# ADR-0020: The start-date form asks what a date means, and only "Correct my original date" can go before a recorded year

## Status

Accepted, 2026-12-14 (Journey's D7, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). It answers `project.md`'s open question 1 and settles `project.md` D6's request that changes the hawl start. The recorder's three answers were built in PR #TBD, for [issue 69](https://github.com/osamaps518/sure-trust-me-zakah/issues/69), and are in [Completed years](../design-zakah/completed-years.md). The form that asks ships in the same batch, for [issue 70](https://github.com/osamaps518/sure-trust-me-zakah/issues/70).

## Context

The start date is one overwritten date (`ZakahSetting#confirm_hawl_start`), and the field had one meaning. A truthful old date gave years that couldn't be paid. A date before the latest recorded year was saved and then ignored, because the walk takes the later of the stored start and the rows (`Zakah::Hawl#saved_start_on`). A new date saved while a completed year had no row dropped that year unseen.

The same date can mean different things. An account opened with Sure's default date two years back makes a date that means "this never happened" look like a new hawl.

## Decision

- **The user says what the date means.** When the date implies a completed year, or years are recorded, or a year has completed under the current start with no row, there are three answers, each an entry point of `Zakah::YearRecorder`:
  - **"I already paid those years"** stores the date's latest anniversary on or before today, or the date itself when it has none yet, as the confirmed start. No row is written, and it waits for nothing.
  - **"Start a new hawl"** records the years under the old start that ended before the new date, then saves the new date as the confirmed start. A year that would have ended on or after the new date never completed, so it isn't recorded.
  - **"Correct my original date"** previews the years from the new date, each walked from the anniversary of the one before while that one is due. The unpaid rows on or after the new date change or are removed, and a year with no row is added. Saved with the preview's digest, those rows are replaced by new ones, with a new `created_at`, and the new date is saved as the confirmed start. The digest also covers the start stored when the preview was taken, and its confirmation, so a preview is stale once another request saves a start, even when no row changes.
- **Only a correction can go before a recorded year.** The first two refuse a start on or before the latest recorded anniversary (`:start_before_recorded`), and the form names it. A paid year on or after the new date refuses a correction (`:paid_year_in_the_way`) until that payment is undone.
- **Each answer is saved whole or not at all,** under the lock on the user's `zakah_settings` row, in one transaction with the start. When a year it needs waits, for prices while their import runs or for accounts never asked about, nothing is saved.
- **The price import is queued at once,** not after the transaction commits, so an import asked for by an answer that saves nothing outlives its rollback. The form would otherwise say prices are coming while no import runs.

## Alternatives considered

- **The date deciding by itself:** after the latest anniversary a new hawl, before it a correction. Rejected: an account opened with Sure's default date makes a date that means "this never happened" look like a new hawl.
- **Always correcting, or always a new hawl.** Rejected: each one is wrong for the user the other fits, and a correction rewrites unpaid years.
- **A new hawl recording every year ended by today.** Rejected: a new hawl dated inside what would have been a later year says that year never completed, and the new date would then be refused as on or before the latest recorded anniversary.

## Consequences

- Someone with recorded years answers one more question when they change the date.
- A corrected row is a new row, so its headline time starts again (ADR-0015), and a second apply with the same digest finds new row ids and saves nothing.
- A start saved after a year that can't be worked out is followed (ADR-0019), so "I already paid those years" gets a user off it.

## Revisit when

- A paid year has to be corrected.
