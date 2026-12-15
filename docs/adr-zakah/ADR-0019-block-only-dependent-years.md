# ADR-0019: Let an unresolved year block only years that depend on it

## Status

Accepted, 2026-12-14

## Context

A year with an unknown outcome may eventually turn out to have nothing due. Its anniversary would then cease to be a valid start for the next hawl. Waiting for that outcome protected later calculations, but it could also stop them forever if Sure's balance history began too late to resolve the old year.

## Decision

The report and the recorder use [the same test](../../app/models/zakah/report.rb). An unknown year blocks later calculations unless the user has confirmed a start strictly after its anniversary. A start on the anniversary could still depend on that year's outcome.

Keep the unresolved year in history and continue to check it. If its prices are missing, the recorder can still record years from a later confirmed start. The report can likewise show a completed year from that start before the recorder saves it.

## Alternatives considered

Waiting for every older year to have a known outcome would ignore a valid new start. Deleting older unresolved years when the user confirms a date would lose the opportunity to recover an amount due if the missing history becomes available.

## Consequences

A user can have a current estimate alongside an older year with no amount. Confirming a new start settles nothing about what the user owed for that earlier year.

## Revisit when

An earlier unpaid amount affects a later calculation, for example as a debt deduction.
