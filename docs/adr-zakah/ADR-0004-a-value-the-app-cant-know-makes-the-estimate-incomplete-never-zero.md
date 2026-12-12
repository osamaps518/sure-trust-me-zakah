# ADR-0004: A value the app can't know makes the estimate incomplete; it is never counted as 0

## Status

Accepted, 2026-12-04 ([issue 7](https://github.com/osamaps518/sure/issues/7); [How the estimate is worked out](../zakah-rules.md#how-the-estimate-is-worked-out); built in [PR 12](https://github.com/osamaps518/sure/pull/12), used by [PR 14](https://github.com/osamaps518/sure/pull/14) and [PR 15](https://github.com/osamaps518/sure/pull/15)).

## Context

Sure's own totals turn unknowns into numbers. `BalanceSheet` and `InvestmentStatement` count a missing exchange rate as 0 (`app/models/balance_sheet/account_totals.rb`, `app/models/investment_statement.rb`). The chart builder carries the last balance forward, counts an account as 0 before its first row, and takes "the latest earlier rate regardless of age, then the earliest **future** rate" (Codex review, team round notes, not in the repo). Sync can drop a foreign entry it can't convert, or value a foreign holding at 1:1 (team round notes, not in the repo).

For zakah, a wrong 0 can show "below nisab" to someone who owes, or fake a hawl break or start. Codex (team round notes, not in the repo): "a verified zero and an unknown obligation lead to different results."

## Decision

- An unknown amount is nil and carries at least one reason, a gap. It is never 0. `Zakah::Figure` (`app/models/zakah/figure.rb`) raises if an amount is nil without a gap, or set with gaps. A known 0 is fine.
- A `Zakah::Gap` (`app/models/zakah/gap.rb`) holds the reason and, when known, the account or metal and the date. Gaps travel from each line up to the result, which says "estimate incomplete" and shows each reason as a sentence (`zakah.gaps.*` in `config/locales/views/zakah/en.yml`).
- The main cases:
  - **Metal quotes:** no XAU/XAG rate within 5 days on or before the date gives `missing_metal_quote` (`app/models/zakah/metal_price.rb`; ADR-0006).
  - **Exchange rates:** no stored rate within 5 days on or before the date gives `missing_fx_rate`, and a rate dated after the date is never used (`app/models/zakah/rates.rb`). A record sync couldn't convert makes the account unknown from that record's date on (`app/models/zakah/net_wealth/missing_rates.rb`).
  - **History:** a day before an account's first balance row is `before_history`, unless the history starts from a recorded zero. An account with no rows is `no_balance_history` (`app/models/zakah/net_wealth.rb`, `app/models/zakah/net_wealth/history.rb`).
  - **Unknown asset kind:** `missing_asset_kind` or `unclassified_asset`. An asset with no settled ruling (pension, crypto) is `needs_review`.
  - Others: `unsupported_currency`, `negative_cash`, `no_accounts_chosen`, `missing_debt_offset`, `needs_gold_weight`, `outside_calendar_range`.
- A gap only blocks the amounts that depend on it. A missing rate on an exempt asset held for personal need doesn't block the estimate, and a debt known to be 0 never waits on the surplus (team round notes, not in the repo).
- `Zakah::Calculator` (`app/models/zakah/calculator.rb`) turns a missing input that has no reason into a `missing_amount` gap. It never raises and never returns 0.

## Alternatives considered

- **Count it as 0.** This is what Sure's totals do. The team round's findings say not to reuse them because "a missing FX rate counts as 0" (team round notes, not in the repo). Rejected: a stub or a missing input would show a false "below nisab" ([issue 7](https://github.com/osamaps518/sure/issues/7); team round notes, not in the repo).
- **Use the last known value.** This is what Sure's chart builder does, with rates of any age and a fallback to a future rate. Rejected: a wrong rate on one day "can fake a break or a start" ([issue 9](https://github.com/osamaps518/sure/issues/9)'s owner, comment on [issue 8](https://github.com/osamaps518/sure/issues/8)). The app keeps a bounded version: a rate or quote at most 5 days old (weekends and holidays have none), and a balance carried forward from the latest row on or before the day.
- **Let the user type the value.** For metal prices it was planned and then dropped (ADR-0006). Typing an exchange rate or a past balance wasn't considered. (not recorded as discussed) The user does answer what Sure can't know: account kinds, personal need or surplus, and the hawl date.

## Consequences

- Many real users will see "estimate incomplete" instead of an amount: anyone with a ticked pension or crypto account, backfilled accounts, foreign entries with no stored rate, or a first visit before the price import has run.
- It is cautious on purpose. An unconvertible record makes the account unknown from its date onward, even on days it may not affect. A rate stored after a balance row was computed isn't caught until the next sync ([PR 14](https://github.com/osamaps518/sure/pull/14)).
- Every new input or ruling has to name its gap and add a sentence to the locale file.
- The hawl walk can't prove a start across a gap (ADR-0007).

## Revisit when

- Demo testing with real data (M2 plan, team round notes, not in the repo; [issue 22](https://github.com/osamaps518/sure/issues/22)) shows most accounts end up incomplete.
- A second madhab rules on pensions and crypto, so `needs_review` stops being common.
- Sure's sync stops dropping or 1:1-valuing records it can't convert, so the "from that date onward" rule can be narrowed.
