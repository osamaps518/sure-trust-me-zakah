# ADR-0008: Store a snapshot of each completed year

## Status

Accepted, 2026-12-13

## Context

The original calculator saved the amount due for each completed year but discarded the information used to calculate it. If someone later removed an account or changed their madhab, the calculator could no longer explain the old amount. It also saved the time someone clicked Mark paid, which could be days after they paid.

## Decision

Keep one row per user and anniversary in `zakah_years`. Store the start date, outcome, amount, currency and payment date in columns. The database distinguishes `due`, `nothing_due` and `unknown`. A due year must have an amount and can have a payment date. Other years have neither.

Store the explanation together in a JSONB column. It includes the rules, nisab, figures, account names and values, and gaps in the calculation. See the [migration](../../db/migrate/20261213100000_add_record_to_zakah_years.rb).

## Alternatives considered

Separate columns for each figure and a table for account details would make comparisons across years easier. The calculator reads those details together for one year, so a separate table would add a join to reconstruct the same explanation.

## Consequences

Old rows keep their amounts. Those without an amount become `unknown`. Their original inputs cannot be recovered, so the migration leaves the start date blank and the snapshot empty. It converts payment timestamps to dates in the family's time zone, losing the time of day.

## Revisit when

A report needs to compare individual figures or accounts across years.
