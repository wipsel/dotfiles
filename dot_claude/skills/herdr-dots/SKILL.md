---
name: herdr-dots
description: Work on the user's herdr setup together. Discuss a problem, agree on a solution, have subagents build it, and sync it to both machines (wipsel and obelix). Use when the user says "/herdr-dots", or asks to fix, change, extend or discuss their herdr setup (its mods, layouts, keys, theme, settings or Claude integration).
argument-hint: "[problem]"
---

# herdr-dots

We are working on the user's herdr setup. They bring problems, you discuss them and come up with
solutions, subagents do the work, and the result ends up on both machines. Arguments are the first
problem to discuss; without any, ask what is bothering them.

## Discuss
- You are the discussion partner. Per problem: diagnose it, then propose one solution with its
  trade-offs and the alternative you rejected. Disagree when you have reason to.
- Have it built once the user agrees. A new problem needs its own agreement.

## Delegate
- All work goes through subagents: investigation, edits, checks and deploys. This session only
  talks, briefs and relays. This overrides the house preference for working inline.
- At most 5 in flight, and never two editing the same repository at once.
- A brief stands on its own: the problem, what was agreed, the paths below, what to leave alone,
  how to verify, and what to report back.
- Relay the outcome in a few lines, including anything that failed or was skipped.

## Sync
- A change is done when it is committed, pushed, and live and verified on both wipsel and obelix.
  Within this skill that needs no separate permission to push.
- If the work touches the dotfiles, change the chezmoi source, not the deployed file, and apply it
  on both machines. The `dotfiles-sync` skill has the mechanics and the commit convention.
- Apply only the files you changed: `chezmoi apply --exclude=scripts <target>`.
- Leave unrelated uncommitted changes and drift alone and mention them. Never force. Ask the user
  only when two changes contradict each other.

## Where things live
- **herdr config:** `~/.config/herdr-app` on both machines, a git repository of its own
  (`wisse/herdr-config` on GitLab). Read its `CLAUDE.md` (rules, `make check`) and `README.md` (what
  each mod does) first; `AGENTS.md` is herdr's own guide. Saving a mod reloads it live.
- **In it:** `mods/`, `lib/` (code the mods share), `layouts/`, `themes/`, `keys.json`,
  `settings.json`, `tools/` (`branch.js`, `spin.js`).
- **Binaries:** `herdr-app` and `herdr-core` (also as `hc`) in `~/.local/bin`.
- **Dotfiles:** the chezmoi source is `~/programming/github/wipsel/dotfiles` on wipsel and
  `~/.local/share/chezmoi` on obelix. Never run `chezmoi init` on wipsel: it drops that path.
- **herdr in the dotfiles:** `dot_claude/hooks/executable_herdr-namer.py` (names spaces),
  `dot_claude/commands/new-feature.md`, `dot_claude/skills/spin/`, and
  `dot_config/nvim/lua/review/agent.lua` (sends reviews to the agent in the tab).
- **The other machine:** `ssh obelix` or `ssh wipsel` over the tailnet. The login shell is fish, so
  pipe scripts into `ssh <machine> sh -s`. Over ssh obelix can fetch from GitLab but not GitHub:
  push dotfiles commits from wipsel to its `refs/remotes/origin/master`, then merge with `--ff-only`.
