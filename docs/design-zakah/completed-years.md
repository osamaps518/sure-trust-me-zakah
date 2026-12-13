# Completed years

A completed hawl year is one row of `zakah_years`, one per user and anniversary. Why it is shaped this way: [ADR-0008](../adr-zakah/ADR-0008-a-years-row-gains-start-on-outcome-and-one-json-record-and-paid-on-replaces-paid-at.md).

## The row

| Column | Type | |
|---|---|---|
| `anniversary_on` | date, not null | Unique with `user_id` |
| `outcome` | string, not null | `due`, `nothing_due` or `unknown` |
| `due_amount`, `currency` | decimal, string | The amount due, present exactly when the outcome is `due` |
| `start_on` | date | The start the year was counted from. Null only for rows saved before the record existed |
| `paid_on` | date | The date the user paid. Set only on a `due` year |
| `record` | `jsonb`, not null, default `{}` | What counted (below) |
| `created_at` | datetime | When the year was recorded |

The database refuses an outcome outside the three, an amount that disagrees with the outcome, and a date paid on a year that isn't due (`chk_zakah_years_*`).

`ZakahYear` (`app/models/zakah_year.rb`):

- `outcome_due?`, `outcome_nothing_due?`, `outcome_unknown?`. `due` is the amount as `Money` in the row's own currency, or nil.
- `paid?` reads `paid_on`. `status` is `:paid`, `:due`, `:nothing_due` or `:unknown`, for the history's pill.
- `mark_paid(on:)` marks a due year paid on that date. It returns false for a year that isn't due, or a date after today in the family's time zone. A paid year keeps its first date.
- `undo_payment` clears `paid_on` and nothing else.

Rows saved before the record existed were migrated: an amount made the year `due`, none made it `unknown`, and `paid_at` became a date in the family's time zone. They have no start and an empty record.

## The record

Amounts are decimal strings in the row's currency. Kinds and treatments are keys, so they translate when shown. These are copies, not links: an account deleted later keeps its line.

```json
{
  "rules": { "madhab": "hanafi", "name": null, "worn_jewelry": "counted", "debt_method": "full", "hawl_break": "at_ends", "rate": "0.025" },
  "nisab": { "threshold": "5950.00", "metal": "silver", "gold_per_gram": "85.10", "silver_per_gram": "1.05" },
  "figures": { "zakatable_total": "12000.00", "debt_deducted": "500.00", "surplus_used": "0.00", "net": "11500.00" },
  "accounts": [ { "name": "Checking", "accountable_type": "Depository", "asset_kind": null, "treatment": "full_balance", "value": "8000.00" } ],
  "left_out": [ "Gold coins" ],
  "never_asked": [],
  "days": { "total": 354, "unchecked": 0 },
  "gaps": []
}
```

- `name` is the user's own rules' name when `madhab` is `custom`.
- An amount that couldn't be worked out is `null`, never left out.
- `never_asked` lists the accounts the user was never asked about. Only a year recorded by Mark paid can have any.
- `days.total` is the days from the day after the start to the anniversary. `days.unchecked` counts those that couldn't be valued.
- `gaps` says why an `unknown` year couldn't be worked out, in the valuation's order: `{ "reason": "before_history", "account": "Checking Account", "metal": null, "on": "2026-03-19" }`, where `reason` is a key under `zakah.gaps`. It is `[]` for a year worked out in full.

Readers treat `{}`, or a missing key, as "no record of what counted".

## The next hawl

`Zakah::Hawl` (`app/models/zakah/hawl.rb`) starts the next cycle from the latest saved year's anniversary, or from the user's confirmed start if that is later. A `nothing_due` year starts no cycle: its anniversary is lost, and a new hawl starts when wealth next reaches nisab (`project.md` D6, #TBD).

- While the latest `nothing_due` year is on or after that start, the walk has no confirmed start and reports no reset. `zakah_settings` keeps the user's date and its confirmation: the walk works this out from the row, so removing the row brings the old start back.
- The finder looks only at days after that anniversary, as if the anniversary were a break. It proposes the first day at or above nisab after it, never the anniversary or a day before it. With no such day, wealth is below nisab today.
- A start the user confirms after that anniversary is walked as usual.
