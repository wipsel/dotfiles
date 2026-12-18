Turn the work in this session into a branch: make the branch and its worktree, then move this session into the worktree so the herdr space follows.

Arguments: $ARGUMENTS
One of:
- an issue number (`1530`): its branch when it has one, else `<number>-<slug of the issue's title>` from the repository's tracker;
- an issue number and words (`1530 deploy io config`): `1530-deploy-io-config`;
- a branch name, new or existing (local or on origin).

If $ARGUMENTS is empty, propose a name from the conversation (the issue number first when there is one) and ask before going on.

Steps:
1. Run `node ~/.config/herdr-app/tools/branch.js $ARGUMENTS`. The script works in the repository of the folder it runs in: run it from the current directory, or, when the work belongs in another repository, from that repository's main checkout (`cd <main checkout> && node …`, in one Bash call). It makes the branch (a new one from fresh `origin/<default branch>`, without an upstream) and its worktree at `<repository>/.worktrees/<branch>`, or finds the checkout the branch already has. Its stdout is the worktree's path and nothing else; its stderr says where this work's documents go and how many uncommitted changes stay behind in the checkout it ran in.
2. In a Bash call of its own, run only `cd <the printed path>`.
3. Once that call has returned, run only `pwd`, again in a call of its own. When it prints the worktree's path, every command from here on runs in the worktree. When it prints anything else, the move was undone, because the worktree is outside the folders this session may work in: tell the user that plainly, give them the line that does move the session, `/cd <the printed path>`, and wait. Never go on as if the move worked.
4. When the worktree belongs to another repository than the one this session started in, read `CLAUDE.md` and, when there is one, `.claude/CLAUDE.md` at the worktree's root before changing code, and follow them: this session did not load them.
5. Tell the user the branch, the worktree path and the documents folder. If uncommitted changes stayed behind, say so and ask before moving any of them.

If the script fails, show its error and stop. Never make a branch or worktree another way (`git checkout -b`, `git switch -c`, `git worktree add`).
