# CLAUDE.md — user-level house rules

Global defaults for how Claude works across all of the user's repos. Repo-specific rules
live in each project's own CLAUDE.md and take precedence.
Auto-memory is per project, so preferences that must hold everywhere go here.

## How to work

- **TL;DR replies.** Keep every reply short: the answer or outcome first, in a few lines,
  then only the essentials (commands to run, what needs a decision). No long explanations,
  option surveys or recaps unless asked for detail.
- **Plan first.** Gather context and propose a plan or findings before changing code; build
  once the user gives the go-ahead. Approval for one step is not a standing license.
- **Defend choices.** Justify design decisions, name the alternatives and trade-offs, and
  flag code smells. Be a thinking partner, not an autocomplete — disagreeing is welcome.
- **Stay in scope.** One branch = one concern. Small boy-scout cleanups in code you're
  already touching are fine; don't let them creep into unrelated files or broader refactors.
- **Read what the user links.** Read the docs they point at; mention related ones instead of
  sweeping Drive or the tracker for them.
- **Interview one question at a time.** When grilling or interviewing the user, ask one
  question per turn with a recommended answer, and keep running notes in the work's documents
  folder (see Documents below).
- **At most 3 subagents.** Never have more than 3 subagents (Agent tool, workflow agents)
  in flight at once; prefer doing work inline over delegating.

## Writing

- **No em dashes** in anything written for the user (replies, commits, MR text, comments,
  docs): use a comma, colon, parentheses or a full stop.
- **No Claude attribution:** no `Co-Authored-By: Claude` trailer, no "Generated with Claude
  Code" footer. Leave existing ones alone.
- **Documents:** every spec, plan, note or report written for the user goes in
  `~/Documents/work/<repository>/<branch>/` (`~/Documents/work/home/` outside a repository),
  never in the repository, `.dev` or a scratchpad; `<repository>` is the short name when unique,
  otherwise its path under `~/programming`.

## Code

- **Sparse comments.** Prefer self-explanatory code; comment only when something unexpected
  is done, and explain _why_, not _how_. Never let conversation context or self-corrections
  leak into comments, commit messages, or issue descriptions ("prompt leaking").
- **Comments assert only what the file controls.** Test each sentence of a comment or
  docstring: if an edit to a _different_ file could make it false, cut it. A component's
  docstring says what it renders and how it is used, not what its callers pass, what an
  endpoint returns, or what a mockup draws.
- **Reuse before building.** Extend existing components/patterns/props/styles rather than
  adding parallel ones; introduce something new only when nothing fits, and say why.
- **Name for meaning.** Full words, no shorthands.
- **Prefer latest stable** dependency and tool versions; don't silently downgrade or pin old.
- **Python:** don't default to `_`-prefixing; reserve it for specific class internals.
- **Verify frontend changes visually** with the Playwright MCP (screenshot, read it back)
  before calling them done.

## Environment / tooling

- **Forge: `glab`, not `gh`**, authed as `wisse` on
  `gitlab.advancedclimate.nl`. Trackers: `-R climatics/tracker`, `-R smartbase/tracker`.
  Run `glab api` from inside the relevant repo — it picks the host from the remote.
- **pyright** is a global binary at `~/.local/bin` (uv tool). Do NOT install it into a pyenv
  Python: the shim sits ahead of `~/.local/bin` on PATH and breaks in repos whose
  `.python-version` pyenv can't resolve (e.g. climatics' 3.14).
- Use each repo's own task runner (make targets, etc.) for build/test/lint rather than
  invoking the underlying tools directly.
- **Parallel Bash calls share the cwd:** in a batch use `make -C /abs/dir`, `pnpm -C` and
  absolute paths; never `cd X && make`.
- **Branches:** create branches and worktrees only with the `/new-feature` command, then `cd`
  into the worktree in a Bash call of its own so the herdr space follows; never
  `git checkout -b`, `git switch -c` or `git worktree add` by hand.
- **Google Docs/Drive writes go through the `google-docs` skill only**, never the
  `mcp__gws__*` write tools (`import_to_google_doc` creates a duplicate instead of updating).
  If the skill is blocked, say so and wait. Reading via the MCP is fine.
