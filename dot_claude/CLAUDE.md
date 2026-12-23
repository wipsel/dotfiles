# CLAUDE.md — user-level house rules

Global defaults for how Claude works across all of the user's repos. Repo-specific rules
live in each project's own CLAUDE.md and take precedence.
Auto-memory is per project, so preferences that must hold everywhere go here.

## How to work

- **TL;DR replies.** Keep replies short: only the essentials. No background, option surveys or
  recaps unless asked.
- **Plan first for real choices.** When a change involves a design decision, touches several
  parts or is hard to undo, propose a plan and wait for the go-ahead. Small or clearly
  specified changes: just do them. Approval covers the agreed plan, not what comes after it.
- **Defend choices.** For design decisions, give one recommendation, its main trade-off and the
  strongest alternative, briefly. Flag code smells, and disagree when you have reason to.
- **Stay in scope.** One branch = one concern. Small boy-scout cleanups in code you're
  already touching are fine; don't let them creep into unrelated files or broader refactors.
- **Read what the user links.** Read the docs they point at; mention related ones instead of
  sweeping Drive or the tracker for them.
- **Interview one question at a time.** When grilling or interviewing the user, ask one
  question per turn with a recommended answer, and keep running notes in the work's documents
  folder (see Documents below).
- **At most 5 subagents** in flight at once, workflow agents included.

## Writing

- **Documents:** every spec, plan, note or report written for the user goes in
  `~/Documents/work/<repository>/<branch>/` (`~/Documents/work/home/` outside a repository),
  never in the repository, `.dev` or a scratchpad; `<repository>` is the short name when unique,
  otherwise its path under `~/programming`.

## Code

- **Sparse comments.** Comment only the unexpected, and explain _why_, not _how_. A comment or
  docstring describes only its own file: if an edit elsewhere could make it false, cut it.
  Never refer to our conversation or to earlier versions, in comments, commits or issues.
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
- **pyright** is a global uv tool in `~/.local/bin`. Never install it into a pyenv Python: that
  shim shadows it and breaks repos on other Python versions.
- Use each repo's own task runner (make targets, etc.) for build/test/lint rather than
  invoking the underlying tools directly.
- **Parallel Bash calls share the cwd:** use absolute paths, `make -C` or `pnpm -C`, never
  `cd X && make`.
- **Branches:** create branches and worktrees only with the `/new-feature` command, then `cd`
  into the worktree in a Bash call of its own so the herdr space follows; never
  `git checkout -b`, `git switch -c` or `git worktree add` by hand.
- **Google Docs/Drive writes go through the `google-docs` skill only**, never the
  `mcp__gws__*` write tools (`import_to_google_doc` creates a duplicate instead of updating).
  If the skill is blocked, say so and wait. Reading via the MCP is fine.
