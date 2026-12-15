# ADR-0020: Ask what a change of hawl start means

## Status

Accepted, 2026-12-14

## Context

Overwriting a hawl start could silently discard a completed year the app had yet to record. An earlier date could also be saved and then ignored because the calculation continued from the latest recorded anniversary. The date alone cannot tell us which years the user wants to keep.

## Decision

When a year has ended under the current or proposed start, or a year is already recorded, [ask the user what the date means](../../app/controllers/zakah/hawl_controller.rb).

- **I already paid those years** advances the start to the latest anniversary on or before today, using the entered date if none has passed. It creates no payment or year records.
- **Start a new hawl** records completed years under the old start that ended strictly before the new date, then saves the date.
- **Correct my original date** previews which years the correction would add, replace or remove from that date onward. The user must undo any payment in that period before correcting it.

Only a correction can set the start on or before the latest recorded anniversary. The recorder saves the date and all affected years in one transaction.

## Alternatives considered

Treating every later date as a new hawl would preserve years calculated from an erroneous original date. Treating every change as a correction could rewrite valid unpaid years.

## Consequences

A correction replaces records and restarts the 28-day display period. If a missing price prevents the save, the import stays queued so a later attempt can succeed.

## Revisit when

Users need to correct a date while preserving payments in the affected years.
