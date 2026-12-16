# Completed years

The original calculator saved the amount due for each completed year but discarded the information used to calculate it. Each new record keeps the rules, accounts and figures behind the result. The user can see what counted even if they later change their answers or delete an account.

A **hawl** is one Hijri year from a confirmed start. If it reaches its **anniversary** without breaking, the calculator values the user's wealth on that day against **nisab**, the threshold for zakah. See [The calculation](the-calculation.md) for the rules.

A **provisional** year appears in the report before the recorder saves it. A **recorded** year has a row in `zakah_years`. Either can have one of three outcomes. **Due** has an amount, **nothing due** means wealth fell short of nisab on the anniversary, and **unknown** means the calculator lacked enough information to decide. Payment changes the status of a due year and leaves its outcome intact.

```mermaid
flowchart TD
    A[Hawl reaches its anniversary] --> P[Provisional year in the report]
    P -->|Record| D[Due]
    P -->|Record| N[Nothing due]
    P -->|Record| U[Unknown]
    U -->|Recheck| D
    U -->|Recheck if no year depends on it| N
    D -->|Mark as paid| Paid[Paid]
    Paid -->|Undo| D
```

This is the usual path through the report. The recorder can also catch up on several years in one run. Only a user can request a recalculation or correct the start date.

## Recording a year

[Zakah::Report](../../app/models/zakah/report.rb) reads the user's rows once and uses the same rows to calculate the current hawl. This keeps a year visible even if a job saves it while the page loads. History lists recorded years newest first. It can show one provisional year above them, the oldest completed year still awaiting recording.

`GET /zakah` queues [Zakah::RecordYearsJob](../../app/jobs/zakah/record_years_job.rb) when `needs_recording?` is true. This includes Turbo prefetches because a click can reuse the prefetched page. The job runs on `low_priority`, even if the user has since turned zakah off. A cache key per user suppresses duplicate jobs until the job finishes or 15 minutes pass.

[Zakah::YearRecorder](../../app/models/zakah/year_recorder.rb) is the only service that writes a year's calculation to the database. Its `record_pending` method rechecks unknown years first, then records missing years, oldest first. It returns the rows it wrote and the reason it stopped, if any. It never deletes a row.

For each year the recorder locks the user's `zakah_settings` row, reloads the user and calculates the year in the family's time zone. Releasing the lock between years lets another request proceed during a long catch-up. The lock also protects against duplicate jobs if the cache key expires early. See [ADR-0009](../adr-zakah/ADR-0009-record-years-in-the-background.md).

## Missing information

Waiting for data leaves a provisional year unsaved. An **unknown** record means the calculation ran and still couldn't establish the result. History shows the first recorded reason when available.

[Zakah::PriceHistory](../../app/models/zakah/price_history.rb) checks gold, silver and the required exchange rates from the start through the anniversary. It requests imports for missing prices. An account needs an answer if the user can see and open it but has no `zakah_account_settings` row for it. [ADR-0010](../adr-zakah/ADR-0010-check-prices-and-account-choices.md) explains when the recorder waits.

| Operation | Missing prices | Unanswered accounts |
|---|---|---|
| Background recording and rechecks | Wait until all required prices are available, even if queueing failed | Wait for answers |
| Recalculate, correct the start or record past years before a new hawl | Wait only while an import is pending | Wait for answers |
| Mark a provisional year as paid | Wait only while an import is pending | Omit those accounts and save their names in `never_asked` |

An import stays pending for up to 15 minutes. The next attempt can run after six hours. A missing balance or price can leave individual days unchecked even when the anniversary has a known result. History shows the count for those years.

The page queues the job only when all visible accounts have answers and at least one relevant year can proceed without waiting for an import or retry. It considers the provisional year and unknown records older than the latest change to the user's zakah settings or account answers. Among unknown years that block later ones, it checks prices for the oldest if any need another look.

## Payment and undo

The user can mark due years paid in any order. [Zakah::PaymentsController](../../app/controllers/zakah/payments_controller.rb) finds the anniversary in the current user's report. The dialog at `GET /zakah/years/:anniversary_on/payment/new` defaults to today in the family's time zone. Earlier dates, including dates before the anniversary, are valid.

1. `POST /zakah/years/:anniversary_on/payment` checks the ISO date `paid_on` and decimal `expected_due` shown in the dialog. Missing or malformed fields return 400 before any write.
2. `record_for_payment` fetches the row or records the provisional year first. A pending import can delay recording. An unknown outcome prevents payment. A missing year or one with nothing due returns 404.
3. Under a lock on the year, the controller checks the outcome and amount again. A changed amount or future payment date reopens the dialog with a 422 response. A newly recorded year stays in history. A successful payment keeps the first date if the request is repeated.

After confirmation, `DELETE /zakah/years/:anniversary_on/payment` clears only `paid_on`. Neither action changes the hawl dates or creates a transaction in Sure.

## Recalculating a year

**Recalculate** is available on any recorded, unpaid year with no later paid year. This restriction covers even a later paid year with an independent start. The preview at `GET /zakah/years/:anniversary_on/recalculation/new` uses today's answers to calculate the selected year and each [dependent year](#how-years-depend-on-each-other) from its own start. It leaves the rows untouched. See [ADR-0018](../adr-zakah/ADR-0018-recalculate-years-atomically.md).

| What changed | What the preview shows |
|---|---|
| Including a forgotten account changes the amount | The old and new amounts for each affected year |
| A newly discovered drop broke the hawl | Removal of that year and all dependent years, with the date of the drop |
| A year now has nothing due or an unknown outcome | The new outcome and removal of all dependent years |
| Only the start, currency or record changed | The user can save the revised details even if the amount stayed the same |
| Nothing changed | No save action. Closing the dialog refreshes the page in case a job updated it |

When a year's outcome or amount changes, or a year is removed, the dialog is titled **Review changes**. It says how many unpaid years would change, counting only those years, and that paid years stay unchanged if the user has any. A table lists every affected year with its recorded and updated result, including a year whose result stays the same. Amounts are hidden in privacy mode. Nothing due, an unknown result and a removal with its reason are written in words, never as a zero or a difference. On a phone each year stacks its two labelled values. The table is hand-written, not a `DS::Table`: that component can't stack, and the year and both results don't fit side by side at 390 px with large amounts. When no result changes, the dialog shows one sentence instead of the table ([PR 105](https://github.com/osamaps518/sure-trust-me-zakah/pull/105)).

`POST /zakah/years/:anniversary_on/recalculation` sends the preview's SHA-256 digest. It covers row IDs, anniversaries, old and new outcomes, amounts, currencies, starts, removals and the proposed records, including whether they differ. The recorder locks the user's settings and year rows and repeats the calculation. A different digest returns a fresh preview with 422. An ineligible year returns 404. Neither saves changes.

On a match the recorder applies all changes in one transaction. It deletes removed years and updates the others in place, preserving their IDs and `created_at`.

## Changing the start

[Zakah::HawlController](../../app/controllers/zakah/hawl_controller.rb) accepts `PATCH /zakah/hawl` and rejects malformed or future dates. It asks what the date means if the first anniversary of that date is today or earlier or the report already lists a completed year, even a provisional one. Otherwise it can save or clear the start after checking again under the settings lock. Once a year has ended, the user can no longer clear the date.

| Choice | Effect |
|---|---|
| **I already paid those years** | Confirm the latest anniversary on or before today, or the entered date if its first anniversary is still ahead. Create no years or payment records. |
| **Start a new hawl** | Record completed years under the old start that ended strictly before the new date, stopping at a blocking unknown year. Confirm the new date even if that year remains unknown. |
| **Correct my original date** | Preview a replacement history from the entered date. The user must undo any payments for years ending on or after that date first. Earlier years stay intact. |

Only a correction may set a start on or before the latest recorded anniversary. **Confirm this date** on [the card](the-card.md) selects a correction in that case and a new hawl otherwise. See [ADR-0020](../adr-zakah/ADR-0020-ask-what-a-new-start-means.md).

A correction calculates successive years while each is due. It includes a final year with nothing due or an unknown outcome, and omits a broken hawl. The preview stays in the start-date form and lists additions, replacements and removals in the table that [Recalculate](#recalculating-a-year) uses. An added year has "No record" as its recorded result. It uses the same checks as Recalculate, adding the proposed start, stored start and confirmation timestamp to the digest. Saving recreates every affected row with a new ID and `created_at`, even if its anniversary stayed the same.

Each choice saves the start and all year changes together. Waiting for prices or answers rolls back the changes. A requested price import stays queued so it can supply the missing data.

The start, payment and recalculation dialogs each get a fresh ID on every render. This lets Turbo replace and reopen the dialog after repeated 422 responses.

## How years depend on each other

A later year depends on the preceding year when its `start_on` equals the earlier anniversary. A different confirmed start breaks that link. The recorder assumes a link for older rows with no start and uses the history before their anniversary to reconstruct it. Recalculate leaves such a row unchanged if the reconstructed year ends on a different date.

- **Due.** The next hawl starts on the anniversary, paid or unpaid, unless the user confirmed a later date.
- **Nothing due.** The anniversary starts no new cycle. The user's confirmed date stays on file, but the calculator looks for a day strictly after the anniversary when wealth reaches nisab again. If today's anniversary was recorded with nothing due and a later sync puts wealth over nisab that same day, the card offers Recalculate where available.
- **Unknown.** Each unknown year blocks new records and provisional years unless the user confirmed a start strictly after its anniversary. A year before that start remains visible and eligible for rechecking, but a wait on it leaves the new cycle free to proceed. Already recorded later years remain visible and payable. See [ADR-0019](../adr-zakah/ADR-0019-block-only-dependent-years.md).

A recheck can change an unknown year to due, or to nothing due if no year depends on it. It preserves `created_at`. If neither change is possible, even when a recheck finds a break in the hawl, only `updated_at` changes. Waiting for data leaves the row untouched.

## Storage reference

[ZakahYear](../../app/models/zakah_year.rb) stores one row per user and anniversary. The database enforces the unique pair, the three outcomes, and the rules for amounts and payment dates. See [ADR-0008](../adr-zakah/ADR-0008-snapshot-completed-years.md).

| Column | Meaning |
|---|---|
| `user_id`, `anniversary_on` | Owner and anniversary date |
| `start_on` | Date the year was counted from |
| `outcome` | `due`, `nothing_due` or `unknown` |
| `due_amount`, `currency` | Amount only for `due`. New rows store the family's primary currency for all outcomes. |
| `paid_on` | Payment date, allowed only for `due` |
| `created_at`, `updated_at` | When the row was created and last updated |
| `record` | JSONB copy of what counted, default `{}` |

Older rows have no `start_on` and an empty record. The migration classified rows with an amount as `due` and the rest as `unknown`. It converted `paid_at` to a date in the family's time zone.

### What counted

The history disclosure reads only the saved record: the madhab, the nisab, the metal that set it with its price per gram, the total, the debts deducted and the surplus set against them, the net, the account lines, and the names of the accounts left out or never answered. A line shows only when the record has its key, and a debt line only when its amount is above zero. Amounts are decimal strings at the recorded currency's precision. Unavailable amounts are `null`. Rule and treatment keys can be translated when displayed.

```json
{
  "rules": {
    "madhab": "hanafi", "name": null, "worn_jewelry": "counted",
    "debt_method": "full", "hawl_break": "at_ends", "rate": "0.025"
  },
  "nisab": {
    "threshold": "624.75", "metal": "silver",
    "gold_per_gram": "85.10", "silver_per_gram": "1.05"
  },
  "figures": {
    "zakatable_total": "8000.00", "debt_deducted": "0.00",
    "surplus_used": "0.00", "net": "8000.00"
  },
  "accounts": [
    {
      "name": "Checking", "accountable_type": "Depository",
      "asset_kind": null, "treatment": "full_balance", "value": "8000.00"
    }
  ],
  "left_out": ["Gold coins"],
  "never_asked": [],
  "days": { "total": 354, "unchecked": 0 },
  "gaps": []
}
```

- `rules.name` holds the user's name for custom rules.
- `accounts` includes all selected accounts, including debts. `left_out` names unselected accounts that need review or a gold weight.
- `days` counts the days after the start through the anniversary and how many couldn't be compared with nisab.
- `gaps` lists the reasons for an unknown outcome in calculation order. Each entry has a `reason` key and, where available, an `account`, `metal` and ISO date `on`.

## Known limit

Each year uses the wealth held on its anniversary. The calculator never deducts an earlier year's unpaid zakah as a debt. For a Hanafi user with unpaid zakah, this can overstate the next year's amount. See the [Journey scope](../specs-zakah/journey.md#non-goals).
