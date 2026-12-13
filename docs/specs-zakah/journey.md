# Journey

Milestone 1 of [`project.md`](project.md). Problem, Goals and Non-goals were agreed by the owner on 2026-12-12. The design (step 2) is in progress: Design agreed on 2026-12-13, Decisions agreed on 2026-12-13, with the three Design points they changed (D2, D5, D7). Contracts agreed on 2026-12-13. Failure modes and invariants agreed on 2026-12-13. Assumptions agreed on 2026-12-13. Step 3, the split, agreed on 2026-12-13. Line numbers were read at `c62d1dd3f`.

## Problem

The zakah page's user opens it a few times a year with one question: how long until my zakah is due, have I reached nisab, or what do I owe. The page is laid out in the order the estimate is computed, a summary card and then five steps, so in most states the answer has to be dug out, and in some the page gives a dead end or a figure the user can't trust. What a completed year is was added in the team round's last hours: opening the page saves it, it holds only an amount, and the page and the assistant read it differently. Round two is judged on the product and on fixing what is weak, and this page is where both show.

Along the user's way, in order:

1. **Turning it on.** The toggle reloads Preferences and doesn't link to the page (`app/controllers/settings/preferences_controller.rb:39`, `app/views/settings/preferences/_zakah.html.erb`).
2. **The first visit.** A dash, "Estimate incomplete" and five steps. Nothing says what to do first. Maliki applies unasked, and a named madhab can't be chosen: "Choose my madhab" opens "Your own rules" (`app/views/zakah/show.html.erb:9`, `config/locales/views/zakah/en.yml:119`), saving it always stores `custom` (`app/controllers/zakah/custom_madhabs_controller.rb:12`), and nothing in `app/` links to the endpoint that saves a named one (`app/controllers/zakah/madhabs_controller.rb:5-13`). A Hanafi user who goes through it is told by the assistant that they follow "My rules" (`app/models/assistant/function/get_zakah.rb:53-57`).
3. **Reaching nisab.** This is the moment the user came to check. The card says "Estimate incomplete" and "—", and the button that confirms the date found is in step 5 (`app/views/zakah/_summary.html.erb:22-23`, `:47-48`, `:101-107`; `app/views/zakah/_hawl.html.erb:67-70`).
4. **While the hawl runs.** The headline is the anniversary date, and the time left has to be worked out from a ring captioned "N of M days elapsed" (`app/views/zakah/_summary.html.erb:43-44`, `:119`; `config/locales/views/zakah/en.yml:163`). Below nisab the headline is "No zakah due", and the distance to nisab is never stated, though the assistant's tool has it (`app/models/assistant/function/get_zakah.rb:43`). The hawl step says wealth "must stay above the nisab" for the year under every madhab (`config/locales/views/zakah/hawl/en.yml:16`), which isn't the Hanafi rule the code applies (`app/models/zakah/madhabs/hanafi.rb:12`).
5. **A year completes.** Opening the page saves it, in a GET, up to ten years at once (`app/controllers/zakah_controller.rb:5`, `app/models/zakah/report.rb:4`, `:21-25`, `:96`). The card then shows last year's amount beside the new year's ring (`app/views/zakah/show.html.erb:12-16`), while the assistant reports the new cycle and never mentions that year (`project.md`, D4's evidence). The row holds an amount, a currency and `paid_at` (`db/schema.rb:3201-3210`): nothing says what counted.
6. **Paying.** Mark paid stores the time of the click (`app/models/zakah_year.rb:33`), which no screen shows. Undo is one tap with no question (`app/views/zakah/_history.html.erb:23-24`).
7. **Coming back months later.**
   - An account added since the user chose theirs is left out without a word. Only accounts with a saved tick count (`app/models/zakah/net_wealth.rb:95-99`), a new one starts unticked (`app/views/zakah/accounts/_table.html.erb:8`), and the page lists ticked accounts only (`app/views/zakah/_assets.html.erb:2-6`). Money moved into the new account lowers the counted wealth, and under three of the four madhabs one valued day below nisab resets the hawl (`app/models/zakah/hawl.rb:123-126`).
   - A reset is explained with two numbers and advice to correct the balance history in Sure (`config/locales/views/zakah/hawl/en.yml:25-26`).
   - The start-date form asks one question, "The day your wealth first reached the nisab", and takes any past date (`config/locales/views/zakah/hawl/en.yml:12`, `app/views/zakah/hawl/edit.html.erb:9`). Someone who has paid zakah for years answers truthfully and gets one saved year for each anniversary passed (`app/models/zakah/report.rb:21-25`). Where account history doesn't reach that far, those years have no amount and can't be marked paid (`app/models/zakah_year.rb:30-34`). A date before the latest saved year's anniversary is saved and then ignored, and the form still says saved (`app/models/zakah/hawl.rb:57`, `app/controllers/zakah/hawl_controller.rb:13-14`).
8. **An incomplete estimate.** "Review N items" goes to the first step with any warning, blocking or not (`app/helpers/zakah_helper.rb:57`). An account with no settled ruling, or one that needs a gold weight, says the estimate "stays incomplete while this account is ticked" and offers "View account", where nothing can be fixed (`config/locales/views/zakah/en.yml:92-93`, `app/helpers/zakah_helper.rb:63-65`).
9. **Asking the assistant.** Its tool returns the anniversary but not the days left, and is told never to calculate (`app/models/assistant/function/get_zakah.rb:10`, `:59-68`). The ask button sends the same question in every state (`config/locales/views/zakah/en.yml:9`).
10. **On a phone.** Nothing links to the page below the `lg` width (`app/helpers/application_helper.rb:193`; `project.md`, Assumptions), and nobody has opened it at that width.

Point 5's disagreement was run on 2026-12-12 (`project.md`, D4). Point 7's false reset, its years that can't be paid and its ignored date were reproduced the same day, and point 10 was checked in a browser at 390 px (Assumptions). The rest is read from the code.

## Goals

Journey builds G1, G2 and G3 of `project.md`, and the structure `project.md` gives it: D3's test, D4, D5's guard tests, D6 and the removal of two unused associations.

- **J1. In every state, the card leads with that state's answer** (G1).

  | State | The card leads with |
  |---|---|
  | Nothing chosen yet | What to do first, in order: the madhab the numbers will follow, the user's accounts, then the start date |
  | Not at nisab | How far, as an amount |
  | Reached nisab, start not confirmed | The date found, the anniversary it gives, and Confirm or "Use another date", in the card |
  | Hawl running | The time left, then the amount so far, marked as not final |
  | A year is due | The amount, due since when, and a pay button |
  | The hawl was reset | What happened in plain words, and what to do next |
  | Estimate incomplete | The first reason that blocks it, with that reason's way out |

  In every state the card names the madhab the numbers follow and how many accounts they count. Turning zakah on leads to the page: the preference card links to it once the toggle is on.
- **J2. A year's states are defined once, and a completed year is recorded in one place** (`project.md` G2, D4, D6). The card, the history list and the assistant read the same report. The assistant's tool gets the state's name and the days left, the same fields the card prints, and the ask button names what it asks about. No GET and no assistant call writes a zakah table.
- **J3. A past year can be trusted and managed** (`project.md` G3, D6). Its record shows what counted. Mark paid asks for the date paid, with today as the default, and the history shows it. Undo asks first. The user can correct a recorded year while it is unpaid. Years saved before this round keep their amounts and paid marks.
- **J4. The figure rests on answers the user gave, and says so where it doesn't.** Accounts the user was never asked about are counted and named on the card, with the way to answer. A named madhab can be chosen. An account the app can't rule on can be left out, and the figure then says "Left out: X". The start-date form asks what a date means when it implies completed years, or when years already exist. Where the page states the hawl rule, it states the one the user's madhab applies.
- **J5. The card fits a phone's width, and a phone can reach the page.**
- **J6. The structure `project.md` promises is in place:** `project.md` D3's test, D5's seven guard tests, and the two unused associations removed.

### How we'll know it worked

- Each row of J1's table has a test of what the card leads with.
- For the same user and day, the card and the assistant's tool name the same state. The case in `project.md` D4's evidence (one saved year, the next hawl pending) no longer disagrees.
- A test shows that opening the page and calling the tool write no zakah row.
- The false reset and the unpayable years of point 7, reproduced before the build (Assumptions), can't be reproduced after it.

### Already decided

The owner's answers of 2026-12-12, from the ideas round held before this spec. Step 2 writes each as a decision; they are listed here so the design starts from them.

- **A due year on the card.** It is the headline, with a pay button, until a set time after the first visit that follows the anniversary (two to four weeks: step 2 picks the number). After that it is a line on the card: its amount, due since when, and the pay button. The line can't be skipped. Undoing a payment returns the year to the headline only while its time isn't up.
- **Several unpaid years** are listed newest first. No order of payment is enforced: any due year can be marked paid.
- **The madhab is chosen in one dialog.** On save, three choices that equal a madhab's store that madhab, and anything else stores `custom`. The four madhabs give four different combinations (`app/models/zakah/madhabs/custom.rb:8-10`), so the match is never ambiguous.
- **Reaching nisab with a found start waiting for confirmation** is a card state of its own.
- **Accounts never asked about.** The card says how many were added since the user chose theirs and links to the form that exists. After a reset they are asked about before Confirm is offered, because confirming overwrites the only stored start (`app/models/zakah_setting.rb:25-29`).
- **An account the app can't rule on** has one way out: leave it out, shown as "Left out: X".
- **The start-date form asks.** The field is reworded to mean the start of the current zakah year. When the date implies completed years, or years exist, the form offers: "I already paid those years" (start from the latest anniversary and record nothing before it), "Correct my original date" (preview the years affected, with a paid year in the way named), or "Start a new hawl" (the earlier years are kept). If prices are still importing and an affected year can't be previewed, the old date stays and the form says when to retry.
- **The walk stops at a year whose outcome is unknown,** as it stops at a year with no row (`project.md`, D6).

## Non-goals

- A reminder that the anniversary has come (a calendar file, or a dot on the nav item).
- A payment ledger: part payments, payees, "remaining".
- Paying in advance (`project.md`, Extras).
- An enforced order of payment between unpaid years.
- Counting an account the app can't rule on by the user's own answer (Extras).
- Choosing which accounts counted in a past year (Extras; `project.md`, D6).
- Deducting an earlier year's unpaid zakah from the next year's wealth, as the Hanafi view does. The app values each year on its own, and the design doc says so as a known limit.
- Naming which account fell when a hawl is reset (Extras).
- The phone layout beyond the summary card: the five steps and the forms (Extras).
- A setup wizard, or a stored "setup finished" mark. The first visit's order comes from the card's own states.
- Reworking the five steps. They stay below the card as the working-out, and change only where the card takes something over from them or a line states a rule wrongly.
- Performance work beyond what `project.md` D4 and D6 remove (`project.md`, Non-goals).
- Year comparison, monthly savings and a printed report, from the team round's list of later features.

## Design

Journey changes three things in zakah's core: the report gets a state and stops writing, one service records completed years, and a year's row holds the record of what counted. The card, the history list, the assistant and the forms are then rebuilt on that answer. The five steps below the card stay as the working-out. The two designs this comes from, and the owner's answers to where they differed, are in the owner's `second-designs/2026-12-12-journey-design-compared.md`.

```mermaid
flowchart LR
  page[Page GET] -. queues, not on prefetch .-> job[Record job]
  pay[Mark paid] --> rec
  recalc[Recalculate] --> rec
  start[Start-date form] --> rec
  job --> rec[Year recorder]
  rec --> rows[(zakah_years)]
  rows --> report[Zakah::Report]
  report --> card[Card and history]
  report --> tool[Assistant tool]
```

### The report answers with a state

`Zakah::Report` no longer saves anything: `roll_over`, `MAX_ROLL_OVERS`, `save_completed_year` and `last_year` go (`app/models/zakah/report.rb:4`, `:11-25`, `:47-54`, `:72-98`). Its answer has three parts.

- **The running cycle,** as today: the hawl, the breakdown, the net, the nisab and the result.
- **The completed years,** newest first. These are the saved rows, plus the oldest completed year with no row, worked out on the read and marked provisional. The report goes no further than that year, or than a recorded year whose outcome is unknown (`project.md`, D6).
- **The state,** one of seven, from J1's table. When more than one applies, the first in this order wins:
  1. `year_due`: an unpaid, due year inside its headline time. If several are, the newest leads.
  2. `setup`: no accounts chosen yet (`Zakah::NetWealth::NO_ACCOUNTS_CHOSEN`, `app/models/zakah/net_wealth.rb:9`).
  3. `reset`: the hawl broke since the confirmed start.
  4. `start_found`: a start was found and isn't confirmed.
  5. `incomplete`: something blocks the estimate.
  6. `below_nisab` or `hawl_running`.

Each state's headline facts are worked out once, in the report, so the card and the assistant print the same thing: the days left, the amount still needed to reach nisab, the first blocking reason and its way out, the madhab's name, how many accounts count, the accounts never asked about, and the accounts left out.

**The headline time** is 28 days from the year's row's `created_at`. The row is written by the job that the first visit after the anniversary queues, so that is when the clock starts. A provisional year (no row yet) is always inside it. Once the time is up, the year is a line on the card. Undoing a payment brings a year back to the headline only if its 28 days aren't up.

### One service records years

The year recorder is the only code that writes a completed year's row. It has four callers:

- **The job the page queues.** A GET of the page that finds a completed year with no row, or an unpaid year recorded as unknown, queues it, the way the page queues the price import (`app/models/zakah/price_history.rb:104-120`). A Turbo prefetch queues it too (D2).
- **Mark paid,** for a year with no row.
- **Recalculate.**
- **The start-date form,** for a new hawl.

It runs per user, holding a lock on the user's `zakah_settings` row, so a job and a request never record from two different starts. It works in the family's time zone (`app/models/assistant/function/get_zakah.rb:28`). It takes each completed year without a row, oldest first, and for each one:

1. **Waits for prices.** If any day of the year has no stored gold, silver or exchange rate, it asks `Zakah::PriceHistory` to import the whole year and stops. Today the import covers the last 365 days and only the two end dates of an older year (`app/models/zakah/price_history.rb:50-63`). A year-long window is the size it already imports. Once that import has run and some days still have no price, the job keeps waiting and is queued again at most every 6 hours, while the user's own requests record the year, counting those days as unchecked (Failure modes).
2. **Waits for answers.** If a visible account has no `zakah_account_settings` row, the user was never asked about it, and the recorder stops. Saving the accounts form writes a row for every listed account, ticked or not (`app/components/DS/toggle.html.erb:3`, `app/controllers/zakah/accounts_controller.rb:17-22`). Mark paid doesn't wait for this (D5).
3. **Walks the year and saves its row.** The row holds the outcome, the amount, the start, the record, and how many days couldn't be checked.
4. **Moves on or stops.** It goes on to the next year, or stops at an unknown outcome. A later run gives an unpaid unknown year its outcome once that can be worked out.

A year with nothing due is recorded and doesn't start the next year. The hawl's start becomes unconfirmed again, and the finder looks only at days after that anniversary (`project.md`, D6).

### The year's row

| Column | |
|---|---|
| `anniversary_on`, `due_amount`, `currency` | as today |
| `start_on` | new: the start this year was counted from |
| `outcome` | new: `due`, `nothing_due` or `unknown`, with a check constraint, as `zakah_account_settings` has for its kinds (`db/schema.rb`) |
| `paid_on` | new date, replaces `paid_at`. The migration copies each `paid_at` as a date in the family's time zone |
| `record` | new JSON, empty for years saved before this round (the page says "no record of what counted") |
| `created_at` | as today: when the year was recorded, which starts its headline time |

The record holds:

- **The rules:** the madhab or the user's own rules' name, the three choices, and the rate.
- **The nisab:** the threshold, which metal set it, and the gold and silver price per gram on the anniversary.
- **The figures:** the zakatable total, the debt deducted, the surplus used, and the net.
- **The accounts:** each counted account's name, kind, treatment and value on the anniversary, and the accounts left out.
- **The days:** how many days the year had, and how many couldn't be checked.

These are copies, not links: an account deleted later keeps its line.

### Paying, undoing, recalculating

- **The payment routes name a year by its anniversary,** so they work for a provisional year (`config/routes.rb:517-519` takes a row id today).
- **Mark paid** opens a dialog asking for the date paid, today by default and never in the future. For a year with no row it records the year first. If the recorded amount differs from the one the dialog showed, the dialog shows again with the new amount.
- **Undo** asks first (`DS::Button`'s `confirm:`, `app/components/DS/button.rb:8`, `:29`).
- **Recalculate** is offered on an unpaid recorded year with no paid year after it. It previews every affected year: that year and each unpaid year after it, each walked from the row before it with the user's answers as they are now (`Zakah::Hawl.new(user, saved_before:)`, `app/models/zakah/hawl.rb:43-48`). Each year shows its old and new result. If a year breaks or comes out with nothing due, the preview shows the years after it as removed. On confirm the recorder works it out again under the lock. If anything differs from what the preview showed, the preview shows again. Otherwise every change is saved in one transaction.

### The start-date form

The field asks for the start of the current zakah year. When the date implies a completed year, or years are recorded, the form asks what the user means:

- **"I already paid those years":** the stored start becomes the latest anniversary of that date on or before today. Nothing before it is recorded.
- **"Correct my original date":** a preview, as Recalculate's, of the years from the new date. A paid year on or after the new date is named, and nothing is saved until its payment is undone. On confirm, the unpaid rows on or after the new date are replaced in one transaction.
- **"Start a new hawl":** the years already completed under the old start are recorded first, in the request. Then the new date is saved.

Under "I already paid those years" and "Start a new hawl", a start on or before the latest recorded anniversary is refused, and the form names that anniversary; "Correct my original date" is the way to an earlier one. Today such a date is saved and then ignored (`app/models/zakah/hawl.rb:57`). If the recorder can't settle a year the answer needs, because prices are importing or accounts were never asked about, nothing is saved. The form then says why, and when to try again or which accounts to review.

### The card and what it links to

The card is drawn per state, from the report alone. Every state shows four things:

- **The madhab line,** "Your numbers follow Maliki", with Change. This is also the first-visit step for the madhab. Maliki stays the default, and nothing records whether the user chose it.
- **How many accounts count.**
- **Accounts never asked about,** with a link to the accounts form.
- **"Left out: X"** for each account left out.

Unpaid years past their headline time follow as one line each, newest first, with the pay button. A reset while some accounts were never asked about says the drop may be money moved into one of them, and leads with reviewing them. Confirm is offered once they are answered. The ask button's question is chosen by state.

- **The madhab dialog.** "Choose my madhab" opens one dialog: four madhabs as presets that fill the three choices, which stay editable. On save, three choices equal to a madhab's store that madhab, and anything else stores `custom` (`Zakah::Madhabs::Custom.choices_of`, `app/models/zakah/madhabs/custom.rb:19-24`). The dialog's route and controller are renamed from `custom_madhab` to `madhab`, replacing today's update-only `Zakah::MadhabsController`, which nothing links to.
- **An account the app can't rule on.** Its way out is "Leave it out", which unticks that one account. "Left out: X" lists the unticked accounts whose ruling is "review", or whose kind needs a gold weight. Both are worked out from the answers, so no column is added.
- **The hawl rule's text** comes from the user's madhab: one text per break rule (`config/locales/views/zakah/hawl/en.yml:16`, `app/models/zakah/hawl.rb:18-21`).
- **The assistant's tool** returns the state, the days left, the amount needed to reach nisab, and the years (anniversary, outcome, amount, date paid, provisional or not). It reads the report alone, and its own query for unticked accounts goes (`app/models/assistant/function/get_zakah.rb:74-78`).
- **Turning zakah on.** Once the toggle is on, the preference card links to the page. There is no redirect.
- **The phone.** The zakah nav item, with its gate, is added at the top of the phone's account drawer (`app/views/layouts/application.html.erb:37-50`). The layout already mentions zakah (`:18`), so this is one more line in a listed file, not a new seam. The owner may change it after trying Sure on a phone.
- **J6.** `project.md` D3's test, D5's seven guard tests and the removal of the two unused associations are built as `project.md` states them.

## Decisions

Journey's own decisions. The project's are cited as `project.md` D1 to D6, and Journey builds D3 to D6 as written there. The two designs these come from, and the owner's picks, are in the owner's `second-designs/2026-12-12-journey-design-compared.md`.

### D1. The report names one state: the first of seven, in a fixed order, that applies

- **Why:** J1 and J2. The card leads with one answer, and the assistant has to name the same one (`project.md` D4), so the choice is made once, in the report. The order puts the debt first: once a year completes its zakah is owed (ADR-0007), so a due year leads even if the user has since unticked every account. `reset` comes before `start_found`, because after a reset the finder proposes a new start (`app/models/zakah/hawl.rb:84-85`), and a user shown only "start found" wouldn't know their old one broke. What the other states would add is a line under the headline in every state: unpaid years past their time, accounts never asked about, accounts left out, the madhab.
- **Rejected:** a state for each combination (a due year and a reset, say). Seven card layouts become dozens, and the assistant gets the same mix to explain.
- **Rejected:** each reader deciding for itself, as today: `project.md` D4.
- **Cost:** when two states apply, the second one waits. A due year hides a reset until it is paid or its time is up, and the reset is still in the steps below.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** a state needs the headline at the same time as another.
- **Built:** -

### D2. A due year leads the card for 28 days from its row's `created_at`, and every GET of the page queues the recording, prefetches included

- **Why:** the owner's rule is that the time counts from the first visit after the anniversary. That visit queues the job that writes the row, so the row's `created_at` is that moment, with no new column, endpoint or script. 28 days: many people pay from their next salary, about a month away, and come back to mark it paid. After that the year stays on the card as a line with its pay button.

  Prefetches have to queue it, which changes what the Design section first said. Prefetch is on in this app: no page sets `turbo-prefetch` to false, and the nav item takes no `data:` option (`app/views/layouts/shared/_nav_item.html.erb:1`). On hover Turbo sends the GET with `X-Sec-Purpose: prefetch`, and a click within 10 seconds uses that response and sends no second request ([Turbo, history and cache](https://github.com/hotwired/turbo/blob/main/_autodocs/api-reference/history-cache.md): a click "consumes the cache"; [fetch](https://github.com/hotwired/turbo/blob/main/_autodocs/api-reference/fetch.md): the cached response is used "instead of issuing a new fetch"). A page that skipped prefetches would queue nothing on the usual visit, hover then click.
- **Rejected:** 21 days (Codex's pick): about a week short of a monthly salary.
- **Rejected:** a script that posts when the page becomes visible, storing the visit's date (Codex's design): a new endpoint, a new column and JavaScript, to close the hover gap named under Cost.
- **Rejected:** turning prefetch off on the zakah link: Sure's `_nav_item.html.erb` would need a `data:` option, which adds a seam (`project.md` D3). The drawer entry and the Preferences link would need it too.
- **Cost:** hovering the nav item without clicking starts the 28 days. When the recorder waits for prices or answers, the row and the clock start later than the visit, so the year leads longer, never shorter. Rows saved before this round have an old `created_at` and start as lines. A row replaced by "Correct my original date" is a new year and starts its own time; Recalculate updates rows in place and keeps it.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** the owner finds 28 days wrong in use.
- **Built:** -

### D3. A year's row gains `start_on`, `outcome` and one JSON `record`, and `paid_on` replaces `paid_at`

- **Why:** J3 and `project.md` D6, which says what a row holds but not how. Nothing queries a year's figures: the card, the history and the assistant read whole rows. So the record is one `jsonb` column, as `zakah_settings.custom_rules` is (`db/schema.rb:3197`): one shape to write and one to test. `outcome` is a column because the walk and the recorder query it (stop at `unknown`), checked by a constraint like those on `zakah_account_settings` (`db/schema.rb:3185-3186`). `paid_at` holds the time of the click (`app/models/zakah_year.rb:33`); J3 asks for the date paid, and Rails names a date `_on`. The migration copies each `paid_at` as a date in the family's time zone.
- **Rejected:** the figures in columns with the rules and account lines in JSON (this session's first design): columns nothing filters on, and two places to read one year.
- **Rejected:** a table of account lines per year: a fourth zakah table for data that is only ever read with its year.
- **Rejected:** keeping `paid_at` and storing a date in it (Codex's design): a name that says time and holds a date misleads.
- **Rejected:** a version key in the record: it is for a later shape nobody has asked for. Old rows already have an empty record, so readers handle a missing one from the start.
- **Cost:** a figure inside the record can't be filtered in SQL. If a later shape changes it, readers handle both.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** something has to query a figure across years.
- **Built:** -

### D4. The recorder imports every day's prices of a year before recording it, and the record counts the days still unchecked

- **Why:** a day with no price can't be valued, and such a day never breaks the hawl (`app/models/zakah/hawl.rb:123-127`). Today's import covers the last 365 days in full and only single dates before that (`app/models/zakah/price_history.rb:55-60`, `:74-79`). Both cases in Assumptions come from this: a drop in an older year wasn't seen until every day had a price, and a year was recorded as due with most of its days unvalued. A whole year is the window the import already fetches for the recent year.
- **Rejected:** recording and saying how many days weren't checked, without the import (Codex's pick): the drop reproduced in Assumptions would still be recorded as due.
- **Rejected:** refusing to record a year with any unchecked day: days before an account's history in Sure begins can never be valued, so that year, and every year after it, would never be recorded.
- **Cost:** an old year waits one more import before it is recorded, and its quotes are fetched and stored. Days with no balance history stay unchecked; the record and the page say how many. A day the provider can't price after the import stays unchecked too, but only in a year the user records themselves (Mark paid, Recalculate, the start-date form): the job doesn't record it. A year paid during a provider outage can miss a drop below nisab, and its record says how many days weren't checked.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** the price provider limits how much history one import may fetch.
- **Built:** -

### D5. The recorder waits while there are accounts the user was never asked about; Mark paid records anyway

- **Why:** money moved into an account never asked about reads as a drop, and resets the hawl under three of the madhabs (Assumptions). A year recorded at that moment would be fixed with the wrong figure, and only Recalculate, which the user has to find, would correct it. "Never asked" needs no column: saving the accounts form writes a row for every listed account, ticked or not (`app/components/DS/toggle.html.erb:3`, `app/controllers/zakah/accounts_controller.rb:17-22`), so an account with no row was never asked about. Mark paid is the exception: the user has seen the amount and paid it, and a payment kept from the record by an account question is worse than a figure the card already warns about. That record lists the accounts never asked about.
- **Rejected:** recording anyway and flagging the year: the correction is then the user's to find.
- **Rejected:** Mark paid waiting too: the payment couldn't be recorded until the form was saved.
- **Cost:** a user who never answers keeps the year provisional, and leading the card, until they do or they pay. An account opened in Sure after the anniversary still has to be answered before that year is recorded, though it held nothing then.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** users report being stuck on a provisional year by an account opened later.
- **Built:** -

### D6. Recalculate previews every affected year, and saves all of them in one transaction or none

- **Why:** a recalculated year can move, break or come out as nothing due, and each unpaid year after it is anchored on the row before it. `Zakah::Hawl.new(user, saved_before:)` walks each of them from that row, with no chaining in memory (`app/models/zakah/hawl.rb:43-58`; checked two years back, Assumptions). So the user sees every result before anything changes. If the confirm finds anything different from the preview, the preview shows again.
- **Rejected:** previewing the one year, then deleting it and the unpaid rows after it for the recorder to write again (this session's first design): the later years' results appear only after the save, and the user could lose a year they didn't expect to.
- **Cost:** a preview runs one walk per affected year.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** a preview is too slow with many unpaid years.
- **Built:** -

### D7. The start-date form asks what a date means, and only "Correct my original date" can go before a recorded year

- **Why:** this answers `project.md`'s open question 1. Today the field has one meaning, a truthful old date gives years that can't be paid, and a date before the latest saved year is saved and ignored (Assumptions; `app/models/zakah/hawl.rb:57`). The three answers, the preview, the paid year that blocks a correction and the wait for prices are in the Design section. "I already paid those years" and "Start a new hawl" never touch recorded years, so a start before the latest one is refused there, and the form names it.
- **Rejected:** the date deciding by itself (after the latest anniversary a new hawl, before it a correction): an account opened with Sure's default date two years back (`app/models/account/opening_balance_manager.rb:68-75`) makes a date that means "this never happened" look like a new hawl (`project.md`, Open questions).
- **Rejected:** always correcting, or always a new hawl: each one is wrong for the user the other fits, and a correction rewrites unpaid years.
- **Cost:** someone with recorded years answers one more question when they change the date.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** a paid year has to be corrected (`project.md` D6).
- **Built:** -

### D8. The madhab is chosen in one dialog, the three choices decide what is stored, and nothing records whether it was chosen

- **Why:** J4. Four presets fill the three choices; three choices equal to a madhab's store that madhab (`Zakah::Madhabs::Custom.choices_of`, `app/models/zakah/madhabs/custom.rb:19-24`), and the four give four different combinations (`:8-10`), so the match is never ambiguous. Maliki stays the default, and the card's madhab line, with Change, is the first-visit step: it never blocks. The dialog edits the `madhab` column whatever it stores, so its route and controller are renamed from `custom_madhab` to `madhab`, and today's update-only `Zakah::MadhabsController` and its route are replaced (`app/controllers/zakah/madhabs_controller.rb`, `config/routes.rb:515-516`): nothing links to them, and the dialog does what they did. The rename touches 13 lines in 7 files, nearly all of which this dialog rewrites anyway. The column `custom_madhab_name` keeps its name: it is the name of the user's own rules.
- **Rejected:** a separate picker for the named madhabs (the ideas round's report): two places to change one setting.
- **Rejected:** a stored mark that the user chose (Codex's design): Non-goals rule out a stored "setup finished" mark, and Maliki is a choice the user can see and change.
- **Cost:** the app can't tell a user who chose Maliki from one who never looked, so the madhab line shows in every state.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** the default madhab stops being a sound answer for a user who never chose.
- **Built:** -

### D9. "Leave it out" unticks the account, and "Left out" is worked out from ticks and rulings

- **Why:** J4. An unticked account isn't counted (`app/models/zakah/net_wealth.rb:95-99`), so leaving one out is unticking it. "Left out: X" lists the unticked accounts whose ruling is "review", or whose kind needs a gold weight. No column.
- **Rejected:** a stored "left out" flag: a second way to say the account isn't counted.
- **Cost:** an account the user unticked for another reason, with such a ruling, is shown as left out too. The statement is still true.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** counting such an account by the user's own answer is built (Extras).
- **Built:** -

### D10. A phone reaches the page from the top of the account drawer

- **Why:** J5. Below `lg` nothing links to the page (Assumptions). The drawer is in the layout, which already mentions zakah (`app/views/layouts/application.html.erb:18`, `:37-50`), so this is one more line in a listed seam: the number `project.md` D3's test holds for that file goes up. The owner may move it after trying Sure on a phone.
- **Rejected:** the Preferences link only: user menu, Settings, Preferences, then the link.
- **Rejected:** a seventh bottom-bar entry: the bar already has six (Assumptions), and it is Sure's.
- **Cost:** the drawer, which lists accounts, gets one entry that isn't one.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** the owner has tried it on a phone.
- **Built:** -

### D11. Turning zakah on shows a link to the page, with no redirect

- **Why:** J1 says the preference card links to the page once the toggle is on. The toggle's save is Sure's controller (`app/controllers/settings/preferences_controller.rb:39`), and a link changes only zakah's partial.
- **Rejected:** redirecting to the page after the toggle (Codex's design): a change to Sure's controller flow, and a user turning several preferences on is taken away from the page.
- **Cost:** one more click.
- **Confirmed by:** set in the criteria pass.
- **Revisit when:** the owner tries it and wants the redirect.
- **Built:** -

## Contracts

Journey's shapes for `project.md`'s contracts: the names other code calls and the words the user reads. Bodies, helper names and private methods are the builder's. There is no mockup: the card keeps today's `DS::Card`, pill, headline and lines (`app/views/zakah/_summary.html.erb`), so no new shape is drawn. Strings are English only, as all of zakah's are (`config/locales/views/zakah/`).

### The year's row

One migration, `ActiveRecord::Migration[8.1]`, after `20261205160000_create_zakah_years.rb`.

| Column | Type | |
|---|---|---|
| `start_on` | date, null | Null only for rows saved before this round |
| `outcome` | string, not null | Check constraint: `due`, `nothing_due` or `unknown` |
| `paid_on` | date, null | Replaces `paid_at`, which is removed |
| `record` | jsonb, not null, default `{}` | |

Two more check constraints: `due_amount` is present exactly when `outcome` is `due`, and `paid_on` is set only when `outcome` is `due`. The unique index on `user_id, anniversary_on` stays (`db/schema.rb:3209`).

**Existing rows.** A row with an amount becomes `due`, one without becomes `unknown`: today only due and incomplete years are saved (`app/models/zakah/report.rb:94`). Each `paid_at` becomes a date in the family's `resolved_time_zone` (`app/models/family.rb:855`), converted in Ruby because the zone names are Rails's. `start_on` stays null and `record` empty. A paid row always has an amount (`app/models/zakah_year.rb:31`), so every row passes the constraints. Rolling back sets `paid_at` to the start of `paid_on` in that zone.

**`ZakahYear`.**

- `enum :outcome, { due:, nothing_due:, unknown: }, prefix: true, validate: true`. The prefix keeps `outcome_due?` apart from `due`, which still returns the amount as `Money` or nil.
- `paid?` reads `paid_on`. `status` returns `:paid`, `:due`, `:nothing_due` or `:unknown`, for the history's pill.
- `mark_paid(on:)` returns false unless the outcome is `due` and the date isn't after today in the family's zone. `undo_payment` clears `paid_on`. These two are the only writes outside the recorder.
- `record!` goes: the recorder writes rows.

**The record,** as stored. Amounts are decimal strings in the row's `currency`; kinds and treatments are keys, so they translate when shown. Readers treat a missing key, or `{}`, as "no record".

```json
{
  "rules": { "madhab": "hanafi", "name": null, "worn_jewelry": "counted", "debt_method": "full", "hawl_break": "at_ends", "rate": "0.025" },
  "nisab": { "threshold": "5950.00", "metal": "silver", "gold_per_gram": "85.10", "silver_per_gram": "1.05" },
  "figures": { "zakatable_total": "12000.00", "debt_deducted": "500.00", "surplus_used": "0.00", "net": "11500.00" },
  "accounts": [ { "name": "Checking", "accountable_type": "Depository", "asset_kind": null, "treatment": "full_balance", "value": "8000.00" } ],
  "left_out": [ "Gold coins" ],
  "never_asked": [],
  "days": { "total": 354, "unchecked": 0 }
}
```

`name` is the user's own rules' name when `madhab` is `custom`. `never_asked` is filled only by Mark paid, which doesn't wait for answers (D5).

### `Zakah::Report`

- `new(user, today: Date.current, import_prices: false)`. `roll_over:`, `MAX_ROLL_OVERS`, `LastYear` and `last_year` go. It writes no zakah table.
- `state`: one of `:year_due`, `:setup`, `:reset`, `:start_found`, `:incomplete`, `:below_nisab`, `:hawl_running`, in D1's order.
- `years`: newest first, each a `Zakah::Report::Year` with `anniversary_on`, `start_on`, `outcome`, `due`, `paid_on`, `record`, `provisional?` and `headline?`. A provisional year has no row and no record.
- `headline_year`: the year the card leads with in `:year_due`, else nil. A year is in its headline time while `created_at` is less than 28 days ago, or while it is provisional.
- `days_left`: `anniversary_on - today` in `:hawl_running`, else nil.
- `amount_to_nisab`: the nisab minus the net, as `Money`, in `:below_nisab`, else nil.
- `amount_so_far`: the running cycle's net times the rate, while it is at or above nisab; nil otherwise.
- `blocker`: in `:incomplete`, the first `Zakah::Gap` that blocks the result; nil otherwise.
- `madhab_name`, `counted_accounts_count`, `never_asked_accounts` (visible accounts the user can open with no `zakah_account_settings` row, as listed by `app/controllers/zakah/accounts_controller.rb:32`), and `left_out_accounts` (D9).
- `needs_recording?`: true when a visit could change what the recorder finds, and only then:
  - the oldest completed year has no row, no account is in `never_asked_accounts`, and no price import for that year is pending or waiting to retry (`Zakah::PriceHistory::Status#retry_at` in the future); or
  - an unpaid row is `unknown`, and the newest `updated_at` among the user's `zakah_settings` and `zakah_account_settings` rows is later than that row's `updated_at`.

  A visit doesn't queue the recorder on a timer. Saving the accounts form changes the first condition, and an answer saved in any zakah form changes the second. A fix made in Sure (an account's type, balance history or currency) is picked up by Recalculate, which the year's line offers.
- `hawl`, `breakdown`, `net`, `nisab`, `comparison`, `result`, `prices`, `hawl_history`, `calendar`, `rules` and `setting` stay, describing the running cycle.

### `Zakah::YearRecorder`

The only code that creates a row or changes anything in it but `paid_on`. Every entry point takes the lock on the user's `zakah_settings` row (created first if missing, as `zakah_setting!` does, `app/controllers/concerns/zakah_feature_guardable.rb:33`) and works in the family's time zone.

| Entry point | Called by | Answers |
|---|---|---|
| Record what is pending | the job | the years recorded, and why it stopped, if it did |
| Record one year for payment | Mark paid | the row, or why it can't be recorded. Doesn't wait for answers (D5), or for prices once an import has run |
| Preview a recalculation, or a corrected start | Recalculate, the start-date form | one change per affected year (its anniversary, before and after: outcome, amount and start, or removed), and a digest of them |
| Apply that change, with the digest | the same | saved in one transaction, or a new preview if the digest differs |
| Start a new hawl | the start-date form | the years under the old start recorded, then the new start saved; or why not |
| Already paid | the start-date form | the start set to the date's latest anniversary on or before today; no row written |

Why it stops or refuses, one symbol each: `:prices_importing` (with `retry_at` from `Zakah::PriceHistory::Status`), `:never_asked` (with the accounts), `:unknown` (the year it stopped at), `:start_before_recorded` (with the latest recorded anniversary), `:paid_year_in_the_way` (with that year).

`Zakah::PriceHistory` gains a way to import a given date range if missing, returning the `Status` it returns today (`app/models/zakah/price_history.rb:11-15`).

### `Zakah::RecordYearsJob`

`perform(user)`, on `:low_priority` as `Zakah::PriceHistoryImportJob` is. When the recorder re-checks an `unknown` row and it stays unknown, it touches the row's `updated_at`, so the same answers never queue it twice. `ZakahController#show` queues it when `needs_recording?`, at most once per user at a time: it claims a cache key with `unless_exist`, as the price import does (`app/models/zakah/price_history.rb:109`), and the job deletes the key when it ends. The key expires after 15 minutes if the job dies.

### Routes

All under `resource :zakah` (`config/routes.rb:510`). Years are named by their anniversary: `resources :years, only: [], param: :anniversary_on`, with an ISO date (`2026-03-14`). A date that isn't one of the report's completed years answers 404.

| Route | Action | Params |
|---|---|---|
| `GET /zakah` | `zakah#show` | queues the job |
| `GET /zakah/years/:anniversary_on/payment/new` | `zakah/payments#new` | the Mark paid dialog, in the modal frame |
| `POST /zakah/years/:anniversary_on/payment` | `zakah/payments#create` | `paid_on`, and `expected_due`, the amount the dialog showed |
| `DELETE /zakah/years/:anniversary_on/payment` | `zakah/payments#destroy` | |
| `GET /zakah/years/:anniversary_on/recalculation/new` | `zakah/recalculations#new` | the preview, in the modal frame |
| `POST /zakah/years/:anniversary_on/recalculation` | `zakah/recalculations#create` | `preview_digest` |
| `GET`, `PATCH /zakah/hawl` | `zakah/hawl#edit`, `#update` | `zakah_setting[hawl_start_on]`, `meaning` (`already_paid`, `correct` or `new_hawl`), and `preview_digest` when confirming a correction |
| `GET`, `PATCH /zakah/madhab` | `zakah/madhabs#edit`, `#update` | the dialog of D8: `zakah_setting[custom_madhab_name]` and `zakah_setting[custom_rules]`, as `custom_madhab` takes them today |

`/zakah/custom_madhab` and `Zakah::CustomMadhabsController` become the row above; today's update-only `PATCH /zakah/madhab` goes (D8). Recalculate on a year that isn't offered it (paid, or a paid year after it) answers 404. "Leave it out" submits the accounts form for that one account, which the form already accepts (`app/controllers/concerns/zakah_account_form.rb:5-9`).

**Already-open pages.** A page loaded before the deploy posts a payment to a row id, which isn't a date, and gets 404. Accepted: the reload shows the new buttons.

### The assistant's tool

`get_zakah` reads the report alone. Its output, compared with today's (`app/models/assistant/function/get_zakah.rb:29-48`):

- **New:** `state`; `days_left`; `amount_to_nisab`; `amount_so_far`; `due_year` (`anniversary_on`, `due`) in `year_due`; `counted_accounts`; `never_asked` and `left_out` (account names); `years`, newest first, up to `LIST_LIMIT`, each `anniversary_on`, `outcome`, `due`, `paid_on` and `provisional`, with `more_years`.
- **Gone:** `status` (`state` replaces it), `due` (`amount_so_far` and `due_year` replace it), `net_minus_nisab` (`amount_to_nisab`), and the unticked accounts added to `accounts` (`:74-78`).
- **The rest stays:** `valued_on`, `currency`, `madhab`, `hawl`, the net, debt and nisab figures, `accounts` (the counted lines), `gaps`, `sources`.

Its description gains two sentences: "`days_left`, `amount_to_nisab` and `amount_so_far` are worked out already: quote them. An account in none of `accounts`, `never_asked` or `left_out` was left unticked by the user." Old chats keep the old shape in their stored results, which nothing reads again.

### The card's words

Keys go under `zakah.summary` in `config/locales/views/zakah/en.yml` unless said otherwise. `%{madhab}` is `madhab_name`; dates are `zakah_date`'s, Gregorian with Hijri (`app/helpers/zakah_helper.rb`).

| State | Pill | Headline | Under it | Action |
|---|---|---|---|---|
| `setup` | Getting started | Three steps to your first estimate | 1. Your numbers follow %{madhab}. Change it if you follow another madhab. 2. Choose the accounts that hold your wealth. 3. Confirm the day your wealth first reached nisab. | Choose accounts |
| `below_nisab` | Below nisab | %{amount} below nisab | Your hawl starts the day your net zakatable wealth reaches %{nisab}. | |
| `start_found` | Nisab reached | You reached nisab on %{date} | With this start date, your hawl anniversary is %{anniversary}. | Confirm this date; Use another date |
| `hawl_running` | Hawl running | %{count} days left (one: 1 day left) | Your hawl ends on %{date}. So far: %{amount}, an estimate until that day. | |
| `year_due` | Zakah due | %{amount} | Due since %{date}. %{rate} of the net zakatable wealth held that day. | Mark as paid |
| `reset` | Hawl reset | Your hawl started again | On %{date} your net zakatable wealth fell to %{net}, below the nisab of %{nisab}, so the year that began on %{start} no longer counts. Then either: It reached nisab again on %{found}. Or: A new hawl starts when your wealth reaches nisab again. | Confirm this date, when a start was found |
| `incomplete` | Estimate incomplete | The blocker's message (`zakah_gap_message`) | %{count} more to review (only when there are more) | The blocker's way out |

In every state but `setup`, these lines follow, each only when it has something to say:

- Your numbers follow %{madhab}. **Change**
- Counting %{count} accounts (one: Counting 1 account)
- New since you chose your accounts: %{names}. They aren't counted until you choose. **Review accounts**
- Left out: %{names}
- For each unpaid year past its headline time: %{amount} due since %{date}. **Mark as paid**

**A reset with accounts never asked about** puts this before the reset's text, and offers Confirm only once they are answered: "%{names} were added since you chose your accounts. If money moved into one of them, the drop may not be real. Choose for them first." with **Review accounts**.

**The blocker's way out.** "needs review" and "needs a gold weight" get **Leave it out** (D9), which replaces their "View account". Every other reason keeps today's action (`zakah_gap_action`, `app/helpers/zakah_helper.rb:59-66`). Their messages stop saying the estimate "stays incomplete while this account is ticked", since the button now says what to do (`config/locales/views/zakah/en.yml:92-93`): "%{account} has no settled ruling in this madhab yet." and "%{account} is valued by its pure gold weight, which you can't enter yet.

**The ask button** asks by state, under `zakah.ask`:

| State | Question |
|---|---|
| `setup` | How do I set up my zakah? |
| `below_nisab` | How is my nisab calculated, and how close am I to reaching it? (today's `nisab`) |
| `start_found` | What does reaching nisab on this date mean for my zakah? |
| `hawl_running` | What happens when my hawl ends? |
| `year_due` | How was my zakah for this year worked out? |
| `reset` | Why did my hawl start again? |
| `incomplete` | today's `gap`: "%{message} How does this affect my zakah estimate, and what can I do about it?" |

### Paying and correcting

| Where | Words |
|---|---|
| Mark paid dialog | Title: Mark %{date} as paid. Body: %{amount} for the zakah year that ended on %{date}. Field: Date paid (today by default). Button: Mark as paid |
| Its errors | The date paid can't be after today. / This year's amount is now %{amount}. Check it, then mark it as paid. / This year can't be worked out yet, so it can't be marked as paid. %{reason} |
| Undo's confirm | Title: Undo this payment? Body: The year due %{date} will show as unpaid again. Button: Undo payment |
| Recalculate | Button: Recalculate. Preview title: Recalculate with your answers today. A year: %{date}: %{before} → %{after}. A removed year: %{date}: removed, because the hawl broke on %{on}, or: removed, because nothing was due on %{prior}. Nothing changes: Nothing changes. Button: Save these results |
| Preview out of date | Something changed since you opened this. Check the new results. |
| History statuses (`zakah.history.status`) | Due; Paid on %{date}; Nothing due; Not worked out yet. A provisional year adds: Not recorded yet |
| An unknown year that Recalculate is offered on | %{reason} Fixed this in Sure? **Recalculate** |
| History record | What counted (a disclosure with the record). No record: No record of what counted for this year. Unchecked days: %{count} of %{total} days couldn't be checked. |

### The start-date form

Under `zakah.hawl.edit` (`config/locales/views/zakah/hawl/en.yml`):

| Where | Words |
|---|---|
| Field | Start of your current zakah year |
| Description | The day your current hawl began. Zakah is due one Hijri year later. |
| The question | This date means a zakah year has already ended. Which is it? |
| I already paid those years | Your zakah year starts on %{date}, its latest anniversary. Nothing earlier is recorded. |
| Correct my original date | See which years change before anything is saved. |
| Start a new hawl | Your recorded years stay as they are. |
| Refused: before a recorded year | Choose a date after %{date}, your latest recorded anniversary, or choose "Correct my original date". |
| Refused: a paid year in the way | The year due %{date} is marked as paid. Undo that payment before you correct the date. |
| Waiting for prices | Prices for these years are still coming in. Try again after %{time}. Your date hasn't changed. |
| Waiting for answers | Choose for these accounts first: %{names}. Your date hasn't changed. **Review accounts** |

### Elsewhere

- **The hawl rule's text** replaces `zakah.hawl.explanation` with one per break rule: `any_day`: "Hawl: one full Hijri year in which your wealth never falls below the nisab." `at_ends`: "Hawl: one full Hijri year. Your wealth must reach the nisab when it starts and when it ends; a dip in between doesn't break it, losing all of it does." (`config/locales/views/zakah/en.yml`, `rule_notes.hawl_break.at_ends`, already says the second.)
- **The madhab dialog** keeps "Choose my madhab" as its link. Its presets are the four names in `zakah.madhabs.names`; its save button and notices stay.
- **Preferences,** once the toggle is on: a link, "Open the Zakah page", to `zakah_path`, under `zakah.preference`.
- **The phone drawer:** the entry is `zakah_nav_item`'s, with its label and gate (`app/helpers/application_helper.rb:193`).

## Failure modes and invariants

`project.md`'s invariants and failure modes hold as written there. This section adds Journey's, and settles the row `project.md` left to Journey: a change of the hawl start. Three points settle what the sections above leave open: missing prices, the job's re-check of an `unknown` row, and how long the job holds the lock. The owner agreed all three on 2026-12-13.

What always holds:

- Only `Zakah::YearRecorder` creates a year's row, changes its outcome, amount, start or record, or removes it. `paid_on` changes only by Mark paid and Undo.
- A row is removed only when the user confirms a preview that showed it removed: Recalculate, or "Correct my original date". The job never removes one.
- A paid year changes only by Undo, which clears `paid_on` and keeps the rest (`project.md`). Recalculate and a corrected start refuse while a paid year is in their way.
- Every write the recorder makes holds the lock on the user's `zakah_settings` row. A change to several rows (Recalculate, "Correct my original date", "Start a new hawl") is one transaction: all of it is saved, or none.
- The page and the assistant's tool never take the lock and never wait for it. A read during recording sees a year as provisional or as recorded, never half-written.
- The recorder never records past a year with no row, or past one whose outcome is `unknown`. Rows saved before this round can already sit past one (below).
- A preview is applied only if a fresh one, worked out under the lock, has the same digest.
- Mark paid marks the amount the dialog showed, or nothing.

| Situation | Behaviour |
|---|---|
| The page is opened again while the job is queued or running | Not queued again: the job's cache key is held until it ends, and expires after 15 minutes if it dies (Contracts). |
| How often the job runs | One per user at a time, and only when `needs_recording?` is true; never on a timer. For each completed year it runs at most twice while prices come in normally: once to ask for the import, once to record. While a row stays `unknown`, once more per change to the zakah answers. While prices stay missing after an import, at most once per 6 hours of visits (next row). |
| A year's import has run and some days still have no price | The job doesn't record the year. `needs_recording?` treats the wait before the next import (`RETRY_AFTER`, 6 hours, `app/models/zakah/price_history.rb:7`, `:37-38`) as pending, so a visit queues the job again only after it. The user's own requests (Mark paid, Recalculate, the start-date form) record anyway, counting those days as unchecked, as days with no balance history already are (D4). While an import is running, all of them wait. Without this, a year whose prices the provider can't give is never recorded and can never be paid, and the job is queued on every visit. |
| An `unknown` row saved before this round, with a paid year after it | The old rollover saved incomplete years and walked on from them (`app/models/zakah/report.rb:21-25`, `:94`), so a paid year can follow one. Recalculate isn't offered on it, because a paid year follows, so only a change to the zakah answers re-checks it (`needs_recording?`'s second condition). Accepted. |
| The job re-checks an `unknown` row | It changes the row only when the walk now gives an outcome it may set: `due` with its amount, or `nothing_due` when no row follows. A broken hawl, or `nothing_due` with a row after it, leaves the row `unknown` and touches its `updated_at`. Where Recalculate is offered, its preview shows the break and what it removes. |
| A request needs the lock while the job holds it | It waits. The job takes the lock one year at a time, so a request waits for one year's walk at most. |
| Mark paid on a year the job is recording | The request waits for the lock, then finds the row. If the amount is the one the dialog showed, the year is marked paid. If not, the dialog shows again with the new amount and nothing is marked. |
| Mark paid sent twice (a double click, two tabs) | The second finds the year paid and changes nothing; the first date stays. To change the date, the user undoes the payment and marks it again. |
| Mark paid with a date after today in the family's time zone | Refused: "The date paid can't be after today." |
| Mark paid with a date before the anniversary | Taken. Accepted: `paid_on` has no earliest date (Contracts), and paying in advance is an Extras feature, not a check here. |
| Mark paid on a year that can't be paid | An anniversary that isn't a completed year: 404. An `unknown` year: "This year can't be worked out yet, so it can't be marked as paid." with the reason. Undo on an unpaid year changes nothing. |
| Two tabs confirm the same Recalculate or corrected start | The second's digest no longer matches, so it shows the new preview ("Something changed since you opened this"), usually "Nothing changes". |
| A later year is marked paid between a Recalculate preview and its confirm | Recalculate is no longer offered, so the confirm answers 404 (Contracts). Accepted: it takes two tabs racing. |
| The background worker isn't running | `project.md`'s row holds. A provisional year is always inside its headline time (D2), so it leads the card until the user pays it or starts a new hawl. |
| The start-date form can't settle a year it needs | Nothing is saved. The form says why: when to retry for prices, or which accounts to choose for (Contracts). |
| The user changes the hawl start (`project.md`'s open row) | Settled by D7. Nothing at or before the latest recorded anniversary changes unless the user confirms "Correct my original date", and a paid year in the way refuses it. |
| Zakah is turned off while the job is queued | The job records anyway. A year is valued as of its anniversary whenever the job runs, and turning zakah off keeps the user's rows. |
| The user is deleted while the job is queued | The job is discarded (`app/jobs/application_job.rb:17`); the rows went with the user (`app/models/user.rb:46`). |
| The family's primary currency changes after a year is recorded | The row keeps its amount and currency. The running cycle and later years use the new one, and so does a provisional year until it is recorded. |
| A row saved before this round | It keeps its amount and paid mark. `start_on` is null and the record empty, so the page says "No record of what counted". Recalculate, on an unpaid one, writes its start and record. A paid one never gains a record. |
| The migration is rolled back | `paid_at` is rebuilt from `paid_on`; `start_on`, `outcome` and every record are dropped. Accepted: rolling back gives up this round's records. |

## Assumptions

Checked on 2026-12-12, before the design, on the code at `c62d1dd3f`. The reproductions are one throwaway test file, run in the dev container: 6 runs, 20 assertions, no failures. The phone check is a throwaway system test in headless Chrome at 390 x 844. Both files, their output and the screenshots are kept outside the repo, in the owner's `journey-design/` folder.

- **Money moved into an account the user was never asked about resets the hawl.** Checking holds 10,000 from a confirmed start, and on one day 9,800 moves to a new, unticked account. The report says the hawl reset that day, net 200 against a nisab of 595, and the status is below nisab. With the new account ticked, the same data gives no reset and a running hawl on 10,000.
- **A truthful old start date saves a year for each anniversary, and the older ones can't be paid.** A start four years back, on an account whose history in Sure starts 90 days ago: one read with `roll_over` saved four years. The three older ones have no amount and `mark_paid` returns false.
- **A year can be recorded as due though most of its days couldn't be valued.** The fourth year of that case was recorded as due, 250, with a history that covers its last 31 days only. A day that can't be valued never breaks the hawl (`app/models/zakah/hawl.rb:123-127`).
- **A drop below nisab in a year older than the price window isn't seen.** This is the audit's finding, and the one `project.md` asks about recording several past years in one run. A confirmed start two and a half years back, with a month at 100 inside the first year. With gold and silver prices stored as the page's import asks for them, the last year and the old anniversary only (`app/models/zakah/price_history.rb:50-63`), both completed years were recorded as due and no reset was reported. With a price stored for every day, the same data gives a reset on the day of the drop and no recorded year.
- **A start date before the latest saved year is saved and ignored.** The form's save returned true and stored the date, and the walk still started at the saved year's anniversary.
- **A recorded year can be worked out again while its row exists,** two years back too: `Zakah::Hawl.new(user, saved_before:)` gave the older of two saved years its own start, its anniversary and the amount in its row (`app/models/zakah/hawl.rb:43-48`). Open question 1 leaned on this.
- **At 390 px the page doesn't scroll sideways, and the summary card fits.** In three states (first visit, hawl running, a year due) the card is 351 px wide and nothing in it passes its edge. While the hawl runs, the headline date wraps to two lines.
- **The accounts form doesn't fit at 390 px.** Its assets table is 383 px wide in a 335 px box, so 48 px of the Kind column sit behind a sideways scroll, and Save is below the first screen. The start-date dialog fits.
- **No visible link leads to the page at 390 px.** The page has one link to `/zakah`, in the desktop sidebar, which is hidden below `lg`. The bottom bar has six entries (Home, Transactions, Bills, Reports, Plan, Assistant), the drawer lists accounts only, and the user menu has Settings, Changelog, Contact and Log out.
- [ACK] A real phone. Headless Chrome has no touch and draws a 15 px scrollbar, so a phone has slightly more room than measured, and the measurement is the worst case. Risk accepted by the owner on 2026-12-13. Checked by a system test at 390 x 844 in the criteria of the batch that builds the card: the card doesn't scroll sideways, and the drawer entry shows. The owner also tries the built card on a phone before that batch is merged.
- Not measured: the audit's finding that the walk runs twice per load from the second year on (`app/models/zakah/report.rb:50-54`, `:72-87`). `project.md` D4 and D6 remove the second walk: a recorded year is read from its row.

The design's own, checked on 2026-12-13 on the code at `fac145a65`, the same app code. The browser check is a throwaway system test in headless Chrome, and the timing a throwaway script on the dev database; both, and their output, are in the owner's `journey-design/assumptions/`.

- **Hovering the Zakah link prefetches the page, and the click reuses it** (D2, and the audit's F6). At desktop width, a hover sent one `GET /zakah` with `X-Sec-Purpose: prefetch`, and the click after it sent nothing. Turbo here is turbo-rails 2.0.16 (`Gemfile.lock:874`). Its build listens for `mouseenter` only, so a tap on a phone sends an ordinary GET, which queues the job just the same.
- **The job's claim holds once per user across processes.** Production caches in Redis (`config/environments/production.rb:73`), and Rails writes `unless_exist` as Redis `SET NX` (activesupport 8.1.4.1, `redis_cache_store.rb:389-390`). Tests use `:null_store` (`config/environments/test.rb:32`), where every write succeeds, so a test of the claim swaps in a `MemoryStore`, as `test/jobs/zakah/price_history_import_job_test.rb:10-11` does.
- **A request waits for the lock and doesn't fail.** `config/database.yml` sets no lock or statement timeout; only `Transfer` and `Rule::SafeRegex` set one, inside their own transactions (`app/models/transfer.rb:203`, `app/models/rule/safe_regex.rb:63`). Postgres's `lock_timeout` is 0 by default, which means no limit ([PostgreSQL, client connection defaults](https://www.postgresql.org/docs/current/runtime-config-client.html)).
- **One year's walk takes about a second.** For a dev user with 32 accounts, a walk took 1.4 s cold and 0.3 s warm, about 33 queries each; a walk from a saved year's start (`saved_before:`) took 0.6 s. So a request waits about a second behind the job, and a run that walks a few years ends well inside the 15 minutes its key lasts.
- **`:low_priority` is a queue the worker reads** (`config/sidekiq.yml`), with the lowest weight, behind syncs.
- **The contracts' Rails features exist.** Rails is 8.1.4.1 (`Gemfile.lock:631`). `enum` takes `prefix:` and `validate: true`; with `validate:`, an unknown value makes the record invalid instead of raising ([Rails 8.1, `ActiveRecord::Enum`](https://api.rubyonrails.org/v8.1.3/classes/ActiveRecord/Enum.html)).
- **An older year's prices use the same call as today's recent year:** a start and an end date a year apart (`app/models/zakah/price_history.rb:55-60`). Of the providers Sure offers for rates (`app/models/provider/registry.rb:243-244`), only Twelve Data has gold and silver: a live call to Yahoo Finance for XAU/USD and XAG/USD answered "No chart data found" for 2024 and for 2019, and Frankfurter has none. Twelve Data's docs give the maximum of 5000 days when dates are set ([`time_series/cross`](https://twelvedata.com/docs/llms/market-data/time-series-cross.md)); its `/time_series` page names only the default of 30, and Sure sends no `outputsize` (`app/models/provider/twelve_data.rb:93-97`).
- **Twelve Data returns every trading day of gold for a full year, older years included,** with the call Sure sends. Live, on 2026-12-13: XAU/USD gave 277 days for the last year, 257 for December 2024 to November 2025 and 260 for 2021, with no gap over 4 days, all from `/time_series` with no `outputsize` (`app/models/provider/twelve_data.rb:89-104`). The `/time_series` page's default of 30 doesn't apply when dates are set.
- **Silver needs a paid Twelve Data plan.** On the free plan XAG/USD answers 404, "This symbol is available starting with the Grow or Venture plan". Sure then tries `/time_series/cross`, which costs 5 more credits and fails with "base parameter is missing or invalid", and that error replaces the plan message (`app/models/provider/twelve_data.rb:100-124`). Every madhab's nisab compares both metals (`basis: :lower`, `app/models/zakah/madhabs/base.rb:13`), and a missing price leaves the nisab with a gap (`app/models/zakah/nisab.rb:49-67`). So on a free key no estimate completes, today as well as for Journey's older years.
- [ACK] That a Grow or Venture plan returns a full year of silver, older years included. Not checked: it needs the paid plan. Risk accepted by the owner on 2026-12-13, and the docs say a plan with silver is needed (PR #34). Checked by the recorder's test in the criteria: a year whose import leaves days with no price is not recorded by the job, and Mark paid records it with those days counted as unchecked.

## Open questions

None. The six that step 1 left are answered in Decisions: correcting a recorded year (D6), how long a due year leads (D2), waiting for accounts never asked about (D5), how a phone reaches the page (D10), what the row holds (D3), and days that couldn't be valued (D4).

## Batches

Four batches, one PR each.

**Sequence:** Batches 2 and 3 wait for Batch 1: the card's states read the recorded years, and Recalculate is part of the recorder. Once Batch 1 is merged they can run in parallel; they share the two zakah locale files and `config/routes.rb`, so the second to merge rebases. Batch 4 waits for none and can run alongside any of them. `project.md` D3's test pins how many lines of each listed file mention zakah, and Batches 1 and 2 change some of those numbers (`db/schema.rb` gains the three `chk_zakah_years_*` constraints, the layout gains the drawer entry), so whichever of them merges after Batch 4 updates its number.

**Every sub-issue's Check** runs in the dev container from the sub-issue's worktree (`AGENTS.md`): `bin/rails test` on the files it names, with `PARALLEL_WORKERS=4`; `bin/rubocop` on its Ruby files; `bundle exec erb_lint` on its ERB files.

### Batch 1: A completed year is recorded once, with what counted, and paid on a date

- **Status:** Split
- **Parent issue:** -
- **Planned at:** `c62d1dd3f` (`main`; the spec branch changes no app code)
- **Order:** 1.1 and 1.2 in parallel. Then 1.3, which needs only 1.1. Then 1.4, 1.5 and 1.6, in turn.

Once merged, opening the page writes nothing. A completed year is recorded by a job the page queues, in one place, with its outcome and what counted. The history list shows each year's status, its record and its unchecked days, and a year not recorded yet. Mark paid asks for the date paid, and Undo asks first.

It builds J2 except the tool and the ask button, J3 except correcting a recorded year, D3, D4 and D5, the queueing half of D2, `project.md` D6 except Recalculate and the start-date form, and the "never writes" half of `project.md` D4.

Until Batch 2 is merged, the card shows the running cycle only: a due year is in the history list with its pay button, no longer on the card, because `last_year` goes with the rollover.

#### Criteria

Written in the criteria pass.

#### 1.1 The year's new columns, and the page stops writing (-)

- **Needs:** none
- **Reserves:** migration `20261213100000`, after `20261205160000`, and schema version `2026_12_13_100000`; ADR-0008.
- **Read first:**
  - `db/migrate/20261205140000_make_maliki_the_default_madhab.rb` and `test/migrations/make_maliki_the_default_madhab_migration_test.rb`: a zakah data migration and its test.
  - `db/migrate/20261204120000_create_zakah_settings.rb:23-32`: how zakah's check constraints are written.
  - `Family#resolved_time_zone` (`app/models/family.rb:855`).
- **Don't:**
  - Convert `paid_at` in SQL: the zone names are Rails's (Contracts, existing rows).
  - Keep `ZakahYear.record!` or the rollover for the sub-issues that follow. Nothing writes a year between this one and 1.5, which is fine inside the batch.
  - Redraw the card: it loses the `last_year` summary and shows the running cycle. Batch 2 redraws it.
- **Files:**
  - `db/migrate/20261213100000_add_record_to_zakah_years.rb` (create): the four columns, the three check constraints, the existing rows and the rollback, as Contracts say.
  - `db/schema.rb` (change): written by running the migration (`bin/rails db:migrate`), on the dev and test databases (the hackathon folder's `AGENTS.md`).
  - `test/migrations/add_record_to_zakah_years_migration_test.rb` (create)
  - `app/models/zakah_year.rb` (change): the enum, `paid?`, `status`, `mark_paid(on:)` and `undo_payment`; `record!` goes.
  - `test/models/zakah_year_test.rb` (create)
  - `app/models/zakah/report.rb` (change): `roll_over:`, `MAX_ROLL_OVERS`, `LastYear`, `last_year`, `value_last_year` and `save_completed_year` go.
  - `app/controllers/zakah_controller.rb` (change): no `roll_over:`.
  - `app/controllers/zakah/payments_controller.rb` (change): `mark_paid(on:)` with today in the family's zone, until 1.6 adds the dialog.
  - `app/views/zakah/show.html.erb`, `app/views/zakah/_summary.html.erb` (change): the `last_year` summary and the `year:` local go.
  - `app/views/zakah/_history.html.erb`, `config/locales/views/zakah/en.yml` (change): the pills of the four statuses (Contracts, history statuses).
  - Tests that relied on the rollover, rewritten with rows created directly: `test/models/zakah/report_test.rb` (`:27`, `:52`, `:73`), `test/controllers/zakah/payments_controller_test.rb` (`:16`), `test/controllers/zakah_controller_test.rb` (`:584`) and `test/views/zakah/summary_test.rb` (`:30`).
  - `test/controllers/zakah_controller_test.rb`, `test/models/assistant/function/get_zakah_test.rb` (change): opening the page and calling the tool write no zakah row.
  - `docs/adr-zakah/ADR-0008-*.md`, `docs/design-zakah/completed-years.md` (create)
- **Criteria:** set in the criteria pass.
- **Decisions built:** D3; `project.md` D4, the half that says the report never writes (Batch 2 moves the last readers onto it).
- **Records:** ADR-0008 for D3. Creates `docs/design-zakah/completed-years.md`: the row and the record's shape.
- **Check:** the tests named above.

#### 1.2 Prices for a whole past year (-)

- **Needs:** none
- **Reserves:** none
- **Read first:** `Zakah::PriceHistory` (`app/models/zakah/price_history.rb`): `#import_if_missing` (`:31-39`), `#windows` (`:73-79`) and `#enqueue` (`:104-132`), the claims and the `Status` to reuse; `test/models/zakah/price_history_test.rb` for its cache setup.
- **Don't:** change what a page load imports today, the last 365 days and two dates of an older year (`:50-63`). The recorder asks for a past year; the page doesn't (D4).
- **Files:**
  - `app/models/zakah/price_history.rb` (change): import a given date range if missing, every day of gold, silver and the rates the user's accounts need, returning `Status` (Contracts, `Zakah::YearRecorder`); and read that range's `Status` without queueing, for `needs_recording?` (1.5).
  - `test/models/zakah/price_history_test.rb` (change)
- **Criteria:** set in the criteria pass.
- **Decisions built:** D4, the import.
- **Records:** none. 1.4 writes D4's ADR and documents the import.
- **Check:** `test/models/zakah/price_history_test.rb`, `test/jobs/zakah/price_history_import_job_test.rb`.

#### 1.3 The walk after a year with nothing due (-)

- **Needs:** 1.1 (`outcome`)
- **Reserves:** none
- **Read first:** `Zakah::Hawl` (`app/models/zakah/hawl.rb`): `#saved_start_on` (`:54-58`), `#last_year_on` (`:94-100`) and `#discover_start` (`:134-156`); the Hanafi case at `test/models/zakah/hawl_test.rb:266-278`; `test/support/zakah_walk_test_helper.rb`.
- **Don't:** write `zakah_settings` to unconfirm the start. The walk works it out from the row, so removing the row (Batch 3) needs no second change.
- **Files:**
  - `app/models/zakah/hawl.rb` (change): a `nothing_due` row doesn't start the next year. While the latest one is on or after the confirmed start, the walk has no confirmed start, and the finder looks only at days after that anniversary (`project.md` D6, a year that completes with nothing due).
  - `test/models/zakah/hawl_test.rb` (change)
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** set in the criteria pass.
- **Decisions built:** `project.md` D6, a year with nothing due.
- **Records:** the design doc.
- **Check:** `test/models/zakah/hawl_test.rb`, `test/models/zakah/report_test.rb`.

#### 1.4 The year recorder (-)

- **Needs:** 1.2, 1.3
- **Reserves:** ADR-0009, ADR-0010, ADR-0011.
- **Read first:**
  - `Zakah::Report#evaluate` (`app/models/zakah/report.rb:57-70`): one walk and the figures a record copies.
  - `Zakah::Hawl.new(user, saved_before:)` (`app/models/zakah/hawl.rb:43-48`).
  - `zakah_setting!` (`app/controllers/concerns/zakah_feature_guardable.rb:33`): the setting is created before it is locked.
  - The tool's zone (`app/models/assistant/function/get_zakah.rb:28`).
- **Don't:**
  - Hold the lock across more than one year (Failure modes).
  - Record past an `unknown` year, or remove a row: the job's path never removes one (Failure modes).
- **Files:**
  - `app/models/zakah/year_recorder.rb` (create): "Record what is pending" (Contracts). The lock and the family's zone; the waits for prices, and the 6-hour rule after an import has run; the wait for answers; the walk; the row with its outcome, start, record and unchecked days; the re-check of an unpaid `unknown` row; and the stop reasons `:prices_importing`, `:never_asked` and `:unknown`.
  - `test/models/zakah/year_recorder_test.rb` (create)
  - `docs/adr-zakah/ADR-0009-*.md`, `-0010-*.md`, `-0011-*.md` (create); `docs/design-zakah/completed-years.md` (change)
- **Criteria:** set in the criteria pass.
- **Decisions built:** `project.md` D6, one service; D4; D5, the wait (Mark paid's exception is 1.6).
- **Records:** ADR-0009 for `project.md` D6, ADR-0010 for D4, ADR-0011 for D5; the design doc.
- **Check:** `test/models/zakah/year_recorder_test.rb`.

#### 1.5 The report's years, and the job the page queues (-)

- **Needs:** 1.4
- **Reserves:** none
- **Read first:** `Zakah::PriceHistory#enqueue` (`app/models/zakah/price_history.rb:104-132`), the `unless_exist` claim; `app/jobs/zakah/price_history_import_job.rb`, and its test's `MemoryStore` (`test/jobs/zakah/price_history_import_job_test.rb:10-11`).
- **Don't:**
  - Skip prefetch requests (D2).
  - Let the report write or take the lock (Failure modes).
  - Add `headline?` or `headline_year`: the card that reads them is Batch 2's.
- **Files:**
  - `app/models/zakah/report.rb` (change): `years` as `Zakah::Report::Year`, newest first, with the provisional year, stopping at an `unknown` row; `needs_recording?` (Contracts).
  - `app/models/zakah/report/year.rb` (create)
  - `app/jobs/zakah/record_years_job.rb` (create): Contracts, `Zakah::RecordYearsJob`.
  - `app/controllers/zakah_controller.rb` (change): queues it when `needs_recording?`, claiming the cache key.
  - `app/views/zakah/show.html.erb`, `app/views/zakah/_history.html.erb`, `config/locales/views/zakah/en.yml` (change): the history list reads the report's years. Each year's status, "Not recorded yet", what counted in a disclosure, "No record of what counted", and the unchecked days (Contracts, Paying and correcting).
  - `test/models/zakah/report_test.rb`, `test/controllers/zakah_controller_test.rb` (change); `test/jobs/zakah/record_years_job_test.rb`, `test/views/zakah/history_test.rb` (create)
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** set in the criteria pass.
- **Decisions built:** D2, the queueing (Batch 2 builds the 28 days and writes its ADR); `project.md` D4, the completed years as part of the report.
- **Records:** the design doc.
- **Check:** the four test files named above.

#### 1.6 Paying a year on a date (-)

- **Needs:** 1.5
- **Reserves:** none
- **Read first:** `app/views/zakah/hawl/edit.html.erb`, a `DS::Dialog` form in the modal frame; `DS::Button`'s `confirm:` (`app/components/DS/button.rb:6-10`).
- **Don't:** make Mark paid wait for accounts never asked about (D5), or for prices once their import has run (D4).
- **Files:**
  - `config/routes.rb` (change): years by anniversary, with `payment` `new`, `create` and `destroy` (Contracts, Routes).
  - `app/controllers/zakah/payments_controller.rb` (change): the year found among the report's years by its anniversary, or 404; `new` shows the dialog; `create` takes `paid_on` and `expected_due`; `destroy` undoes.
  - `app/views/zakah/payments/new.html.erb` (create)
  - `app/models/zakah/year_recorder.rb` (change): "Record one year for payment", with `never_asked` in the record.
  - `app/views/zakah/_history.html.erb`, `config/locales/views/zakah/en.yml` (change): Mark as paid opens the dialog, Undo asks first, and a paid year says "Paid on %{date}".
  - `test/controllers/zakah/payments_controller_test.rb`, `test/models/zakah/year_recorder_test.rb`, `test/views/zakah/history_test.rb` (change)
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** set in the criteria pass.
- **Decisions built:** `project.md` D6, Mark paid on a year with no row; D5, Mark paid's exception.
- **Records:** the design doc.
- **Check:** the three test files named above.

### Batch 2: The card leads with each state's answer

- **Status:** Planned

J1, the rest of J2 (the tool's state and days left, the ask button by state), J4 except the start-date form, and J5. D1, D2's 28 days, D8, D9, D10 and D11. The rest of `project.md` D4: the tool reads only the report, and the families estimate comes through it instead of the helper's own call (`app/helpers/zakah_helper.rb:188-189`). The 390 px system test of Assumptions' `[ACK]`.

### Batch 3: A recorded year can be corrected

- **Status:** Planned

J3's correction and J4's start-date form: Recalculate and its preview (D6), the start-date form's three answers (D7), and the recorder's entry points for them (preview, apply, start a new hawl, already paid).

### Batch 4: The structure `project.md` promises

- **Status:** Planned

J6: `project.md` D3's test, D5's seven guard tests, and the two unused associations removed.
