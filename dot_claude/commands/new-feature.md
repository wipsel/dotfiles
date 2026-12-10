Turn the work in this session into a branch: make the branch and its worktree, then move this session into the worktree so the herdr space follows.

Arguments: $ARGUMENTS
One of:
- an issue number (`1530`): its branch when it has one, else `<number>-<slug of the issue's title>` from the repository's tracker;
- an issue number and words (`1530 deploy io config`): `1530-deploy-io-config`;
- a branch name, new or existing (local or on origin).

If $ARGUMENTS is empty, propose a name from the conversation (the issue number first when there is one) and ask before going on.

Steps:
1. From the current directory, run `node ~/.config/herdr-app/tools/branch.js $ARGUMENTS`. It makes the branch (a new one from fresh `origin/<default branch>`, without an upstream) and its worktree at `<repository>/.worktrees/<branch>`, or finds the checkout the branch already has. Its stdout is the worktree's path and nothing else; its stderr says where this work's documents go and how many uncommitted changes stay behind in the current checkout.
2. In a Bash call of its own, run only `cd <the printed path>`. Every command after it runs in the worktree.
3. Tell the user the branch, the worktree path and the documents folder. If uncommitted changes stayed behind, say so and ask before moving any of them.

If the script fails, show its error and stop. Never make a branch or worktree another way (`git checkout -b`, `git switch -c`, `git worktree add`).
