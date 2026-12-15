# ADR-0014: Use one report for the page and assistant

## Status

Accepted, 2026-12-13

## Context

The zakah page once showed a user $16,722.68 due while the assistant reported only that the next hawl was still running. The page read the last saved year. The assistant read the current estimate and missed the unpaid year.

## Decision

The page, year history and assistant read [`Zakah::Report`](../../app/models/zakah/report.rb). It calculates the current hawl and lists completed years from the same records, without writing any zakah records. It supplies the figures and chooses which fact to show first.

A recent unpaid year takes priority even if the current hawl has reset. If an unresolved year prevents the report from listing a new amount due, the report marks the estimate incomplete and identifies the earliest year blocking it. A start the user confirmed after that year's anniversary is independent of it ([ADR-0019](ADR-0019-block-only-dependent-years.md)).

## Alternatives considered

Letting each reader choose what to show led to the disagreement above. A separate history report would still need to share the last recorded anniversary with the current calculation, since that date can start the next hawl.

## Consequences

A change in priority affects the page and assistant together. Only one fact can lead. While a due year takes priority, the user has to look further down the page to see a reset.

## Revisit when

A reader needs completed years without the current estimate.
