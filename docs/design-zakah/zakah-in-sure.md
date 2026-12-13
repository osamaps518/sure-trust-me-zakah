# Zakah in Sure

A seam is a line in one of Sure's own files that mentions zakah. Each follows the pattern Sure uses for its own optional pages and does nothing while zakah is off. Why they stay in Sure's files and how the list is kept true: [ADR-0012](../adr-zakah/ADR-0012-a-seam-stays-in-sures-file-when-it-follows-sures-own-pattern-and-a-test-pins-the-list.md).

## The seams

| What | File | Lines |
|---|---|---|
| The route, `resource :zakah` | `config/routes.rb` | 3 |
| The navigation item, `zakah_nav_item` | `app/helpers/application_helper.rb` | 6 |
| The item in the sidebar's list | `app/views/layouts/application.html.erb` | 1 |
| The toggle's card in Preferences | `app/views/settings/preferences/show.html.erb` | 1 |
| The toggle's save | `app/controllers/settings/preferences_controller.rb` | 3 |
| The user: `zakah_enabled?`, `zakah_setting_or_default`, the setting and the years | `app/models/user.rb` | 5 |
| The assistant's tool list, `get_zakah` for a user with zakah on | `app/models/assistant.rb` | 1 |
| The demo task, `demo_data:zakah` | `lib/tasks/demo_data.rake` | 4 |
| The sidebar's label | `config/locales/views/layout/en.yml` | 1 |
| The breadcrumb's label | `config/locales/breadcrumbs/en.yml` | 1 |
| Zakah's three tables | `db/schema.rb` | 13 |
| The link in the onboarding guide | `docs/onboarding/guide.md` | 1 |
| The toggle's tests | `test/controllers/settings/preferences_controller_test.rb` | 22 |
| The user's methods' tests | `test/models/user_test.rb` | 16 |
| The tool list's tests | `test/models/assistant_test.rb` | 4 |

Two of zakah's own files mention it without saying so in their path, so the list holds them too: the migration that made Maliki the default madhab, `db/migrate/20261205140000_make_maliki_the_default_madhab.rb` (3), and its test, `test/migrations/make_maliki_the_default_madhab_migration_test.rb` (4).

Neither `User` nor `Account` has an association to `zakah_account_settings`: the foreign keys delete a user's or an account's answers with them (`db/schema.rb`).

## The test

`test/architecture/zakah_seams_test.rb` holds the list above as `SEAMS`: 17 files, each with its number of lines that contain `zakah` in any case. It reads every file under `app`, `bin`, `config`, `db`, `lib`, `spec`, `test` and `docs`, with no git, and skips:

- a file whose path contains `zakah`: it is zakah's own;
- `docs/reviews/` and `app/assets/builds/`, which git doesn't track.

It fails when an unlisted file mentions zakah, when a listed file's number differs, and when a listed file is gone or no longer mentions it. The message has one line per file at fault, for example:

```
  app/models/family.rb: not listed, 1 found
  config/routes.rb: 3 pinned, 4 found
```

## What it can't tell

- **What a line does.** It counts lines. That a changed seam still does nothing with zakah off is the reviewer's to check.
- **Files it doesn't read.** The root's own files, `README.md` among them, and Sure's other folders (`.github/`, `public/`, `mobile/`, `desktop/`, `charts/`, `vendor/` and the rest). A seam there isn't noticed.
- **A line moved within a file,** or one swapped for another in the same file: the number stays the same.

Locally it also reads files git ignores under its folders, such as `docs/superpowers/`. One that mentions zakah fails the test on that machine only.

## Changing the list

A pull request that adds, removes or moves a seam changes `SEAMS` in the test and the table above in the same commit, and the reviewer reads the changed lines. A file renamed shows as two lines in the failure: the old path pinned with none found, and the new one not listed.
