# ADR-0008: A year's row gains `start_on`, `outcome` and one JSON `record`, and `paid_on` replaces `paid_at`

## Status

Accepted, 2026-12-13 (Journey's D3, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD, for [issue 36](https://github.com/osamaps518/sure-trust-me-zakah/issues/36): the migration, its check constraints and `ZakahYear`. The row and the record's shape are in [Completed years](../design-zakah/completed-years.md).

## Context

`project.md` D6 ([`docs/specs-zakah/project.md`](../specs-zakah/project.md)) makes a completed year a saved row that holds its outcome (due, nothing due or unknown), its amount and how the amount was reached: the rules, the nisab, the figures, and each counted account's name, kind, treatment and value. It says what a row holds, not how.

Before this, a row held the anniversary, the amount, its currency and `paid_at`, the time of the click (`db/migrate/20261205160000_create_zakah_years.rb`). A missing amount meant the estimate was incomplete. Only due and incomplete years were saved (`app/models/zakah/report.rb` before this change).

Nothing queries a year's figures: the card, the history and the assistant read whole rows. The walk and the recorder do query the outcome, to stop at an unknown year. Journey's J3 asks for the date the user paid, not when they clicked.

## Decision

- **Four columns.** `start_on` (date) is the start the year was counted from. `outcome` (string, not null) is `due`, `nothing_due` or `unknown`. `paid_on` (date) replaces `paid_at`. `record` (`jsonb`, not null, default `{}`) holds what counted, as `zakah_settings.custom_rules` holds the user's own rules.
- **Three check constraints,** written as `zakah_account_settings`'s are (`db/migrate/20261204120000_create_zakah_settings.rb`): the outcome is one of the three; the amount is present exactly when the outcome is `due`; `paid_on` is set only on a `due` year.
- **Existing rows.** A row with an amount becomes `due`, one without becomes `unknown`. Each `paid_at` becomes a date in the family's time zone (`Family#resolved_time_zone`), converted in Ruby because the zone names are Rails's, not Postgres's. `start_on` stays null and `record` empty. Rolling back puts `paid_at` at the start of `paid_on` in that zone.
- **`ZakahYear`** (`app/models/zakah_year.rb`) has `enum :outcome` with a prefix, so `due` still returns the amount as `Money`. `mark_paid(on:)` takes a date and refuses one after the family's today, and anything but a due year. `record!` goes: the year recorder is the only writer of a row (Journey).

## Alternatives considered

- **The figures in columns, the rules and account lines in JSON.** This was the session's first design. Rejected: columns that nothing filters on, and two places to read one year.
- **A table of account lines per year.** Rejected: a fourth zakah table for data that is only ever read with its year.
- **Keep `paid_at` and store a date in it** (Codex's design). Rejected: a name that says time and holds a date misleads.
- **A version key in the record.** Rejected: it is for a later shape nobody has asked for. Old rows already have an empty record, so readers handle a missing one from the start.

## Consequences

- A figure inside the record can't be filtered in SQL. If a later shape changes it, readers handle both shapes.
- Readers treat `{}`, or a missing key, as "no record". Every row saved before this has one, and the page says "No record of what counted for this year."
- The time of a payment is gone. An old `paid_at` keeps only its date in the family's zone.
- Rolling back drops every start, outcome and record.
- The report no longer saves years (`project.md` D4), and nothing writes one until the recorder is built later in the same batch.

## Revisit when

- Something has to query a figure across years.
