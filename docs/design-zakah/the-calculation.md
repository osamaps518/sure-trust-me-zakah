# The calculation

The calculator combines account balances, prices and the user's chosen rules to estimate zakah. See [Zakah rules](../zakah-rules.md) for the sources behind each ruling.

![How zakah is worked out: accounts, the madhab's rules and metal prices become net wealth and nisab, the hawl compares them day by day, and the result goes to the report and the year recorder](the-calculation.svg)

## A worked example

Suppose a user follows the Hanafi rules and confirms a start date. Their wealth stays above nisab throughout the Hijri year. On the anniversary, their selected accounts hold $8,000 in savings and $3,000 in cash in a current account. They also have $1,000 of eligible debt.

1. Both cash balances count in full, giving $11,000.
2. The Hanafi rule deducts the full $1,000 debt, leaving $10,000.
3. Suppose the gold threshold is $7,000 and the silver threshold is $600. The calculator uses the lower threshold, so the $10,000 qualifies.
4. The rate applies to the entire $10,000. At 2.5%, the amount due is **$250**.

These figures are illustrative. If the silver price is missing on the anniversary, the calculator cannot establish the threshold and reports an incomplete estimate.

## The parts

| Part | Code | What it gives |
|---|---|---|
| The madhab | `Zakah::Madhab`, `Zakah::Madhabs::*` | Every ruling, each with its sources: how each kind of asset counts, how debts are deducted, the nisab, what breaks the hawl, the rate |
| What counts | `Zakah::Classification` | The ruling each ticked account falls under, from its type or the kind the user gave it |
| Net wealth | `Zakah::NetWealth`, `Zakah::Calculator.net` | For any day, each account's value, the zakatable total, the debts, and the net after them |
| Nisab | `Zakah::Nisab`, `Zakah::MetalPrice` | For any day, the threshold in the family's currency |
| The hawl | `Zakah::Hawl` | The start found or confirmed, a reset, the anniversary, and the day to value |
| The result | `Zakah::Calculator.result` | One status, and the amount when zakah is due |

These components read data without changing it. `Zakah::Calculator` performs arithmetic on the figures it receives, with no database or rate lookups.

## Where the madhabs differ

A madhab is a set of rulings, each a value from a closed list ([ADR-0003](../adr-zakah/ADR-0003-rulings-come-from-a-madhab-with-closed-options-the-default-is-maliki-and-the-user-picks-one-of-four-or-their-own-rules.md)). The calculator uses each ruling directly. The four schools share the defaults in `Zakah::Madhabs::Base` and differ on three questions.

| | Maliki (default) | Hanafi | Shafi'i | Hanbali |
|---|---|---|---|---|
| Worn jewelry | Exempt | Counts | Exempt | Exempt |
| Debts | Set against surplus assets first, the rest deducted | Deducted in full | Not deducted | Deducted in full |
| What breaks the hawl | Any day below nisab | Only a day with nothing left | Any day below nisab | Any day below nisab |

The user's own rules (`Zakah::Madhabs::Custom`) pick one of these views for each of the three.

## What counts

Only selected accounts contribute to the estimate ([ADR-0005](../adr-zakah/ADR-0005-the-user-ticks-their-accounts-each-at-100-percent-for-the-current-user-only.md)). The ruling determines how much of each asset counts.

| Ruling | Effect |
|---|---|
| `full_balance`, `market_value` | The account's whole value counts |
| `cash_only` | Only the cash in it counts |
| `exempt` | Adds nothing. Under the Maliki debt rule it can still be set against debts, if the user marked it as surplus |
| `review`, `pure_gold_weight` | The app can't work it out, so the total is unknown |

An asset whose kind is missing or unclear leaves the total unknown too. An asset that counts but is overdrawn joins the debts instead of lowering the total.

## Net wealth against nisab

The calculator subtracts deductible debts from the zakatable total, with a minimum net wealth of zero. The nisab is the lower of 85 g of gold and 595 g of silver at that day's stored prices ([ADR-0006](../adr-zakah/ADR-0006-metal-prices-come-from-imported-xau-xag-rates-never-fetched-by-the-page-and-never-typed.md)). Wealth exactly equal to nisab qualifies.

## The hawl

`Zakah::Hawl#status` compares the two for each day of the last year, and for the days of an older confirmed start's hawl. The balances and the prices are loaded in bulk, not day by day.

1. **With no confirmed start** the calculator searches back from today. It stops at a day that broke the hawl or the anniversary of a year recorded with nothing due, whichever comes first. It proposes the earliest day at or above nisab after that boundary. If it reaches a day it can't value, or a year back, with no such day, it finds no start and says why. The user has to confirm a start ([ADR-0001](../adr-zakah/ADR-0001-the-app-finds-the-hawl-start-from-account-data-and-the-user-confirms-it.md)).
2. **With a confirmed start** it looks for a day that breaks the hawl, up to the anniversary or today. If the hawl breaks, the user must confirm any proposed replacement start ([ADR-0007](../adr-zakah/ADR-0007-zakah-is-calculated-only-from-a-confirmed-start-and-a-real-drop-below-nisab-resets-the-hawl.md)).
3. **The anniversary** is one Hijri year after the start, in the Umm al-Qura calendar ([ADR-0002](../adr-zakah/ADR-0002-hijri-dates-come-from-an-umm-al-qura-table-and-dates-outside-it-are-a-gap.md)).

The calculator uses today's values until the hawl ends. It then uses the values on the anniversary.

## The result

`Zakah::Calculator.result` gives the first of these that applies:

| Status | When |
|---|---|
| `incomplete` | The hawl has a gap, such as a start not confirmed yet |
| `below_nisab` | No hawl is running, and wealth is below nisab today |
| `hawl_pending` | The hawl is running |
| `incomplete` | The hawl is complete, and the net or the nisab on the anniversary is unknown |
| `below_nisab` | The hawl is complete, and the net is below nisab on the anniversary |
| `due` | The hawl is complete, and the net reaches nisab: the whole net times 2.5%, rounded to the currency's minor unit |

## An unknown is never zero

A missing amount carries a `Zakah::Gap` identifying the reason and, when available, the account, metal and date. If the calculator needs that amount to decide whether zakah is due, it returns `incomplete` ([ADR-0004](../adr-zakah/ADR-0004-a-value-the-app-cant-know-makes-the-estimate-incomplete-never-zero.md)).

Timing matters. A missing price on the anniversary can prevent the calculator from determining the amount due. An unchecked day during a confirmed hawl cannot establish a reset. The countdown can continue even when today's estimate is unavailable. The [year record](completed-years.md#missing-information) counts unchecked days.

## Who uses it

- **`Zakah::Report`** runs it as of today. The page and the assistant both read the report, so they give the same answer ([The card](the-card.md)).
- **`Zakah::YearRecorder`** runs it for a completed year and saves the result with what counted ([Completed years](completed-years.md)).
