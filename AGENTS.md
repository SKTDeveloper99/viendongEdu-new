# Viễn Đông app (viendongEdu-new)

Lanes (owner 2026-12-17): every piece of work is one branch `claude/<topic>`
in a worktree under `.claude/worktrees/` (never beside the repo), opened as
one pull request into `main`. A PR merges only when the Flutter check is
green; the branch and worktree go away on merge.

Never run `flutter build` or change the version name or build number
without the owner's word in the current message. Never push to `tdat535/*`.
Do not add AI coauthor, sign-off or generated-by lines to commits or files.
