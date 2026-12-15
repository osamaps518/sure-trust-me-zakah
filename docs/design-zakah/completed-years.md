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

Amounts are decimal strings in the row's currency, with a point and no grouping whatever the locale. Kinds and treatments are keys, so they translate when shown. These are copies, not links: an account deleted later keeps its line.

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
- `never_asked` lists the accounts the user was never asked about when the year was recorded. Only a year recorded by Mark paid can have any.
- `days.total` is the days from the day after the start to the anniversary. `days.unchecked` counts those that couldn't be valued.
- `gaps` says why an `unknown` year couldn't be worked out, in the valuation's order: `{ "reason": "before_history", "account": "Checking Account", "metal": null, "on": "2026-03-19" }`, where `reason` is a key under `zakah.gaps`. It is `[]` for a year worked out in full.

Readers treat `{}`, or a missing key, as "no record of what counted".

## Recording a year

`Zakah::YearRecorder` (`app/models/zakah/year_recorder.rb`) is the only code that creates a row or changes anything in it but `paid_on` ([ADR-0009](../adr-zakah/ADR-0009-one-service-records-completed-years-one-year-at-a-time-under-a-lock-in-the-familys-time-zone.md)). `Zakah::YearRecorder.new(user).record_pending` returns the rows it wrote, oldest first, and why it stopped, if it did.

- **The lock.** Each year is worked out and saved holding a row lock on the user's `zakah_settings` row, created first if missing. The lock is taken again for each year, so a request waits for one year's walk at most.
- **The day.** Today is the family's (`Family#resolved_time_zone`), in a job too.
- **Unknown years first.** Each year recorded as `unknown` is walked again from its own `start_on` (`Zakah::Hawl.new(user, start_on:)`), or, with no `start_on`, as the latest year saved before it. It becomes `due` with its amount, or `nothing_due` if no row follows from it, with its start and record; it keeps its `created_at`. The row after it follows from it when that row's `start_on` is its anniversary, or when it has none, as in a recalculation; a row counted from a start the user confirmed later doesn't (#73). Otherwise, a hawl broken inside the year included, only its `updated_at` moves. No row is ever removed.
- **Then each completed year with no row,** oldest first, from the walk's confirmed start. Before the walk it waits:
  - **for prices** ([ADR-0010](../adr-zakah/ADR-0010-the-recorder-imports-every-days-prices-of-a-year-before-recording-it-and-the-record-counts-the-days-still-unchecked.md)): if a day from the start to the anniversary has no gold, silver or needed rate, the whole range is imported afresh (`Zakah::PriceHistory#import_range_if_missing`). It waits while any day is still missing (`Zakah::PriceHistory#range_missing?`, the import's own check, not its cache marks): while that import runs, once it has run until its 6-hour retry is due, and when it couldn't be queued;
  - **for answers** ([ADR-0011](../adr-zakah/ADR-0011-the-recorder-waits-while-there-are-accounts-the-user-was-never-asked-about-and-mark-paid-records-anyway.md)): while a visible account the user can open has no `zakah_account_settings` row.
- **It stops** at the first wait, or while a row that holds the years after it back is `unknown`, naming the oldest such row: nothing is recorded after it. Rows saved before the record existed can already sit after one; they stay listed and payable. A wait during a re-check leaves the row as it was.
- **An unknown row before a confirmed start holds nothing back** ([ADR-0019](../adr-zakah/ADR-0019-an-unknown-year-holds-back-only-the-cycle-that-chains-from-it-a-start-the-user-confirmed-after-its-anniversary-is-followed.md), #73). While the user's stored start is confirmed and later than an `unknown` row's anniversary, the years from that start are recorded as usual, and the row stays `unknown` and is still re-checked. A wait during its re-check stops only that re-check: the run goes on to the next `unknown` row and then to the years from the start. An `unknown` row on or after the stored start holds back as before, and so does every `unknown` row while the start isn't confirmed (`Zakah::Report.holds_back?`).

| Stop | With |
|---|---|
| `:prices_importing` | `retry_at`: when the import may be asked for again; nil while it runs, or when it couldn't be queued |
| `:never_asked` | `accounts`: the accounts never asked about |
| `:unknown` | `year`: the row recorded as unknown |
| `:start_before_recorded` | `year`: the latest recorded year. Only from "Already paid" and "Start a new hawl" (below) |
| `:paid_year_in_the_way` | `year`: the oldest paid year on or after a corrected start (below) |

**Recording one year for payment.** `Zakah::YearRecorder.new(user).record_for_payment(anniversary_on)` is Mark paid's entry point, under the same lock and in the same zone (Journey's D5, #50). It returns the year's row if it has one. Otherwise it records the completed year with no row that ends on that date, as `record_pending` would, with two exceptions:

- It doesn't wait for answers. The accounts never asked about go uncounted, and their names go in the record's `never_asked`.
- It waits for prices only while their import runs (`:prices_importing`). Once the import has run, or its 15-minute pending mark has run out with no worker to take it, or it couldn't be queued, it records the year, counting the days still without a price as unchecked.

It returns the new row (which can be `unknown`), the `Stop`, or nil when no completed year with no row ends on that date. While an `unknown` row holds the years after it back it records nothing and returns the `:unknown` stop.

What the recorder writes in the record:

- `rules`: the madhab's key, or `custom` with the user's own rules' name; the option of each of the three rules; the rate.
- `nisab`, `figures` and `accounts` from the anniversary's valuation. `accounts` lists every ticked account, debts included. Amounts, and the metals' prices per gram, are rounded to the currency's minor unit.
- `left_out`: the unticked accounts whose ruling is "review" or needs a gold weight (Journey's D9).
- `never_asked`: the names of the visible accounts with no answer. Empty unless Mark paid recorded the year, since the job waits for answers.
- `days.unchecked`: the days after the start, through the anniversary, that couldn't be compared with the nisab, for a missing balance or a missing price.
- `gaps`: the result's gaps, for an `unknown` year.

## Recalculating a year

Recalculate works a recorded year out again with the user's answers as they are now, and the unpaid years after it ([ADR-0018](../adr-zakah/ADR-0018-recalculate-previews-every-affected-year-and-saves-all-of-them-in-one-transaction-or-none.md), #73). The recorder has two entry points for it, under the same lock and in the same zone.

**The preview.** `Zakah::YearRecorder.new(user).preview_recalculation(anniversary_on)` writes no row. It answers nil when Recalculate isn't offered on that year: it has no row, it is paid, or a later year is paid. It answers a `Stop` while it waits: `:never_asked` while a visible account has no answer, as the job waits, or `:prices_importing` while the years' prices import. Once their import has run it doesn't wait for a retry: the days still without a price count as unchecked, as for Mark paid. Otherwise it answers a `Preview`:

- **`changes`,** one `Change` per affected year, oldest first: the year asked for, then each year that follows from the one before it. A year follows when its `start_on` is that year's anniversary, or when it has none (saved before the record existed). A row counted from a start the user confirmed later doesn't follow, and isn't in the preview.
- **Each year is walked from its own row's `start_on`** (`Zakah::Hawl.new(user, start_on:)`), or, with none, as the latest year saved before it. A row with no start whose walk doesn't end on its anniversary is listed as it is, the same before and after.
- **A `Change`** has `anniversary_on`, `year_id`, `before` and `after`, each an `Outcome` (`outcome`, `due` as `Money` or nil, `start_on`), and `record_differs`: the record worked out now, or its currency, isn't the one stored. A year with no amount keeps its figures as decimals, so a currency changed at the same values shows only there.
- **A removed year** has no `after`, and its `removal` says why: `:hawl_broke` with the day it broke, or `:nothing_due` or `:unknown` with the anniversary of the earlier year that came out so. The year asked for is removed when its hawl broke. Once a year breaks, or comes out with nothing due or unknown, every year after it is removed.
- **`digest`,** a SHA-256 of each change's row id, anniversary, before and after (each amount with its currency), removal, `record_differs`, and the record and currency worked out. A second save of the same preview therefore finds a new digest, since the record no longer differs.

| Example | Preview for 2026-06-16 |
|---|---|
| A forgotten account ticked | 2026-06-16: due 500.00 → 625.00; 2027-06-06: due 750.00 → 875.00 |
| A drop found later | both removed, the hawl broke on 2025-10-01 |
| The anniversary's balance corrected below nisab | 2026-06-16: due 500.00 → nothing due; 2027-06-06 removed, nothing due on 2026-06-16 |
| An account that adds nothing ticked | both the same, each with `record_differs` |

**The save.** `Zakah::YearRecorder.new(user).apply_recalculation(anniversary_on, digest)` locks the user's year rows (`SELECT ... FOR UPDATE`) and works the preview out again. With the same digest it saves every change in one transaction and answers true: a row whose outcome, amount, start or record differs is updated in place, keeping its id and `created_at`, and a removed row is deleted. With another digest it saves nothing and answers the new preview. It answers nil or a `Stop` as the preview does. Mark paid holds only the year's own row lock, so a payment committed during the save is waited for and then found.

**The dialog.** `Zakah::RecalculationsController` (`app/controllers/zakah/recalculations_controller.rb`, #73) shows the recorder's answer and works nothing out. It finds the year among the report's years by the anniversary in the path, and answers 404 unless Recalculate is offered on it (`recalculable?`, below): a provisional year, a paid one, one with a paid year after it, any other date, another user's year. A year a first tab's save removed is not found in a second.

| Route | |
|---|---|
| `GET /zakah/years/:anniversary_on/recalculation/new` | The preview, in the modal frame, titled "Recalculate with your answers today" |
| `POST /zakah/years/:anniversary_on/recalculation` | `preview_digest`. Saved: back to the page with "Recalculated years saved." Another digest: 422, the new preview under "Something changed since you opened this. Check the new results." A wait: 422, the dialog with the wait's words |

What the dialog shows (`app/views/zakah/recalculations/new.html.erb`, `ZakahHelper#zakah_recalculation_kind`):

- **Lines,** when any year's outcome or amount changes, or a year is removed: one per change, "%{date}: %{before} → %{after}", where a side is the amount for a due year and the history's status otherwise (Nothing due; Not worked out yet). A removed year reads "%{date}: removed, because the hawl broke on %{on}", "because nothing was due on %{prior}" or "because %{prior} can't be worked out yet". A year that stays the same keeps its line, both sides equal. Dates are in the family's format, without the Hijri date. With Save these results.
- **"The results stay the same, but what counted for them has changed."**, with Save and no line, when only a start or a record differs.
- **"Nothing changes."**, with no Save, when the save would write nothing. Closing this one reloads the page: the job may have recorded the year after the page was opened, so the page behind the dialog can be out of date (#86).
- **The waits,** with no Save: "Choose for these accounts first: %{names}." with Review accounts, or "Prices for these years are still coming in. Try again in a few minutes."

A 422 shows the dialog open however many times in a row it comes, as the start-date form does (Shown again, every time, under Changing the start).

The route's line in `config/routes.rb` doesn't mention zakah, so the file stays at its pinned three lines (`test/architecture/zakah_seams_test.rb`).

## Changing the start

The start-date form's three answers are entry points of the recorder, under the same lock and in the same zone ([ADR-0020](../adr-zakah/ADR-0020-the-start-date-form-asks-what-a-date-means-and-only-correct-my-original-date-can-go-before-a-recorded-year.md), #73). Each saves the start as confirmed (`ZakahSetting#confirm_hawl_start`) in the same transaction as its rows, or saves nothing. Each raises `ActiveRecord::RecordInvalid` for a date the setting refuses (after today).

**Already paid.** `already_paid(date)` stores the date's latest anniversary on or before today, or the date itself when it has none yet, and answers that start. It writes no row and waits for nothing. It answers `:start_before_recorded` when that start is on or before the latest recorded anniversary.

**Start a new hawl.** `start_new_hawl(start_on)` records each completed year under the old start that ended before `start_on`, oldest first, as `record_pending` would, then saves `start_on`. A year ending on `start_on` or later isn't recorded: the new hawl says it never completed. Nothing is recorded past an `unknown` row that holds the years after it back, and the start is still saved. It answers the rows recorded, or a `Stop` with nothing saved: `:start_before_recorded` when `start_on` is on or before the latest recorded anniversary, `:never_asked`, or `:prices_importing` while a year's prices import (once their import has run it records, counting the days still without a price as unchecked).

**Correct my original date.** `preview_correction(start_on)` writes nothing and answers a `Preview`, as Recalculate's:

- The years from `start_on` that have ended are walked, each from the anniversary of the one before while that one is due (`Zakah::Hawl.new(user, start_on:)`), with the user's answers as they are now. A year with nothing due, or unknown, is the last; a broken hawl adds none.
- Each unpaid row on or after `start_on` is a `Change`: walked again when a year ends on its anniversary, with its before and after, or removed (`:start_corrected`, on `start_on`). Each year walked with no row is added: a `Change` with no `year_id` and no `before`. Rows before `start_on` aren't touched or listed.
- The digest covers `start_on` too, so a preview for one date is never applied to another, and the start stored when the preview was taken, with its confirmation, so a preview is stale once another request saves a start, even when no row changes.
- It answers `:paid_year_in_the_way` while a paid year is on or after `start_on`, and waits as "Start a new hawl" does.

| Example U, read on 2027-06-07, corrected to 2025-07-10 | |
|---|---|
| 2026-06-16 | due 500.00 → removed, the years now count from 2025-07-10 |
| 2026-06-30 | new, due 750.00, counted from 2025-07-10 |
| 2027-06-06 | due 750.00 → removed |

`apply_correction(start_on, digest)` locks the user's year rows and works the preview out again. With the same digest it deletes every row of the preview, creates each year walked as a new row, with a new `created_at`, and saves `start_on`, in one transaction, and answers true. A row a correction keeps at the same anniversary is a new row too, so applying the same digest twice saves nothing the second time: the row ids differ. With another digest it saves nothing and answers the new preview.

**Imports that outlive a rollback.** An answer that stops for prices rolls its transaction back, the years it recorded before the stop included. `Zakah::PriceHistoryImportJob` is queued at once (`enqueue_after_transaction_commit = false`), so the import that answer asked for is still queued.

**The form.** `PATCH /zakah/hawl` (`Zakah::HawlController#update`, #73) takes `zakah_setting[hawl_start_on]`, `meaning` (`already_paid`, `correct` or `new_hawl`) and, to save a correction, `preview_digest`. It works no year out and writes no row: the recorder does.

- **A malformed or future date** is refused before anything else, with the setting's error, as before.
- **When it asks.** A date asks what it means when its latest anniversary (`Zakah::YearRecorder#latest_anniversary`, the start "I already paid those years" would store) is not the date itself, or when the report lists any year: one recorded, or one ended under the current start with no row yet. With no `meaning`, nothing is saved and the form shows again (422) with the date and the question, "What does this date mean for the zakah years that have already ended?", and its three answers. Otherwise the date is saved at once, with "Hawl start date saved.", under the lock on the user's `zakah_settings` row, as the answers are, once the report read again under it still lists no year; if one has ended since, the form asks. A refusal or a question creates no `zakah_settings` row.
- **Each answer** goes to its entry point. "I already paid those years" says the start it would store: "Your zakah year starts on %{date}, its latest anniversary. Nothing earlier is recorded.", or without "its latest anniversary" for a date with none yet. Saved, it goes back with "Your zakah year starts on %{date}."; "Start a new hawl" with "Hawl start date saved."
- **"Correct my original date"** shows the preview's lines, as Recalculate's, with Save these results, which sends the digest back. Two lines are the correction's own: "%{date}: new, %{after}" for a year with no row, and "%{date}: removed, because your zakah years now count from %{start}". Every change has its line, a row replaced at the same anniversary and amount included. With no change, it says "No recorded year changes. The start still does." While the preview shows, the date and the answer are shown as sent and can't be edited, so Save these results saves only what is shown; Cancel goes back. A `preview_digest` sent with another answer, or with an empty date, saves nothing and shows the form again. Saved: "Hawl start date corrected." Another digest: the new preview under "Something changed since you opened this. Check the new results."
- **Why nothing was saved,** on the form again: "Choose a date after %{date}, your latest recorded anniversary, or choose "Correct my original date"."; "The year due %{date} is marked as paid. Undo that payment before you correct the date."; "Prices for these years are still coming in. Try again in a few minutes. Your date hasn't changed."; "Choose for these accounts first: %{names}. Your date hasn't changed." with Review accounts.
- **An empty date** removes the start and its confirmation, with "Hawl start date removed.", only while the report, read again under the lock, lists no year. Otherwise nothing is saved and the form says "A zakah year has already ended, so your start date can't be removed. Choose a date." The hint "Leave it empty to remove your date." shows only while the start can be removed.
- **The card's Confirm this date** sends the date found with `Zakah::Report#confirm_meaning`: `new_hawl`, or `correct` when that date is on or before the latest recorded anniversary (an `unknown` newest row whose walk now breaks, or a start cleared before this form with years on record). A first visit's Confirm therefore saves with no question. The question needs no JavaScript: the server shows the form again.

**Shown again, every time.** The form, Recalculate's dialog and Mark as paid's post to the whole page, so a 422 replaces the page with the dialog alone. Turbo 8 renders a failed form's page as a refresh (no visit is in progress, `PageView#isPageRefresh` in turbo-rails' `turbo.js`), and the layout's `turbo_refreshes_with method: :morph` makes that a morph. The first 422 adds a new `<dialog>`, whose `DS--dialog` controller connects and opens it. A second 422 is the same page again, so idiomorph would patch that `<dialog>` in place: the server's markup has no `open`, the morph removes it, the controller doesn't connect again, and the user sees an empty page. Each render therefore gives its `<dialog>` a new id (`ZakahHelper#zakah_dialog_id`): idiomorph matches an element that has an id only to one with the same id, so it inserts the new dialog and drops the old one, and the new one opens itself. This stays in zakah's views, with no JavaScript and no change to `DS::Dialog` or the layout. While a correction's preview shows, its disabled answers lose the pointer and hover, and are dimmed.

## The report's years

`Zakah::Report#years` (`app/models/zakah/report.rb`) lists the completed years newest first, each a `Zakah::Report::Year` (`app/models/zakah/report/year.rb`): `anniversary_on`, `start_on`, `outcome` (`:due`, `:nothing_due` or `:unknown`), `due`, `paid_on`, `record`, `provisional?` and `status`. The report writes nothing (`project.md` D4, #50).

- **The recorded rows,** and above them the oldest completed year with no row, worked out on the read and marked provisional. It is the running cycle's year once that has completed from a confirmed start, since the walk starts after the latest row. A provisional year has no record.
- **Nothing follows an unknown year that holds the years after it back.** While such a row is `unknown`, no provisional year is listed. Rows saved before the record existed that sit after an unknown one are listed as they are. While the newest row is `unknown` and holds back, the running cycle stays on that year: it is walked from the row's `start_on`, or, with none, as the latest year saved before it, as the recorder walks it again. So `hawl` is that year's, not a new one from its anniversary.
- **An unknown year before a confirmed start holds nothing back** ([ADR-0019](../adr-zakah/ADR-0019-an-unknown-year-holds-back-only-the-cycle-that-chains-from-it-a-start-the-user-confirmed-after-its-anniversary-is-followed.md), #73). While the user's stored start is confirmed and later than an `unknown` row's anniversary, the running cycle follows the stored start and its completed year is listed as provisional. The unknown row stays listed below it. An `unknown` row on or after the stored start, or any while the start isn't confirmed, holds back as above. The card's `earlier_year_unknown` names the oldest row that holds back, the one the recorder stops at.
- **Whether Recalculate is offered.** Each year's `recalculable?` is true for a recorded row that is unpaid with no paid year after it, whatever its outcome; false for a provisional year. The history's button, the dialog's 404 and the card's way out all read it, so they follow one rule (#73).
- **One read of the rows.** The rows are read once, and the running cycle walks from that read (`Zakah::Hawl.new(user, saved_years:)`), so a year the job records during the read shows as provisional or as recorded, never as neither. The read takes no lock.

`needs_recording?` says whether a visit could change what the recorder finds. It looks at each year the recorder would walk: the provisional year, and each `unknown` row whose `updated_at` is older than the newest `updated_at` among the user's `zakah_settings` and `zakah_account_settings` rows and that the recorder reaches. Those rows are every one that holds nothing back, and the oldest that does, which stands for the ones after it. It is true when one of those years has prices neither importing nor waiting to retry (`Zakah::PriceHistory#range_status`), each year's prices checked on their own, so an old year's missing prices don't hold back the cycle a later start frees (#73). It is false while a visible account has no answer. It queues and claims nothing.

## The job the page queues

`GET /zakah` queues `Zakah::RecordYearsJob` (`app/jobs/zakah/record_years_job.rb`) when the report needs recording, a Turbo prefetch included (Journey's D2: a click after a hover reuses the prefetched page and sends no second request). The job runs `record_pending` on the `low_priority` queue, also for a user who turned zakah off after it was queued.

- **Once per user at a time.** `queue_for` claims the cache key `zakah_record_years:<user id>` with `unless_exist`, as the price import claims its windows, and queues only if the claim is new. The job deletes the key when it ends, whether it recorded, stopped or raised.
- **A job that dies** leaves the key until it expires, 15 minutes after the claim. A job still waiting in the queue after that can be followed by a second, which waits for the lock and finds the years recorded.

## The history list

`app/views/zakah/_history.html.erb` draws the report's years. Each year shows its anniversary, its amount beside it when due, and its status: Due, Paid on a date, Nothing due, or Not worked out yet. A provisional year whose outcome is known adds "Not recorded yet"; one that can't be worked out says only "Not worked out yet".

- **Mark as paid** on an unpaid due year, provisional included, and **Undo** on a paid one. Both name the year by its anniversary: `/zakah/years/2026-06-16/payment` (`config/routes.rb`, `param: :anniversary_on`). Mark as paid opens the dialog in the modal frame; Undo asks first ("Undo this payment?", "The year due %{date} will show as unpaid again.", "Undo payment") through `DS::Button`'s `confirm:`.
- **Paid on** its date, a row saved before the record existed included.
- **What counted,** a disclosure with the record: the madhab (or the user's own rules' name), the nisab, the net, and each account's name and value, as copied when the year was recorded. A row with an empty record says "No record of what counted for this year."
- **Unchecked days:** "265 of 355 days couldn't be checked.", only when there are some, and never on an `unknown` year, which wasn't worked out at all.
- **Why a year is unknown:** an `unknown` row shows its record's first gap's message, the same words Mark paid's error ends with (`ZakahHelper#zakah_record_reason`). A row with an empty record shows none. Where Recalculate is offered, the reason is followed by "Fixed this? Recalculate": the fix may be on this page (Leave it out, a kind, a debt's answer) or elsewhere in Sure.
- **Recalculate** on each year it is offered on (`recalculable?`), opening `/zakah/years/2026-06-16/recalculation/new` in the modal frame: beside the status, or after an unknown year's reason (#73).

## Paying a year

`Zakah::PaymentsController` (`app/controllers/zakah/payments_controller.rb`) finds the year among the report's years by the anniversary in the path, a provisional year included (`project.md` D6, Mark paid on a year with no row, #50). Any other date, `nothing_due` year, or another user's year answers 404.

| Route | |
|---|---|
| `GET /zakah/years/:anniversary_on/payment/new` | The dialog, for a due year: "Mark %{date} as paid", "%{amount} for the zakah year that ended on %{date}", a Date paid field set to the family's today, and Mark as paid. It sends the amount it showed as `expected_due`. |
| `POST /zakah/years/:anniversary_on/payment` | `paid_on` and `expected_due`. Records the year first if it has no row (`record_for_payment`), then marks it paid on that date. |
| `DELETE /zakah/years/:anniversary_on/payment` | Clears `paid_on` and nothing else. Changes nothing on an unpaid year. |

What `create` answers:

- **400,** with nothing recorded, when `paid_on` isn't an ISO date or `expected_due` isn't a decimal, or either is missing or not a single value. Both are read before the year is recorded.
- **Paid,** back to the page, when the row is due and its amount is still `expected_due`. A date before the anniversary is taken. A year already paid keeps its first date.
- **The dialog again,** with nothing marked: "The date paid can't be after today." (the family's today), or "This year's amount is now %{amount}. Check it, then mark it as paid." with the new amount, when the row's amount isn't the one the dialog showed. A year recorded by this request stays recorded.
- **Back to the page with "This year can't be worked out yet, so it can't be marked as paid."** for an `unknown` row, followed by its record's first gap (none for a row saved before the record existed); or, when the year's prices are still importing, by "Prices for this year are still coming in.", with no row written.

The amount check and the mark hold a row lock on the year, so two requests can't both mark it. The row's outcome is read again under that lock, so a Recalculate saved after the row was found is seen: a row now with nothing due, or removed, answers 404, and one now `unknown` answers as above.

## The next hawl

`Zakah::Hawl` (`app/models/zakah/hawl.rb`) starts the next cycle from the latest saved year's anniversary, or from the user's confirmed start if that is later. A `nothing_due` year starts no cycle: its anniversary is lost, and a new hawl starts when wealth next reaches nisab (`project.md` D6, #50).

- While the latest `nothing_due` year is on or after that start, the walk has no confirmed start and reports no reset. `zakah_settings` keeps the user's date and its confirmation: the walk works this out from the row, so removing the row brings the old start back.
- The finder looks only at days after that anniversary, as if the anniversary were a break. It proposes the first day at or above nisab after it, never the anniversary or a day before it. With no such day, wealth is below nisab today, unless the anniversary is today. Then today's comparison decides: below nisab, it is below nisab today; can't be compared, the walk gives that comparison's gaps; at or above nisab (a deposit synced, or an account ticked, after the year was recorded), the walk finds no start and gives one gap, `nisab_on_lost_anniversary`, dated the next day, the first a start can be found on. The estimate is then incomplete, and the card offers Recalculate on that year, which values the day as it is now (The card, #73).
- A start the user confirms after that anniversary is walked as usual.

## Known limits

- **Each year is valued on its own.** A year's net is the wealth held on its anniversary, and an earlier year's zakah, paid or not, isn't deducted from it. The Hanafi view deducts an earlier year's unpaid zakah from the next year's wealth, as a debt owed; the app doesn't, under any madhab, so a Hanafi user with an unpaid year sees the next year's amount a little higher than their madhab would give (`journey.md`, Non-goals).
