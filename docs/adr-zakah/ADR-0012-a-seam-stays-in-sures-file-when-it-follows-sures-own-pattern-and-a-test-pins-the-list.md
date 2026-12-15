# ADR-0012: A seam stays in Sure's file when it follows Sure's own pattern, and a test pins the list

## Status

Accepted, 2026-12-13 (`project.md` D3, [`docs/specs-zakah/project.md`](../specs-zakah/project.md)). Built in PR #51, for [issue 45](https://github.com/osamaps518/sure-trust-me-zakah/issues/45): the test, and the two associations nothing read removed. The list as built is in [Zakah in Sure](../design-zakah/zakah-in-sure.md).

One exception, decided by the owner on 2026-12-15 and built in PR #TBD, for [issue 92](https://github.com/osamaps518/sure-trust-me-zakah/issues/92): a line in Sure's `app/controllers/pwa_controller.rb` that fixes a bug of Sure's own. It isn't a seam: it doesn't mention zakah, so the test doesn't see it, and it works with zakah off too. It is here because the bug can refuse the first zakah form sent after login. What it does, and what it leaves open: [Zakah in Sure](../design-zakah/zakah-in-sure.md#a-fix-in-sure-that-isnt-a-seam).

## Context

Zakah is built into a copy of Sure, not beside it. It needs Sure's users, account permissions, balances, navigation and assistant, so some of Sure's own files have to mention it: a route, a navigation item, the preferences toggle, the user's associations, the assistant's tool list, the demo task. A reviewer asks where zakah touches Sure, and a list in a document goes stale the first time someone adds a line and forgets it.

Sure already pins lists this way: `test/architecture/ai_feature_guard_test.rb` scans the controllers against a constant and tells the reader what to add when it fails.

Two associations, `has_many :zakah_account_settings` on `User` and on `Account`, were seams that nothing read. The foreign keys already delete those rows (`on_delete: :cascade` in `db/schema.rb`), so they only made Sure's `Account` model a seam.

## Decision

- **A seam stays in Sure's file** when it follows the pattern Sure uses for its own optional pages and does nothing while zakah is off.
- **A test pins the list:** `test/architecture/zakah_seams_test.rb` holds each file of Sure's that mentions zakah with the number of its lines that do, and fails when an unlisted file starts to, when a listed file's number changes, or when a listed file is gone. Its message lists every file at fault with both numbers and says where to change the list.
- **It reads eight folders:** `app`, `bin`, `config`, `db`, `lib`, `spec`, `test` and `docs`, without git, skipping `docs/reviews/` and `app/assets/builds/`, which git doesn't track. A file whose path says zakah is zakah's own and isn't read.
- **The two unused associations go.** Deleting a user or an account still deletes their answers, by the foreign key alone.

## Alternatives considered

- **A Rails engine.** Rejected: it would still need Sure's users, permissions, balances, navigation and assistant, so the seams would stay, only further from view.
- **The list in a document only.** Rejected: nothing would notice a new seam.
- **Pin the files without the numbers.** Rejected: most seams are in Sure's code files, and a new line in one of them would pass.
- **Find the files with `git ls-files`.** Rejected: git doesn't run in the dev container from a worktree, so the test could only pass in CI.
- **Scan the whole repo.** Rejected: the root holds untracked folders (`.worktrees/`, `log/`, `tmp/`, `node_modules/`). The root's own files, `README.md` among them, are left unread with them.

## Consequences

- A pull request that adds or removes a zakah line in a listed file changes the test's number and the design doc's list too.
- The test counts lines. That a seam still does nothing with zakah off stays a reviewer's job.
- A seam in the root's own files or in Sure's other folders (`.github/`, `public/`, `mobile/` and the rest) isn't noticed.
- Locally, a file git ignores under the eight folders (`docs/superpowers/`, for one) fails the test if it mentions zakah.

## Revisit when

- Zakah is proposed to upstream Sure.
