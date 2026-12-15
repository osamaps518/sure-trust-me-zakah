# The calculation

How zakah's parts turn the user's accounts into one result. The rulings themselves and their sources are in [Zakah rules](../zakah-rules.md); this is how the code applies them.

![How zakah is worked out: accounts, the madhab's rules and metal prices become net wealth and nisab, the hawl compares them day by day, and the result goes to the report and the year recorder](the-calculation.svg)

## The parts

| Part | Code | What it gives |
|---|---|---|
| The madhab | `Zakah::Madhab`, `Zakah::Madhabs::*` | Every ruling, each with its sources: how each kind of asset counts, how debts are deducted, the nisab, what breaks the hawl, the rate |
| What counts | `Zakah::Classification` | The ruling each ticked account falls under, from its type or the kind the user gave it |
| Net wealth | `Zakah::NetWealth`, `Zakah::Calculator.net` | For any day, each account's value, the zakatable total, the debts, and the net after them |
| Nisab | `Zakah::Nisab`, `Zakah::MetalPrice` | For any day, the threshold in the family's currency |
| The hawl | `Zakah::Hawl` | The start found or confirmed, a reset, the anniversary, and the day to value |
| The result | `Zakah::Calculator.result` | One status, and the amount when zakah is due |

None of them writes to the database. `Zakah::Calculator` is arithmetic only: it reads no database and no rates.

## The madhab decides, the code follows

A madhab is a set of rulings, each a value from a closed list ([ADR-0003](../adr-zakah/ADR-0003-rulings-come-from-a-madhab-with-closed-options-the-default-is-maliki-and-the-user-picks-one-of-four-or-their-own-rules.md)). The parts read the value and never ask which madhab it came from. The schools share every ruling (`Zakah::Madhabs::Base`) but three:

| | Maliki (default) | Hanafi | Shafi'i | Hanbali |
|---|---|---|---|---|
| Worn jewelry | Exempt | Counts | Exempt | Exempt |
| Debts | Set against surplus assets first, the rest deducted | Deducted in full | Not deducted | Deducted in full |
| What breaks the hawl | Any day below nisab | Only a day with nothing left | Any day below nisab | Any day below nisab |

The user's own rules (`Zakah::Madhabs::Custom`) pick one of these views for each of the three.

## What counts

Only the accounts the user ticked are read ([ADR-0005](../adr-zakah/ADR-0005-the-user-ticks-their-accounts-each-at-100-percent-for-the-current-user-only.md)). Each asset's ruling is one of:

| Ruling | Effect |
|---|---|
| `full_balance`, `market_value` | The account's whole value counts |
| `cash_only` | Only the cash in it counts |
| `exempt` | Adds nothing. Under the Maliki debt rule it can still be set against debts, if the user marked it as surplus |
| `review`, `pure_gold_weight` | The app can't work it out, so the total is unknown |

An asset whose kind is missing or unclear leaves the total unknown too. An asset that counts but is overdrawn joins the debts instead of lowering the total.

## Net wealth against nisab

The net is the zakatable total minus the debts the madhab deducts, and never below zero. The nisab is the lower of 85 g of gold and 595 g of silver at that day's stored prices ([ADR-0006](../adr-zakah/ADR-0006-metal-prices-come-from-imported-xau-xag-rates-never-fetched-by-the-page-and-never-typed.md)). A net equal to the nisab reaches it.

## The hawl

`Zakah::Hawl#status` compares the two for each day of the last year, and for the days of an older confirmed start's hawl. The balances and the prices are loaded in bulk, not day by day.

1. **With no confirmed start** it walks back from today to the last day that broke the hawl. The start it finds is the first day at or above nisab after that. If it reaches a day it can't value, or a year back, with no such day, it finds no start and says why. The user has to confirm a start ([ADR-0001](../adr-zakah/ADR-0001-the-app-finds-the-hawl-start-from-account-data-and-the-user-confirms-it.md)).
2. **With a confirmed start** it looks for a day that breaks the hawl, up to the anniversary or today. One found is a reset, and the start found after it waits to be confirmed ([ADR-0007](../adr-zakah/ADR-0007-zakah-is-calculated-only-from-a-confirmed-start-and-a-real-drop-below-nisab-resets-the-hawl.md)).
3. **The anniversary** is one Hijri year after the start, in the Umm al-Qura calendar ([ADR-0002](../adr-zakah/ADR-0002-hijri-dates-come-from-an-umm-al-qura-table-and-dates-outside-it-are-a-gap.md)).

Once the hawl is complete, everything is valued on the anniversary. Until then, on today.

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

An amount that can't be worked out is nil with its reasons, each a `Zakah::Gap` that names what is missing, the account or metal, and the day. The gaps travel with the amounts to the result, so a missing price or balance makes the estimate `incomplete` and never reads as "below nisab" ([ADR-0004](../adr-zakah/ADR-0004-a-value-the-app-cant-know-makes-the-estimate-incomplete-never-zero.md)).

## Who uses it

- **`Zakah::Report`** runs it as of today. The page and the assistant both read the report, so they give the same answer ([The card](the-card.md)).
- **`Zakah::YearRecorder`** runs it for a completed year and saves the result with what counted ([Completed years](completed-years.md)).
