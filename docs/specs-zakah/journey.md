# Journey

Milestone 1 of [`project.md`](project.md). Problem, Goals and Non-goals were agreed by the owner on 2026-12-12. The design (step 2) is in progress: Design agreed on 2026-12-13, Decisions agreed on 2026-12-13, with the three Design points they changed (D2, D5, D7). Line numbers were read at `c62d1dd3f`.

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

1. **Waits for prices.** If any day of the year has no stored gold, silver or exchange rate, it asks `Zakah::PriceHistory` to import the whole year and stops. Today the import covers the last 365 days and only the two end dates of an older year (`app/models/zakah/price_history.rb:50-63`). A year-long window is the size it already imports.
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

- **The madhab dialog.** "Choose my madhab" opens one dialog: four madhabs as presets that fill the three choices, which stay editable. On save, three choices equal to a madhab's store that madhab, and anything else stores `custom` (`Zakah::Madhabs::Custom.choices_of`, `app/models/zakah/madhabs/custom.rb:19-24`). `Zakah::MadhabsController` and its route go: the dialog covers them, and nothing links to them.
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
- **Cost:** an old year waits one more import before it is recorded, and its quotes are fetched and stored. Days with no balance history stay unchecked; the record and the page say how many.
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

- **Why:** J4. Four presets fill the three choices; three choices equal to a madhab's store that madhab (`Zakah::Madhabs::Custom.choices_of`, `app/models/zakah/madhabs/custom.rb:19-24`), and the four give four different combinations (`:8-10`), so the match is never ambiguous. Maliki stays the default, and the card's madhab line, with Change, is the first-visit step: it never blocks. `Zakah::MadhabsController` and its route go (`app/controllers/zakah/madhabs_controller.rb`, `config/routes.rb:515`): nothing links to them, and the dialog does what they did.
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
- [UNVERIFIED] A real phone. Headless Chrome has no touch and draws a 15 px scrollbar, so a phone has slightly more room than measured. The owner checks the built card on a phone before the batch that builds it is merged.
- [UNVERIFIED] That hovering the nav link prefetches the page (the audit's F6). `project.md` D6 accepts a prefetch queueing the recording job, so nothing depends on it.
- Not measured: the audit's finding that the walk runs twice per load from the second year on (`app/models/zakah/report.rb:50-54`, `:72-87`). `project.md` D4 and D6 remove the second walk: a recorded year is read from its row.

## Open questions

None. The six that step 1 left are answered in Decisions: correcting a recorded year (D6), how long a due year leads (D2), waiting for accounts never asked about (D5), how a phone reaches the page (D10), what the row holds (D3), and days that couldn't be valued (D4).
