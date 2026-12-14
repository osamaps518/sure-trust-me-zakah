# ADR-0018: Recalculate previews every affected year, and saves all of them in one transaction or none

## Status

Accepted, 2026-12-14 (Journey's D6, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). The recorder's preview and its save were built in PR #TBD, for [issue 66](https://github.com/osamaps518/sure-trust-me-zakah/issues/66), and are in [Completed years](../design-zakah/completed-years.md). The dialog ships in the same batch, for [issue 67](https://github.com/osamaps518/sure-trust-me-zakah/issues/67).

## Context

A recorded year can be wrong once the user fixes something: an account they forgot to tick, a balance history corrected in Sure, a rate that was missing. Recalculating it can move its amount, break its hawl, or leave it with nothing due. Each unpaid year after it was counted from its anniversary, so those years change too.

`Zakah::Hawl.new(user, saved_before:)` walks a year as if only the rows before it existed (`app/models/zakah/hawl.rb`). That walk takes the later of the user's stored start and those rows, so once the stored start has moved past a year (a start confirmed after a year with nothing due, say) it walks the newer cycle, not the year asked about. Each row since this round stores the start it was counted from (`start_on`, ADR-0008).

## Decision

- **The preview lists every affected year before anything changes:** the year asked for, and each unpaid year that follows from it, oldest first. A year follows from the one before it when its `start_on` is that year's anniversary, or when it has none (saved before the record existed).
- **Each year is walked from its own row's `start_on`,** with the user's answers as they are now, and not chained in memory. A row with no `start_on` is walked with `saved_before:`, and stays as it is if that walk doesn't end on its anniversary.
- **A year whose hawl broke is removed, and so is every year that follows from a year that breaks, or comes out with nothing due or unknown.** Only those years can be removed: a year that doesn't follow, counted from a start the user confirmed later, isn't in the preview. Each removed year says why: the day the hawl broke, or the earlier year.
- **Each year that stays says whether the record worked out now differs from the one stored,** so Save can be offered when only what counted has changed.
- **Saving works the preview out again under the locks** on the user's `zakah_settings` row and their year rows, and saves only if its digest is the one the user saw: every row updated in place, keeping its `created_at`, and every removed row deleted, in one transaction. Otherwise nothing is saved and the new preview is the answer.
- **It waits for accounts never asked about, and for prices only while their import runs:** it is the user's own request, as Mark paid is (ADR-0010, ADR-0011).

## Alternatives considered

- **Previewing the one year, then deleting it and the unpaid rows after it for the recorder to write again.** Rejected: the later years' results appear only after the save, and the user could lose a year they didn't expect to.
- **Walking every year with `saved_before:` alone.** Rejected: once the stored start has moved past a year, the walk is the newer cycle's.
- **Deleting and recreating a row that stays.** Rejected: it would lose its `created_at`, which starts its headline time (ADR-0015).

## Consequences

- A preview runs one walk per affected year, and saving runs them again.
- A paid year is never touched: Recalculate isn't offered on a paid year or on one with a paid year after it.
- A year that comes out unknown removes the unpaid years after it; the job records them again once it has its outcome.
- A year saved before the record, whose walk no longer ends on it, can't be recalculated: it stays as it is.

## Revisit when

- A preview is too slow with many unpaid years.
