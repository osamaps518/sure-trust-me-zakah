# ADR-0015: A due year leads the card for 28 days from its row's `created_at`, and every GET of the page queues the recording, prefetches included

## Status

Accepted, 2026-12-13 (Journey's D2, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). The queueing was built in PR #50, for [issue 40](https://github.com/osamaps518/sure-trust-me-zakah/issues/40), and is in [Completed years](../design-zakah/completed-years.md). The 28 days were built in PR #TBD, for [issue 58](https://github.com/osamaps518/sure-trust-me-zakah/issues/58), and are in [The card](../design-zakah/the-card.md).

## Context

The owner's rule is that a due year leads the card for a while after the first visit that follows its anniversary, and is then a line on the card with its pay button. That visit queues the job that records the year (`app/controllers/zakah_controller.rb`), so the row's `created_at` is that moment, with no new column, endpoint or script.

Prefetch is on in this app: no page sets `turbo-prefetch` to false, and the nav item takes no `data:` option (`app/views/layouts/shared/_nav_item.html.erb`). On hover Turbo sends the GET with `X-Sec-Purpose: prefetch`, and a click within 10 seconds uses that response and sends no second request. A page that skipped prefetches would queue nothing on the usual visit, hover then click (checked in a browser, Journey's Assumptions).

## Decision

- **Every GET of the page queues the recording when the report needs it,** a prefetch included.
- **A due year leads for 28 days from the day its row was written,** counted in days of the family's time zone, as today is. Written on day D, it leads from D to D + 27 and is a line from D + 28. `Zakah::Report::HEADLINE_DAYS` holds the number.
- **A provisional year, with no row yet, always leads.**
- **A row saved before the record existed (no `start_on`) never leads,** whatever its `created_at`: one saved shortly before the deploy has no record to lead with.
- **A paid year never leads.** Undoing a payment brings it back to the headline only while its 28 days aren't up.

## Alternatives considered

- **21 days.** Rejected: about a week short of a monthly salary. Many people pay from their next salary and come back to mark it paid.
- **28 times 24 hours from `created_at`.** Rejected: the card would change in the middle of a day.
- **A script that posts when the page becomes visible, storing the visit's date.** Rejected: a new endpoint, a new column and JavaScript, to close the hover gap below.
- **Turning prefetch off on the zakah link.** Rejected: Sure's `_nav_item.html.erb` would need a `data:` option, a new seam (`project.md` D3), and the drawer entry and the Preferences link would need it too.

## Consequences

- Hovering the nav item without clicking starts the 28 days.
- When the recorder waits for prices or answers, the row and the clock start later than the visit, so the year leads longer, never shorter.
- A row replaced by "Correct my original date" is a new year and starts its own time; Recalculate updates rows in place and keeps it (Journey's Batch 3).

## Revisit when

- The owner finds 28 days wrong in use.
