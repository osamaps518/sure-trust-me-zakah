# ADR-0018: Preview and save all affected years together

## Status

Accepted, 2026-12-14

## Context

A corrected balance can reveal that a hawl broke before its anniversary. If the following year started on that anniversary, it loses its start date too. Someone recalculating a single year could unknowingly erase several years of history.

## Decision

Recalculate previews the selected year and every later year that depends on it. It stops at an independent start and explains each proposed removal. If the selected year or any later year is marked paid, recalculation is unavailable.

On save, [`Zakah::YearRecorder`](../../app/models/zakah/year_recorder.rb) locks the user's settings and year records and repeats the calculation. It compares a digest of the proposed changes, including the underlying records, with the preview the user approved. If they differ, it returns a fresh preview without saving. Otherwise it applies every update and removal in one transaction.

## Alternatives considered

Deleting later years and letting the background job rebuild them would reveal which years disappeared only after the user saved. Comparing amounts alone would miss a change in which accounts contributed to the same total.

## Consequences

The user can inspect the full effect before committing. Years that remain keep their original recording dates. Saving repeats the work of the preview and holds the locks while it runs, so other changes to the user's settings may have to wait.

## Revisit when

Recalculating a long history of unpaid years causes noticeable delays.
