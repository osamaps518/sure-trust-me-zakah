# ADR-0009: Record completed years in the background

## Status

Accepted, 2026-12-12

## Context

A completed year can disappear from a calculation if someone changes the start date before paying. The original page saved a year during a read request. Catching up on several missed years that way would make the user wait.

## Decision

The [page](../../app/controllers/zakah_controller.rb) queues a background job when a year needs recording. Turbo can reuse a response it fetched on hover. Skipping those requests would miss visits where the click sends no second request.

The job, Mark paid, Recalculate and the start date form all use [the same recorder](../../app/models/zakah/year_recorder.rb). It works in the family's time zone and locks the user's zakah settings so two requests cannot calculate from different starts at once. The job releases the lock between years. Corrections keep it across all affected years.

The job rechecks unknown years, then records missing years oldest first. An unknown year can still turn out to have nothing due, so its anniversary cannot yet start the next hawl. If the user confirms a start date after that anniversary, recording can continue from the new date while the older year stays in the history ([ADR-0019](ADR-0019-block-only-dependent-years.md)).

## Alternatives considered

A scheduled job would also record years for people who never visit the page. Waiting for Mark paid would leave unpaid years vulnerable to later account changes.

## Consequences

Hovering alone can trigger recording. Without a worker, a year can stay provisional until someone marks it paid or starts a new hawl. Until then, deleting an account can still change the amount.

## Revisit when

Users need to correct paid years or recording one year at a time takes too long.
