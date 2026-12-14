-- One review at a time: the repo read for a scope, its changed files, the
-- branch's stored drafts and the merge request. Review buffers and decorations
-- read from here.
local diff = require("review.diff")
local drafts = require("review.drafts")
local git = require("review.git")
local gitlab = require("review.gitlab")
local util = require("review.util")

local M = {}

---@type table?
M.current = nil

-- The session being started, until its first read is done.
local opening = nil

-- GitLab usernames per host, asked once per Neovim.
local usernames = {}

-- How long starting a review waits for GitLab to say which merge request the
-- branch has.
local LOOKUP_TIMEOUT_MS = 4000

local Session = {}
Session.__index = Session

local function new(cwd)
    return setmetatable({
        cwd = cwd,
        scope = "branch",
        checkout = nil,
        repo = nil,
        files = {},
        by_path = {},
        order = {},
        details = {},
        buffers = {},
        store = nil,
        state = nil,
        mr = nil,
        mr_error = nil,
        mr_loading = false,
        mr_checked = false,
        lookup_error = nil,
        read_base = nil,
        warned = {},
        loading = false,
        loaded_at = 0,
        waiting = {},
    }, Session)
end

--- The session, started for `cwd` when there is none or it's for another
--- checkout. Calls `on_ready(session)` once the repo has been read, or reports
--- why it couldn't be.
function M.ensure(cwd, on_ready)
    local session = M.current
    if
        session
        and session.repo
        and vim.startswith(cwd .. "/", session.repo.top .. "/")
    then
        on_ready(session)
        return
    end
    if opening then
        util.notify("Still opening the review")
        return
    end
    session = new(cwd)
    opening = session
    session:start(function(ok)
        opening = nil
        if ok then
            if M.current and M.current ~= session then
                M.current:dispose()
            end
            M.current = session
            on_ready(session)
        end
    end)
end

function Session:dispose()
    for _, buf in pairs(self.buffers) do
        if vim.api.nvim_buf_is_valid(buf) then
            pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
    end
    self.buffers = {}
end

--- What the scope "branch" compares against: the chosen base branch as `ref`;
--- else the remembered merge request as `merge_request`, with its base commit
--- as `commit` and its target branch as `ref`; else nothing (automatic:
--- origin/HEAD, develop, main or master).
function Session:base()
    local state = self.state
    if state.base then
        return { ref = state.base }
    end
    local mr = state.merge_request
    if mr then
        return {
            ref = "origin/" .. mr.target,
            commit = mr.base_sha,
            merge_request = mr,
        }
    end
    return {}
end

local function same_base(one, other)
    return one.ref == other.ref and one.commit == other.commit
end

--- The base of the scope "branch" in words: the merge request's target branch
--- and number when GitLab's base commit is used (origin/<target> when the
--- local branch stood in for it), else the branch compared against.
function Session:base_name()
    local repo = self.repo
    if not repo or not repo.merge_base then
        return "?"
    end
    local mr = repo.wanted.merge_request
    if mr and repo.base_commit == "used" then
        return ("%s (!%d)"):format(mr.target, mr.iid)
    end
    if mr and repo.base == "origin/" .. mr.target then
        return ("%s (!%d)"):format(repo.base, mr.iid)
    end
    return repo.base
end

--- Why the scope "branch" may not compare what it should, for as long as it
--- holds: a base branch that doesn't resolve, GitLab's base commit unusable
--- here, the merge request unknown, or a local HEAD other than the merge
--- request's.
function Session:warnings()
    local repo = self.repo
    if self.scope ~= "branch" or not repo then
        return {}
    end
    local warnings = {}
    if repo.unresolved then
        table.insert(warnings, repo.unresolved .. " not found")
    end
    if self.state.base then
        return warnings
    end
    local wanted = repo.wanted.merge_request
    if wanted and not wanted.base_sha then
        table.insert(warnings, "GitLab gave no base commit")
    elseif repo.base_commit == "missing" then
        table.insert(warnings, "GitLab's base commit is missing locally")
    elseif repo.base_commit == "unrelated" then
        table.insert(warnings, "GitLab's base commit isn't in HEAD's history")
    end
    if self.lookup_error then
        table.insert(
            warnings,
            "merge request lookup failed: " .. self.lookup_error
        )
    end
    local mr = self.state.merge_request
    if self.mr_checked and mr and mr.head_sha and mr.head_sha ~= repo.head then
        table.insert(warnings, "HEAD isn't the merge request's head")
    end
    return warnings
end

-- Notifies each warning once, when it starts to hold.
function Session:announce_warnings()
    local holding = {}
    for _, warning in ipairs(self:warnings()) do
        holding[warning] = true
        if not self.warned[warning] then
            util.warn(
                ("Comparing against %s: %s"):format(self:base_name(), warning)
            )
        end
    end
    self.warned = holding
end

function Session:where()
    return self.repo and self.repo.top or self.cwd
end

function Session:scope_words()
    local repo = self.repo or {}
    if self.scope == "work" then
        return "uncommitted changes"
    end
    if self.scope == "since" then
        return repo.snapshot and "what changed since the last review was sent"
            or "uncommitted changes (nothing sent yet)"
    end
    if self.scope:sub(1, 7) == "commit:" then
        local sha = self.scope:sub(8)
        for _, commit in ipairs(repo.commits or {}) do
            if commit.sha == sha then
                return ("commit %s %s"):format(commit.short, commit.subject)
            end
        end
        return "commit " .. sha:sub(1, 8)
    end
    if repo.merge_base then
        return ("branch %s against %s"):format(
            repo.branch or "HEAD",
            self:base_name()
        )
    end
    return "uncommitted changes (no base branch found)"
end

--- A short name for the scope, for titles.
function Session:scope_label()
    if self.scope == "work" then
        return "uncommitted"
    end
    if self.scope == "since" then
        return self.repo and self.repo.snapshot and "since last send"
            or "since last send (none)"
    end
    if self.scope:sub(1, 7) == "commit:" then
        return "commit " .. self.scope:sub(8, 15)
    end
    local label = "branch vs " .. self:base_name()
    for _, warning in ipairs(self:warnings()) do
        label = label .. " · ⚠ " .. warning
    end
    return label
end

--- Finds the checkout, settles what the scope "branch" compares against and
--- reads the repo. Calls `on_done(ok)`.
function Session:start(on_done)
    git.locate(self.cwd, function(checkout, err)
        if not checkout then
            util.error(err)
            on_done(false)
            return
        end
        self:load_state(checkout)
        if self.state.base or self.state.merge_request ~= nil then
            self:refresh(on_done)
            self:load_mr()
            return
        end
        self:wait_for_mr(function()
            self:refresh(on_done)
        end)
    end)
end

-- Loads the stored state of `checkout`'s branch, forgetting what was known
-- about the merge request of the branch before.
function Session:load_state(checkout)
    self.checkout = {
        top = checkout.top,
        branch = checkout.branch,
        origin = checkout.origin,
    }
    self.store = drafts.load(checkout.gitdir)
    self.state = self.store:of(checkout.branch)
    self.mr, self.mr_error, self.lookup_error = nil, nil, nil
    self.mr_checked = false
    self.warned = {}
end

-- Looks the merge request up and calls `on_settled()` once it's known which
-- one it is, or after LOOKUP_TIMEOUT_MS, saying it's waiting meanwhile.
function Session:wait_for_mr(on_settled)
    local settled = false
    local function settle()
        if not settled then
            settled = true
            on_settled()
        end
    end
    self:load_mr(settle)
    if settled then
        return
    end
    util.notify(
        ("Looking up the merge request of %s…"):format(self.checkout.branch)
    )
    vim.defer_fn(function()
        if not settled then
            self.lookup_error = ("no answer within %d s"):format(
                LOOKUP_TIMEOUT_MS / 1000
            )
            settle()
        end
    end, LOOKUP_TIMEOUT_MS)
end

--- Reads the repo again. Calls `on_done(ok)`; refreshes asked for while one
--- runs share its result.
function Session:refresh(on_done)
    if on_done then
        table.insert(self.waiting, on_done)
    end
    if self.loading then
        self.again = true
        return
    end
    self.loading = true
    local base = self:base()
    self.read_base = base
    git.read(self.cwd, self.scope, base, function(repo, err)
        self.loading = false
        if not repo then
            util.error(err)
            self:finish_refresh(false)
            return
        end
        local moved = self.checkout.top ~= repo.top
            or self.checkout.branch ~= repo.branch
        repo.wanted = base
        self.repo = repo
        if moved then
            self:load_state(repo)
            if not same_base(self:base(), base) then
                -- The branch's own base wasn't known when this read started.
                self.again = true
            end
            self:load_mr()
        end
        if repo.truncated then
            util.warn(
                "The diff is too large to read whole; the last files are left out"
            )
        end
        self:set_files(diff.parse(repo.diff, false))
        repo.diff = nil
        self.loaded_at = vim.uv.now()
        if self.again then
            self.again = false
            self:refresh()
            return
        end
        self:finish_refresh(true)
    end)
end

function Session:finish_refresh(ok)
    local waiting = self.waiting
    self.waiting = {}
    for _, callback in ipairs(waiting) do
        callback(ok)
    end
    if ok then
        self:announce_warnings()
        vim.api.nvim_exec_autocmds("User", { pattern = "ReviewRefreshed" })
    end
end

function Session:set_files(files)
    self.files = files
    self.by_path, self.order = {}, {}
    for index, file in ipairs(files) do
        self.by_path[file.path] = file
        self.order[file.path] = index
    end
end

-- What a file's whole-file diff depends on besides its own changes.
function Session:endpoints_key()
    local repo = self.repo
    return table.concat({
        self.scope,
        repo.merge_base or "",
        repo.head or "",
        repo.snapshot or "",
        repo.tree or "",
    }, ":")
end

--- A changed file's rows with the whole file as context: { rows, binary, status
--- }, or nil when `path` isn't changed in this scope. Read when first asked for
--- and again when the diff changed.
function Session:detail(path)
    local file = self.by_path[path]
    if not file then
        return nil
    end
    local key = self:endpoints_key() .. "\0" .. file.text
    local cached = self.details[path]
    if cached and cached.key == key then
        return cached
    end
    local text = file.binary and ""
        or git.file_diff_wait(self.repo, self.scope, path)
    local parsed = text and diff.parse(text, true)[1]
    local detail = {
        key = key,
        rows = parsed and parsed.rows or {},
        binary = file.binary,
        status = file.status,
        failed = text == nil,
    }
    self.details[path] = detail
    return detail
end

function Session:comments()
    return self.state and self.state.comments or {}
end

function Session:save()
    if self.store then
        self.store:save()
    end
end

function Session:find_comment(id)
    for index, comment in ipairs(self:comments()) do
        if comment.id == id then
            return comment, index
        end
    end
end

function Session:threads()
    return self.mr and self.mr.threads or {}
end

function Session:find_thread(id)
    for _, thread in ipairs(self:threads()) do
        if thread.id == id then
            return thread
        end
    end
end

function Session:included(id)
    return vim.tbl_contains(self.state and self.state.included or {}, id)
end

function Session:project()
    return self.checkout and gitlab.project_of(self.checkout.origin)
end

--- Loads the branch's merge request in the background: first which one it is,
--- which settles the base (`on_found()` is called then, or at once when there
--- is nothing to ask), then its approvals and threads, after which the views
--- redraw.
function Session:load_mr(on_found)
    on_found = on_found or function() end
    local project = self:project()
    local branch = self.checkout and self.checkout.branch
    if not project or not branch or self.mr_loading then
        on_found()
        return
    end
    if vim.fn.executable("glab") == 0 then
        self.mr_error = "glab is not installed here"
        self.lookup_error = self.mr_error
        on_found()
        return
    end
    self.mr_loading = true
    util.async(function()
        local function moved()
            return self.checkout.branch ~= branch
        end
        local mr, err = gitlab.find_merge_request(project, branch)
        if moved() then
            self.mr_loading = false
            return
        end
        self:take_lookup(mr, err)
        on_found()
        if mr then
            if usernames[project.host] == nil then
                usernames[project.host] = gitlab.username(project.host) or false
            end
            self.me = usernames[project.host] or nil
            mr, err = gitlab.load_details(mr)
        end
        self.mr_loading = false
        if moved() then
            return
        end
        if mr == nil then
            self.mr, self.mr_error = nil, err
        else
            self.mr, self.mr_error = mr or nil, nil
        end
        vim.api.nvim_exec_autocmds("User", { pattern = "ReviewMergeRequest" })
    end)
end

-- Takes in which merge request the branch has (`mr`: false for none, nil when
-- GitLab couldn't be asked, `err` saying why): remembers it for the next
-- review of the branch and reads the repo again when it moved the base.
function Session:take_lookup(mr, err)
    if mr == nil then
        self.mr_error, self.lookup_error = err, err
        self:announce_warnings()
        return
    end
    self.lookup_error = nil
    self.mr_checked = true
    local remembered = mr
            and {
                iid = mr.iid,
                target = mr.target,
                base_sha = mr.refs and mr.refs.base_sha,
                head_sha = mr.refs and mr.refs.head_sha,
            }
        or false
    if not vim.deep_equal(remembered, self.state.merge_request) then
        self.state.merge_request = remembered
        self:save()
    end
    if self.read_base and not same_base(self.read_base, self:base()) then
        self:refresh(function(ok)
            if ok then
                util.notify(
                    ("Base is now %s · %s"):format(
                        self:base_name(),
                        util.plural(#self.files, "file")
                    )
                )
            end
        end)
        return
    end
    self:announce_warnings()
    vim.api.nvim_exec_autocmds("User", { pattern = "ReviewMergeRequest" })
end

return M
