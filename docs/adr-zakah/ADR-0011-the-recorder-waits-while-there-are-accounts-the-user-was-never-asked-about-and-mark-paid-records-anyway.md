# ADR-0011: The recorder waits while there are accounts the user was never asked about; Mark paid records anyway

## Status

Accepted, 2026-12-13 (Journey's D5, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD, for [issue 39](https://github.com/osamaps518/sure-trust-me-zakah/issues/39): the wait. Mark paid's exception comes later in Journey. Both are in [Completed years](../design-zakah/completed-years.md).

## Context

Money moved into an account the user was never asked about reads as a drop, and resets the hawl under three of the madhabs (Journey's Assumptions). A year recorded at that moment is fixed with the wrong figure, and only Recalculate, which the user has to find, corrects it.

Saving the accounts form writes a row of `zakah_account_settings` for every listed account, ticked or not (`app/components/DS/toggle.html.erb`, `app/controllers/zakah/accounts_controller.rb`). So an account with no row was never asked about, with no column needed to say so.

## Decision

- **The recorder doesn't record a year while a visible account the user can open has no `zakah_account_settings` row.** It stops with `:never_asked` and those accounts, and records nothing. A re-check of an `unknown` year stops the same way and leaves the row as it was.
- **Mark paid is the exception** (later in Journey): the user has seen the amount and paid it. Its record lists the accounts never asked about under `never_asked`; the recorder's own records have none.

## Alternatives considered

- **Recording anyway and flagging the year.** Rejected: the correction is then the user's to find.
- **Mark paid waiting too.** Rejected: the payment couldn't be recorded until the form was saved.

## Consequences

- A user who never answers keeps the year unrecorded until they do, or until they pay.
- An account opened in Sure after the anniversary still has to be answered before that year is recorded, though it held nothing then.

## Revisit when

- Users report being stuck on an unrecorded year by an account opened later.
