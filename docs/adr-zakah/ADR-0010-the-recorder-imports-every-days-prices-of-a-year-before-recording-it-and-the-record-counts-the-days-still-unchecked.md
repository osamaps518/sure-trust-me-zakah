# ADR-0010: The recorder imports every day's prices of a year before recording it, and the record counts the days still unchecked

## Status

Accepted, 2026-12-13 (Journey's D4, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD, for [issue 37](https://github.com/osamaps518/sure-trust-me-zakah/issues/37) (the import of a whole year's prices) and [issue 39](https://github.com/osamaps518/sure-trust-me-zakah/issues/39) (the recorder's wait and the record's unchecked days). Mark paid, which records without the wait once the import has run, comes later in Journey. Both are in [Completed years](../design-zakah/completed-years.md).

## Context

A day with no price can't be valued, and such a day never breaks the hawl (`app/models/zakah/hawl.rb`). The page imports the last 365 days in full and only single dates before that (`app/models/zakah/price_history.rb`). Two cases in Journey's Assumptions come from this: a drop below nisab in an older year wasn't seen until every day had a price, and a year was recorded as due with most of its days unvalued.

Sure's importer starts no earlier than the first date the provider ever returned for a pair, so once the recent year is stored an older range is skipped without asking the provider (`app/models/exchange_rate/importer.rb`). Its own `clear_cache: true` fetches a range afresh, and `ExchangeRate.import_provider_rates` and zakah's import job already pass it on.

## Decision

- **Before recording a year, the recorder asks for every day of it,** from its start to its anniversary, of gold, silver and the rates the user's accounts need (`Zakah::PriceHistory#import_range_if_missing`), with `clear_cache: true`.
- **It waits while that import runs** and stops with `:prices_importing`. The job also waits when the import couldn't be queued: it asks whether a day is still missing (`Zakah::PriceHistory#range_missing?`, the same check the import made) rather than reading the import's cache marks, which a failed queue leaves empty. So a failed queue doesn't let the job record a year with missing prices, and the next visit asks again. Mark paid waits only while the import runs, so after a failed queue it records the year with those days unchecked, as with no worker.
- **Once the import has run and some days still have no price,** the job keeps waiting until the import's retry is due, 6 hours later (`Zakah::PriceHistory::RETRY_AFTER`), and stops with `:prices_importing` and that `retry_at`. The user's own requests record the year anyway (later in Journey).
- **The record counts the days it couldn't check:** `days.unchecked` is how many days after the start, through the anniversary, couldn't be compared with the nisab, for a missing price or a missing balance alike. `days.total` is all of those days.

## Alternatives considered

- **Recording and saying how many days weren't checked, without the import** (Codex's pick). Rejected: the drop reproduced in Assumptions would still be recorded as due.
- **Clearing the pair's first-date mark, or changing Sure's importer.** Rejected: the first writes a table of Sure's, the second is a new seam (`project.md` D3).
- **Refusing to record a year with any unchecked day.** Rejected: days before an account's history in Sure begins can never be valued, so that year, and every year after it, would never be recorded.

## Consequences

- An old year waits one more import before it is recorded, and its quotes are fetched and stored. The fresh fetch replaces the prices already stored inside that year with the provider's.
- Days with no balance history stay unchecked, and the record says how many.
- A day the provider can't price stays unchecked too, but only in a year the user records themselves: the job doesn't record it.
- Sure's importer carries the last price over a day the provider skipped, so such a day counts as checked. Days stay unchecked only before the provider's first price, or when it returns nothing.
- Counting the unchecked days reads the year's balances and prices a second time, after the walk.

## Revisit when

- The price provider limits how much history one import may fetch.
