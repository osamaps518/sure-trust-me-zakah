# ADR-0019: An unknown year holds back only the cycle that chains from it: a start the user confirmed after its anniversary is followed

## Status

Accepted, 2026-12-14 (Journey's D12, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). It narrows `project.md` D6's rule on an unknown year, which names this exception. Built in PR #TBD, for [issue 68](https://github.com/osamaps518/sure-trust-me-zakah/issues/68), and in [Completed years](../design-zakah/completed-years.md).

## Context

A year recorded as `unknown` kept the running cycle on it and stopped the recorder, whatever start was saved later (`Zakah::Report#provisional_year` and `#walk_options`, `Zakah::YearRecorder#record_next`). When an account's history in Sure starts after that year, no answer and no fix in Sure ever works it out, so the user never got off it. A start saved after it was saved and then ignored.

`project.md` D6 holds later years back because an unknown year can still come out as nothing due, which withdraws the start of the year after it. A start the user gave themselves doesn't depend on that year: the walk already takes the later of the stored start and the rows (`Zakah::Hawl#saved_start_on`).

## Decision

- **While the user's stored start is confirmed and later than an `unknown` row's anniversary, that row holds nothing back.** The running cycle follows the stored start, its completed year is listed as provisional, and the recorder records the years from it.
- **The row stays.** It is still listed as "Not worked out yet", still re-checked, and still offered Recalculate.
- **Its re-check stands alone.** When it stops for prices or accounts, the recorder goes on to the next `unknown` row and then to the years after the stored start. So `needs_recording?` checks each year's prices on their own: the provisional year's, and each `unknown` row's that is behind the answers and that the recorder reaches.
- **An `unknown` row on or after the stored start holds back as before,** and so does every `unknown` row while the start isn't confirmed.
- **The job's re-check sets `nothing_due` when no row follows from the year:** the row after it follows when its `start_on` is that year's anniversary, or when it has none. A row counted from a start confirmed later doesn't, and a year with nothing due withdraws only the start of the year that follows from it.

## Alternatives considered

- **"Correct my original date" also removing the unpaid rows before a later new date.** Rejected: the stored start stays the user's first date while the rows chain forward, so every row since that first date would be in the correction's way, and one paid year among them refuses it until that payment is undone.
- **A known limit in the design doc.** Rejected: it is the dead end Journey sets out to remove, and the spec says it can't be reproduced after the build.

## Consequences

- The unknown year stays in the history for good, with no amount.
- It changes what Batch 1 built in the report's provisional year and running cycle, and in the recorder's stop, and their tests gain the cases above. Batch 1's tests of an unknown row that holds back pass unchanged.
- An old year's missing prices no longer hold back the years from a later start.

## Revisit when

- A year's figure comes to depend on the year before it, as deducting an earlier year's unpaid zakah would make it.
