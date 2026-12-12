# ADR-0006: Gold and silver prices come from imported XAU/XAG exchange rates; the page never fetches them, and there's no manual price

## Status

Accepted, 2026-12-04 ([Rate and nisab](../zakah-rules.md#rate-and-nisab), [PR 12](https://github.com/osamaps518/sure/pull/12); built in [PR 15](https://github.com/osamaps518/sure/pull/15)). Recorded by [PR 18](https://github.com/osamaps518/sure/pull/18) on 2026-12-05, see [Known limits](../zakah-rules.md#known-limits).

## Context

The nisab is the lower of 85 g of gold and 595 g of silver, priced on the date ([en/470932](https://www.islamweb.net/en/fatwa/470932/)). The app needs a dated price for each metal on every day of the hawl walk (ADR-0001), not only today.

XAU and XAG are already currencies in Sure, quoted per troy ounce (`config/currencies.yml`). The default provider is Twelve Data, which falls back to keyless Frankfurter, and Frankfurter returns both metals (checked live for USD on 2026-06-03, team round notes, not in the repo). A normal sync imports only the currency pairs the accounts use, so metal history is usually missing ([PR 15](https://github.com/osamaps518/sure/pull/15)).

## Decision

- Prices are the stored XAU/XAG rates in the family currency (`family.primary_currency_code`), divided by 31.1034768 for grams (`app/models/zakah/metal_price.rb`).
- A price may be up to 5 days older than the date, because weekends and holidays have none. **A price dated after the date is never used** (`app/models/zakah/rates.rb`, `ExchangeRate::NEAREST_RATE_LOOKBACK_DAYS`).
- The page never calls the provider. When stored rates are missing for the ranges it needs (the past year, the valuation date, the hawl start), it queues `Zakah::PriceHistoryImportJob` (`app/jobs/zakah/price_history_import_job.rb`) and shows "Preparing your price history" (`app/models/zakah/price_history.rb`). A range the provider couldn't fill is tried again after 6 hours.
- There is no manual price. A missing price is a `missing_metal_quote` gap: the estimate is incomplete, never 0 (ADR-0004).
- Step 4 shows both metal values, the one used, and each quote's date.

## Alternatives considered

- **Fetch prices when the page loads.** Sure's `ExchangeRate` lookup makes an HTTP call when a rate is missing (team round notes, not in the repo). The walk covers about a year of days, and [issue 9](https://github.com/osamaps518/sure/issues/9) requires "no SQL or HTTP per day". So the page reads only stored rates, and a background job fills the gaps.
- **Manual price entry.** This was in the MVP plan in the team round's findings ("with a manual fallback"), in Codex's review ("a dated manual price if a quote is unavailable"), and in the first [issue 11](https://github.com/osamaps518/sure/issues/11) text and design-v1 (a price per gram with its currency and date in `zakah_settings`). The design notes dropped it because the app can supply both metals itself. Design-v1 had also noted that one dated manual price per metal "serves the anniversary valuation but not a year-long hawl walk" (team round notes, not in the repo).
- **Sure's usual lookup, which can fall back to a later rate.** [Issue 9](https://github.com/osamaps518/sure/issues/9)'s owner asked for "never a rate from after the date", because a wrong rate on one day "can fake a break or a start" (comment on [issue 8](https://github.com/osamaps518/sure/issues/8)).

## Consequences

- On a first visit, or after confirming an older start date, the page says "Preparing your price history" until the job runs. Where no worker runs (local dev), the job never runs and prices have to be imported by hand (team round notes, not in the repo).
- If the provider has no quote for a currency or a date, the user can't do anything about it in the app, and the estimate stays incomplete. Codex checked only two requests (USD, one date): "Other currency/date pairs still need validation" (team round notes, not in the repo).
- Only about a year of history is kept for the walk (`Zakah::PriceHistory`); an older start date loads only its own few days. ADR-0007 handles that edge.
- There is no nisab form or route. Adding manual prices later needs a migration, a form and a route.

## Revisit when

- A family currency or a date turns up for which the provider has no XAU/XAG quote.
- Price history has to go back more than a year, for example for later hawl years (M2 plan, R1; team round notes, not in the repo).
