# Journey

Milestone 1 of [`project.md`](project.md). Problem, Goals and Non-goals were agreed by the owner on 2026-12-12. The design (step 2) is in progress: Design agreed on 2026-12-13, Decisions agreed on 2026-12-13, with the three Design points they changed (D2, D5, D7). Contracts agreed on 2026-12-13. Failure modes and invariants agreed on 2026-12-13. Assumptions agreed on 2026-12-13. Step 3, the split, agreed on 2026-12-13. Batch 4 split into sub-issues on 2026-12-13, and the choices its split made agreed the same day. Step 4, Batch 1's criteria, agreed on 2026-12-13. Batch 1 approved by the owner on 2026-12-13, with its issues created (#35 and its sub-issues #36 to #41). Step 4, Batch 4's criteria, agreed on 2026-12-13. Batch 4 reviewed on 2026-12-13, batch only, and approved the same day under its own Approval line, with its issues created (#44 and its sub-issues #45 to #47). Batch 5 added by the owner on 2026-12-13, as a stub. Batch 2 split into sub-issues on 2026-12-13, and the split's choices agreed the same day. Step 4, Batch 2's criteria, drafted on 2026-12-13 and agreed on 2026-12-14, with the eleven points they settled written in Contracts. Batch 2 reviewed on 2026-12-14, design and batch, and approved by the owner the same day with what the review changed, with its issues created (#57 and its sub-issues #58 to #64). Step 4, Batch 3's criteria, agreed on 2026-12-14. Batch 3 reviewed on 2026-12-14, design and batch, and approved by the owner the same day with what the review changed, with its issues created (#65 and its sub-issues #66 to #70). Line numbers were read at `c62d1dd3f`.

The design was reviewed with Batch 1 on 2026-12-13 at `3ba0f89ec`, and the owner agreed the review's changes the same day; the reports, and how each finding was settled, are in the owner's `audits/2026-12-13-journey-batch-1-*.md`. It was reviewed again with Batch 2 on 2026-12-14 at `69f172c6c`, because Batch 2's split and criteria had written into D1 and Contracts since, and the owner agreed the review's changes the same day; those reports, and how each finding was settled, are in the owner's `audits/2026-12-14-journey-batch-2-*.md`. It was reviewed a third time with Batch 3 on 2026-12-14 at `35ea67fba`, because D12 and Batch 3's criteria had written into Design, Decisions, Contracts and Failure modes since. The owner decided its two open findings the same day, and agreed the review's other changes with his approval; those reports, and how each finding was settled, are in the owner's `audits/2026-12-14-journey-batch-3-*.md`.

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

- **A due year on the card.** It is the headline, with a pay button, until a set time after the first visit that follows the anniversary (two to four weeks: step 2 picks the number). After that it is a line on the card: its amount, due since when, and a link to its row in the history, where its pay button is (the owner, 2026-12-15, #82). The line can't be skipped. Undoing a payment returns the year to the headline only while its time isn't up.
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
- Reworking the five steps. They stay below the card as the working-out, and change only where the card takes something over from them or a line states a rule wrongly. One exception, by the owner on 2026-12-15 (#83): on a wide page the four steps after Assets sit two by two. It changes where they sit, not what they say.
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
- **The completed years,** newest first. These are the saved rows, plus the oldest completed year with no row, worked out on the read and marked provisional. The report goes no further than that year, or than a recorded year whose outcome is unknown (`project.md`, D6), unless the user confirmed a start after that unknown year's anniversary (D12).
- **The state,** one of seven, from J1's table. When more than one applies, the first in this order wins:
  1. `year_due`: an unpaid, due year inside its headline time. If several are, the newest leads.
  2. `setup`: no accounts chosen yet (`Zakah::NetWealth::NO_ACCOUNTS_CHOSEN`, `app/models/zakah/net_wealth.rb:9`).
  3. `reset`: the hawl broke since the confirmed start.
  4. `start_found`: a start was found and isn't confirmed.
  5. `incomplete`: something blocks the estimate.
  6. `below_nisab` or `hawl_running`.

Each state's headline facts are worked out once, in the report, so the card and the assistant print the same thing: the days left, the amount still needed to reach nisab, the first blocking reason and its way out, the madhab's name, how many accounts count, the accounts never asked about, and the accounts left out.

**The headline time** is 28 days from the year's row's `created_at`. The row is written by the job that the first visit after the anniversary queues, so that is when the clock starts. A provisional year (no row yet) is always inside it, and a row saved before this round never is. Once the time is up, the year is a line on the card. Undoing a payment brings a year back to the headline only if its 28 days aren't up.

### One service records years

The year recorder is the only code that writes a completed year's row. It has four callers:

- **The job the page queues.** A GET of the page that finds a completed year with no row, or an unpaid year recorded as unknown, queues it, the way the page queues the price import (`app/models/zakah/price_history.rb:104-120`). A Turbo prefetch queues it too (D2).
- **Mark paid,** for a year with no row.
- **Recalculate.**
- **The start-date form,** for a new hawl.

It runs per user, holding a lock on the user's `zakah_settings` row, so a job and a request never record from two different starts. It works in the family's time zone (`app/models/assistant/function/get_zakah.rb:28`). It takes each completed year without a row, oldest first, and for each one:

1. **Waits for prices.** If any day of the year has no stored gold, silver or exchange rate, it asks `Zakah::PriceHistory` to import the whole year and stops. Today the import covers the last 365 days and only the two end dates of an older year (`app/models/zakah/price_history.rb:50-63`). A year-long window is the size it already imports. Sure's importer skips an older year once a recent one is stored, so this import asks it to fetch the range afresh (D4). Once that import has run and some days still have no price, the job keeps waiting and is queued again at most every 6 hours, while the user's own requests record the year, counting those days as unchecked (Failure modes).
2. **Waits for answers.** If a visible account has no `zakah_account_settings` row, the user was never asked about it, and the recorder stops. Saving the accounts form writes a row for every listed account, ticked or not (`app/components/DS/toggle.html.erb:3`, `app/controllers/zakah/accounts_controller.rb:17-22`). Mark paid doesn't wait for this (D5).
3. **Walks the year and saves its row.** The row holds the outcome, the amount, the start, the record, and how many days couldn't be checked.
4. **Moves on or stops.** It goes on to the next year, or stops at an unknown outcome. A later run gives an unpaid unknown year its outcome once that can be worked out.

A year with nothing due is recorded and doesn't start the next year. The hawl's start becomes unconfirmed again, and the finder looks only at days after that anniversary (`project.md`, D6). On the anniversary itself there is no such day yet. If wealth is back at nisab that same day, the card says a start can be found from the next day, and offers Recalculate on the year that just ended (Contracts, `Zakah::Report`, nisab reached on a lost anniversary).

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
- **The gaps:** for a year that couldn't be worked out, why.

These are copies, not links: an account deleted later keeps its line.

### Paying, undoing, recalculating

- **The payment routes name a year by its anniversary,** so they work for a provisional year (`config/routes.rb:517-519` takes a row id today).
- **Mark paid** opens a dialog asking for the date paid, today by default and never in the future. For a year with no row it records the year first. If the recorded amount differs from the one the dialog showed, the dialog shows again with the new amount.
- **Undo** asks first (`DS::Button`'s `confirm:`, `app/components/DS/button.rb:8`, `:29`).
- **Recalculate** is offered on an unpaid recorded year with no paid year after it. It previews every affected year: that year and each unpaid year that follows from it, each walked from the row before it with the user's answers as they are now (`Zakah::Hawl.new(user, saved_before:)`, `app/models/zakah/hawl.rb:43-48`). Each is walked from its own row's `start_on`, not with `saved_before:` alone: that walk takes the later of the user's stored start and the row before (`app/models/zakah/hawl.rb:57`), so once the stored start has moved past a year (a new start confirmed after a year with nothing due, or "Start a new hawl") it would walk the newer cycle. A row saved before this round has no `start_on`: it is walked with `saved_before:`, and if that walk doesn't end on the row's anniversary the row is left as it is. Each year shows its old and new result. Save is offered only when it would write something: a start or a record can differ while every result stays the same (Contracts, Paying and correcting). If a year breaks or comes out with nothing due, the preview shows the years after it as removed. The same when it comes out unknown: nothing is worked out past an unknown year (`project.md` D6), so the unpaid years after it are shown as removed, and the job records them again once that year has its outcome. On confirm the recorder works it out again under the lock. If anything differs from what the preview showed, the preview shows again. Otherwise every change is saved in one transaction.
- **The years that follow from a year.** A year follows from the one before it when its `start_on` is that year's anniversary. A row with no `start_on`, saved before this round, counts as following. A row counted from a start the user confirmed later (D12) doesn't follow: it is not in the preview and is never removed by it. Whether Recalculate is offered doesn't depend on this: not while any later year is paid.

### The start-date form

The field asks for the start of the current zakah year. When the date implies a completed year, or years are recorded, or a year has completed under the current start and isn't recorded yet, the form asks what the user means:

- **"I already paid those years":** the stored start becomes the latest anniversary of that date on or before today. Nothing before it is recorded.
- **"Correct my original date":** a preview, as Recalculate's, of the years from the new date. A paid year on or after the new date is named, and nothing is saved until its payment is undone. On confirm, the unpaid rows on or after the new date are replaced in one transaction.
- **"Start a new hawl":** the years already completed under the old start are recorded first, in the request. Then the new date is saved.

Under "I already paid those years" and "Start a new hawl", a start on or before the latest recorded anniversary is refused, and the form names that anniversary; "Correct my original date" is the way to an earlier one. Today such a date is saved and then ignored (`app/models/zakah/hawl.rb:57`). If the recorder can't settle a year the answer needs, because prices are importing or accounts were never asked about, nothing is saved. The form then says why, and when to try again or which accounts to review.

An empty date removes the start only while no zakah year has ended: no year is on record and none has completed under the current start. Otherwise it saves nothing, and the form says the start can't be removed (Batch 3, choice 2).

**The card's Confirm this date** isn't the form's question. It confirms the date the app found. That date is usually after the latest recorded anniversary (AC20), so Confirm is sent as "Start a new hawl" (`meaning` `new_hawl`) and asks nothing: the years that date completes are due at once (AC60). It can be on or before that anniversary in two cases:

- The newest row is `unknown` and its year's walk now breaks: the walk stays on that year, and the start it finds comes before the row's anniversary (`app/models/zakah/report.rb:89-94`, `app/models/zakah/hawl.rb:151-163`).
- The start was cleared before Batch 3 with years on record: the finder proposes a recorded year's own start (Batch 3, choice 2).

Then Confirm is sent as "Correct my original date" (`meaning` `correct`). The user sees the correction's preview and saves it, one more click. Agreed by the owner on 2026-12-14. While a paid year is in the way, the paid-year refusal answers, as it does for a typed date. Not picked: a Confirm that is refused; the card offering the start-date form in place of Confirm.

### The card and what it links to

The card is drawn per state, from the report alone. Every state shows four things:

- **The madhab line,** "Your numbers follow Maliki", with Change. This is also the first-visit step for the madhab. Maliki stays the default, and nothing records whether the user chose it.
- **How many accounts count.**
- **Accounts never asked about,** with a link to the accounts form.
- **What is left out**: the names of one or two accounts, or for more, how many, with a link to the list under Assets.

Every unpaid due year that isn't the headline follows as one line, newest first, with a link to its row in the history, where its pay button is, in every state. A reset while some accounts were never asked about says the drop may be money moved into one of them, and leads with reviewing them. Confirm is offered once they are answered. The ask button's question is chosen by state.

- **The madhab dialog.** "Change my madhab" opens one dialog: four madhabs as presets that fill the three choices, which stay editable. On save, three choices equal to a madhab's store that madhab, and anything else stores `custom` (`Zakah::Madhabs::Custom.choices_of`, `app/models/zakah/madhabs/custom.rb:19-24`). The dialog's route and controller are renamed from `custom_madhab` to `madhab`, replacing today's update-only `Zakah::MadhabsController`, which nothing links to.
- **An account the app can't rule on.** Its way out is "Leave it out", which unticks that one account. "Left out: X" lists the unticked accounts whose ruling is "review", or whose kind needs a gold weight. Both are worked out from the answers, so no column is added.
- **The hawl rule's text** comes from the user's madhab: one text per break rule (`config/locales/views/zakah/hawl/en.yml:16`, `app/models/zakah/hawl.rb:18-21`).
- **The assistant's tool** returns the state, the days left, the amount needed to reach nisab, and the years (anniversary, outcome, amount, date paid, provisional or not). It reads the report alone, and its own query for unticked accounts goes (`app/models/assistant/function/get_zakah.rb:74-78`).
- **Turning zakah on.** Once the toggle is on, the preference card links to the page. There is no redirect.
- **The phone.** The zakah nav item, with its gate, is added at the top of the phone's account drawer (`app/views/layouts/application.html.erb:37-50`). The layout already mentions zakah (`:18`), so this is one more line in a listed file, not a new seam. The owner may change it after trying Sure on a phone.
- **J6.** `project.md` D3's test, D5's seven guard tests and the removal of the two unused associations are built as `project.md` states them.

## Decisions

Journey's own decisions. The project's are cited as `project.md` D1 to D6, and Journey builds D3 to D6 as written there. The two designs these come from, and the owner's picks, are in the owner's `second-designs/2026-12-12-journey-design-compared.md`.

### D1. The report names one state: the first of seven, in a fixed order, that applies

- **Why:** J1 and J2. The card leads with one answer, and the assistant has to name the same one (`project.md` D4), so the choice is made once, in the report. The order puts the debt first: once a year completes its zakah is owed (ADR-0007), so a due year leads even if the user has since unticked every account. `reset` comes before `start_found`, because after a reset the finder proposes a new start (`app/models/zakah/hawl.rb:84-85`), and a user shown only "start found" wouldn't know their old one broke. What the other states would add is a line under the headline in every state: unpaid years that aren't the headline, accounts never asked about, accounts left out, the madhab.
- **Rejected:** a state for each combination (a due year and a reset, say). Seven card layouts become dozens, and the assistant gets the same mix to explain.
- **Rejected:** each reader deciding for itself, as today: `project.md` D4.
- **The case with none of the seven:** while a row is `unknown`, no provisional year is listed, so a running cycle that has completed with an amount due has no year to lead with. The state is then `incomplete`, and the blocker is a gap of its own, `earlier_year_unknown`, dated with the anniversary of the oldest unknown year, the one the recorder stops at (Contracts, `Zakah::Report`). Agreed by the owner on 2026-12-13. The two ways that lead there, and what wasn't picked, are under Batch 2.
- **Cost:** when two states apply, the second one waits. A due year hides a reset until it is paid or its time is up, and the reset is still in the steps below.
- **Confirmed by:** AC71 (each state) and AC72 (the order); AC74 (the case with none); AC88 and AC89 (the card's words for each); AC64 (the card and the tool name the same one).
- **Revisit when:** a state needs the headline at the same time as another.
- **Built:** PR #71 (#58, #60, #61)

### D2. A due year leads the card for 28 days from its row's `created_at`, and every GET of the page queues the recording, prefetches included

- **Why:** the owner's rule is that the time counts from the first visit after the anniversary. That visit queues the job that writes the row, so the row's `created_at` is that moment, with no new column, endpoint or script. 28 days: many people pay from their next salary, about a month away, and come back to mark it paid. After that the year stays on the card as a line with its pay button.

  Prefetches have to queue it, which changes what the Design section first said. Prefetch is on in this app: no page sets `turbo-prefetch` to false, and the nav item takes no `data:` option (`app/views/layouts/shared/_nav_item.html.erb:1`). On hover Turbo sends the GET with `X-Sec-Purpose: prefetch`, and a click within 10 seconds uses that response and sends no second request ([Turbo, history and cache](https://github.com/hotwired/turbo/blob/main/_autodocs/api-reference/history-cache.md): a click "consumes the cache"; [fetch](https://github.com/hotwired/turbo/blob/main/_autodocs/api-reference/fetch.md): the cached response is used "instead of issuing a new fetch"). A page that skipped prefetches would queue nothing on the usual visit, hover then click.
- **Rejected:** 21 days (Codex's pick): about a week short of a monthly salary.
- **Rejected:** a script that posts when the page becomes visible, storing the visit's date (Codex's design): a new endpoint, a new column and JavaScript, to close the hover gap named under Cost.
- **Rejected:** turning prefetch off on the zakah link: Sure's `_nav_item.html.erb` would need a `data:` option, which adds a seam (`project.md` D3). The drawer entry and the Preferences link would need it too.
- **Cost:** hovering the nav item without clicking starts the 28 days. When the recorder waits for prices or answers, the row and the clock start later than the visit, so the year leads longer, never shorter. Rows saved before this round (no `start_on`) start as lines whatever their `created_at`, since one saved shortly before the deploy keeps it (`db/migrate/20261213100000_add_record_to_zakah_years.rb`): they have no record to lead with. A row replaced by "Correct my original date" is a new year and starts its own time; Recalculate updates rows in place and keeps it.
- **Confirmed by:** AC1 and AC34, for the queueing. The 28 days: AC62 and AC73.
- **Revisit when:** the owner finds 28 days wrong in use.
- **Built:** PR #50 (#40), the queueing. PR #71 (#58, #61), the 28 days.

### D3. A year's row gains `start_on`, `outcome` and one JSON `record`, and `paid_on` replaces `paid_at`

- **Why:** J3 and `project.md` D6, which says what a row holds but not how. Nothing queries a year's figures: the card, the history and the assistant read whole rows. So the record is one `jsonb` column, as `zakah_settings.custom_rules` is (`db/schema.rb:3197`): one shape to write and one to test. `outcome` is a column because the walk and the recorder query it (stop at `unknown`), checked by a constraint like those on `zakah_account_settings` (`db/schema.rb:3185-3186`). `paid_at` holds the time of the click (`app/models/zakah_year.rb:33`); J3 asks for the date paid, and Rails names a date `_on`. The migration copies each `paid_at` as a date in the family's time zone.
- **Rejected:** the figures in columns with the rules and account lines in JSON (this session's first design): columns nothing filters on, and two places to read one year.
- **Rejected:** a table of account lines per year: a fourth zakah table for data that is only ever read with its year.
- **Rejected:** keeping `paid_at` and storing a date in it (Codex's design): a name that says time and holds a date misleads.
- **Rejected:** a version key in the record: it is for a later shape nobody has asked for. Old rows already have an empty record, so readers handle a missing one from the start.
- **Cost:** a figure inside the record can't be filtered in SQL. If a later shape changes it, readers handle both.
- **Confirmed by:** AC9, AC11, AC12, AC13, AC22, AC23
- **Revisit when:** something has to query a figure across years.
- **Built:** PR #50 (#36)

### D4. The recorder imports every day's prices of a year before recording it, and the record counts the days still unchecked

- **Why:** a day with no price can't be valued, and such a day never breaks the hawl (`app/models/zakah/hawl.rb:123-127`). Today's import covers the last 365 days in full and only single dates before that (`app/models/zakah/price_history.rb:55-60`, `:74-79`). Both cases in Assumptions come from this: a drop in an older year wasn't seen until every day had a price, and a year was recorded as due with most of its days unvalued. A whole year is the window the import already fetches for the recent year.

  It can't be asked for the plain way, though. Sure's importer starts no earlier than the first date the provider ever returned for the pair (`app/models/exchange_rate/importer.rb:199-203`). Once the recent year is stored, an older range has no day it expects, so it is skipped without a call to the provider (`:18`, `:300-306`; Assumptions). The recorder's import passes `clear_cache: true`, the importer's own switch for fetching a range afresh (`:232-233`). `ExchangeRate.import_provider_rates` takes it (`app/models/exchange_rate/provided.rb:249`) and the import job passes it on (`app/jobs/zakah/price_history_import_job.rb:10`), so nothing of Sure's changes. The page's own import of an older anniversary's two dates meets the same skip and stays as it is: the recorder's import is what brings an older year's prices.
- **Rejected:** recording and saying how many days weren't checked, without the import (Codex's pick): the drop reproduced in Assumptions would still be recorded as due.
- **Rejected:** clearing the pair's first-date mark, or changing the importer: the first writes a table of Sure's, and the second is a new seam (`project.md` D3).
- **Rejected:** refusing to record a year with any unchecked day: days before an account's history in Sure begins can never be valued, so that year, and every year after it, would never be recorded.
- **Cost:** an old year waits one more import before it is recorded, and its quotes are fetched and stored. Days with no balance history stay unchecked; the record and the page say how many. A day the provider can't price after the import stays unchecked too, but only in a year the user records themselves (Mark paid, Recalculate, the start-date form): the job doesn't record it. A year paid during a provider outage can miss a drop below nisab, and its record says how many days weren't checked.
  - The fresh fetch replaces the prices already stored inside that year with the provider's (`app/models/exchange_rate/importer.rb:62-65`).
  - Sure's importer stores a price for every date after the provider's first one in a range, carrying the last price forward (`app/models/exchange_rate/importer.rb:56-85`). So a day the provider skipped inside the year is valued at the price before it, however old, and counts as checked. Days stay unchecked only before the provider's first price, or when it returns nothing at all.
  - The same holds for a year paid while the worker is stopped, or more than 15 minutes behind: the payment doesn't wait for an import that hasn't started (Contracts, `Zakah::YearRecorder`).
  - An exchange rate the import stores makes Sure rebuild the balances that went without it, in a job of its own (`app/models/exchange_rate/importer.rb:158-162`, `app/models/exchange_rate/balance_refresh.rb:32-36`, `:79-86`). Zakah's missing-rate warning clears as soon as the rate is stored (`app/models/zakah/net_wealth/missing_rates.rb:86-96`), so a year recorded before that rebuild ends holds a balance without the entry Sure had dropped. Accepted: nothing of Sure's says when such a rebuild has ended (it is a queued job before any sync exists), it takes a foreign-currency entry or holding whose rate was missing, and Recalculate corrects an unpaid year.
- **Confirmed by:** AC5, AC7, AC15, AC16, AC25, AC27, AC41
- **Revisit when:** the price provider limits how much history one import may fetch.
- **Built:** PR #50 (#37, #39)

### D5. The recorder waits while there are accounts the user was never asked about; Mark paid records anyway

- **Why:** money moved into an account never asked about reads as a drop, and resets the hawl under three of the madhabs (Assumptions). A year recorded at that moment would be fixed with the wrong figure, and only Recalculate, which the user has to find, would correct it. "Never asked" needs no column: saving the accounts form writes a row for every listed account, ticked or not (`app/components/DS/toggle.html.erb:3`, `app/controllers/zakah/accounts_controller.rb:17-22`), so an account with no row was never asked about. Mark paid is the exception: the user has seen the amount and paid it, and a payment kept from the record by an account question is worse than a figure the card already warns about. That record lists the accounts never asked about.
- **Rejected:** recording anyway and flagging the year: the correction is then the user's to find.
- **Rejected:** Mark paid waiting too: the payment couldn't be recorded until the form was saved.
- **Cost:** a user who never answers keeps the year provisional, and leading the card, until they do or they pay. An account opened in Sure after the anniversary still has to be answered before that year is recorded, though it held nothing then.
- **Confirmed by:** AC6, AC26, AC40
- **Revisit when:** users report being stuck on a provisional year by an account opened later.
- **Built:** PR #50 (#39, #41)

### D6. Recalculate previews every affected year, and saves all of them in one transaction or none

- **Why:** a recalculated year can move, break or come out as nothing due, and each unpaid year after it is anchored on the row before it. `Zakah::Hawl.new(user, saved_before:)` walks each of them from that row, with no chaining in memory (`app/models/zakah/hawl.rb:43-58`; checked two years back, Assumptions). That holds only while the user's stored start is no later than the year walked, because the walk takes the later of the two (`:57`). So each year is walked from its own row's `start_on`, which D3 stores, and `saved_before:` is left for rows that have none. So the user sees every result before anything changes. If the confirm finds anything different from the preview, the preview shows again.
- **Rejected:** previewing the one year, then deleting it and the unpaid rows after it for the recorder to write again (this session's first design): the later years' results appear only after the save, and the user could lose a year they didn't expect to.
- **Cost:** a preview runs one walk per affected year.
- **Confirmed by:** AC100 to AC104 from the user's side; AC111 to AC118 and AC140 for the preview and saving it; AC119 to AC124 for the dialog.
- **Revisit when:** a preview is too slow with many unpaid years.
- **Built:** PR #73 (#66, #67)

### D7. The start-date form asks what a date means, and only "Correct my original date" can go before a recorded year

- **Why:** this answers `project.md`'s open question 1. Today the field has one meaning, a truthful old date gives years that can't be paid, and a date before the latest saved year is saved and ignored (Assumptions; `app/models/zakah/hawl.rb:57`). The three answers, the preview, the paid year that blocks a correction and the wait for prices are in the Design section. "I already paid those years" and "Start a new hawl" never touch recorded years, so a start before the latest one is refused there, and the form names it. The form also asks when a year has completed under the current start and has no row yet. Saving a new start would otherwise drop that year unseen, because the start is one overwritten date (`app/models/zakah_setting.rb:25-29`).
- **Rejected:** the date deciding by itself (after the latest anniversary a new hawl, before it a correction): an account opened with Sure's default date two years back (`app/models/account/opening_balance_manager.rb:68-75`) makes a date that means "this never happened" look like a new hawl (`project.md`, Open questions).
- **Rejected:** always correcting, or always a new hawl: each one is wrong for the user the other fits, and a correction rewrites unpaid years.
- **Cost:** someone with recorded years answers one more question when they change the date.
- **Confirmed by:** AC105 and AC107 to AC110 from the user's side; AC130 to AC134 for the recorder's three answers; AC135 to AC139 for the form.
- **Revisit when:** a paid year has to be corrected (`project.md` D6).
- **Built:** PR #73 (#69, #70)

### D8. The madhab is chosen in one dialog, the three choices decide what is stored, and nothing records whether it was chosen

- **Why:** J4. Four presets fill the three choices; three choices equal to a madhab's store that madhab (`Zakah::Madhabs::Custom.choices_of`, `app/models/zakah/madhabs/custom.rb:19-24`), and the four give four different combinations (`:8-10`), so the match is never ambiguous. Maliki stays the default, and the card's madhab line, with Change, is the first-visit step: it never blocks. The dialog edits the `madhab` column whatever it stores, so its route and controller are renamed from `custom_madhab` to `madhab`, and today's update-only `Zakah::MadhabsController` and its route are replaced (`app/controllers/zakah/madhabs_controller.rb`, `config/routes.rb:515-516`): nothing links to them, and the dialog does what they did. The rename touches 13 lines in 7 files, nearly all of which this dialog rewrites anyway. The column `custom_madhab_name` keeps its name: it is the name of the user's own rules.
- **Rejected:** a separate picker for the named madhabs (the ideas round's report): two places to change one setting.
- **Rejected:** a stored mark that the user chose (Codex's design): Non-goals rule out a stored "setup finished" mark, and Maliki is a choice the user can see and change.
- **Cost:** the app can't tell a user who chose Maliki from one who never looked, so the madhab line shows in every state.
- **Confirmed by:** AC68 from the user's side; AC80 to AC83 for the dialog; AC94 for the card's line. That nothing records whether it was chosen: review only.
- **Revisit when:** the default madhab stops being a sound answer for a user who never chose.
- **Built:** PR #71 (#59, #62)

### D9. "Leave it out" unticks the account, and "Left out" is worked out from ticks and rulings

- **Why:** J4. An unticked account isn't counted (`app/models/zakah/net_wealth.rb:95-99`), so leaving one out is unticking it. "Left out: X" lists the unticked accounts whose ruling is "review", or whose kind needs a gold weight. No column.
- **Rejected:** a stored "left out" flag: a second way to say the account isn't counted.
- **Cost:** an account the user unticked for another reason, with such a ruling, is shown as left out too. The statement is still true.
- **Confirmed by:** AC67 from the user's side; AC76 for the rule; AC94 for the card's line; AC97 and AC98 for "Leave it out". That no column is added: review only.
- **Revisit when:** counting such an account by the user's own answer is built (Extras).
- **Built:** PR #71 (#58, #62, #63)

### D10. A phone reaches the page from the top of the account drawer

- **Why:** J5. Below `lg` nothing links to the page (Assumptions). The drawer is in the layout, which already mentions zakah (`app/views/layouts/application.html.erb:18`, `:37-50`), so this is one more line in a listed seam: the number `project.md` D3's test holds for that file goes up. The owner may move it after trying Sure on a phone.
- **Rejected:** the Preferences link only: user menu, Settings, Preferences, then the link.
- **Rejected:** a seventh bottom-bar entry: the bar already has six (Assumptions), and it is Sure's.
- **Cost:** the drawer, which lists accounts, gets one entry that isn't one.
- **Confirmed by:** AC69 and AC99. Where the entry sits: by hand, the owner on a phone.
- **Revisit when:** the owner has tried it on a phone.
- **Built:** PR #71 (#64)

### D11. Turning zakah on shows a link to the page, with no redirect

- **Why:** J1 says the preference card links to the page once the toggle is on. The toggle's save is Sure's controller (`app/controllers/settings/preferences_controller.rb:39`), and a link changes only zakah's partial.
- **Rejected:** redirecting to the page after the toggle (Codex's design): a change to Sure's controller flow, and a user turning several preferences on is taken away from the page.
- **Cost:** one more click.
- **Confirmed by:** AC70
- **Revisit when:** the owner tries it and wants the redirect.
- **Built:** PR #71 (#64)

### D12. An unknown year holds back only the cycle that chains from it: a start the user confirmed after its anniversary is followed

- **Why:** D7 is there so that no start is saved and then ignored, and the check before Batch 3's split found one that still was (Batches, Batch 3, with the run). A year recorded as `unknown` kept the running cycle on it and stopped the recorder, whatever start was saved later (`app/models/zakah/report.rb:74`, `:80`, `:89-94`; `app/models/zakah/year_recorder.rb:121-122`). When the account's history in Sure starts after that year, no answer and no fix in Sure ever works it out, so the user never got off it.

  `project.md` D6 holds later years back because an unknown year can still come out as nothing due, which withdraws the start of the year after it. A start the user gave themselves doesn't depend on that year: the walk already takes the later of the stored start and the rows (`app/models/zakah/hawl.rb:68`). So while the user's stored start is confirmed and later than an `unknown` row's anniversary, that row holds nothing back: the running cycle and the recorder follow the stored start. The row stays in the history as "Not worked out yet", is still re-checked, and is still offered Recalculate. An `unknown` row on or after the stored start holds back as before, and so does every `unknown` row while the start isn't confirmed.

  Agreed by the owner on 2026-12-14. It narrows `project.md` D6's rule on an unknown year, which now names this exception.
- **Rejected:** "Correct my original date" also removing the unpaid rows before a later new date. The stored start stays the user's first date while the rows chain forward (`app/models/zakah/hawl.rb:58-61`), so every row since that first date would be in the correction's way, and one paid year among them refuses it until that payment is undone.
- **Rejected:** a known limit in the design doc. It is the dead end Problem's point 7 names, and "How we'll know it worked" says it can't be reproduced after the build.
- **Cost:** it changes what Batch 1 built in three places (`app/models/zakah/report.rb:80`, `:89-94`; `app/models/zakah/year_recorder.rb:121-122`) and their tests. The unknown year stays in the history for good, with no amount.
- **Confirmed by:** AC106 from the user's side; AC125 to AC128 for the report and the recorder; AC118 and AC129 for the years that follow from a year (P17); AC141 for the card's way out of `earlier_year_unknown`.
- **Revisit when:** a year's figure comes to depend on the year before it, as deducting an earlier year's unpaid zakah would make it (Non-goals).
- **Built:** PR #73 (#68)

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
  "days": { "total": 354, "unchecked": 0 },
  "gaps": []
}
```

An amount the walk couldn't work out is `null`, never left out: for a year whose account has no balance that day, `figures.zakatable_total`, `figures.net` and that account's `value`. `gaps` says why the year's result is blocked, as the anniversary's valuation gave the reasons and in its order: `{ "reason": "before_history", "account": "Checking Account", "metal": null, "on": "2026-03-19" }`, where `reason` is a key under `zakah.gaps`. It is `[]` for a year worked out in full. The reason an `unknown` year shows, in Mark paid's error and on its line, is the first gap's message. It is read from the record and not worked out again, so it says why the year was recorded as unknown.

`name` is the user's own rules' name when `madhab` is `custom`. `never_asked` is filled only by Mark paid, which doesn't wait for answers (D5). `days.total` is the anniversary minus the start: the days the walk checks (`app/models/zakah/hawl.rb:114`), which don't include the start day. A Hijri year gives 354 or 355, and now and then 353: 1 Rajab 1419 to 1 Rajab 1420 is 1998-10-22 to 1999-10-10 (`config/zakah/umm_al_qura.yml`).

### `Zakah::Report`

- `new(user, today: Date.current, import_prices: false)`. `roll_over:`, `MAX_ROLL_OVERS`, `LastYear` and `last_year` go. It writes no zakah table.
- `state`: one of `:year_due`, `:setup`, `:reset`, `:start_found`, `:incomplete`, `:below_nisab`, `:hawl_running`, in D1's order.
- `years`: newest first, each a `Zakah::Report::Year` with `anniversary_on`, `start_on`, `outcome`, `due`, `paid_on`, `record`, `provisional?` and `headline?`. A provisional year has no row and no record. While the newest row is `unknown`, nothing follows it in `years`, and the running cycle stays on that year: `hawl` is that year's, not a new one started from its anniversary, as the walk would start it today (`app/models/zakah/hawl.rb:57`).
- `headline_year`: the year the card leads with in `:year_due`, else nil. A year is in its headline time while it is provisional, and for 28 days from the day its row was written, counted in days of the family's time zone, as `today` is. Written on day D, it leads from D to D + 27 and is a line from D + 28: Example A, recorded on 2026-06-17, leads until 2026-07-14. A row written at 2026-06-17 02:30 UTC for a family in America/New_York was written on the 16th there, so it is a line from 2026-07-14. Not picked: 28 times 24 hours from `created_at`, which changes the card in the middle of a day. A row saved before this round (no `start_on`, an empty record) is never in its headline time: the migration keeps its `created_at`, so one saved shortly before the deploy would otherwise lead with no record to draw the card from (D2).
- `days_left`: `anniversary_on - today` in `:hawl_running`, else nil.
- `amount_to_nisab`: the nisab minus the net, as `Money`, in `:below_nisab`, else nil.
- `amount_so_far`: in `:hawl_running`, the running cycle's net times the rate, while it is at or above nisab; nil otherwise. Never in another state: before a start is confirmed no amount is worked out (ADR-0007, Decision 1), and in `:year_due` the amount is the year's.
- `blockers`: in `:incomplete`, the `Zakah::Gap`s that block the result, in order; empty otherwise. While no start is confirmed or found, the first gap is always `hawl_day_unknown`, and its cause comes after it (`app/models/zakah/hawl.rb:167`). When the day that couldn't be compared is today, that gap is left out, so its cause leads (Example L with no start confirmed leads with Bitcoin's `needs_review`). When it is an earlier day, it stays first (Example M).
- `blocker`: the first of `blockers`; nil outside `:incomplete`. In the case with none of the seven states (D1) the result itself is due, and `blockers` is that one gap, `Zakah::Gap.new(reason: :earlier_year_unknown, on:)`, with the anniversary of the oldest `unknown` row: the one the recorder stops at (`app/models/zakah/year_recorder.rb:121-122`), and the one `needs_recording?` checks first. Rows saved before this round can hold several.
- `madhab_name`, `counted_accounts_count` (every ticked account, debts and exempt ones included), `never_asked_accounts` (visible accounts the user can open with no `zakah_account_settings` row, as listed by `app/controllers/zakah/accounts_controller.rb:32`), and `left_out_accounts` (D9): all four from today's answers. A recorded `Zakah::Report::Year` gives the same three of its own record (the madhab's name from `rules`, or its `name`, or "My rules"; the number of `accounts` lines; `left_out`), which the card shows in `:year_due` (The card's words).
- `needs_recording?`: true when a visit could change what the recorder finds, and only then. No account is in `never_asked_accounts`, no price import for the year in question is pending or waiting to retry (`Zakah::PriceHistory::Status#retry_at` in the future), and one of these holds:
  - the oldest completed year has no row; or
  - an unpaid row is `unknown`, and the newest `updated_at` among the user's `zakah_settings` and `zakah_account_settings` rows is later than that row's `updated_at`.

  Both cases wait for the accounts and the prices: an `unknown` year whose re-check stopped for either would otherwise be queued again on every visit.

  A visit doesn't queue the recorder on a timer. Saving the accounts form changes `never_asked_accounts`, and an answer saved in any zakah form changes the second case. For that, each form that saves an answer (the accounts form, with Leave it out through it; the debts form; the madhab dialog) saves it holding the lock on the user's `zakah_settings` row, as the recorder takes it (`with_lock`, `app/models/zakah/year_recorder.rb:59-63`). An answer sent while the recorder walks a year then waits for that year's row, and its `updated_at` is later than the row's. Without the lock, the recorder can read the old answer and write the row after the new one is saved, and nothing would check that row again. A re-check walks from the row's own start, so the start-date form doesn't need this. A fix made in Sure (an account's type, balance history or currency) is picked up by Recalculate, which the year's line offers.
- **An `unknown` row before a confirmed start (D12).** While the user's stored start is confirmed and later than an `unknown` row's anniversary, that row holds nothing back, whatever `years` and `needs_recording?` say above about an `unknown` row. The running cycle follows the stored start, and the provisional year is listed. The row stays in `years`, and a change to the zakah answers still queues its re-check (`needs_recording?`'s second case).

  Its re-check stands alone. When it stops for prices or accounts, the recorder goes on to the next `unknown` row and then to the years after the stored start. Today the first stop ends the run (`app/models/zakah/year_recorder.rb:35`, `:68-75`), so an old year's missing prices would hold back the cycle D12 frees. So `needs_recording?` checks each year's prices separately. It is true when a year a visit could change has prices that are neither importing nor waiting to retry. Those years are the provisional year, and each `unknown` row that is behind the answers (its `updated_at` earlier than the newest answer's, `needs_recording?`'s second case above) and that the recorder reaches: every row that holds nothing back, and the oldest one that does. A row whose prices wait is left out, so it doesn't queue the job on every visit. It doesn't hold back another row's re-check either.
- **Nisab reached on a lost anniversary.** On the anniversary of the latest year recorded with nothing due, the finder has no day to look at (`app/models/zakah/hawl.rb:153-161`). When today's net is known and at or above nisab, the walk gives one gap, `Zakah::Gap.new(reason: :nisab_on_lost_anniversary, on:)`, dated the next day, the first a start can be found on. It finds no start and doesn't say wealth is below nisab today. The result is then incomplete, as with any gap of the walk's (`app/models/zakah/calculator.rb:61`), so the state is `:incomplete`, that gap is the one blocker, and `amount_to_nisab` is nil. A net below nisab that day stays `:below_nisab`, and one that can't be compared keeps its own gaps (PR #71's review note A1). Until Batch 3 the walk says below nisab today without comparing, and `amount_to_nisab` is negative (PR #71's review note Q1). Batch 3's.
- `confirm_meaning`: the `meaning` the card's Confirm this date sends with the date found. It is `:correct` when that date is on or before the latest recorded anniversary, else `:new_hawl`, and nil when no date is found (Design, The start-date form). Batch 3's.
- `hawl`, `breakdown`, `net`, `nisab`, `comparison`, `result`, `prices`, `hawl_history`, `calendar`, `rules` and `setting` stay, describing the running cycle.

### `Zakah::YearRecorder`

The only code that creates a row or changes anything in it but `paid_on`. Every entry point takes the lock on the user's `zakah_settings` row (created first if missing, as `zakah_setting!` does, `app/controllers/concerns/zakah_feature_guardable.rb:33`) and works in the family's time zone.

Applying a recalculation or a corrected start also locks the user's year rows (`lock`, `SELECT ... FOR UPDATE`) before it works the preview out again. Mark paid releases the settings lock once it has the row, and marks it paid under that row's own lock (`app/models/zakah/year_recorder.rb:47-51`, `app/controllers/zakah/payments_controller.rb:21-27`). Without the row locks, a payment committed between the apply's check that no year is paid and its write would have its amount overwritten, or its row deleted. With them, the apply waits for that payment and then finds the year paid.

| Entry point | Called by | Answers |
|---|---|---|
| Record what is pending | the job | the years recorded, and why it stopped, if it did |
| Record one year for payment | Mark paid | the row, or why it can't be recorded. Doesn't wait for answers (D5), or for prices once an import has run |
| Preview a recalculation, or a corrected start | Recalculate, the start-date form (the card's Confirm this date too, when the date found is on or before the latest recorded anniversary) | one change per affected year (its anniversary, before and after: outcome, amount and start, or removed, and whether its record differs from the one stored), and a digest of the changes and of what Save would write: for each change, its before and after, the id of the row it changes or removes, and the record it would save; for a corrected start, the start too. Each amount goes in with its currency |
| Apply that change, with the digest | the same | saved in one transaction, or a new preview if the digest differs |
| Start a new hawl | the start-date form and the card's Confirm this date (when the date found is after the latest recorded anniversary) | the years under the old start recorded, then the new start saved; or why not |
| Already paid | the start-date form | the start set to the date's latest anniversary on or before today; no row written |

Why it stops or refuses, one symbol each: `:prices_importing` (with `retry_at` from `Zakah::PriceHistory::Status`), `:never_asked` (with the accounts), `:unknown` (the year it stopped at), `:start_before_recorded` (with the latest recorded anniversary), `:paid_year_in_the_way` (with that year).

"Once an import has run" means the range's `Status` is no longer `importing`: the import job ended, or its 15-minute pending mark ran out because no worker took it in time (`app/models/zakah/price_history.rb:5`, `:35`). The second case is on purpose. With no worker a year can still be marked paid, in that request (`project.md`, Failure modes, the worker isn't running), and a mark only the import job could set would make that impossible.

`Zakah::Hawl.new` gains `start_on:`, the start to walk from in place of the stored one. The recorder passes a row's own `start_on` whenever it walks a recorded year again: the job's re-check of an `unknown` row, Recalculate, and the preview of a corrected start.

`Zakah::PriceHistory` gains a way to import a given date range if missing, returning the `Status` it returns today (`app/models/zakah/price_history.rb:11-15`). Its imports are queued with `clear_cache: true` (D4).

`Zakah::PriceHistoryImportJob` is queued at once, not after the transaction commits: it sets `enqueue_after_transaction_commit` to false, where every job inherits true (`app/jobs/application_job.rb:14`). An answer of the start-date form that stops for prices saves nothing, so its transaction rolls back, and a deferred job goes with it (activejob 8.1.4.1, `enqueue_after_transaction_commit.rb`: the job is queued in `ActiveRecord.after_all_transactions_commit`, which never runs after a rollback). The import's cache marks are written outside the database and stay (`app/models/zakah/price_history.rb:149-176`), so the form would say prices are coming while no import runs. The job takes only the family, which is already committed.

### `Zakah::RecordYearsJob`

`perform(user)`, on `:low_priority` as `Zakah::PriceHistoryImportJob` is. When the recorder re-checks an `unknown` row and it stays unknown, it touches the row's `updated_at`, so the same answers never queue it twice. It touches the row only after walking the year. A re-check that stops for prices, or for accounts never asked about, leaves the row as it was, so the visit after the import, or after the accounts form is saved, queues it again. `ZakahController#show` queues it when `needs_recording?`, at most once per user at a time: it claims a cache key with `unless_exist`, as the price import does (`app/models/zakah/price_history.rb:109`), and the job deletes the key when it ends. The key expires after 15 minutes if the job dies. The 15 minutes count from the claim, so a job that waits longer than that in the queue can be followed by a second. That one is harmless: it waits for the lock and finds the years recorded (the unique index, `db/schema.rb:3209`). "One at a time" is the usual case, not a guarantee.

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
| `GET /zakah/hawl/edit`, `PATCH /zakah/hawl` | `zakah/hawl#edit`, `#update` | `zakah_setting[hawl_start_on]`, `meaning` (`already_paid`, `correct` or `new_hawl`; the card's Confirm this date sends the report's `confirm_meaning`: `new_hawl`, or `correct` for a date found on or before the latest recorded anniversary), and `preview_digest` when confirming a correction |
| `GET /zakah/madhab/edit`, `PATCH /zakah/madhab` | `zakah/madhabs#edit`, `#update` | the dialog of D8: `zakah_setting[custom_madhab_name]` and `zakah_setting[custom_rules]`, as `custom_madhab` takes them today |

`/zakah/custom_madhab` and `Zakah::CustomMadhabsController` become the row above; today's update-only `PATCH /zakah/madhab` goes (D8). Recalculate on a year that isn't offered it (paid, or a paid year after it) answers 404. "Leave it out" submits the accounts form for that one account, which the form already accepts (`app/controllers/concerns/zakah_account_form.rb:5-9`).

**Already-open pages.** A page loaded before the deploy posts a payment to a row id, which isn't a date, and gets 404. Accepted: the reload shows the new buttons.

### The assistant's tool

`get_zakah` reads the report alone. Its output, compared with today's (`app/models/assistant/function/get_zakah.rb:29-48`):

- **New:** `state`; `days_left`; `amount_to_nisab`; `amount_so_far`; `due_year` (`anniversary_on`, `due`, `currency`, and `record`, the year's stored record, once it has one) in `year_due`; `counted_accounts`; `never_asked` and `left_out` (account names); `years`, newest first, up to `LIST_LIMIT`, each `anniversary_on`, `outcome`, `due`, `currency`, `paid_on` and `provisional`, with `more_years`. A year's `currency` is its own (`Zakah::Report::Year#currency`), which the record's decimal strings are in: it can differ from the top-level `currency`, the family's today (Failure modes, a currency change), and a formatted amount doesn't always tell them apart (JPY and CNY both show `¥`, `config/currencies.yml`).
- **Gone:** `status` (`state` replaces it), `due` (`amount_so_far` and `due_year` replace it), `net_minus_nisab` (`amount_to_nisab`), and the unticked accounts added to `accounts` (`:74-78`).
- **The rest stays:** `valued_on`, `currency`, `madhab`, `hawl`, the net, debt and nisab figures, `accounts` (the counted lines), `gaps`, `sources`.
- **In the case with none of the seven states** (D1), `state` is `incomplete`, and `gaps` would be empty, because the running cycle's own result is due. The blocker's message is the first of `gaps`.

Its description gains these sentences: "`days_left`, `amount_to_nisab` and `amount_so_far` are worked out already: quote them. When `more_accounts` is false and no `account_name` was given, an account in none of `accounts`, `never_asked` or `left_out` isn't counted: the user left it unticked, or Sure no longer shows it to them (disabled, or no longer shared). In `year_due`, explain the due year from `due_year.record`: the other figures describe the running cycle."

- The third sentence and `record` in `due_year` are there because in `year_due` the ask button asks how that year was worked out, and the tool's net, nisab and accounts are the running cycle's: in Example A they say 30,000 for a year due on 20,000.
- The ask button's question in `year_due` names the headline year's anniversary (The card's words), because the job the visit queued can record a newer year before the question is sent: in Example B the card shows 2026-06-16 at $500.00 as provisional, and once the job has recorded both years `due_year` is 2027-06-06. The year asked about is then in `years`, with its amount and currency and no record. Accepted: the assistant can tell the two apart by the date, and the page, reloaded, leads with the newer year.
- The second sentence's condition is there because `accounts` stops at `LIST_LIMIT` and can be narrowed by name (`app/models/assistant/function/get_zakah.rb:2`, `:20`, `:71`), so without it a ninth counted account would be called unticked.
- Old chats keep the old shape in their stored results. A chat continued after the deploy sends them to the model again with its history (`app/models/assistant/responder.rb:171-213`), beside the new description. Accepted: a new question calls the tool again, and the newer result has the new shape.

### The card's words

Keys go under `zakah.summary` in `config/locales/views/zakah/en.yml` unless said otherwise. `%{madhab}` is `madhab_name`; dates are `zakah_date`'s, Gregorian with Hijri (`app/helpers/zakah_helper.rb`).

| State | Pill | Headline | Under it | Action |
|---|---|---|---|---|
| `setup` | Getting started | Three steps to your first estimate | 1. Your numbers follow %{madhab}. Change it if you follow another madhab. 2. Choose the accounts that hold your wealth. 3. Confirm the day your wealth first reached nisab. | Choose accounts |
| `below_nisab` | Below nisab | %{amount} below nisab | Your hawl starts the day your net zakatable wealth reaches %{nisab}. | |
| `start_found` | Nisab reached | You reached nisab on %{date} | With this start date, your hawl anniversary is %{anniversary}. | Confirm this date; Use another date |
| `hawl_running` | Hawl running | %{count} days left (one: 1 day left) | Your hawl ends on %{date}. So far: %{amount}, an estimate until that day. With no `amount_so_far` (today's net below nisab or unknown), it ends after the date: Your hawl ends on %{date}. | |
| `year_due` | Zakah due | %{amount} | Due since %{date}. %{rate} of the net zakatable wealth held that day. | Mark as paid |
| `reset` | Hawl reset | Your hawl started again, when a start was found; else Your hawl year no longer counts | When a start was found: Your wealth fell below nisab, so that year no longer counts. Otherwise no line. Then the facts as tiles, each a label, a date and, under it, that day's Hijri date. "Fell below nisab": the day, with %{net}, nisab %{nisab}. "Year that no longer counts", or "That hawl year" when no start was found: the day it began, with Began on %{date}. Then one of four. A start was found: a third tile, "Reached nisab again", with the date found. Below nisab today, in the third tile's place: A new hawl starts when your wealth reaches nisab again. Today can't be compared with nisab, in the same place: `zakah.gaps.hawl_day_unknown` for today, Your wealth could not be compared with nisab on %{date}. Otherwise, because the day it got back to nisab can't be found (`hawl_day_unknown` on an earlier day, or the history's limit), in the same place: The day it reached nisab again can't be found., then today's "Above nisab since at least %{date}." (`zakah.hawl.since_at_least`) when that date is known | Confirm this date, when a start was found; Confirm your hawl start date (the start-date form, in the modal frame, as today's card offers it, `app/views/zakah/_summary.html.erb:105-110`), when neither |
| `incomplete` | Estimate incomplete | The blocker's message (`zakah_gap_message`) | %{count} more to review (only when there are more): the rest of `blockers`, not the steps' other warnings. It is text, not a link: once the first is settled, the next one leads. | The blocker's way out |

In every state but `setup`, these lines follow, each only when it has something to say:

- Your numbers follow %{madhab}. **Change**
- Counting %{counted} of %{count} accounts (one: Counting 1 of 1 account). %{counted} counts every ticked account, debts and exempt ones included: the number the user ticked in the form, and the number of lines in a year's record and in the tool's `accounts`. With the form saved and nothing ticked it says "Counting 0 of 10 accounts", which is why the card then says "$595.00 below nisab". Not picked: only the accounts that add to the total, a number the user never chose. %{count} is every visible account the user can open, debts included too. A recorded headline year says Counting %{count} accounts (one: Counting 1 account): its record holds what counted, not how many accounts there were.
- In a warning under the headline, not with the other lines: New since you chose your accounts: %{names}. They aren't counted until you choose. **Review accounts** (one account: New since you chose your accounts: %{names}. It isn't counted until you choose.)
- Left out: %{names}, for one or two accounts. For more: Left out: %{count} accounts. **See them**, which opens the Assets step, where a table, Left out, lists them with their rulings.

In `year_due` with a recorded headline year, the madhab, the count and Left out are that year's, from its record (`Zakah::Report`, `madhab_name`), as its net and nisab are: the amount was worked out under those answers, and today's may have changed since. Change still opens the dialog, which changes the running cycle and later years, not this one. A provisional year was worked out under today's answers, so it shows today's. The new-accounts line always shows today's.

In every state, `setup` included, each unpaid due year that isn't the headline has its line, newest first: %{amount} due since %{date}. **See in zakah history**, which goes to that year's row in the history, where its Mark as paid is. This includes a year still inside its headline time: two years recorded by one job, as in AC4, are both inside it, and the older one has only this line on the card.

**A reset with accounts never asked about** puts this before the reset's text, and offers Confirm, or the start-date form, only once they are answered: "%{names} were added since you chose your accounts. If money moved into one of them, the drop may not be real. Choose for them first." with **Review accounts**. For one account: "%{names} was added since you chose your accounts. If money moved into it, the drop may not be real. Choose for it first."

**While prices are importing** and the blocker is a missing price, the card keeps today's pill, "Preparing your price history…", with today's message as its headline, "Gold, silver and exchange rate history is downloading. Reload the page in a minute.", no action and no count (`app/views/zakah/_summary.html.erb:16-18`, `config/locales/views/zakah/nisab/en.yml:15-18`). The state is still `incomplete`, for the report and the tool. Once the import has run and a price is still missing (Example N), the card leads with that price's message, with no action.

**A completed hawl below nisab, before it is recorded** (Example C read on 2026-06-17, before the job): the state is `below_nisab`, and the figures are the anniversary's. The headline stays, and the line under it is today's "Below nisab on the hawl anniversary of %{date}." (`zakah.result.below_nisab`), not "Your hawl starts the day…", which would speak of that day as if it were today. It lasts until the job records the year, or longer while an account was never asked about (D5). The tool's `valued_on` already gives that date.

**The rest of today's card** (the net wealth and nisab line with its ask button, the bar, the "How this amount was calculated" popover, "Valued on" and "first year only") stays as today where a state's words don't replace it, with four changes:

- In `year_due` the net, the nisab and the popover are the headline year's own, from its record once it has one. Example A recorded and read on 2026-06-25 says $20,000.00 and "$20,000.00 × 2.5% = $500.00", not the running cycle's $30,000.00.
- The bar shows only when the net is below the nisab, and the ring is gone.
- `setup` shows none of them: there is nothing to value yet.
- `incomplete` has no popover. Today's shows whenever the running cycle's result is due or below nisab (`app/views/zakah/_summary_explanation.html.erb:6-7`), and in the case with none of the seven states (D1) that result is due while the card says it can't be worked out yet.

Replaced by a state's words, so gone: "Review N items", the reset line, the found-start lines and their link, "Above nisab since at least" (but in the reset's third ending), the two below-nisab sentences (but the one above, for a completed hawl), "Hawl completed and valued on", and the rate's own line.

**The blocker's way out.** "needs review" and "needs a gold weight" get **Leave it out** (D9), which replaces their "View account". Every other reason keeps today's action (`zakah_gap_action`, `app/helpers/zakah_helper.rb:59-66`). Five reasons have no action there and get one: `missing_debt_offset` opens the debts form, where that answer is given (`edit_zakah_debts_path`), and `hawl_history_limit`, `hawl_day_unknown`, `missing_anniversary` and `outside_calendar_range` open the start-date form, as today's card does when no start can be found (`app/views/zakah/_summary.html.erb:109-114`). A missing price has no action, and neither has `missing_amount`: nothing the user does brings either. The labels are **Leave it out**, and for the two forms today's own, **Review your debts** and **Confirm your hawl start date** (`config/locales/views/zakah/debts/en.yml:18`, `config/locales/views/zakah/hawl/en.yml:23`). Their messages stop saying the estimate "stays incomplete while this account is ticked", since the button now says what to do (`config/locales/views/zakah/en.yml:92-93`): "%{account} has no settled ruling in this madhab yet." and "%{account} is valued by its pure gold weight, which you can't enter yet."

`earlier_year_unknown` (D1, the case with none of the seven states) reads "The year due %{date} isn't worked out yet, so later years wait for it.", under `zakah.gaps`. It has no action in Batch 2. Batch 3 (3.2) gives it one, as the card's `incomplete` action. Where Recalculate is offered on that year, the action is **Recalculate**, which opens that year's dialog in the modal frame. Otherwise a paid year follows it, and the action is **Confirm your hawl start date**, the start-date form in the modal frame: a start confirmed after the unknown year frees the cycle (D12). Decided by the owner on 2026-12-14. Not picked: Batch 2 building it, whose AC97 gives it no action, while Recalculate's route is Batch 3's; or nobody building it.

`nisab_on_lost_anniversary` (`Zakah::Report`, nisab reached on a lost anniversary) reads "Your last hawl year ended today with nothing due. A new start can be found from %{date}.", under `zakah.gaps`, with the next day as its date. It belongs to the hawl step, as the walk's other gaps do. Batch 3 (3.2) builds it. Its way out, as the card's `incomplete` action, is **Recalculate** on the year that ended today, which opens that year's dialog in the modal frame. That year was valued earlier in the day, and walked again with the day's figures as they are now it can come out due. Recalculate is always offered on it: it is unpaid, and no row follows it. Left as it is, the next day's visit finds the start, as before. Decided by the owner on 2026-12-14, from PR #71's review note Q1. Not picked: the card as PR #71 left it for that day, "-$405.00 below nisab" in the run; a start found on the lost anniversary itself, which the walk rules out (`project.md` D6); or building it on PR #71, where the blocker would have had no way out.

**The ask button** asks by state, under `zakah.ask`:

| State | Question |
|---|---|
| `setup` | How do I set up my zakah? |
| `below_nisab` | How is my nisab calculated, and how close am I to reaching it? (today's `nisab`) |
| `start_found` | What does reaching nisab on this date mean for my zakah? |
| `hawl_running` | What happens when my hawl ends? |
| `year_due` | How was my zakah for the year due %{date} worked out? (`%{date}` is the headline year's anniversary, as `zakah_date` gives it; why, under The assistant's tool) |
| `reset` | Why did my hawl start again? With no new start date found: Why does my hawl year no longer count? (`reset_broken`) |
| `incomplete` | today's `gap`: "%{message} How does this affect my zakah estimate, and what can I do about it?" |

### Paying and correcting

| Where | Words |
|---|---|
| Mark paid dialog | Title: Mark %{date} as paid. Body: %{amount} for the zakah year that ended on %{date}. Field: Date paid (today by default). Button: Mark as paid |
| Its errors | The date paid can't be after today. / This year's amount is now %{amount}. Check it, then mark it as paid. / This year can't be worked out yet, so it can't be marked as paid. %{reason} |
| Undo's confirm | Title: Undo this payment? Body: The year due %{date} will show as unpaid again. Button: Undo payment |
| Recalculate | Button: Recalculate. Preview title: Recalculate with your answers today. A year: %{date}: %{before} → %{after}. A removed year: %{date}: removed, because the hawl broke on %{on}, or: removed, because nothing was due on %{prior}, or: removed, because %{prior} can't be worked out yet. Button: Save these results |
| Recalculate, when no year's outcome or amount changes | Every year's start and record are as stored too: Nothing changes. No button. A start or a record differs: The results stay the same, but what counted for them has changed. Button: Save these results |
| A preview's lines, Recalculate's and a corrected start's | Dates are in the family's date format, without the Hijri date, as the Mark paid dialog's are. %{before} and %{after} are the amount for a due year, and the history's status for the others: Nothing due; Not worked out yet. A year that stays the same, listed beside one that changes, has its line with both sides equal. A year a corrected start adds: %{date}: new, %{after}. A row a corrected start replaces: %{date}: removed, because your zakah years now count from %{start} |
| Recalculate's waits, in place of the preview and with no Save | Prices for these years are still coming in. Try again in a few minutes. / Choose for these accounts first: %{names}. **Review accounts** |
| Preview out of date | Something changed since you opened this. Check the new results. |
| Notice after Recalculate saves | Recalculated years saved. |
| History statuses (`zakah.history.status`) | Due; Paid on %{date}; Nothing due; Not worked out yet. A provisional year whose outcome is known adds: Not recorded yet |
| An unknown year that Recalculate is offered on | %{reason} Fixed this? **Recalculate** |
| History record | What counted (a disclosure with the record). No record: No record of what counted for this year. Unchecked days, on a year that was worked out: %{count} of %{total} days couldn't be checked. |

### The start-date form

Under `zakah.hawl.edit` (`config/locales/views/zakah/hawl/en.yml`):

| Where | Words |
|---|---|
| Field | Start of your current zakah year |
| Description | The day your current hawl began. Zakah is due one Hijri year later. |
| The question | What does this date mean for the zakah years that have already ended? |
| I already paid those years | Your zakah year starts on %{date}, its latest anniversary. Nothing earlier is recorded. Where the date has no anniversary yet: Your zakah year starts on %{date}. Nothing earlier is recorded. |
| Correct my original date | See which years change before anything is saved. |
| Start a new hawl | Your recorded years stay as they are. |
| The correction's preview | The lines of Recalculate's preview (Paying and correcting), and its button: Save these results. Where no row changes: No recorded year changes. The start still does |
| Refused: before a recorded year | Choose a date after %{date}, your latest recorded anniversary, or choose "Correct my original date". |
| Refused: a paid year in the way | The year due %{date} is marked as paid. Undo that payment before you correct the date. |
| Waiting for prices | Prices for these years are still coming in. Try again in a few minutes. Your date hasn't changed. (The form waits only while an import runs, when `Zakah::PriceHistory::Status` has no `retry_at`, `app/models/zakah/price_history.rb:139-147`; the import's pending mark lasts 15 minutes at most, `:5`.) |
| Waiting for answers | Choose for these accounts first: %{names}. Your date hasn't changed. **Review accounts** |
| Hint, shown only while the start can be removed | Leave it empty to remove your date. |
| An empty date once a zakah year has ended | A zakah year has already ended, so your start date can't be removed. Choose a date. |
| Notices | A date saved with no question, and "Start a new hawl": Hawl start date saved. "I already paid those years": Your zakah year starts on %{date}. "Correct my original date": Hawl start date corrected. An emptied date: Hawl start date removed. |

### Elsewhere

- **The hawl rule's text** replaces `zakah.hawl.explanation` with one per break rule: `any_day`: "Hawl: one full Hijri year in which your wealth never falls below the nisab." `at_ends`: "Hawl: one full Hijri year. Your wealth must reach the nisab when it starts and when it ends; a dip in between doesn't break it, losing all of it does." (`config/locales/views/zakah/en.yml`, `rule_notes.hawl_break.at_ends`, already says the second.)
- **The madhab dialog** has "Change my madhab" as its link. Its presets are the four names in `zakah.madhabs.names`; its save button stays. Today its title is "Your own rules" and it requires a name (`config/locales/views/zakah/en.yml:21-47`, `app/views/zakah/custom_madhabs/edit.html.erb:12`). It becomes:
  - The title is "Your madhab", with today's description.
  - "Start from" shows the stored madhab selected, and nothing selected when the user's own rules are stored.
  - The name field stays, labelled "Name for your own rules", and is no longer required. It is used only when the three choices match no madhab; left empty, the rules are called "My rules", as today.
  - The notice is "Madhab saved." when a madhab is stored and "Your rules are saved." when not. Both exist today.
- **Preferences,** once the toggle is on: a link, "Open the Zakah page", to `zakah_path`, under `zakah.preference`.
- **The phone drawer:** the entry is `zakah_nav_item`'s, with its label and gate (`app/helpers/application_helper.rb:193`).

## Failure modes and invariants

`project.md`'s invariants and failure modes hold as written there. This section adds Journey's, and settles the row `project.md` left to Journey: a change of the hawl start. Three points settle what the sections above leave open: missing prices, the job's re-check of an `unknown` row, and how long the job holds the lock. The owner agreed all three on 2026-12-13.

What always holds:

- Only `Zakah::YearRecorder` creates a year's row, changes its outcome, amount, start or record, or removes it. `paid_on` changes only by Mark paid and Undo.
- A row is removed only when the user confirms a preview that showed it removed: Recalculate, or "Correct my original date". The job never removes one.
- A paid year changes only by Undo, which clears `paid_on` and keeps the rest (`project.md`). Recalculate and a corrected start refuse while a paid year is in their way. Their apply locks the year rows before it checks, so a payment in flight is seen (Contracts, `Zakah::YearRecorder`).
- Every write the recorder makes holds the lock on the user's `zakah_settings` row. A change to several rows (Recalculate, "Correct my original date", "Start a new hawl") is one transaction: all of it is saved, or none.
- The page and the assistant's tool never take the lock and never wait for it. A read during recording sees a year as provisional or as recorded, never half-written. A read during a change of the start can pair the old start with the new rows (below).
- The recorder never records past a year with no row, or past one whose outcome is `unknown`, unless the user's confirmed start is later than that `unknown` year's anniversary (D12). Rows saved before this round can already sit past one (below).
- A preview is applied only if a fresh one, worked out under the lock, has the same digest.
- A zakah answer (the accounts form, the debts form, the madhab dialog) is saved under the same lock, so it is never older than a row the recorder wrote from the answer before it (Contracts, `needs_recording?`).
- Mark paid marks the amount the dialog showed, or nothing.

| Situation | Behaviour |
|---|---|
| The page is opened again while the job is queued or running | Not queued again: the job's cache key is held until it ends, and expires after 15 minutes if it dies (Contracts). A job still waiting in the queue after those 15 minutes can be followed by a second (next row). |
| How often the job runs | One per user at a time (normally: a second can follow a job that waited more than 15 minutes in the queue, and finds nothing to do), and only when `needs_recording?` is true; never on a timer. For each completed year it runs at most twice while prices come in normally: once to ask for the import, once to record. While a row stays `unknown`, once more per change to the zakah answers (and, like a year with no row, not while its prices are importing or an account was never asked about). While prices stay missing after an import, at most once per 6 hours of visits (next row). |
| A year's import has run and some days still have no price | The job doesn't record the year. `needs_recording?` treats the wait before the next import (`RETRY_AFTER`, 6 hours, `app/models/zakah/price_history.rb:7`, `:37-38`) as pending, so a visit queues the job again only after it. The user's own requests (Mark paid, Recalculate, the start-date form) record anyway, counting those days as unchecked, as days with no balance history already are (D4). While an import is running, all of them wait. Without this, a year whose prices the provider can't give is never recorded and can never be paid, and the job is queued on every visit. |
| An `unknown` row saved before this round, with a paid year after it | The old rollover saved incomplete years and walked on from them (`app/models/zakah/report.rb:21-25`, `:94`), so a paid year can follow one. Recalculate isn't offered on it, because a paid year follows, so only a change to the zakah answers re-checks it (`needs_recording?`'s second condition). Accepted. |
| The job re-checks an `unknown` row | It changes the row only when the walk now gives an outcome it may set: `due` with its amount, or `nothing_due` when no row follows from it (Design, "Paying, undoing, recalculating"). A broken hawl, or `nothing_due` with a row that follows from it, leaves the row `unknown` and touches its `updated_at`. Where Recalculate is offered, its preview shows the break and what it removes. The re-check walks the year from the row's own `start_on`. A row saved before this round has none and is walked with `saved_before:`; if that walk doesn't end on the row's anniversary, because the user's start has moved since, the row stays `unknown` and is touched. |
| The start is changed while a completed year has no row yet | Batch 3's form asks first (D7). Until Batch 3 is merged the form is today's and the year is dropped (Batches, Batch 1). |
| The start is cleared while a completed year has no row yet | From Batch 3 an empty date saves nothing once a zakah year has ended, and the form says the start can't be removed (Design, The start-date form; Batch 3, choice 2). Until then the year is dropped, as above. |
| The date found is on or before the latest recorded anniversary | The card's Confirm sends "Correct my original date", so the user sees the correction's preview and saves it (Design, The start-date form). There are two cases: the newest row is `unknown` and its year's walk now breaks, or the start was cleared before Batch 3 with years on record. In the second, a paid year on or after the date found refuses it with "The year due %{date} is marked as paid. Undo that payment before you correct the date." until that payment is undone. Accepted by the owner on 2026-12-14. |
| An answer is saved while the recorder walks a year | It waits for the lock, then saves, so its `updated_at` is later than the year's row. If the row was recorded `unknown` from the old answer, the next visit queues its re-check (Contracts, `needs_recording?`). |
| The job records a newer year between the card and the ask button's question | The question names the year the card showed. The tool's `due_year` is the newer one, and the year asked about is in `years` without its record. Accepted (Contracts, The assistant's tool). |
| A year is recorded between an exchange-rate import and the balance rebuild that import starts | It holds the balance from before the rebuild. Accepted (D4, Cost): Recalculate corrects an unpaid year. |
| A year is recorded with nothing due on its anniversary, and wealth is back at nisab that same day (a deposit synced, or an account ticked) | The row keeps what the day held when it was recorded. From Batch 3 the card is `incomplete`: it says a new start can be found from the next day and offers Recalculate on that year, which values the day as it is now (Contracts, `Zakah::Report`, nisab reached on a lost anniversary). Left alone, the next day's visit finds the start. Until Batch 3 the card says "below nisab" with a negative amount for the rest of that day. |
| A request needs the lock while the job holds it | It waits. The job takes the lock one year at a time, so a request waits for one year's walk at most. |
| Mark paid on a year the job is recording | The request waits for the lock, then finds the row. If the amount is the one the dialog showed, the year is marked paid. If not, the dialog shows again with the new amount and nothing is marked. |
| Mark paid sent twice (a double click, two tabs) | The second finds the year paid and changes nothing; the first date stays. To change the date, the user undoes the payment and marks it again. |
| Mark paid with a date after today in the family's time zone | Refused: "The date paid can't be after today." |
| Mark paid with a date before the anniversary | Taken. Accepted: `paid_on` has no earliest date (Contracts), and paying in advance is an Extras feature, not a check here. |
| Mark paid on a year that can't be paid | An anniversary that isn't a completed year: 404. An `unknown` year: "This year can't be worked out yet, so it can't be marked as paid." with the reason. A `nothing_due` year, which has no pay button: 404, as Recalculate answers for a year it isn't offered on. Undo on an unpaid year changes nothing. |
| Two tabs confirm the same Recalculate or corrected start | The second's digest no longer matches, so it shows the new preview ("Something changed since you opened this"), usually "Nothing changes". A corrected start replaces rows with new ones, so the second's digest differs there too: it names the rows' ids (Contracts, `Zakah::YearRecorder`). If the first Recalculate removed the year the second was opened for, the second answers 404, as for any year Recalculate isn't offered on (Contracts, Routes). |
| The page is read while a corrected start or a new hawl is saved | The report reads the setting, then the rows (`app/models/zakah/report.rb:9`, `:52`). Under PostgreSQL's Read Committed, each query sees what was committed when it ran, so one read can pair the old start with the new rows. In AC137's correction, the year it removed is then shown as provisional. Accepted: the next read is right, and nothing is written from it. The job, Mark paid and the form work again from a read under the lock, and Mark paid on a year that is gone answers 404. |
| A later year is marked paid between a Recalculate preview and its confirm | Recalculate is no longer offered, so the confirm answers 404 (Contracts). Accepted: it takes two tabs racing. |
| The background worker isn't running | `project.md`'s row holds. A provisional year is always inside its headline time (D2), so it leads the card until the user pays it or starts a new hawl. If the year's prices are missing, Mark paid records it once the import's 15-minute pending mark has run out, with those days unchecked (Contracts, `Zakah::YearRecorder`). |
| The start-date form can't settle a year it needs | Nothing is saved. The form says why: when to retry for prices, or which accounts to choose for (Contracts). |
| The user changes the hawl start (`project.md`'s open row) | Settled by D7. Nothing at or before the latest recorded anniversary changes unless the user confirms "Correct my original date", and a paid year in the way refuses it. |
| Zakah is turned off while the job is queued | The job records anyway. A year is valued as of its anniversary whenever the job runs, and turning zakah off keeps the user's rows. |
| The user is deleted while the job is queued | The job is discarded (`app/jobs/application_job.rb:17`); the rows went with the user (`app/models/user.rb:46`). |
| The family's primary currency changes after a year is recorded | The row keeps its amount and currency. The running cycle and later years use the new one, and so does a provisional year until it is recorded. |
| A row saved before this round | It keeps its amount and paid mark. `start_on` is null and the record empty, so the page says "No record of what counted". An unpaid one is a line on the card, never its headline, however recent its `created_at` (D2). Recalculate, on an unpaid one, writes its start and record. A paid one never gains a record. |
| The migration is rolled back | `paid_at` is rebuilt from `paid_on`; `start_on`, `outcome` and every record are dropped. Accepted: rolling back gives up this round's records. |

## Assumptions

Checked on 2026-12-12, before the design, on the code at `c62d1dd3f`. The reproductions are one throwaway test file, run in the dev container: 6 runs, 20 assertions, no failures. The phone check is a throwaway system test in headless Chrome at 390 x 844. Both files, their output and the screenshots are kept outside the repo, in the owner's `journey-design/` folder.

- **Money moved into an account the user was never asked about resets the hawl.** Checking holds 10,000 from a confirmed start, and on one day 9,800 moves to a new, unticked account. The report says the hawl reset that day, net 200 against a nisab of 595, and the status is below nisab. With the new account ticked, the same data gives no reset and a running hawl on 10,000.
- **A truthful old start date saves a year for each anniversary, and the older ones can't be paid.** A start four years back, on an account whose history in Sure starts 90 days ago: one read with `roll_over` saved four years. The three older ones have no amount and `mark_paid` returns false.
- **A year can be recorded as due though most of its days couldn't be valued.** The fourth year of that case was recorded as due, 250, with a history that covers its last 31 days only. A day that can't be valued never breaks the hawl (`app/models/zakah/hawl.rb:123-127`).
- **A drop below nisab in a year older than the price window isn't seen.** This is the audit's finding, and the one `project.md` asks about recording several past years in one run. A confirmed start two and a half years back, with a month at 100 inside the first year. With gold and silver prices stored as the page's import asks for them, the last year and the old anniversary only (`app/models/zakah/price_history.rb:50-63`), both completed years were recorded as due and no reset was reported. With a price stored for every day, the same data gives a reset on the day of the drop and no recorded year.
- **A start date before the latest saved year is saved and ignored.** The form's save returned true and stored the date, and the walk still started at the saved year's anniversary.
- **A recorded year can be worked out again while its row exists,** two years back too: `Zakah::Hawl.new(user, saved_before:)` gave the older of two saved years its own start, its anniversary and the amount in its row (`app/models/zakah/hawl.rb:43-48`). Open question 1 leaned on this. It holds only while the user's stored start is on or before that year's: the walk takes the later of the stored start and the row before (`:57`). Read from the code in the spec review of 2026-12-13, not run.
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
- **Sure's importer skips an older year after a recent one, unless asked with `clear_cache: true`.** Checked on 2026-12-13 with a throwaway script in the dev container, a stand-in provider and a rolled-back transaction (the owner's `journey-design/assumptions/importer_clamp.rb` and `importer-clamp-output.txt`). After a year ending today was imported for a pair, a plain import of 2024-06-26 to 2025-06-16 made no call to the provider and stored nothing. With `clear_cache: true` it asked for 2024-06-21 to 2025-06-16 and stored all 356 days. Twelve Data sets no `max_history_days`, so the importer doesn't shorten the range (`app/models/provider/exchange_rate_concept.rb:85-87`).
- [ACK] That a Grow or Venture plan returns a full year of silver, older years included. Not checked: it needs the paid plan. Risk accepted by the owner on 2026-12-13, and the docs say a plan with silver is needed (PR #34). Checked by the recorder's test in the criteria: a year whose import leaves days with no price is not recorded by the job, and Mark paid records it with those days counted as unchecked.

Batch 4's split, checked on 2026-12-13 on the code at `c62d1dd3f`. The scan is a throwaway script run in the dev container; it and its output are in the owner's `journey-design/assumptions/` (`seam_scan.rb`, `seam-scan-output.txt`).

- **The seam list can be found without git.** Read from the folders 4.1 names, about 8,600 files in under a second, the scan finds the same 18 files with the same numbers as `git grep -ic zakah`: the 15 seams, `app/models/account.rb`, and the two Maliki migration files. Outside those folders, which the test doesn't read (4.1, Don't), no tracked file mentions zakah today: `git grep -il zakah` over the root's files and Sure's other folders finds nothing (spec review, at `0a1a08b64`). git doesn't run in the dev container from a worktree: `git ls-files` answers "fatal: not a git repository".
- **Nothing reads the two associations.** `zakah_account_settings` appears in `app/`, `lib/`, `config/` and `test/` only on the two `has_many` lines (`app/models/user.rb:45`, `app/models/account.rb:36`), and `ZakahAccountSetting` names no inverse (`app/models/zakah_account_setting.rb:11-12`).
- **Every rule in `project.md` D5 has a public method on Sure's side to compare with:** the ones 4.2's and 4.3's Read first name.
- **Batch 4 shares one file with Batch 1, the design docs' index.** Both create `docs/design-zakah/README.md`: Batch 1's branch already has it (`zakah/journey-batch-1`, `910fbaf49`, found in the spec review), though its sub-issues don't list it. Otherwise Batch 1's sub-issues list none of `app/models/user.rb`, `app/models/account.rb`, `test/models/zakah/rates_test.rb`, `test/models/zakah/net_wealth_test.rb` or `test/models/zakah_account_setting_test.rb`; the other files here are new. ADR-0012 and ADR-0013 follow Batch 1's ADR-0008 to -0011.

Batch 4's criteria, checked on 2026-12-13 on the same code. One throwaway test file runs every example of AC52 to AC59 through Sure's code and through zakah's, in the dev container: 7 runs, no errors. It and its output are in the owner's `journey-design/assumptions/` (`guard_examples_test.rb`, `guard-examples-output.txt`).

- **On every example, zakah's copy and Sure's rule give the same answer,** with the values the criteria state. So no guard is expected to fail on these cases when it is built.
- **A stored rate of zero can't exist:** the database refuses it (`chk_exchange_rates_rate_positive`, `db/schema.rb:833`). No criterion has that case.
- **A whole sync gives every row the guards need:** rows in two currencies after a currency change, and a provider's EUR holding kept on a linked account (4.3, Read first).
- **Destroying the fixture's member, then the shared account, removes their zakah answers today,** with the associations still there. AC46 keeps that true without them.
- **Found, and outside this batch:** on a linked account, a holding valued one to one on the anchor's day moves every earlier row by the same amount, and zakah names no gap on those days. The linked brokerage's 100 EUR of cash alone, with a deposit of 50 on the 15th and no rate stored: zakah gives 900 for the 18th with no gap, and 880 for the same account built with 1.2 stored. Rule 3's copy checks a row against the holdings of its own date (`app/models/zakah/net_wealth.rb:211-217`), and the reverse calculator carries the anchor day's cash back (`app/models/balance/reverse_calculator.rb:6-10`). No guard of this batch covers it, because zakah copies no rule for it. Put to the owner on 2026-12-13 with a recommendation he didn't take up, so it stands: 4.3's design doc records it as a known limit, and nothing in this batch fixes it.

Found in the spec review of Batch 4, checked on 2026-12-13 at `0a1a08b64` (the same app code) with a throwaway test in the dev container, kept with its output in the owner's `journey-design/assumptions/` (`batch4_review_rule1_2_test.rb`, `batch4-review-rule1-2-output.txt`), set up as AC54 (USD investment account, opening anchor on 1 June, 3 units on the 10th, synced, no provider):

- **AC53's split example agrees today, and the guard catches the change.** A EUR entry on the 3rd with its own rate 0, split in two: Sure keeps the two parts and drops none, and zakah gives no date. With `.excluding_split_parents` taken out of `Balance::SyncCache#entries_scope` (`app/models/balance/sync_cache.rb:144`), Sure drops the parent and zakah still gives no date.
- **Rule 2's copy differs from Sure in two cases, outside AC54's examples.** The owner decided on 2026-12-13: an issue of its own fixes both, in Journey and outside its batches (#49), after 4.2. This batch changes no zakah code, so 4.3's design doc records them as known limits, with that issue, until it is merged.
  - A price Sure uses that zakah doesn't check. A trade of 3 units at no price, labelled Transfer or Buy, takes the nearest stored price of the security, including the latest one before the account's history (`app/models/holding/portfolio_cache.rb:319-321`, `:399-402`, `:441-447`). With only 200 EUR stored on 20 May and no rate, `get_price` for the 10th is 200 and the holding is 600, but zakah gives no date: the trade is in USD, and the price is before the first balance row (`app/models/zakah/net_wealth/missing_rates.rb:43-49`, `:66`). With that price on the 12th instead, Sure values the 10th at 200 unconverted and zakah's date is the 12th.
  - A trade price Sure doesn't use that zakah does. A stored security price outranks a trade's on its date (`app/models/holding/portfolio_cache.rb:298-302`). A EUR purchase at 200 with its own rate of 1.1, a USD price of 200 stored for the 10th, and no rate: `get_price` is the USD price, but zakah gives the 10th, because it checks every foreign trade with units (`app/models/zakah/net_wealth/missing_rates.rb:43-49`). The estimate is then incomplete where Sure's figure is right.

## Open questions

None. The six that step 1 left are answered in Decisions: correcting a recorded year (D6), how long a due year leads (D2), waiting for accounts never asked about (D5), how a phone reaches the page (D10), what the row holds (D3), and days that couldn't be valued (D4).

## Batches

Five batches, one PR each.

**Sequence:** Batches 2 and 3 wait for Batch 1: the card's states read the recorded years, and Recalculate is part of the recorder. Batch 3 also waits for Batch 2 to be merged, and is built on it (the owner, 2026-12-14). 3.2 gives the card's `earlier_year_unknown` blocker, which Batch 2 adds, its way out, and 3.5 changes the card's Confirm, which Batch 2 moves there. The cost: Batch 3's build can't start until Batch 2's PR is merged. The two share the two zakah locale files and `config/routes.rb`. Batch 4 waits for none and can run alongside any of them. `project.md` D3's test pins how many lines of each listed file mention zakah, and Batches 1 and 2 change some of those numbers (`db/schema.rb` gains the three `chk_zakah_years_*` constraints, the layout gains the drawer entry), so whichever of them merges after Batch 4 updates its number, and if Batch 4 merges after one of them, 4.1 pins the numbers it finds then. Batches 1 and 4 both create `docs/design-zakah/README.md`, the design docs' index (ADR-0000), each with a line for its own design doc: the second to merge rebases and keeps one index with both lines. Batch 4 removes `User#zakah_account_settings` and `Account#zakah_account_settings`, which nothing reads today (`project.md`, Design), so no other batch starts to read them. Batch 5 waits for Batches 1, 2 and 3: it polishes and records the page they build.

**Every sub-issue's Check** runs in the dev container from the sub-issue's worktree (`AGENTS.md`): `bin/rails test` on the files it names, with `PARALLEL_WORKERS=4`; `bin/rubocop` on its Ruby files; `bundle exec erb_lint` on its ERB files.

### Batch 1: A completed year is recorded once, with what counted, and paid on a date

- **Status:** Merged
- **Parent issue:** #35
- **Planned at:** `c62d1dd3f` (`main`; the spec branch changes no app code)
- **Order:** 1.1 and 1.2 in parallel. Then 1.3, which needs only 1.1. Then 1.4, 1.5 and 1.6, in turn.

Once merged, opening the page writes nothing. A completed year is recorded by a job the page queues, in one place, with its outcome and what counted. The history list shows each year's status, its record and its unchecked days, and a year not recorded yet. Mark paid asks for the date paid, and Undo asks first.

It builds J2 except the tool and the ask button, J3 except correcting a recorded year, D3, D4 and D5, the queueing half of D2, `project.md` D6 except Recalculate and the start-date form, and the "never writes" half of `project.md` D4.

Until Batch 2 is merged, the card shows the running cycle only: a due year is in the history list with its pay button, no longer on the card, because `last_year` goes with the rollover.

Until Batch 3 is merged, the start-date form is today's: saving another start, or clearing it, while a completed year isn't recorded yet drops that year (`app/controllers/zakah/hawl_controller.rb:9-14`, `app/models/zakah_setting.rb:25-29`). Today the page's GET saves the year before the user can reach the form. In this batch a job saves it a moment later, or not until the accounts never asked about are answered. Accepted for the days between the two batches.

#### Criteria

Agreed by the owner on 2026-12-13, with the four points they settled: what `days.total` counts (Contracts, the record), the running cycle while the newest row is `unknown` (Contracts, `Zakah::Report`), a payment posted for a `nothing_due` year (Failure modes), and 1.4 filling `left_out`. The spec review changed Example F and AC8, and added cases to AC15, AC22, AC28, AC30 and AC33, agreed by the owner on 2026-12-13.

**The examples** the criteria use. Dates are in the family's time zone and amounts in USD. Unless an example says otherwise, gold is 100 a gram and silver 1 a gram on every day, so the nisab is 595; the madhab is Maliki; and every visible account has an answer in the accounts form.

- **A, one year.** `seed_anniversary_example` (`test/support/zakah_walk_test_helper.rb:27-32`) with its start confirmed. Checking Account holds 10,000 from the start, 2025-06-26, 20,000 on the anniversary, 2026-06-16, and 30,000 from the day after. Today is 2026-06-17. The year is due 500.00 (2.5% of 20,000) and has 355 days, 2025-06-27 to 2026-06-16.
- **B, two years.** A, opened on 2027-06-07. A second year ended on 2027-06-06: 750.00 (2.5% of 30,000), counted from 2026-06-16.
- **C, nothing due.** The Hanafi case of `test/models/zakah/hawl_test.rb:266-278`: start 2025-06-26 confirmed with 1,000, 1,200 from 2025-06-29, and 400 from the anniversary, 2026-06-16.
- **D, an account never asked about.** A, plus "New savings" with 5,000 from 2026-01-10 and no `zakah_account_settings` row. Without it the year is 500.00; with it ticked, 625.00 (2.5% of 25,000).
- **E, a hidden drop** (Assumptions; R3 in the owner's `journey-design/journey_repro_test.rb`). Start 2025-06-26 confirmed, 10,000 throughout except 100 from 2025-10-01 to 2025-10-30. Today is 2027-12-01. Prices are stored as a page load asks for them: the last year, and the days just before 2026-06-16.
- **F, prices the provider can't give.** A, with no silver price before 2025-07-22, where the provider's history begins, so the 25 days from 2025-06-27 to 2025-07-21 have none. The year's import has already run. The gap sits before the provider's first price because a real import can't leave one inside the year: Sure's importer carries the last price over a gap inside the range (D4's Cost).
- **G, a start older than the history** (R2). Start 2022-06-01 confirmed. Checking Account's history starts on 2026-03-19 with 10,000, not from a recorded zero. Today is 2026-06-17. The anniversaries passed are 2023-05-22, 2024-05-10, 2025-04-30 and 2026-04-19.
- **H, a late history.** A, but Checking Account's history starts on 2026-03-19, not from a recorded zero, so 265 of the year's 355 days have no balance.

The whole batch, from the user's side:

| # | Criterion | Checked by | Completed by |
|---|---|---|---|
| AC1 | **The first visit after an anniversary.** Example A, no row yet. `GET /zakah` changes no row of a zakah table and queues one `Zakah::RecordYearsJob`. The history lists the year that ended on 2026-06-16: $500.00, "Due", "Not recorded yet", Mark as paid. After the job has run, a second visit lists it without "Not recorded yet" and with What counted (Maliki, nisab $595.00, Checking Account $20,000.00), and queues nothing. One row exists. | `test/controllers/zakah_controller_test.rb`: two `GET /zakah`, the queued job performed between them | 1.5 |
| AC2 | **Paying on a date, and undoing.** Example A, recorded, opened on 2026-06-20. The dialog at `/zakah/years/2026-06-16/payment/new` names $500.00 and offers 2026-06-20 as the date paid. Posting `paid_on` 2026-06-18 makes the history say "Paid on" that date, with Undo and no Mark as paid. Undo's button asks "Undo this payment?" before it sends. After it the year is Due again, with the same amount and What counted, and the hawl's start and its confirmation haven't moved. | `test/controllers/zakah/payments_controller_test.rb`: the three payment routes, then `GET /zakah` | 1.6 |
| AC3 | **Paying when no job has run.** Example A, no row, nothing queued or performed. Posting the payment with `paid_on` 2026-06-17 and `expected_due` 500.00 records the year (due, 500.00, start 2025-06-26, with its record) and marks it paid on 2026-06-17, in that one request. | `payments_controller_test.rb`: `POST /zakah/years/2026-06-16/payment` | 1.6 |
| AC4 | **Coming back after two anniversaries.** Example B, no rows. The first visit lists only the year that ended on 2026-06-16, not recorded yet. After the job, the history lists 2027-06-06 at $750.00 above 2026-06-16 at $500.00, both Due, each with its own Mark as paid, and a further visit queues nothing. | `zakah_controller_test.rb`: `GET /zakah` and the job | 1.5 |
| AC5 | **A drop in an old year is found before the year is recorded.** Example E. The first visit's job writes no row and queues an import of gold and silver for every day of 2025-06-26 to 2026-06-16. With a price then stored for every day, the next visit writes no row and shows the hawl reset on 2025-10-01. Before this batch both years were saved as due (`repro-output.txt`, R3). | `zakah_controller_test.rb`: `GET /zakah` and the job, with the prices seeded in place of the provider | 1.5 |
| AC6 | **An account never asked about holds the year back.** Example D. A visit queues nothing, and the year stays "Not recorded yet" at $500.00. After the accounts form is saved with New savings ticked, the next visit queues the job, and the year is recorded at $625.00 with both accounts under What counted. | `zakah_controller_test.rb`: `GET /zakah`, `PATCH /zakah/accounts`, `GET /zakah` | 1.5 |
| AC7 | **Prices the provider can't give don't block paying.** This is the check Assumptions' silver `[ACK]` names. Example F. The job records nothing and the year stays "Not recorded yet", with Mark as paid. Marking it paid records it as due, $500.00, and the history then says "25 of 355 days couldn't be checked." | `test/models/zakah/year_recorder_test.rb` for the job's half; `payments_controller_test.rb` for the payment and the history | 1.6 |
| AC8 | **A start older than the account's history.** Example G. After the job, the history lists one year, 2023-05-22, "Not worked out yet", with no amount and no Mark as paid, and none of the three later anniversaries. Posting a payment for 2023-05-22 marks nothing and says "This year can't be worked out yet, so it can't be marked as paid." with the reason (the record's first gap: Checking Account's balance history starts on 2026-03-19 and not from a recorded zero). For 2024-05-10 it answers 404. Before this batch four years were saved and three couldn't be paid (R2). | `payments_controller_test.rb`: `GET /zakah` after the job, then the two posts | 1.6 |
| AC9 | **A year saved before this round.** A row with 500.00 USD, paid at 2026-06-17 02:30 UTC, in a family whose zone is America/New_York. After the migration the history shows $500.00, "Paid on" 2026-06-16 (that family's date, not UTC's) and "No record of what counted for this year." | `test/migrations/add_record_to_zakah_years_migration_test.rb` for the row; `test/views/zakah/history_test.rb` for the words | 1.6 |
| AC10 | **A year with nothing due.** Example C. After the job, the history lists 2026-06-16 as "Nothing due", with no amount and no Mark as paid. With 1,000 from 2026-06-20, a visit on 2026-06-25 offers 2026-06-20 as the start to confirm, and however often the page is opened no further year is recorded. | `zakah_controller_test.rb`: `GET /zakah` and the job | 1.5 |

Each sub-issue:

| # | Criterion | Checked by | Sub-issue |
|---|---|---|---|
| AC11 | The migration, on three rows saved before it: 500.00 USD paid at 2026-06-17 02:30 UTC (family in America/New_York), 250.00 USD unpaid, and one with no amount. Up: the first is `due` with `paid_on` 2026-06-16, the second `due` and unpaid, the third `unknown`. Amounts and currencies are as they were, `start_on` is null and `record` is `{}`. Down: the first row's `paid_at` is 2026-06-16 00:00 in America/New_York, and the four new columns are gone. | `add_record_to_zakah_years_migration_test.rb`: `migrate(:down)` and `migrate(:up)`, as `make_maliki_the_default_madhab_migration_test.rb` runs them | 1.1 |
| AC12 | The database refuses each of these, with the model's validations skipped: an `outcome` of "paid"; `due` with no amount; an amount on an `unknown` year; `paid_on` on a `nothing_due` year. | `test/models/zakah_year_test.rb`: `update_columns` raises `ActiveRecord::StatementInvalid` | 1.1 |
| AC13 | `ZakahYear`, for a `due` year of 500.00 in a family in America/New_York at 2026-06-18 02:00 UTC, which is 2026-06-17 there. `mark_paid(on: 2026-06-18)` returns false and marks nothing. `mark_paid(on: 2026-06-17)` sets `paid_on`, and a second `mark_paid(on: 2026-06-10)` leaves it at 2026-06-17. On an `unknown` or `nothing_due` year `mark_paid` returns false. `undo_payment` clears `paid_on` and nothing else. `status` is `:paid`, `:due`, `:nothing_due` or `:unknown`. `due` is still 500.00 USD after the family's currency changes to EUR. | `zakah_year_test.rb`: the model's public methods | 1.1 |
| AC14 | For Example A with no row, and for a user with no zakah rows at all: `GET /zakah` and a `get_zakah` call leave every row of `zakah_years`, `zakah_settings` and `zakah_account_settings` as it was. | `zakah_controller_test.rb` through `GET /zakah`; `test/models/assistant/function/get_zakah_test.rb` through `call` | 1.1 |
| AC15 | Asked for 2025-06-26 to 2026-06-16, with a ticked EUR account and no prices stored: one `Zakah::PriceHistoryImportJob` is queued for XAU, XAG and EUR to USD, each covering those dates with `clear_cache: true`, and the answer is `importing`. Asked again before it runs: nothing more is queued, and it is still `importing`. With a price on every day except 2025-12-01 to 2025-12-31 the import is still queued: the two end dates aren't enough. With a price on every day nothing is queued, and the answer has neither `importing` nor `retry_at`. With a ticked USD investment account whose last balance row before the range, on 2025-05-10, has a EUR holding, and no EUR to USD rate near that day: the import of EUR to USD for 2025-05-10 is queued too. | `test/models/zakah/price_history_test.rb`: the range import, with `assert_enqueued_with` | 1.2 |
| AC16 | After that import has run and the provider gave nothing: the answer has `retry_at` 6 hours after the first ask and isn't `importing`. Asking again before then queues nothing; after it, it queues again. | `price_history_test.rb`, the job performed with `ExchangeRate.import_provider_rates` stubbed | 1.2 |
| AC17 | Reading a range's status queues nothing and claims nothing. For a range never asked for, one whose import is pending, and one waiting to retry, it answers neither, `importing`, and `retry_at`. After the first of those reads, asking still queues the import. | `price_history_test.rb`: `assert_no_enqueued_jobs` around the read | 1.2 |
| AC18 | A page load imports what it did before: the existing tests of `import_if_missing` and of the job pass with no edit. | `price_history_test.rb` and `test/jobs/zakah/price_history_import_job_test.rb`, unchanged | 1.2 |
| AC19 | Example C with its year recorded as `nothing_due`, read on 2026-06-25 with 400 on every day since. The walk has no confirmed start, finds none, says wealth is below nisab today, and reports no reset. `zakah_settings` still holds the start 2025-06-26 and its confirmation. With the row deleted, the same read is again a completed year from 2025-06-26. With the row `due` instead, the next hawl starts on 2026-06-16, as today. | `test/models/zakah/hawl_test.rb`: `Zakah::Hawl#status` | 1.3 |
| AC20 | The same, with 1,000 from 2026-06-20: the start found is 2026-06-20. Today's finder passes over the low to a day before the anniversary (`project.md` D6). With 1,000 from 2026-06-17 instead, it is 2026-06-17: never the anniversary or a day before it. | `hawl_test.rb`: `Zakah::Hawl#status` | 1.3 |
| AC21 | After the user confirms 2026-06-20, the walk's confirmed start is 2026-06-20 and its anniversary 2027-06-10 (5 Muharram 1449). | `hawl_test.rb`: `Zakah::Hawl#status` | 1.3 |
| AC22 | Example A. Recording what is pending writes one row: `anniversary_on` 2026-06-16, `start_on` 2025-06-26, `due`, 500.00 USD, unpaid. Its record holds, as decimal strings: the rules `maliki`, with Maliki's three choices and the rate 0.025; the nisab 595, set by silver, with gold at 100 and silver at 1 a gram; a zakatable total of 20,000, debt deducted 0, surplus used 0 and net 20,000; one account line, Checking Account, `Depository`, `full_balance`, 20,000; nothing left out and no account never asked about; 355 days, 0 unchecked; and no gaps. A second run changes nothing. | `test/models/zakah/year_recorder_test.rb`: the recorder's "record what is pending" | 1.4 |
| AC23 | The record copies the answers of the day it is written. With the user's own rules, named "Family rules", `rules` holds `custom`, that name and their three choices. An unticked crypto account, "Coins" (its ruling is "review", `app/models/zakah/madhabs/base.rb:33`), is under `left_out`; an unticked savings account is not. | `year_recorder_test.rb` | 1.4 |
| AC24 | Example B. One run writes both rows, the older first: 2026-06-16 (start 2025-06-26, 500.00) and 2027-06-06 (start 2026-06-16, 750.00, net 30,000). | `year_recorder_test.rb` | 1.4 |
| AC25 | Waiting for prices. Example E: no row, it stops with `:prices_importing`, and the import of 2025-06-26 to 2026-06-16 is queued. With a price on every day: no row and nothing pending, because the hawl broke on 2025-10-01. Example F: no row, `:prices_importing` with its `retry_at`, and no second import queued. | `year_recorder_test.rb` | 1.4 |
| AC26 | Waiting for answers. Example D: no row, and it stops with `:never_asked`, naming New savings. Once New savings is ticked: 625.00, with both accounts in the record (20,000 and 5,000). Once it is answered and left unticked instead: 500.00, with Checking Account alone. | `year_recorder_test.rb` | 1.4 |
| AC27 | Example H. The year is recorded all the same: `due`, 500.00, 355 days, 265 unchecked. | `year_recorder_test.rb` | 1.4 |
| AC28 | Example G. One row, 2023-05-22, `unknown`, no amount, 355 of 355 days unchecked. Its record has a null net, a null value for Checking Account, and one gap: `before_history`, Checking Account, 2026-03-19. It stops with `:unknown`, naming that year, and writes no row for 2024-05-10, 2025-04-30 or 2026-04-19, on this run or the next. | `year_recorder_test.rb` | 1.4 |
| AC29 | Example C. One row, 2026-06-16, `nothing_due`, no amount, start 2025-06-26. Run again on 2027-07-01, more than a Hijri year later, it writes no second row. | `year_recorder_test.rb` | 1.4 |
| AC30 | Re-checking an unpaid `unknown` row at 2026-06-16. If the walk now gives 500.00 due (Example A), the row becomes `due` with the amount, `start_on` 2025-06-26 and its record, and keeps its `created_at`. If it is still unknown, only `updated_at` changes, and it moves forward. If it now gives nothing due (Example C), the row becomes `nothing_due` when no row follows it; with a row at 2027-06-06 after it, it stays `unknown`, its `updated_at` moves, and the later row is untouched. If the hawl now breaks inside the year (Example A with 100 from 2025-10-01 to 2025-10-30), it stays `unknown` and the row is still there. If the re-check stops for prices or for an account never asked about, the row's `updated_at` doesn't move. With the user's stored start since moved to 2026-08-01, the re-check still walks 2025-06-26 to 2026-06-16 and gives 500.00. | `year_recorder_test.rb` | 1.4 |
| AC31 | The family's zone decides the day. For a family in Pacific/Auckland, Example A run at 2026-06-15 13:00 UTC, which is 01:00 on the 16th there, records the year. Run at 11:00 UTC, 23:00 on the 15th there, it records nothing. | `year_recorder_test.rb`, called outside a request | 1.4 |
| AC32 | `Zakah::Report#years`. Example A with no row: one year, 2026-06-16, start 2025-06-26, `due`, $500.00, unpaid, provisional, no record. Recorded: the same, not provisional, with its record. Example B with no rows: 2026-06-16 alone. Example B with 2026-06-16 recorded: 2027-06-06, provisional at $750.00, then 2026-06-16. Example G once recorded: 2023-05-22 alone, nothing provisional after it, and the running cycle still on that year (`hawl.anniversary_on` is 2023-05-22). | `test/models/zakah/report_test.rb`: `Zakah::Report#years` and `#hawl` | 1.5 |
| AC33 | `needs_recording?` is true for Example A with no row. It is false once that year is recorded; for Example D; while the year's import is pending; and while its `retry_at` is ahead, becoming true again once that has passed. For an unpaid `unknown` row it is false until a `zakah_settings` or `zakah_account_settings` row is saved after the row's `updated_at`, true then, and false again once the job has re-checked the row and left it unknown. With such a newer answer it is still false while that year's import is pending, and while an account was never asked about. | `report_test.rb`: `Zakah::Report#needs_recording?` | 1.5 |
| AC34 | Queueing, with a `MemoryStore` cache. Example A: `GET /zakah` queues one job for the user, and a second GET before it runs queues none. A GET sent with `X-Sec-Purpose: prefetch` queues like any other. After the job has ended, whether it recorded, stopped for prices or raised, a visit that still needs recording queues again. A visit that doesn't need recording queues nothing. | `zakah_controller_test.rb` with `assert_enqueued_jobs`; `test/jobs/zakah/record_years_job_test.rb` for the key after the job | 1.5 |
| AC35 | `Zakah::RecordYearsJob.perform_now(user)` records Example A's year. It is on the `low_priority` queue. It records too when the user turned zakah off after it was queued. | `record_years_job_test.rb` | 1.5 |
| AC36 | The history list, drawn from the report's years. A due year: its amount, "Due", Mark as paid. Nothing due: "Nothing due", no amount, no button. Unknown: "Not worked out yet", no button. A provisional year whose outcome is known adds "Not recorded yet". A recorded year has What counted, showing its record: the madhab, the nisab, the net, and each account's name and value. That line stays after the account is deleted in Sure. An empty record says "No record of what counted for this year." Example H's year says "265 of 355 days couldn't be checked.", and a year with none unchecked has no such line. | `test/views/zakah/history_test.rb`: the `_history` partial given the report's years | 1.5 |
| AC37 | The payment routes name a year by its anniversary. For 2026-06-15 (no anniversary), "abc", a row's id, and an anniversary only another user has a year for, `new`, `create` and `destroy` answer 404 and change nothing. With zakah turned off they redirect to the dashboard, as every zakah route does. | `payments_controller_test.rb` | 1.6 |
| AC38 | The dialog, for Example A in a family in America/New_York at 2026-06-20 02:00 UTC: the title "Mark %{date} as paid" and the body "$500.00 for the zakah year that ended on %{date}", both with 2026-06-16; a Date paid field set to 2026-06-19, the family's today; and the button "Mark as paid". | `payments_controller_test.rb`: `GET /zakah/years/2026-06-16/payment/new` | 1.6 |
| AC39 | `create`, for Example A recorded. With `paid_on` 2026-06-17 and `expected_due` 500.00: paid on that date, then back to the page. With a `paid_on` after the family's today: "The date paid can't be after today.", nothing marked. With `expected_due` 400.00: "This year's amount is now $500.00. Check it, then mark it as paid.", nothing marked. Sent a second time with another date: the first date stays. With a `paid_on` before the anniversary, 2026-06-01: taken. On Example C's `nothing_due` year: 404, nothing marked. On an `unknown` year saved before this round, whose record is empty: "This year can't be worked out yet, so it can't be marked as paid." with no reason after it, nothing marked. | `payments_controller_test.rb`: `POST /zakah/years/:anniversary_on/payment` | 1.6 |
| AC40 | Paying a year not recorded yet. Example A with `expected_due` 400.00: the year is recorded at 500.00 and left unpaid, and the dialog shows the new amount. Example D with `expected_due` 500.00: recorded at 500.00 and paid, with New savings under `never_asked` in its record and Checking Account alone among its accounts. | `payments_controller_test.rb`; `year_recorder_test.rb` for the record | 1.6 |
| AC41 | Paying and prices. Example F: recorded as `due`, 500.00, 25 of 355 days unchecked, and paid. Example A with those prices missing and their import still pending: no row, nothing marked, and "This year can't be worked out yet, so it can't be marked as paid." with the reason, that prices are still coming in. | `payments_controller_test.rb`; `year_recorder_test.rb` for "record one year for payment" | 1.6 |
| AC42 | Undo. `DELETE` on a paid year clears `paid_on` and leaves its amount, outcome, start and record. On an unpaid year it changes nothing. The history's Undo button carries the confirmation "Undo this payment?", "The year due %{date} will show as unpaid again." and "Undo payment". A paid year says "Paid on" its date, a year saved before this round included. | `payments_controller_test.rb`: `DELETE /zakah/years/:anniversary_on/payment`; `history_test.rb` for the button and the words | 1.6 |

**Review only,** each with its reason:

- **The lock.** Every write of the recorder holds the lock on the user's `zakah_settings` row, the job one year at a time, and a request waits behind it (Failure modes). Showing it takes two database connections racing, which is slow and unreliable in this suite. The reviewer reads the recorder's entry points.
- **Only `Zakah::YearRecorder` writes a year's row, and the page and the tool never take the lock.** Both are absences across the code: the reviewer searches for writes to `zakah_years` and for the lock. AC14 covers the reads.
- **The setting "created first if missing".** No case reaches it in this batch: a completed year needs a confirmed start, and that is on the row.
- **The card until Batch 2.** It loses the `last_year` summary and shows the running cycle. Batch 2 redraws it, and its criteria cover it.
- **A user deleted while the job is queued.** `ApplicationJob` discards the job (`app/jobs/application_job.rb:17`), which is Sure's.
- **The payments controller before 1.6.** From 1.1 it marks paid with today's date, and from 1.5 it answers 404 for a year with no row, though that year's button shows. Both are replaced inside the batch, and AC3 covers the button once 1.6 is built.
- **The records:** ADR-0008 to ADR-0011 and `docs/design-zakah/completed-years.md`.

#### 1.1 The year's new columns, and the page stops writing (#36)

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
  - Two tests that confirm a start and then expect the page's GET to have saved the year and started the next hawl: `test/controllers/zakah_controller_test.rb` (`:426`, its lines `:452-458`) and `test/system/zakah_test.rb` (`:59-69`). After this sub-issue the hawl step still starts on 26.06.2025 and no year is listed, until 1.5 lists it as not recorded yet.
  - `test/controllers/zakah_controller_test.rb`, `test/models/assistant/function/get_zakah_test.rb` (change): opening the page and calling the tool write no zakah row.
  - `docs/adr-zakah/ADR-0008-*.md`, `docs/design-zakah/completed-years.md` (create)
- **Criteria:** AC11, AC12, AC13, AC14
- **Decisions built:** D3; `project.md` D4, the half that says the report never writes (Batch 2 moves the last readers onto it).
- **Records:** ADR-0008 for D3. Creates `docs/design-zakah/completed-years.md`: the row and the record's shape.
- **Check:** the tests named above, and every other test file with `zakah` in its path, since any of them may lean on the rollover. `test/system/zakah_test.rb` needs selenium (the hackathon folder's `AGENTS.md`).

#### 1.2 Prices for a whole past year (#37)

- **Needs:** none
- **Reserves:** none
- **Read first:** `Zakah::PriceHistory` (`app/models/zakah/price_history.rb`): `#import_if_missing` (`:31-39`), `#windows` (`:73-79`) and `#enqueue` (`:104-132`), the claims and the `Status` to reuse; `test/models/zakah/price_history_test.rb` for its cache setup.
- **Don't:** change what a page load imports today, the last 365 days and two dates of an older year (`:50-63`). The recorder asks for a past year; the page doesn't (D4).
- **Files:**
  - `app/models/zakah/price_history.rb` (change): import a given date range if missing, every day of gold, silver and the rates the user's accounts need, returning `Status` (Contracts, `Zakah::YearRecorder`); and read that range's `Status` without queueing, for `needs_recording?` (1.5). The rates are the ones `Zakah::NetWealth#rate_windows_between` names for the range, and one of them can be dated before it: a balance row carried into the range's first days checks its holdings' rate on the row's own date (`app/models/zakah/net_wealth/history.rb:52-55`, `:127`). Today's import covers such a date (`app/models/zakah/price_history.rb:58-60`), and the range's import and its `Status` do too. The range's imports carry `clear_cache: true` (D4); a page load's stay as they are.
  - `test/models/zakah/price_history_test.rb` (change)
- **Criteria:** AC15, AC16, AC17, AC18
- **Decisions built:** D4, the import.
- **Records:** none. 1.4 writes D4's ADR and documents the import.
- **Check:** `test/models/zakah/price_history_test.rb`, `test/jobs/zakah/price_history_import_job_test.rb`.

#### 1.3 The walk after a year with nothing due (#38)

- **Needs:** 1.1 (`outcome`)
- **Reserves:** none
- **Read first:** `Zakah::Hawl` (`app/models/zakah/hawl.rb`): `#saved_start_on` (`:54-58`), `#last_year_on` (`:94-100`) and `#discover_start` (`:134-156`); the Hanafi case at `test/models/zakah/hawl_test.rb:266-278`; `test/support/zakah_walk_test_helper.rb`.
- **Don't:** write `zakah_settings` to unconfirm the start. The walk works it out from the row, so removing the row (Batch 3) needs no second change.
- **Files:**
  - `app/models/zakah/hawl.rb` (change): a `nothing_due` row doesn't start the next year. While the latest one is on or after the confirmed start, the walk has no confirmed start, and the finder looks only at days after that anniversary (`project.md` D6, a year that completes with nothing due).
  - `test/models/zakah/hawl_test.rb` (change)
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC19, AC20, AC21
- **Decisions built:** `project.md` D6, a year with nothing due.
- **Records:** the design doc.
- **Check:** `test/models/zakah/hawl_test.rb`, `test/models/zakah/report_test.rb`.

#### 1.4 The year recorder (#39)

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
  - `app/models/zakah/year_recorder.rb` (create): "Record what is pending" (Contracts). The lock and the family's zone; the waits for prices, and the 6-hour rule after an import has run; the wait for answers; the walk; the row with its outcome, start, record and unchecked days, the record's `left_out` worked out by D9's rule (a record is fixed once written, so it can't wait for Batch 2's card line); the re-check of an unpaid `unknown` row; and the stop reasons `:prices_importing`, `:never_asked` and `:unknown`. The record's `gaps`, and `null` for an amount that couldn't be worked out.
  - `app/models/zakah/hawl.rb`, `test/models/zakah/hawl_test.rb` (change): `start_on:`, the start to walk from in place of the stored one (Contracts, `Zakah::YearRecorder`).
  - `test/models/zakah/year_recorder_test.rb` (create)
  - `docs/adr-zakah/ADR-0009-*.md`, `-0010-*.md`, `-0011-*.md` (create); `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC22 to AC31
- **Decisions built:** `project.md` D6, one service; D4; D5, the wait (Mark paid's exception is 1.6).
- **Records:** ADR-0009 for `project.md` D6, ADR-0010 for D4, ADR-0011 for D5; the design doc.
- **Check:** `test/models/zakah/year_recorder_test.rb`, `test/models/zakah/hawl_test.rb`.

#### 1.5 The report's years, and the job the page queues (#40)

- **Needs:** 1.4
- **Reserves:** none
- **Read first:** `Zakah::PriceHistory#enqueue` (`app/models/zakah/price_history.rb:104-132`), the `unless_exist` claim; `app/jobs/zakah/price_history_import_job.rb`, and its test's `MemoryStore` (`test/jobs/zakah/price_history_import_job_test.rb:10-11`).
- **Don't:**
  - Skip prefetch requests (D2).
  - Let the report write or take the lock (Failure modes).
  - Add `headline?` or `headline_year`: the card that reads them is Batch 2's.
- **Files:**
  - `app/models/zakah/report.rb` (change): `years` as `Zakah::Report::Year`, newest first, with the provisional year, stopping at an `unknown` row, with the running cycle staying on that year while it is the newest; `needs_recording?` (Contracts).
  - `app/models/zakah/report/year.rb` (create)
  - `app/jobs/zakah/record_years_job.rb` (create): Contracts, `Zakah::RecordYearsJob`.
  - `app/controllers/zakah_controller.rb` (change): queues it when `needs_recording?`, claiming the cache key.
  - `app/views/zakah/show.html.erb`, `app/views/zakah/_history.html.erb`, `config/locales/views/zakah/en.yml` (change): the history list reads the report's years. Each year's status, "Not recorded yet", what counted in a disclosure, "No record of what counted", and the unchecked days (Contracts, Paying and correcting). Mark as paid and Undo name the year by its anniversary, so a year with no row has its button.
  - `config/routes.rb` (change): years named by their anniversary, with `payment` `create` and `destroy` (Contracts, Routes). A provisional year has no row id for today's route to take (`:517-519`).
  - `app/controllers/zakah/payments_controller.rb`, `test/controllers/zakah/payments_controller_test.rb` (change): the row is found by its anniversary. A year with no row answers 404 until 1.6 records it.
  - `test/models/zakah/report_test.rb`, `test/controllers/zakah_controller_test.rb` (change); `test/jobs/zakah/record_years_job_test.rb`, `test/views/zakah/history_test.rb` (create)
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC32 to AC36; the batch's AC1, AC4, AC5, AC6 and AC10
- **Decisions built:** D2, the queueing (Batch 2 builds the 28 days and writes its ADR); `project.md` D4, the completed years as part of the report.
- **Records:** the design doc.
- **Check:** the five test files named above.

#### 1.6 Paying a year on a date (#41)

- **Needs:** 1.5
- **Reserves:** none
- **Read first:** `app/views/zakah/hawl/edit.html.erb`, a `DS::Dialog` form in the modal frame; `DS::Button`'s `confirm:` (`app/components/DS/button.rb:6-10`).
- **Don't:** make Mark paid wait for accounts never asked about (D5), or for prices once their import has run (D4).
- **Files:**
  - `config/routes.rb` (change): `payment` gains `new` (Contracts, Routes); 1.5 named the years by anniversary.
  - `app/controllers/zakah/payments_controller.rb` (change): the year found among the report's years by its anniversary, a provisional one included, or 404; `new` shows the dialog; `create` takes `paid_on` and `expected_due`; `destroy` undoes.
  - `app/views/zakah/payments/new.html.erb` (create)
  - `app/models/zakah/year_recorder.rb` (change): "Record one year for payment", with `never_asked` in the record.
  - `app/views/zakah/_history.html.erb`, `config/locales/views/zakah/en.yml` (change): Mark as paid opens the dialog, Undo asks first, and a paid year says "Paid on %{date}".
  - `test/controllers/zakah/payments_controller_test.rb`, `test/models/zakah/year_recorder_test.rb`, `test/views/zakah/history_test.rb` (change)
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC37 to AC42; the batch's AC2, AC3, AC7, AC8 and AC9
- **Decisions built:** `project.md` D6, Mark paid on a year with no row; D5, Mark paid's exception.
- **Records:** the design doc.
- **Check:** the three test files named above.

### Batch 2: The card leads with each state's answer

- **Status:** Merged
- **Parent issue:** #57
- **Planned at:** `dc5a4ec22` (`main`, with Batches 1 and 4 merged; the spec branch changes no app code)
- **Order:** 2.1 first. Then 2.2 and 2.3 in parallel: 2.3 needs 2.1, 2.2 shares `config/locales/views/zakah/en.yml` with 2.1, and the two share no file. Then 2.4, 2.5, 2.6 and 2.7, in turn: each changes the card's partial, the zakah locale file or the design doc of the one before.

Once merged, the card answers the question the user came with, in each of the seven states: what to do first, how far from nisab, the date found with Confirm, the days left, the amount due with its pay button, why the hawl started again, or the first thing that blocks the estimate with its way out. Under it the card says which madhab the numbers follow, how many accounts they count, which accounts were added since, and which were left out, and it lists every other unpaid year with its pay button. One dialog chooses a named madhab or the user's own rules. The assistant names the same state as the card. A phone reaches the page from the account drawer, and Preferences links to it once zakah is on.

It builds J1, the rest of J2 (the tool's state and days left, the ask button by state), J4 except the start-date form, and J5. D1, D2's 28 days, D8, D9, D10 and D11. The rest of `project.md` D4: the tool reads only the report, and the families estimate comes through it instead of the helper's own call (`app/helpers/zakah_helper.rb:197-200`). The 390 px system test of Assumptions' `[ACK]`.

Until Batch 3 is merged, "Use another date" opens today's start-date form, and an `unknown` year's line has no Recalculate: a year left `unknown` after its cause is fixed in Sure stays so until a zakah answer changes (below, the case with no state).

**The check before the split** (2026-12-13): PRs #50 and #51 were read, and the decisions, contracts and assumptions this batch relies on were checked against the code at `dc5a4ec22`. They hold, with one hole (next paragraph). What moved since the design was written:

- `Zakah::Report::Year` has `currency`, `status`, `paid?` and `money` beyond its contract, and no `created_at`, `headline?` or `headline_year` yet: 1.5 left them to this batch (PR #50; `app/models/zakah/report/year.rb:9`).
- The "never asked" query is written twice, in the report as a private yes or no and in the recorder as a list (`app/models/zakah/report.rb:59-61`, `app/models/zakah/year_recorder.rb:165-168`). D9's rule is in the recorder alone (`:218-223`).
- Line numbers: the families estimate is at `app/helpers/zakah_helper.rb:197-200`, `zakah_gap_action` at `:59-68`, the two old madhab routes at `config/routes.rb:515-516`, and the tool's own query at `app/models/assistant/function/get_zakah.rb:71-82`.
- The seam test pins `app/views/layouts/application.html.erb` at 1 line, `app/helpers/application_helper.rb` at 6 and `config/routes.rb` at 3 (`test/architecture/zakah_seams_test.rb:10-17`). 2.2's route change keeps the 3, because neither line it touches mentions zakah. 2.7 changes the layout's number.

**One case has none of D1's seven states. Agreed by the owner on 2026-12-13.** While a row is `unknown`, no provisional year is listed (`app/models/zakah/report.rb:79-80`; PR #50, "Review notes applied", A1). If the running cycle has completed and its result is due, the card has an amount and no year to lead with, so `year_due` doesn't apply, and neither does any other state. Two ways lead there, both run on 2026-12-13 (the owner's `journey-design/assumptions/batch2_unknown_state_test.rb` and `batch2-unknown-state-output.txt`):

- **With rows this round's code writes.** Example G: the recorder saves 2023-05-22 as `unknown`, because Checking Account's history starts later. The user then fixes that history in Sure. The running cycle stays on that year (Contracts, `Zakah::Report`) and its walk now gives $250.00 due, but the row is still `unknown`, and nothing queues a re-check: `needs_recording?` is false, since a fix made in Sure is Recalculate's to pick up (Contracts), and Recalculate is Batch 3's.
- **With a row saved before this round.** A row saved `unknown` with a paid year after it (Failure modes names the case): the cycle after the paid year completes with $750.00 due, and no year is listed for it (`test/models/zakah/report_test.rb:116`).

So the first way needs no old data, and removing the team round's rows wouldn't close it. In both, the state is `incomplete`, and `blocker` is a new gap, `earlier_year_unknown`, dated with the anniversary of the oldest unknown year, the one the recorder stops at: "The year due %{date} isn't worked out yet, so later years wait for it." It has no action in this batch; where Batch 3 offers Recalculate on that year, that is its way out. Not picked: an eighth state; or listing the completed cycle as a provisional year, which would let Mark paid record past an unknown year (Failure modes, what always holds). 2.1 builds it. It is written into D1 and Contracts (`Zakah::Report`, and the blocker's way out).

**Choices the split made,** beyond what steps 1 and 2 settled. The owner agreed all of them on 2026-12-13:

- **The families estimate is `Zakah::Report#family_food`:** the estimate for the headline year's amount on its anniversary, in `year_due`, and nil in every other state. `zakah_family_food` goes from the helper. Today it is worked out from the running cycle's result (`app/helpers/zakah_helper.rb:198-200`), which in `year_due` can be another year than the one the card leads with.
- **The date found is confirmed in one place, the card.** Today "Confirm this date" is a button inside step 5, Hawl (`app/views/zakah/_hawl.html.erb:67-70`), and the card only links down to it (`app/views/zakah/_summary.html.erb:104`). J1 puts Confirm in the card. What the split chose is what becomes of step 5's own button: it goes. Kept, there would be two buttons for one action, and step 5's would still confirm a start after a reset while accounts were never asked about, the one moment the card holds Confirm back (Contracts, a reset with accounts never asked about). Step 5 keeps the date found, the anniversary it gives and its link to the start-date form. Not picked: keeping the button and hiding it by the card's rule, which is one rule written in two views.
- **"Never asked" and D9's "left out" are each written once,** where the report and the recorder both call them. 2.1 moves the recorder's two methods; where they live is the builder's.
- **`Zakah::Calculator.due_amount` becomes public,** for `amount_so_far`: it is the one place the rate and its rounding are applied (`app/models/zakah/calculator.rb:80-83`, `:138`). `result` still projects nothing before the anniversary (`:55-68`).
- **Records.** ADR-0014 for D1, ADR-0015 for D2, ADR-0016 for D8, ADR-0017 for D9. D10 and D11 get no ADR: the drawer entry is a row of `docs/design-zakah/zakah-in-sure.md`'s seam list, and both are described in the new `docs/design-zakah/the-card.md`. `docs/zakah-rules.md` and `docs/onboarding/zakah.md` lose "desktop only" and describe the one dialog (`docs/zakah-rules.md:96`, `:108`, `:154`; `docs/onboarding/zakah.md:12`, `:20`). PR #54's stub for Batch 5 proposes removing the same "desktop only" line: 2.7 removes it, as the sub-issue that makes it untrue, so Batch 5's design drops it from its list.
- **The tests of the drawer entry and the Preferences link go in files with `zakah` in their path,** so the numbers the seam test pins for Sure's own test files don't move (`test/controllers/settings/preferences_controller_test.rb` is pinned at 22).
- **Approved before the build:** the batch changes what a user sees.

**What the split left to the criteria pass**, the eight points found while splitting, are P2 to P9 under Criteria, agreed on 2026-12-14 and written in Contracts. The closing quote mark missing after "which you can't enter yet." in the card's words, from Batch 1's spec review, is added.

#### Criteria

Agreed by the owner on 2026-12-14, with the eleven points the draft proposed (below), and the eleven batch criteria as what he would try. The values were run through the walk and the report as they are on `main` (the owner's `journey-design/assumptions/batch2_criteria_examples_test.rb` and `batch2-criteria-examples-output.txt`: 17 runs, no errors).

**The examples** the criteria use. Batch 1's A, B, C, D and G are used as written there. Dates are in the family's time zone and are shown in the family's date format. A date written here with a Hijri date in brackets is shown with it (`zakah_date`). Amounts are in USD. Unless an example says otherwise, gold is 100 a gram and silver 1 a gram on every day, so the nisab is 595; the madhab is Maliki; every visible account has an answer in the accounts form; no year is recorded; and the user has no unticked account the app can't rule on, so nothing is left out.

- **A, at more dates.** Read on 2026-06-06 the hawl has 10 days left and Checking Account holds 10,000, so the amount so far is $250.00. On 2026-06-15 it has 1 day left. Recorded on 2026-06-17, the next hawl runs from 2026-06-16 to 2027-06-06 (1 Muharram 1449 AH) on 30,000, so the amount so far is $750.00, with 346 days left on 2026-06-25, 326 on 2026-07-15 and 321 on 2026-07-20.
- **I, below nisab.** Checking Account holds 400 on every day. Today is 2026-06-17.
- **J, a reset.** Start 2025-06-26 confirmed. Checking Account holds 10,000, then 200 from 2025-10-01, then 10,000 again from 2025-10-31. Today is 2025-12-01. The hawl broke on 2025-10-01 (9 Rabi al-Thani 1447 AH) at $200.00, against a nisab of $595.00. The start found is 2025-10-31 (9 Jumada al-Ula 1447 AH), and its anniversary is 2026-10-20 (9 Jumada al-Ula 1448 AH), 323 days after today.
- **J-moved, a drop that isn't real** (Assumptions, the first reproduction). J, but Checking Account stays at 200 from 2025-10-01, and the other 9,800 sits from that day in "New savings", an account with no answer. With New savings ticked there is no reset: the net is 10,000 and the hawl has 197 days left.
- **K, a dip the Hanafi rule passes over.** Hanafi. Start 2025-06-26 confirmed with 1,000, and 400 from 2026-03-01. Today is 2026-03-10: the hawl has 98 days left and the net, $400.00, is below nisab.
- **L, an account the app can't rule on.** A, plus Bitcoin, a crypto account (its ruling is "review"), ticked and holding 2,000 on every day.
- **M, a history that starts late.** No start confirmed. Checking Account's history starts on 2026-03-19 with 10,000, not from a recorded zero. Today is 2026-06-17. The walk can't compare 2026-03-18 with nisab.
- **N, no silver price.** A with no start confirmed, gold stored, and no silver price on any day.
- **O, a debt.** A, plus Credit Card, ticked and owing 1,000 on every day. On 2026-06-06 the net is 9,000 and the amount so far $225.00.

**The eleven points the draft proposed are agreed** (the owner, 2026-12-14, each as recommended), and written in Contracts. The criteria name them by number:

- **P1**, which reason leads an incomplete card: `Zakah::Report`, `blockers` and `blocker`; the card's words, `incomplete`'s count.
- **P2**, while prices are importing: the card's words.
- **P3**, the rest of today's card: the card's words.
- **P4**, a completed hawl below nisab before it is recorded: the card's words.
- **P5**, `hawl_running` with no amount so far: the card's words, `hawl_running`'s row.
- **P6**, what "Counting %{count} accounts" counts: the card's words, and `Zakah::Report`, `counted_accounts_count`.
- **P7**, the 28 days in days of the family's time zone: `Zakah::Report`, `headline_year`.
- **P8**, the madhab dialog's own words: Elsewhere.
- **P9**, the three reasons with no way out and the new actions' labels: the card's words, the blocker's way out.
- **P10**, one account never asked about: the card's words, the new-accounts line and a reset with accounts never asked about.
- **P11**, the tool in the case with none of the seven states: the assistant's tool.

The whole batch, from the user's side:

| # | Criterion | Checked by | Completed by |
|---|---|---|---|
| AC60 | **The first visit.** A user with zakah on, no answer in the accounts form and Example A's balances, on 2026-06-17. The card says "Getting started", "Three steps to your first estimate" and the three steps. The first names Maliki and opens the madhab dialog, and Choose accounts opens the accounts form. It shows no figure (P3). After the form is saved with Checking Account ticked: "Nisab reached", "You reached nisab on 2025-06-26 (1 Muharram 1447 AH)", "With this start date, your hawl anniversary is 2026-06-16 (1 Muharram 1448 AH).", Confirm this date and Use another date. The hawl step has no Confirm button. After Confirm: "Zakah due", "$500.00", "Due since 2026-06-16 (1 Muharram 1448 AH). 2.5% of the net zakatable wealth held that day." and Mark as paid. | `test/controllers/zakah_controller_test.rb`: `GET /zakah`, `PATCH /zakah/accounts`, `GET /zakah`, `PATCH /zakah/hawl`, `GET /zakah` | 2.4 |
| AC61 | **While the hawl runs.** Example A on 2026-06-06: "Hawl running", "10 days left", "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH). So far: $250.00, an estimate until that day." Under it: "Your numbers follow Maliki." with Change, and "Counting 1 of 10 accounts". On 2026-06-15: "1 day left". On 2026-06-16 the card leads with $500.00 due. | `zakah_controller_test.rb`: `GET /zakah` on the three days | 2.5 |
| AC62 | **A due year leads for 28 days, then is a line.** Example A, recorded on 2026-06-17. On 2026-07-14 the card still leads with $500.00 and Mark as paid, which opens the dialog for 2026-06-16. On 2026-07-15 it leads with "Hawl running", "326 days left" and "So far: $750.00", and has the line "$500.00 due since 2026-06-16 (1 Muharram 1448 AH)." with See in zakah history, and its Mark as paid is on its row. Once paid, the line is gone. Paid on 2026-06-20 instead, the card leads with "346 days left" on 2026-06-25. Undone that day, it leads with $500.00 again. Undone on 2026-07-20, the year is a line under "321 days left" (P7). | `zakah_controller_test.rb`: `GET /zakah`, with the payment routes between visits | 2.5 |
| AC63 | **Two unpaid years.** Example B after the job, on 2027-06-07. The card leads with "$750.00", due since 2027-06-06 (1 Muharram 1449 AH), and has one line, "$500.00 due since 2026-06-16 (1 Muharram 1448 AH).", which ends with See in zakah history, and its Mark as paid is on its row. Paying 2026-06-16 first is taken: the card still leads with $750.00, and has no line. | `zakah_controller_test.rb`: `GET /zakah`, and the payment route | 2.5 |
| AC64 | **The card and the assistant say the same.** This is `project.md` D4's case: one saved year, the next hawl pending. Example A recorded. On 2026-06-25 the card leads with $500.00 due, and `get_zakah` answers `state` `year_due` with `due_year` 2026-06-16 at "$500.00". On 2026-07-20 the card says "321 days left" and "So far: $750.00", and the tool says `hawl_running`, `days_left` 321 and `amount_so_far` "$750.00", with 2026-06-16 in `years`: due, "$500.00", unpaid. | `zakah_controller_test.rb`: `GET /zakah` and `Assistant::Function::GetZakah#call` for the same user, in one test | 2.5 |
| AC65 | **A reset, and a drop that isn't real.** Example J: "Hawl reset", "Your hawl started again", "Your wealth fell below nisab, so that year no longer counts.", then three tiles: "Fell below nisab", 2025-10-01, 9 Rabi al-Thani 1447 AH, "$200.00, nisab $595.00"; "Year that no longer counts", 2025-06-26, "Began on 1 Muharram 1447 AH"; "Reached nisab again", 2025-10-31, 9 Jumada al-Ula 1447 AH; and Confirm this date. After Confirm: "Hawl running", "323 days left". Example J-moved: the card first says that New savings was added, that the drop may not be real, and to choose for it first, with Review accounts (Contracts' words; P10 for one account). Then the reset, ending "A new hawl starts when your wealth reaches nisab again.", with no Confirm. After the accounts form is saved with New savings ticked: "Hawl running", "197 days left", "So far: $250.00", and no reset. Before this batch the page reported the reset and said nothing of the new account (Assumptions). | `zakah_controller_test.rb`: `GET /zakah`, `PATCH /zakah/hawl`, `PATCH /zakah/accounts` | 2.5 |
| AC66 | **Below nisab.** Example I: "Below nisab", "$195.00 below nisab", "Your hawl starts the day your net zakatable wealth reaches $595.00." No action. | `zakah_controller_test.rb`: `GET /zakah` | 2.4 |
| AC67 | **An account the app can't rule on.** Example L with no start confirmed, on 2026-06-17: "Estimate incomplete", "Bitcoin has no settled ruling in this madhab yet." and Leave it out, with nothing more to review (P1). Pressing it unticks Bitcoin and changes no other account's answer. The card then says "You reached nisab on 2025-06-26 (1 Muharram 1447 AH)", with "Left out: Bitcoin" and "Counting 1 of 10 accounts". | `test/controllers/zakah/accounts_controller_test.rb`: `GET /zakah`, the button's `PATCH /zakah/accounts`, `GET /zakah` | 2.6 |
| AC68 | **Choosing a madhab.** Example A on 2026-06-06. "Change my madhab" and the card's Change open the same dialog, at `/zakah/madhab/edit`. Saved from Hanafi's preset, the setting holds `hanafi`, the card says "Your numbers follow Hanafi." and the tool's `madhab` is "Hanafi". Before this batch it held `custom`, and the tool said "My rules". Saved again with debts changed to "Not deducted" and the name "Family rules", it holds `custom` and the card says "Your numbers follow Family rules." With the three choices set back to Maliki's, it holds `maliki`. | `zakah_controller_test.rb`: `GET /zakah` and `PATCH /zakah/madhab`, with one `get_zakah` call | 2.5 |
| AC69 | **On a phone.** At 390 x 844 with zakah on, the account drawer's first entry is Zakah, and it opens the page. The card is no wider than the screen, and the page doesn't scroll sideways, in three states: Example A on 2026-06-06 (the hawl running), Example B after the job (a second year's line), and Example J-moved (the longest text). With zakah off, or without preview features, the drawer has no such entry. This is the check Assumptions' phone `[ACK]` names. | `test/system/zakah_test.rb`, in a 390 x 844 window | 2.7 |
| AC70 | **Turning zakah on.** In Preferences with zakah off there is no link to the page. After the toggle is switched on, the browser is still on Preferences, which now shows "Open the Zakah page". The link opens `/zakah`. | `test/system/zakah_test.rb`: the toggle, then the link | 2.7 |

**By hand,** the owner's: the built card on a real phone before the batch is merged (Assumptions, `[ACK]`), and where the drawer's entry sits (D10). How the card reads when a long reason is its headline (Example M's, or a reset's text) is his to judge at the PR, which carries a screenshot of each state at 390 px.

Each sub-issue:

| # | Criterion | Checked by | Sub-issue |
|---|---|---|---|
| AC71 | `Zakah::Report#state`, and the facts of each state. No answer in the accounts form: `:setup`. Example I: `:below_nisab`, `amount_to_nisab` $195.00. Example A with no start confirmed: `:start_found`, and on 2026-06-17 `amount_so_far` is nil, though the net is $30,000.00. Example A on 2026-06-06: `:hawl_running`, `days_left` 10, `amount_so_far` $250.00; on 2026-06-15, `days_left` 1. Example A on 2026-06-17 with no row: `:year_due`, and `headline_year` is the provisional 2026-06-16 at $500.00. Example J: `:reset`. Example L on 2026-06-17: `:incomplete`, and `blocker` is Bitcoin's `needs_review`. Outside its own state, each of `headline_year`, `days_left`, `amount_so_far`, `amount_to_nisab` and `blocker` is nil. | `test/models/zakah/report_test.rb`: `Zakah::Report#state` and the facts | 2.1 |
| AC72 | The order. Example A recorded on 2026-06-17 and read on 2026-06-25, with every answer in the accounts form deleted: `:year_due`, not `:setup`. Example A recorded, with its answers kept and 100 in Checking Account from 2026-06-20, read on 2026-06-25: `:year_due`, and `:reset` once that year is paid. Example J is `:reset` though a start is found. Example C recorded, with 1,000 from 2026-06-20, on 2026-06-25: `:start_found`, since a year with nothing due never leads. The accounts form saved with nothing ticked: `:below_nisab` with `amount_to_nisab` $595.00, not `:setup`. | `report_test.rb`: `Zakah::Report#state` | 2.1 |
| AC73 | The 28 days (P7). Example A recorded on 2026-06-17: on 2026-07-14 the year's `headline?` is true and the state `:year_due`. On 2026-07-15 `headline?` is false, `headline_year` nil, and the state `:hawl_running` with `days_left` 326. A row written at 2026-06-17 02:30 UTC for a family in America/New_York leads on 2026-07-13 and not on 2026-07-14. Example B after the job: `headline_year` is 2027-06-06. Example A with no row, read on 2026-09-01: still `:year_due`. A paid year never leads: paid, Example A on 2026-06-25 is `:hawl_running`, and `:year_due` again once the payment is undone. A due row whose `created_at` is 40 days back never leads. Nor does an unpaid due row saved before this round (no `start_on`, record `{}`) whose `created_at` is yesterday. | `report_test.rb`: `#state`, `#headline_year` and `Year#headline?` | 2.1 |
| AC74 | The case with none of the seven states. Example G recorded as `unknown`: `:incomplete`, and `blocker` is Checking Account's `before_history`. With its history then fixed in Sure (400 on 2022-05-31, 10,000 from 2022-06-01): still `:incomplete`, `headline_year` nil, and `blocker` is `earlier_year_unknown` on 2023-05-22, whose message names that date. A row `unknown` at 2025-06-26 with a paid year at 2026-06-16, read on 2027-06-07, when the next cycle has completed with $750.00: the same blocker, on 2025-06-26. In both, `years` is what AC32 says. | `report_test.rb`: `#state` and `#blocker` | 2.1 |
| AC75 | Which reason leads (P1). Example L with no start confirmed: Bitcoin's `needs_review`, and none more. Example M: `hawl_day_unknown` on 2026-03-18, and 1 more. Example N: silver's `missing_metal_quote`, and none more; with no gold price either, gold's, and 1 more. Checking Account at 10,000 since 2024, no start confirmed, read on 2026-06-17: `hawl_history_limit` on 2025-06-17, and none more. | `report_test.rb`: `#blocker` and `#blockers` | 2.1 |
| AC76 | The names and counts. `madhab_name` is "Maliki"; "Hanafi" once that is stored; "Family rules" for own rules with that name; "My rules" for own rules with none. `counted_accounts_count` is 2 for Example O and 0 with nothing ticked (P6). `never_asked_accounts` for Example D is New savings alone. `left_out_accounts` lists Bitcoin once it is unticked, and Collectable Account unticked with the kind "Gold kept as savings". It lists neither while ticked, and never an unticked Plaid Depository Account. Example A's year recorded under Maliki, then Hanafi stored and Bitcoin added and answered unticked: the year's madhab name is "Maliki", its account count 1 and its left out none, while `madhab_name` is "Hanafi" and `left_out_accounts` Bitcoin. | `report_test.rb`: the four methods, and the recorded `Zakah::Report::Year`'s three | 2.1 |
| AC77 | `family_food`, with an AUD to USD rate of 0.5 stored for 2026-06-16. Example A recorded and read on 2026-06-25: 10 families, from the headline year's $500.00, though the running cycle has no result yet. On 2026-07-20, in `:hawl_running`: nil, though the year is still unpaid. | `report_test.rb`: `Zakah::Report#family_food` | 2.1 |
| AC78 | The amounts at their edges. Example K: `:hawl_running`, `days_left` 98, `amount_so_far` nil. Example L on 2026-06-06: `:hawl_running`, `amount_so_far` nil. Example O on 2026-06-06: `amount_so_far` $225.00. Example C on 2026-06-17, before the job: `:below_nisab` with `amount_to_nisab` $195.00, and the same on 2026-06-25 with 1,000 from 2026-06-20 (P4). | `report_test.rb` | 2.1 |
| AC79 | What moved keeps its answers. The recorder's tests of `left_out` and `never_asked` (AC23, AC40) and the report's of `needs_recording?` (AC33) pass with no edit. So does AC14: reading any state above changes no row of a zakah table. | `test/models/zakah/year_recorder_test.rb` and `report_test.rb`, unchanged | 2.1 |
| AC80 | The dialog. `GET /zakah/madhab/edit`, in the modal frame: the title "Your madhab" (P8), the four presets Hanafi, Hanbali, Maliki and Shafi'i, and the three rules with the stored choices checked. For a user who never saved, those are Maliki's: jewelry not counted, debts deducted after surplus assets, the hawl breaks. `/zakah/custom_madhab/edit` answers 404. With zakah off, `edit` and `update` redirect as every zakah route does. | `test/controllers/zakah/madhabs_controller_test.rb` | 2.2 |
| AC81 | What is stored. `PATCH /zakah/madhab` with jewelry `counted`, debts `full`, hawl `at_ends` stores `hanafi`. `exempt`, `full`, `any_day`: `hanbali`. `exempt`, `surplus_first`, `any_day`: `maliki`. `exempt`, `none`, `any_day`: `shafii`. `counted`, `none`, `any_day`: `custom`, with those three as its rules. Each redirects to `/zakah`. From `custom`, Hanafi's three store `hanafi`, and the setting's rules are then Hanafi's. | `madhabs_controller_test.rb`: `PATCH /zakah/madhab` | 2.2 |
| AC82 | The name and the notices (P8). The notice is "Madhab saved." when a madhab is stored, and "Your rules are saved." for `custom`. `custom` saved with the name "Family rules" keeps it. Saved with no name, it is taken, and the rules are called "My rules". Opened again after Hanafi was stored, "Start from" shows Hanafi and Hanafi's three are checked. After own rules, no preset is selected and the saved three are checked. In a browser, choosing Hanafi in "Start from" checks Hanafi's three choices, and saving then stores `hanafi`. | `madhabs_controller_test.rb`: `PATCH`, then `GET /zakah/madhab/edit`; `test/system/zakah_test.rb` for the browser | 2.2 |
| AC83 | What is refused. With `hawl_break` "sometimes": 422, the dialog again with its error, and nothing saved. A `zakah_setting[madhab]` param decides nothing: sent as "islamweb", or as "shafii" beside Hanafi's three choices, what is stored is `hanafi`. | `madhabs_controller_test.rb`: `PATCH /zakah/madhab` | 2.2 |
| AC84 | The state's fields. Example A on 2026-06-06: `state` `hawl_running`, `days_left` 10, `amount_so_far` "$250.00", `counted_accounts` 1, and no `status`, `due` or `net_minus_nisab`. Example I: `below_nisab`, `amount_to_nisab` "$195.00", no `days_left`. Example K: `hawl_running`, `days_left` 98, no `amount_so_far`. The test's existing assertions on `valued_on`, `hawl`, the net, debt and nisab figures and `sources` pass with no edit. | `test/models/assistant/function/get_zakah_test.rb`: `call` | 2.3 |
| AC85 | The due year. Example A on 2026-06-17 with no row: `year_due`, and `due_year` is 2026-06-16 at "$500.00", `currency` "USD", with no `record`. Recorded and read on 2026-06-25: `due_year.record` is the row's record, with a net of 20,000, while `net_zakatable_wealth` is "$30,000.00". With the family's currency then changed to EUR: `currency` is "EUR", and `due_year.currency` and that year's `currency` in `years` are still "USD". | `get_zakah_test.rb`: `call` | 2.3 |
| AC86 | `years`. Example B after the job, on 2027-06-07: 2027-06-06 (`due`, "$750.00", no `paid_on`, not provisional), then 2026-06-16 at "$500.00", and `more_years` false. Example A with no row: one year, provisional. Paid on 2026-06-18: `paid_on` "2026-06-18". Example C recorded: `nothing_due`, with no `due`. With nine recorded years: the newest eight, and `more_years` true. | `get_zakah_test.rb`: `call` | 2.3 |
| AC87 | The accounts, the madhab and the description. Example D with Bitcoin and Plaid Depository Account unticked: `never_asked` is New savings, `left_out` is Bitcoin, and `accounts` is Checking Account alone. Plaid Depository Account is in none of the three; today it is listed as not selected. With own rules named "Family rules", `madhab` is "Family rules". The description holds Contracts' three sentences, word for word. In AC74's first case, `state` is `incomplete` and `gaps` starts with the blocker's message (P11). | `get_zakah_test.rb`: `call` and `description` | 2.3 |
| AC88 | The card's words, first four states. `setup`: "Getting started"; "Three steps to your first estimate"; the three steps as Contracts give them, the first naming Maliki and linking to `/zakah/madhab/edit`; Choose accounts, to `/zakah/accounts/edit` in the modal frame. Example I: "Below nisab"; "$195.00 below nisab"; "Your hawl starts the day your net zakatable wealth reaches $595.00."; no action. Example A with no start confirmed, on 2026-06-06: "Nisab reached"; "You reached nisab on 2025-06-26 (1 Muharram 1447 AH)"; "With this start date, your hawl anniversary is 2026-06-16 (1 Muharram 1448 AH)."; Confirm this date and Use another date. Example A on 2026-06-06 and on 2026-06-15: "Hawl running"; "10 days left" and "1 day left"; the text of AC61. The card names its state in `data-zakah-summary`. | `test/views/zakah/summary_test.rb`: the `_summary` partial, given a report in each state | 2.4 |
| AC89 | The card's words, the other three. Example A on 2026-06-17: "Zakah due"; "$500.00"; "Due since 2026-06-16 (1 Muharram 1448 AH). 2.5% of the net zakatable wealth held that day."; Mark as paid. Example J: the words of AC65, with Confirm this date. Example J without the return to 10,000: "Your hawl year no longer counts", and "A new hawl starts when your wealth reaches nisab again." stands in the third tile's place, with no Confirm. The data of `zakah_controller_test.rb`'s "a reset still shows a lower bound when the restart crosses a quote gap" (`:692-709`, a drop on 2025-06-28, then days with no silver price): `reset`, "The day it reached nisab again can't be found. Above nisab since at least 2025-07-03." stands in the third tile's place, with Confirm your hawl start date to `/zakah/hawl/edit` in the modal frame, and no Confirm this date. Example L on 2026-06-17: "Estimate incomplete"; "Bitcoin has no settled ruling in this madhab yet."; no count. Example M: "Your wealth could not be compared with nisab on 2026-03-18."; "1 more to review". Example N with no gold price either, once the import has run: "Gold price unavailable for this date."; "1 more to review"; no action (P1). AC74's fixed history: "The year due 2023-05-22 isn't worked out yet, so later years wait for it."; no action, and no popover, though the running cycle's result is due. | `summary_test.rb` | 2.4 |
| AC90 | The ask button, where the user has the assistant on. It asks, by state: "How do I set up my zakah?"; "How is my nisab calculated, and how close am I to reaching it?"; "What does reaching nisab on this date mean for my zakah?"; "What happens when my hawl ends?"; for Example A on 2026-06-17, "How was my zakah for the year due 2026-06-16 (1 Muharram 1448 AH) worked out?"; "Why did my hawl start again?", or with no new start date found, "Why does my hawl year no longer count?"; and for Example L, "Bitcoin has no settled ruling in this madhab yet. How does this affect my zakah estimate, and what can I do about it?" | `summary_test.rb` | 2.4 |
| AC91 | What else the card shows (P3). Example A recorded and read on 2026-06-25, with AC77's rate: the net is $20,000.00, the nisab $595.00 (silver), the popover's formula "$20,000.00 × 2.5% = $500.00", and the families line "10 families". No $30,000.00 is on the card. Example A on 2026-06-06: the net $10,000.00. The bar shows only when the net is below the nisab, and no state has a ring. `setup` has no net, nisab, bar or popover. | `summary_test.rb` | 2.4 |
| AC92 | Three cases between the states. While prices import and the blocker is a missing price: the pill "Preparing your price history…", the headline "Gold, silver and exchange rate history is downloading. Reload the page in a minute.", no action and no count (P2). Example C on 2026-06-17, before the job: "$195.00 below nisab" and "Below nisab on the hawl anniversary of 2026-06-16 (1 Muharram 1448 AH).", without "Your hawl starts the day" (P4). Example K: "98 days left" and "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH).", with no "So far" (P5). | `summary_test.rb` | 2.4 |
| AC93 | Where the actions go. Confirm this date, in `start_found` and in `reset`, is a button that sends `PATCH /zakah/hawl` with the date found and `meaning` `new_hawl` (Design, The start-date form), which today's controller ignores until Batch 3. Use another date opens `/zakah/hawl/edit` in the modal frame. Mark as paid opens `/zakah/years/2026-06-16/payment/new` in the modal frame. The hawl step still shows the date found, its anniversary and the link to the form, and has no Confirm button. | `summary_test.rb`; `test/views/zakah/hawl_test.rb` for the step | 2.4 |
| AC94 | The three lines, and the new accounts in a warning under the headline, in every state but `setup`, each only when it has something to say. "Your numbers follow Maliki." with Change, to `/zakah/madhab/edit` in the modal frame. Example A: "Counting 1 of 10 accounts". Example O: "Counting 2 of 10 accounts". Nothing ticked: "Counting 0 of 10 accounts" (P6). Example D: "New since you chose your accounts: New savings.", that it isn't counted until the user chooses, and Review accounts, to the accounts form (P10); no such warning when every account is answered. Bitcoin unticked: "Left out: Bitcoin"; no such line when only Plaid Depository Account is unticked. Example A recorded on 2026-06-17 under Maliki, then Hanafi stored and Credit Card (Example O) ticked, read on 2026-06-25: "Your numbers follow Maliki." and "Counting 1 account", the year's. `setup` has none of the four. | `summary_test.rb` | 2.5 |
| AC95 | The other unpaid years. Example B after the job: one line, for 2026-06-16, and none for 2027-06-06, which leads. With a third due year at 2028-05-25 not recorded yet, it leads, and the lines are 2027-06-06 then 2026-06-16. A paid year, Example C's year with nothing due and Example G's unknown year have no line. A due row whose `created_at` is 40 days back has its line in every state, `setup` and `below_nisab` included. Each line ends with See in zakah history, and its Mark as paid, on that year's row, opens that year's dialog. | `summary_test.rb` | 2.5 |
| AC96 | A reset with an account never asked about. Example J with New savings added and not answered: the card says so before the reset's text, with Review accounts, and has no Confirm, though a start is found. Once New savings is answered, ticked or not, Confirm this date is there. | `summary_test.rb`; `zakah_controller_test.rb`: `GET /zakah`, `PATCH /zakah/accounts`, `GET /zakah` | 2.5 |
| AC97 | Each reason's way out (P9). `needs_review` and `needs_gold_weight`: Leave it out, a button that sends `PATCH /zakah/accounts` with that account alone, unticked. `missing_debt_offset`: Review your debts, to `/zakah/debts/edit` in the modal frame. `hawl_history_limit`, `hawl_day_unknown`, `missing_anniversary` and `outside_calendar_range`: Confirm your hawl start date, to `/zakah/hawl/edit` in the modal frame. `missing_metal_quote`, `missing_amount` and `earlier_year_unknown`: none. `missing_asset_kind` keeps Choose a kind, and `before_history` keeps View account. The two messages read "Bitcoin has no settled ruling in this madhab yet." and "Collectable Account is valued by its pure gold weight, which you can't enter yet." In the step's list of reasons the action that sends is a button too. On the card, `incomplete`'s action is its blocker's: Example M's card offers Confirm your hawl start date, and Example L's Leave it out. | `test/helpers/zakah_helper_test.rb`: `zakah_gap_action` and `zakah_gap_message`; `test/views/zakah/gaps_test.rb` for the step; `summary_test.rb` for the card | 2.6 |
| AC98 | Leave it out, and the hawl rule's words. `PATCH /zakah/accounts` with Bitcoin alone, unticked: Bitcoin is unticked, and Checking Account's tick and Collectable Account's kind are as they were. The hawl step says, under Maliki: "Hawl: one full Hijri year in which your wealth never falls below the nisab." Under Hanafi, and under own rules whose hawl choice is `at_ends`: "Hawl: one full Hijri year. Your wealth must reach the nisab when it starts and when it ends; a dip in between doesn't break it, losing all of it does." | `accounts_controller_test.rb`: `PATCH /zakah/accounts`; `hawl_test.rb`: the `_hawl` partial | 2.6 |
| AC99 | The seam list. `test/architecture/zakah_seams_test.rb` passes with `app/views/layouts/application.html.erb` pinned at 2 and no other number changed, and `docs/design-zakah/zakah-in-sure.md` lists the drawer's entry. | `zakah_seams_test.rb` | 2.7 |

**Review only,** each with its reason:

- **The card is drawn from the report alone, and the tool works nothing out.** Both are absences in a view and a class: the reviewer reads `_summary.html.erb` and `get_zakah.rb` for a query or a sum of their own. AC87 covers the query that goes, and AC64 that the two agree.
- **No column, flag or stored mark is added** (D8, D9, Non-goals): the reviewer checks that the batch has no migration.
- **The answer forms save under the lock** (Contracts, `needs_recording?`): the accounts form, the debts form and the madhab dialog. Showing the race takes two database connections, as Batch 1's lock does; the reviewer reads the three `update` actions.
- **The seven ask questions are sent as written.** The button's form is Batch 1's and unchanged; AC90 checks the question each state gives it.
- **Old chats keep the old tool shape** (Contracts, accepted): nothing to test.
- **The step's other content.** The five steps change only where 2.4 and 2.6 say (the hawl step's button and its first sentence, a reason's action). The existing step tests cover the rest.
- **The Hanafi hawl step says its rule twice,** once in the new first sentence and once in the rule note under it, which names whose view it is and cites its sources (`app/views/zakah/_hawl.html.erb:3-4`). Left as it is: the note is where the sources are.
- **The records:** ADR-0014 to ADR-0017, `docs/design-zakah/the-card.md`, and the lines of `docs/zakah-rules.md` and `docs/onboarding/zakah.md` the sub-issues name.

**Size.** 2.1 has nine criteria, the most in the batch, as 1.4 had ten. Its state and its facts could be two sub-issues. It is left as one, because every fact is read off the same walk the state is; the spec review's Readiness judges it.

#### 2.1 The report names the state and its facts (#58)

- **Needs:** none
- **Reserves:** ADR-0014, ADR-0015.
- **Read first:**
  - `Zakah::Report` (`app/models/zakah/report.rb`): `#years`, `#provisional_year` (`:79-85`) and `#needs_recording?` (`:43-49`); `Zakah::Report::Year` (`app/models/zakah/report/year.rb`).
  - `Zakah::Calculator.result` (`app/models/zakah/calculator.rb:57-77`): which hawl and comparison give each result. `Zakah::Hawl::Status` and `Drop` (`app/models/zakah/hawl.rb:6-16`).
  - `Zakah::NetWealth::NO_ACCOUNTS_CHOSEN` (`app/models/zakah/net_wealth.rb:9`, `:127`).
  - `test/models/zakah/report_test.rb` and `test/support/zakah_walk_test_helper.rb`: the seeds of Batch 1's examples.
- **Don't:**
  - Write a zakah table, or take the lock (Failure modes).
  - Add a state, a column or a stored mark: the seven states and the facts are worked out on the read (D1, D8, D9).
  - Change a view. The card reads its old locals until 2.4.
- **Files:**
  - `app/models/zakah/report.rb` (change): `state`, in D1's order; `headline_year`; `days_left`, `amount_to_nisab`, `amount_so_far` and `blocker`; `madhab_name`, `counted_accounts_count`, `never_asked_accounts` and `left_out_accounts` (Contracts, `Zakah::Report`); `family_food` (the split's choices). `needs_recording?` reads the public `never_asked_accounts`. The case with no state, as agreed above: `incomplete`, with the `earlier_year_unknown` blocker.
  - `app/models/zakah/report/year.rb` (change): `created_at`, nil for a provisional year, and `headline?`: provisional, or recorded less than 28 days ago with a `start_on` (D2; a row saved before this round never leads). For a recorded year, its record's madhab name, account count and left out, for the card in `:year_due` (Contracts, `Zakah::Report`).
  - `config/locales/views/zakah/en.yml` (change): `zakah.gaps.earlier_year_unknown` (Contracts, the blocker's way out), which `Zakah::Gap#message` looks up (`app/models/zakah/gap.rb:8-12`).
  - `app/models/zakah/calculator.rb` (change): `due_amount` is public.
  - `app/models/zakah/year_recorder.rb` (change): it calls the shared "never asked" query and the shared D9 rule in place of its own (`:165-168`, `:218-223`).
  - `test/models/zakah/report_test.rb` (change); `test/models/zakah/calculator_test.rb` (change) if `due_amount` gets a test of its own.
  - `docs/adr-zakah/ADR-0014-*.md`, `ADR-0015-*.md`, `docs/design-zakah/the-card.md` (create); `docs/design-zakah/README.md` (change): the index line.
- **Criteria:** AC71 to AC79
- **Decisions built:** D1; D2, the 28 days; D9, "Left out" worked out from ticks and rulings; `project.md` D4, the families estimate through the report.
- **Records:** ADR-0014 for D1, ADR-0015 for D2 (the queueing Batch 1 built, and the 28 days). Creates `docs/design-zakah/the-card.md`: the states, their order, and each fact the report gives.
- **Check:** `test/models/zakah/report_test.rb`, `test/models/zakah/year_recorder_test.rb`, `test/models/zakah/calculator_test.rb`.

#### 2.2 One dialog chooses the madhab (#59)

- **Needs:** 2.1, which changes the same locale file (`config/locales/views/zakah/en.yml`). Built beside 2.3, which shares no file with it.
- **Reserves:** ADR-0016.
- **Read first:**
  - `Zakah::CustomMadhabsController` and `app/views/zakah/custom_madhabs/edit.html.erb`: the dialog as it is, with "Start from" filling the three choices (`app/javascript/controllers/zakah_custom_rules_controller.js`).
  - `Zakah::Madhabs::Custom.choices_of` (`app/models/zakah/madhabs/custom.rb:19-24`) and `ZakahSetting#custom_choices` (`app/models/zakah_setting.rb:18-21`).
- **Don't:**
  - Add a column, or a mark that the user chose (D8).
  - Rename the columns `custom_madhab_name` and `custom_rules`, or the params the form posts (Contracts, Routes).
  - Add a second picker for the named madhabs (D8, Rejected).
- **Files:**
  - `config/routes.rb` (change): `resource :madhab, only: %i[edit update]`; the `custom_madhab` line goes (`:515-516`).
  - `app/controllers/zakah/madhabs_controller.rb` (change): the dialog's `edit` and `update`. On save, three choices equal to a madhab's store that madhab, and anything else stores `custom` (D8). It saves holding the lock on the setting's row (Contracts, `needs_recording?`).
  - `app/controllers/zakah/custom_madhabs_controller.rb` (delete)
  - `app/views/zakah/custom_madhabs/edit.html.erb` (delete), `app/views/zakah/madhabs/edit.html.erb` (create): the same dialog, posting to `zakah_madhab_path`.
  - `config/locales/views/zakah/en.yml` (change): the keys under `zakah.custom_madhabs` move under `zakah.madhabs` (`:21-47`, `:130-140`).
  - `app/helpers/zakah_helper.rb` (change): the option label's keys (`:166-170`).
  - `app/views/zakah/show.html.erb` (change): "Choose my madhab" links to `edit_zakah_madhab_path` (`:9`).
  - `app/javascript/controllers/zakah_custom_rules_controller.js` (change) only if a field's name changes.
  - `test/controllers/zakah/madhabs_controller_test.rb` (change): rewritten for the dialog; `test/controllers/zakah/custom_madhabs_controller_test.rb` (delete); `test/controllers/zakah_controller_test.rb` (change): the link's path (`:119`).
  - `test/system/zakah_test.rb` (change): "Start from" fills the three choices in a browser (AC82). No test drives the presets today, and moving the view can break its `zakah-custom-rules` wiring with every controller test still passing.
  - `docs/adr-zakah/ADR-0016-*.md` (create); `docs/zakah-rules.md` (`:96`, `:108`) and `docs/onboarding/zakah.md` (`:20` on) (change).
- **Criteria:** AC80 to AC83
- **Decisions built:** D8, the dialog and what it stores (2.5 builds the card's madhab line).
- **Records:** ADR-0016 for D8; the two docs above.
- **Check:** `test/controllers/zakah/madhabs_controller_test.rb`, `test/controllers/zakah_controller_test.rb`, `test/models/zakah_setting_test.rb`, `test/architecture/zakah_seams_test.rb`, `test/system/zakah_test.rb` (selenium).

#### 2.3 The assistant's tool reads the report alone (#60)

- **Needs:** 2.1
- **Reserves:** none
- **Read first:** `Assistant::Function::GetZakah` (`app/models/assistant/function/get_zakah.rb`) and its test; Contracts, The assistant's tool.
- **Don't:**
  - Work anything out in the tool: every new field is one of the report's (`project.md` D4).
  - Keep `status`, `due` or `net_minus_nisab` beside their replacements (Contracts).
  - Change `app/models/assistant.rb`: the tool's place in the list is a pinned seam.
- **Files:**
  - `app/models/assistant/function/get_zakah.rb` (change): the output, each year with its own `currency`, and the description's three sentences, as Contracts give them. Its query for unticked accounts goes (`:71-82`), and the madhab's name comes from the report (`:53-57`).
  - `app/models/zakah/report.rb` (change): `difference_from_nisab` goes; only the tool read it (`:20-22`, `get_zakah.rb:43`).
  - `test/models/assistant/function/get_zakah_test.rb` (change)
  - `docs/design-zakah/the-card.md` (change): the tool's fields.
- **Criteria:** AC84 to AC87
- **Decisions built:** `project.md` D4, the tool reads only the report; J2, the same state and days left as the card.
- **Records:** the design doc.
- **Check:** `test/models/assistant/function/get_zakah_test.rb`, `test/models/assistant_test.rb`, `test/models/zakah/report_test.rb`.

#### 2.4 The card's seven states (#61)

- **Needs:** 2.1, 2.2 (the dialog `setup`'s first step opens). Built after 2.3, which changes the same design doc.
- **Reserves:** none
- **Read first:**
  - `app/views/zakah/_summary.html.erb`: the `DS::Card`, pill, headline and lines to keep (Contracts).
  - Contracts, The card's words: the table of states, and the ask button's table.
  - `app/views/zakah/_history.html.erb:34-36`: Mark as paid as a link that opens the dialog. `app/views/zakah/_hawl.html.erb:67-72`: Confirm as a `PATCH` button, and the link to the start-date form.
- **Don't:**
  - Work out in the view what the report gives: the card is drawn from the report alone (Design, The card and what it links to).
  - Draw a new shape (Contracts: no mockup).
  - Rework the five steps (Non-goals). The hawl step loses its Confirm button and nothing else.
  - Build the lines every state shows, or the other unpaid years' lines: 2.5.
- **Files:**
  - `app/views/zakah/_summary.html.erb` (change): one pill, headline, text and action per state, from the report (Contracts, the table). `setup`'s three steps, `start_found`'s Confirm (with `meaning` `new_hawl`) and "Use another date", `year_due`'s Mark as paid for the headline year, `reset`'s three endings and their actions, and `incomplete`'s blocker with "%{count} more to review" and no popover.
  - `app/views/zakah/show.html.erb` (change): the card is given the report.
  - `app/views/zakah/_family_food.html.erb`, `app/helpers/zakah_helper.rb` (change): the estimate is `report.family_food`; `zakah_family_food` goes, and so does what only the old card used (`zakah_gap_count` and `zakah_first_gap_step`, `:55-57`, among them).
  - `test/helpers/zakah_helper_test.rb` (change): the tests of the helpers that go (`:69-70`, `:82`, `:95-108`, `:124`).
  - `app/views/zakah/_hawl.html.erb` (change): the Confirm button goes (`:67-70`).
  - `config/locales/views/zakah/en.yml` (change): the words of each state under `zakah.summary`, and the question of each state under `zakah.ask`; `ask.result` and the old card's keys go. The two messages' new words (`:92-93`, Contracts, the blocker's way out), which AC89 and AC90 show on the card.
  - `test/views/zakah/summary_test.rb` (change): rewritten around a report in each state.
  - `test/controllers/zakah_controller_test.rb` (`:56`, `:313-314` for the two messages, `:443-444`, `:624`, `:919`), `test/views/zakah/hawl_test.rb` (`:42`), `test/system/zakah_test.rb` (`:36`, `:54-56`, `:113`) (change): the lines that assert the old card's review links and the step's Confirm button.
  - `docs/design-zakah/the-card.md` (change)
- **Criteria:** AC88 to AC93; the batch's AC60 and AC66
- **Decisions built:** J1's table; D1 and D2's 28 days, as the card shows them; J2, the ask button by state.
- **Records:** the design doc.
- **Check:** `test/views/zakah/summary_test.rb`, `test/views/zakah/hawl_test.rb`, `test/controllers/zakah_controller_test.rb`, `test/helpers/zakah_helper_test.rb`, `test/system/zakah_test.rb` (selenium).

#### 2.5 What every state shows: the answers behind the figure, and the other unpaid years (#62)

- **Needs:** 2.4, and 2.3 (AC64 reads the tool; it is built before 2.4 already)
- **Reserves:** none
- **Read first:** Contracts, The card's words, from "In every state but `setup`" to the reset with accounts never asked about; `app/views/zakah/_history.html.erb:34-36`.
- **Don't:**
  - Hide a due year's line, or enforce an order of payment (Non-goals; Already decided).
  - Offer Confirm after a reset while an account was never asked about (Contracts).
- **Files:**
  - `app/views/zakah/_summary.html.erb` (change), or a partial it renders: the four lines (the madhab with Change, the accounts counted, the accounts new since with Review accounts, Left out), in every state but `setup`, and in `year_due` from a recorded headline year's record (Contracts, the card's words). Each unpaid due year that isn't the headline, newest first, with Mark as paid, in every state. The reset's text and its withheld Confirm, or start-date form, when accounts were never asked about.
  - `config/locales/views/zakah/en.yml` (change)
  - `test/views/zakah/summary_test.rb`, `test/controllers/zakah_controller_test.rb` (change)
  - `docs/design-zakah/the-card.md` (change); `docs/design-zakah/completed-years.md` (change): the known limit Non-goals promise, that each year is valued on its own and an earlier year's unpaid zakah isn't deducted from the next year's wealth, as the Hanafi view does.
- **Criteria:** AC94 to AC96; the batch's AC61 to AC65 and AC68
- **Decisions built:** J1, what every state names; J4, accounts never asked about named on the card, and "Left out: X"; D8, the madhab line.
- **Records:** the two design docs.
- **Check:** `test/views/zakah/summary_test.rb`, `test/controllers/zakah_controller_test.rb`.

#### 2.6 A blocker's way out, and the hawl rule in the madhab's words (#63)

- **Needs:** 2.4 (the card's `incomplete` action), 2.5 (the same partial, and AC67 reads its "Left out" line).
- **Reserves:** ADR-0017.
- **Read first:**
  - `zakah_gap_action` (`app/helpers/zakah_helper.rb:59-68`) and `app/views/zakah/_gaps.html.erb`, which draws an action as a link. `app/views/zakah/_hawl.html.erb:68-69`: a `DS::Button` that sends a `PATCH` with params.
  - `account_answers` (`app/controllers/concerns/zakah_account_form.rb:5-9`) and `Zakah::AccountsController#update` (`app/controllers/zakah/accounts_controller.rb:12-24`): the form saves the accounts it is sent, one included.
  - `test/helpers/zakah_helper_test.rb:17-26`: two tests that assert today's missing actions.
- **Don't:**
  - Add a column or a flag for "left out" (D9).
  - Give a missing price an action (Contracts).
  - Touch another account's answers when one is left out.
- **Files:**
  - `app/helpers/zakah_helper.rb` (change): "Leave it out" for `needs_review` and `needs_gold_weight`, in place of "View account"; the debts form for `missing_debt_offset`; the start-date form for `hawl_history_limit`, `hawl_day_unknown`, `missing_anniversary` and `outside_calendar_range` (Contracts, The blocker's way out).
  - `app/views/zakah/_gaps.html.erb`, `app/views/zakah/_summary.html.erb` (change): an action that posts is drawn as a button, in the step and as `incomplete`'s action on the card.
  - `app/controllers/zakah/accounts_controller.rb`, `app/controllers/zakah/debts_controller.rb` (change): each saves its answers holding the lock on the user's `zakah_settings` row, created first if missing (Contracts, `needs_recording?`). Leave it out goes through the first.
  - `config/locales/views/zakah/en.yml` (change): the action's label. The two messages' new words are 2.4's.
  - `app/views/zakah/_hawl.html.erb` (`:3`), `config/locales/views/zakah/hawl/en.yml` (`:16`) (change): the hawl's explanation, one text per break rule (Contracts, Elsewhere).
  - `test/helpers/zakah_helper_test.rb`, `test/views/zakah/gaps_test.rb`, `test/views/zakah/hawl_test.rb` (`:21`), `test/views/zakah/summary_test.rb`, `test/controllers/zakah/accounts_controller_test.rb` (change)
  - `test/controllers/zakah_controller_test.rb` (change): the step's View account links for the two reasons (`:316-318`), and the debts step's gap with no link and one debts-form link (`:378-383`), which AC97 changes.
  - `docs/adr-zakah/ADR-0017-*.md` (create); `docs/design-zakah/the-card.md` (change)
- **Criteria:** AC97, AC98; the batch's AC67
- **Decisions built:** D9, "Leave it out" unticks the account; J4, an account the app can't rule on can be left out, and the hawl rule as the user's madhab applies it; J1, the incomplete state's way out.
- **Records:** ADR-0017 for D9; the design doc.
- **Check:** the six test files named above, and `test/controllers/zakah/debts_controller_test.rb`, which passes with no edit.

#### 2.7 Reaching the page: the phone's drawer and the Preferences link (#64)

- **Needs:** 2.6 (the 390 px test reads the finished card)
- **Reserves:** none
- **Read first:**
  - The drawer in `app/views/layouts/application.html.erb:37-52`, and `zakah_nav_item` with its gate (`app/helpers/application_helper.rb:179-196`). The bottom bar leaves out a `desktop_only` item (`application.html.erb:236`).
  - `test/architecture/zakah_seams_test.rb` and `docs/design-zakah/zakah-in-sure.md`, "Changing the list".
  - `test/system/zakah_test.rb:19-36`: turning zakah on in Preferences, in a browser. The owner's `journey-design/phone/`: the system test that measured the card at 390 px.
- **Don't:**
  - Add a bottom-bar entry, or give `_nav_item.html.erb` an option (D10 and D2, Rejected).
  - Redirect after the toggle, or change `Settings::PreferencesController` (D11).
  - Put a test in one of Sure's own test files (the split's choices).
- **Files:**
  - `app/views/layouts/application.html.erb` (change): the zakah item, with its gate, at the top of the drawer (D10).
  - `app/helpers/application_helper.rb` (change) only if its comment stops being true (`:179-182` says desktop only).
  - `test/architecture/zakah_seams_test.rb`, `docs/design-zakah/zakah-in-sure.md` (change): the layout's number, and the helper's if it changed, in `SEAMS` and in the list, with a row for the drawer entry.
  - `app/views/settings/preferences/_zakah.html.erb`, `config/locales/views/zakah/en.yml` (change): "Open the Zakah page", to `zakah_path`, once the toggle is on (Contracts, Elsewhere).
  - `test/system/zakah_test.rb` (change): at 390 x 844 the card doesn't scroll sideways and the drawer's entry opens the page (Assumptions, `[ACK]`); Preferences shows the link once zakah is on.
  - `docs/onboarding/zakah.md` (`:12`), `docs/zakah-rules.md` (`:154`), `docs/design-zakah/the-card.md` (change)
- **Criteria:** AC99; the batch's AC69 and AC70
- **Decisions built:** D10; D11; J5.
- **Records:** the seam list and the design doc; no ADR (the split's choices).
- **Check:** `test/architecture/zakah_seams_test.rb`, `test/system/zakah_test.rb` (selenium), and `test/controllers/settings/preferences_controller_test.rb`, which passes with no edit.

### Batch 3: A recorded year can be corrected

- **Status:** Merged
- **Parent issue:** #65
- **Planned at:** `dc5a4ec22` (`main`, with Batches 1 and 4 merged; the spec branch changes no app code)
- **Order:** built once Batch 2's PR is merged, on its code (Sequence). 3.1, 3.2, 3.3, 3.4 and 3.5, in turn. 3.2 and 3.3 don't need each other, but every sub-issue adds to `docs/design-zakah/completed-years.md`, and 3.1, 3.3 and 3.4 all change the recorder and its test file.

Once merged, an unpaid recorded year has Recalculate: a dialog shows that year and each unpaid year after it, before and after, worked out with the user's answers as they are now, and saves all of them or none. The start-date form asks for the start of the current zakah year. When the date reaches back over a completed year, or years are on record, it asks what the date means and acts on the answer: "I already paid those years", "Correct my original date" with a preview, or "Start a new hawl". A date before a recorded year is no longer saved and then ignored.

It builds J3's correction and J4's start-date form: D6, D7, D12, the recorder's entry points for them (Contracts, `Zakah::YearRecorder`: preview, apply, start a new hawl, already paid), the two `recalculation` routes and the new params of `PATCH /zakah/hawl` (Contracts, Routes), and the words under "Paying and correcting" (Recalculate's rows) and "The start-date form". With it `project.md` D6 is built in full.

Its criteria take AC100 on, and its records ADR-0018 to ADR-0020: Batch 2 has AC60 to AC99 and ADR-0014 to ADR-0017, so the two can be planned at the same time.

**The check before the split,** 2026-12-13, at `dc5a4ec22`: PRs #50 and #51 were read, and what this batch leans on was compared with the code and run where a run could show it. The throwaway test and its output are in the owner's `journey-design/assumptions/` (`batch3_check_test.rb`, `batch3-check-output.txt`: 3 runs, no errors).

- **The contracts hold.**
  - `Zakah::Hawl.new` takes `start_on:` (`app/models/zakah/hawl.rb:50`, `:64-65`), and a walk from a given start pays no attention to the rows. With the old start's two rows in place (2026-06-16 at 500, 2027-06-06 at 750), a walk from 2025-07-10 completed on 2026-06-30, and the next, from 2026-06-30, was still running on 2027-06-07. So a corrected start can be previewed one year after the other while the old rows exist.
  - A walk that breaks names the day: for a year walked from its row's start with a drop to 100, `status.reset.on` was 2025-10-01 (`app/models/zakah/hawl.rb:93-98`). The preview's "the hawl broke on %{on}" needs it, and the recorder's `assess` drops it today (`app/models/zakah/year_recorder.rb:145`).
  - The recorder's lock, zone, waits and stops are as Contracts say (`app/models/zakah/year_recorder.rb:59-64`, `:32`, `:141`, `:14-16`). Years are named by their anniversary in the routes (`config/routes.rb:516-518`), and a controller finds one among the report's years or answers 404 (`app/controllers/zakah/payments_controller.rb:43-46`).
  - The start-date form and its controller are still the team round's (`app/controllers/zakah/hawl_controller.rb`, `app/views/zakah/hawl/edit.html.erb`).
- **What PR #50 decided on the way that this batch follows.**
  - A dialog's error shows the dialog again with 422, and a year the request can't handle goes back to the page with a flash (`app/controllers/zakah/payments_controller.rb:19`, `:28-31`). An error replaces the page behind the dialog, in both dialogs alike (its review note A7, rejected for one dialog alone). The two new dialogs do the same.
  - Mark paid checks the amount the dialog showed and not its currency (#52, open, the owner's). A preview's digest covers each amount with its currency, so the same finding doesn't come back here.
  - While any row is `unknown` the recorder records no new year and the report lists no provisional one, not only while the newest row is (`app/models/zakah/year_recorder.rb:121-122`, `app/models/zakah/report.rb:80`; its review note A1). The next point comes from it.
- **One part of the design didn't hold, and D12 settles it (below).**

**A start confirmed after a year that can't be worked out is followed (D12). Agreed by the owner on 2026-12-14.** Example G's user has one year, 2023-05-22, recorded as `unknown`: the account's history in Sure starts in 2026, so no answer and no fix in Sure will ever work that year out. Nothing in this batch as designed gets them off it:

- "I already paid those years" and "Start a new hawl" save a later start, and the page ignores it. Run: with the stored start moved to 2026-04-19, and to 2026-03-19, the running cycle was still 2022-06-01 to 2023-05-22, incomplete, and the recorder stopped with `:unknown` (`app/models/zakah/report.rb:74`, `:89-94`; `app/models/zakah/year_recorder.rb:121-122`). That is "saved and then ignored" again, the fault D7 is there to remove.
- "Correct my original date" replaces the unpaid rows on or after the new date, and this row is before it.
- Recalculate gives "Nothing changes".

A new user reaches it in two steps: an old date with "Correct my original date" or "Start a new hawl" records the unknown year, and no later answer removes it.

- **The rule.** "Nothing is worked out past a year whose outcome is unknown" (`project.md` D6) covers the cycle that chains from that year, and not a start the user confirmed after it. D12 in Decisions has the rule, its reasons, what was rejected and what it costs. Run: with the unknown row taken away, the same data gave a running hawl from 2026-03-19 to 2027-03-08.
- **Where it is written above:** D12 in Decisions (ADR-0019); Design, "The report answers with a state"; Contracts, `Zakah::Report` (the bullet on an `unknown` row before a confirmed start); the invariant "The recorder never records past ... one whose outcome is `unknown`"; and `project.md` D6's paragraph on an unknown year. 3.3 builds it.

**The choices this split made,** where the design is silent. Each stands unless the owner says otherwise.

1. **Confirm sends "Start a new hawl", or "Correct my original date" for a date on or before a recorded year.** The page's Confirm button patches the found date with no `meaning` (`app/views/zakah/_hawl.html.erb:68-69`; Batch 2 moves it to the card). D7's question would apply to it often: after a year with nothing due there are years on record, and a start found more than a Hijri year back implies a completed one (the finder looks back a calendar year, `app/models/zakah/price_history.rb:19`; the system test's own case, `test/system/zakah_test.rb:59`). The button sends `meaning: new_hawl`, the one of the three answers that fits a date the app found after the latest recorded anniversary. On a first visit there is no old start to record from.
   - The found date isn't always later than every recorded year, as the split first took it to be. In two cases it is on or before the latest recorded anniversary (Design, The start-date form): the newest row is `unknown` and its walk now breaks (`app/models/zakah/report.rb:89-94`, `app/models/zakah/hawl.rb:151-163`), or the start was cleared before this batch with years on record (choice 2). "Start a new hawl" would refuse that date.
   - So for such a date the button sends `meaning: correct`, and the user sees the correction's preview and saves it (the owner, 2026-12-14). The report says which meaning (`confirm_meaning`, Contracts, `Zakah::Report`), as the card is drawn from the report alone.
   - The cost, accepted: in the second case a paid year in the way still refuses it, with the paid-year refusal's words, until that payment is undone.
   - Not picked: a Confirm that is refused; the card offering the start-date form in place of Confirm.
   - The form itself still asks: a date sent with no `meaning` where the question applies saves nothing and shows the form with the question.
2. **An empty date clears the start only while no zakah year has ended** (P18, agreed by the owner on 2026-12-14; `app/views/zakah/hawl/edit.html.erb:9`, the hint "Leave it empty to remove your date."). While no year is on record and none has completed under the current start, an empty date removes the start and its confirmation. Otherwise it saves nothing, the form says "A zakah year has already ended, so your start date can't be removed. Choose a date.", and the hint isn't shown.
   - The split first had an empty date go through "Start a new hawl" with no date: the years completed under the old start recorded, then the start cleared. The criteria's run showed where that ends. With the year on record and no start confirmed, the page finds that year's own start (Example A: 2025-06-26) and offers Confirm. Confirm sent "Start a new hawl" (choice 1 as first written), which is refused, because that date is before 2026-06-16. Choice 1 took a found date to be later than every recorded year, and it isn't once the start is cleared. P18 keeps a start from being cleared that way again. For a start cleared before this batch, Confirm now sends "Correct my original date" (choice 1).
   - Not picked: keeping that, with a Confirm that is refused each time; keeping the finder from proposing a date before a recorded year, which changes the walk Batch 1 built; or asking the question for an empty date, where two of the three answers mean nothing.
   - The cost: once a year has ended, the user can't ask the app to find the start again. They type a date.
3. **"Start a new hawl" records the old start's years that ended before the new date,** not every year that has ended by today. A new hawl dated inside what would have been a later year says that year never completed. Recording it would be wrong, and the new date would then be refused as "on or before the latest recorded anniversary".
4. **Recalculate waits for accounts never asked about,** as the job does: D5 exempts only Mark paid. It waits for prices only while their import runs (Failure modes, "the user's own requests"). The dialog's words for both waits are P14's (Contracts, Paying and correcting).
5. **The report's year says whether Recalculate is offered on it,** beyond the fields Contracts list for `Zakah::Report::Year`, so the history's button and the route's 404 follow one rule.
6. **Records.** ADR-0018 for D6, ADR-0019 for D12, ADR-0020 for D7. Everything goes into `docs/design-zakah/completed-years.md`; no second design doc.

**Left to its criteria pass,** words Contracts don't give:

- From Batch 1's spec review: the form's question, "This date means a zakah year has already ended. Which is it?", doesn't fit the case D7 gained, a year completed under the current start with no row when the new date implies none; "I already paid those years" reads oddly there too.
- What the Recalculate dialog says while prices are importing, and while an account was never asked about. Paying has "Prices for this year are still coming in." (`config/locales/views/zakah/en.yml:147`).
- "Try again after %{time}" has no time while an import is still running: `retry_at` is nil then (`app/models/zakah/year_recorder.rb:11-13`).
- A year a corrected start adds: "%{date}: %{before} → %{after}" has no "before" for a year that had no row.
- What the page says after each save. Today there is one notice, "Hawl start date saved." (`config/locales/views/zakah/hawl/en.yml:32`).

These five are P12 to P16 under Criteria. All five are agreed and written in Contracts, P13 in the form the owner chose after a run.

**Also left to it, from D12:** which rows count as "the years after" an `unknown` year once a later confirmed start has rows of its own. Recalculate removes the unpaid years after a year that comes out unknown (Design, "Paying, undoing, recalculating"; 3.1), and the job's re-check sets `nothing_due` only when no row follows (Failure modes). Both were written when every later row chained from that year. Under D12 a row that follows a later confirmed start doesn't chain from it, so as first written Recalculate on the unknown year would have shown that row as removed. Settled as P17, agreed by the owner on 2026-12-14: a year follows from the one before it when its `start_on` is that year's anniversary (Design, "Paying, undoing, recalculating"). The re-check setting `nothing_due` when no row follows from the year is safe: a year with nothing due withdraws only the start of the year that follows from it.

**Shared with Batch 2,** beyond the Sequence line's two locale files and `config/routes.rb`. Batch 2's split is PR #55, read at `27753f497`. This batch is built after Batch 2's PR is merged, on its code (Sequence).

- **Files:** `app/models/zakah/report.rb` and `app/models/zakah/report/year.rb` (2.1 adds the state and the headline; this batch the rule of choice 5, D12 and `confirm_meaning`), `app/models/zakah/year_recorder.rb` (2.1 moves its "never asked" and "left out" methods), `app/views/zakah/_hawl.html.erb`, `test/views/zakah/hawl_test.rb` and `test/system/zakah_test.rb`. Also the card's files: `app/views/zakah/_summary.html.erb` and `test/views/zakah/summary_test.rb` (2.4 to 2.6; this batch Confirm's `meaning` and `earlier_year_unknown`'s action), and `app/helpers/zakah_helper.rb` and `test/helpers/zakah_helper_test.rb` (2.6's `zakah_gap_action`).
- **Confirm.** 2.4 takes the Confirm button out of the hawl step and puts it on the card, sending `meaning` `new_hawl` (AC93). 3.5 changes that button: it sends the report's `confirm_meaning`, which is `correct` for a date found on or before the latest recorded anniversary (choice 1). AC93's criterion isn't rewritten: wherever its test's date found is after every recorded anniversary, the button still sends `new_hawl`. 3.5 adds the `correct` case to that test, `test/views/zakah/summary_test.rb`, and changes any of its cases that has a date found on or before a recorded anniversary.
- **Unknown years.** PR #55 proposes a blocker for a cycle an earlier unknown year holds back (`earlier_year_unknown`, state `incomplete`), and names Recalculate as its way out. It and D12 change the same lines (`app/models/zakah/report.rb:79-80`) and fit together: D12 says when an unknown year stops holding back, and the blocker covers the cases it still does. Recalculate isn't offered on a year with a paid year after it, which is the case PR #55 describes, so with D12 that blocker's way out is the start-date form: a start confirmed after the unknown year. Where Recalculate is offered on that year, Recalculate is its way out. Batch 2's AC97 gives `earlier_year_unknown` no action. 3.2 gives it one, as Contracts, the blocker's way out, say (the owner, 2026-12-14). It changes AC97's test for that reason in `test/helpers/zakah_helper_test.rb`.
- **Clearing the date.** Read again at `dd573ae8a`, after Batch 2's spec review: PR #55 now writes this split's first choice 2 into Design, "The start-date form" ("Clearing the date ... asks nothing: the years completed under the old start are recorded first ... and then the date and its confirmation are cleared"). P18 replaced that choice on 2026-12-14 (choice 2, above), so where the two meet P18's paragraph stands and PR #55's goes. Its next paragraph said that the date the card confirms is never on or before a recorded anniversary. That doesn't hold once a start is cleared with a year on record, when the date found is that year's own start (choice 2's run), or after an `unknown` row whose walk breaks. Choice 1 now covers both, and Design, The start-date form, says so. The two branches also conflict in text there and in Contracts, `Zakah::Report`, where each added a paragraph; the second to merge keeps both. Done on 2026-12-14, when `main` at `0e234899e` (PR #55 merged) was merged into this branch: P18's paragraph replaced PR #55's in Design, both paragraphs of `Zakah::Report` are kept, and the two other places PR #55 stated the old rule now state P18's: the "Start a new hawl" row of Contracts, `Zakah::YearRecorder`, and Failure modes' row on a start cleared while a completed year has no row.
- **Nisab reached on a lost anniversary.** Added on 2026-12-14, after this batch was approved, by the owner's decision on PR #71's review note Q1. On the anniversary of a year recorded with nothing due, with wealth back at nisab the same day, PR #71's card and tool say "below nisab" with a negative amount, and its review left that to the owner. Run on PR #71's code: Example C recorded on 2026-06-16, then 1,000 in Checking Account that day, gives "-$405.00 below nisab", and `start_found` with 2026-06-17 the next day. The owner merged PR #71 as it was and put the fix here, in 3.2, where the blocker has Recalculate as its way out (Contracts, `Zakah::Report`, nisab reached on a lost anniversary, and The card's words; AC142). For it 3.2 changes `Zakah::Hawl#discover_start`, the lines PR #71's A1 changed (`app/models/zakah/hawl.rb:153-161`). No other sub-issue of this batch changes the walk.

This batch changes no number of `project.md` D3's test: its one line in a file of Sure's is the new route, which doesn't mention zakah (3.2, Don't).

#### Criteria

Agreed by the owner on 2026-12-14, with the seven points the draft proposed (below), and the eleven batch criteria as what he would try. Six points are as the draft recommended. P13 is as he chose after a run showed the draft's fault, and AC100, AC103, AC106, AC110 and AC119 were reworded for it and AC140 added. AC142 was added on 2026-12-14, after the approval, by his decision on PR #71's review note Q1 (above, Shared with Batch 2).

The values were run through the walk and the recorder as they are on `main` (the owner's `journey-design/assumptions/batch3_criteria_examples_test.rb` and `batch3-criteria-examples-output.txt`: 14 runs, no errors; for P13's cases, `batch3_p13_record_compare_test.rb` and `batch3-p13-record-compare-output.txt`: 6 runs, no errors; for AC138's unknown year whose walk breaks, added in the spec review, `batch3_review_confirm_meaning_test.rb` and `batch3-review-confirm-meaning-output.txt`: 1 run, no errors; for AC142, `batch2_q1_lost_anniversary_same_day_test.rb` and `batch2-q1-lost-anniversary-same-day-output.txt` for the day as PR #71 left it and the day after, and `batch3_ac142_recalculate_test.rb` and `batch3-ac142-recalculate-output.txt` for the year walked again: 1 run each, no errors). Nothing of this batch is built, so each year was worked out the way its preview will be: one walk from a given start, valued as the recorder values a year.

**The examples** the criteria use. Batch 1's A, B, C, D and G are used as written there. Dates are in the family's time zone and are shown in the family's date format. Amounts are in USD. Unless an example says otherwise, gold is 100 a gram and silver 1 a gram on every day, so the nisab is 595; the madhab is Maliki; and every visible account has an answer in the accounts form. "Recorded" means the job has run, so the year has its row and its record.

- **Q, a forgotten account.** B, opened on 2027-06-07, with both years recorded: 2026-06-16 at 500.00 and 2027-06-06 at 750.00. New savings (D's account: 5,000 from 2026-01-10) is answered and left unticked. With it ticked the years are 625.00 (2.5% of 25,000) and 875.00 (2.5% of 35,000), and 197 of the first year's 355 days can't be checked, because New savings has no balance before 2026-01-10.
- **R, a drop found later.** A, recorded at 500.00. Then Checking Account's history is corrected in Sure: 100 from 2025-10-01 to 2025-10-30. Walked again, the hawl broke on 2025-10-01, and the start found is 2025-10-31.
- **S, nothing due after all.** B under Hanafi, both years recorded. Then Checking Account's balance on 2026-06-16 is corrected to 400, with 30,000 again from the day after. Walked again, the first year has nothing due. With that year alone on record, the start found is 2026-06-17.
- **T, a late history.** Q's two rows. "Late savings" is ticked: its history starts on 2026-06-17 with 5,000, not from a recorded zero. Walked again, the first year can't be worked out, and its reason is "Late savings: its balance history starts on 2026-06-17, and not from a recorded zero, so the days before are unknown."
- **U, a corrected start.** B, both years recorded. A year counted from 2025-07-10 ends on 2026-06-30 at 750.00 (30,000 that day). The next ends on 2027-06-20, also at 750.00, and hasn't ended on 2027-06-07.
- **V, a EUR account.** A, recorded at 500.00. "Euro savings", in EUR, holds a recorded 0 from 2025-06-20 and 1,000 from 2026-01-10, and is ticked. No EUR to USD rate is stored. With 1.2 stored for every day, the year is 530.00 (2.5% of 21,200).
- **W, a year saved before this round.** A's balances and start, with one row: 2026-06-16, due 250.00, unpaid, with no start and an empty record. Walked again it is 500.00.
- **Y, an account that adds nothing.** B, both years recorded. "Empty pot" holds 0 from 2026-01-10, with no balance before, and is ticked. Walked again the years are still 500.00 and 750.00. Both records gain Empty pot at 0.00, and 197 of the first year's 355 days can't be checked.
- **X, after a year that can't be worked out.** G, with 2023-05-22 recorded as unknown, and the stored start then moved to 2026-04-19, the latest anniversary of 2022-06-01 on or before 2026-06-17. A hawl from 2026-04-19 ends on 2027-04-09, 296 days after 2026-06-17, at 250.00 (2.5% of 10,000).

**Read from the text, not new.** Three edges the criteria state, each as the sections above already have it:

- "I already paid those years" is refused by the start it would store, the date's latest anniversary, and not by the date typed (Design, "The start-date form"). So Example G's user, typing 2022-06-01 with 2023-05-22 on record, is taken: 2026-04-19 is after it.
- "On or before the latest recorded anniversary" includes that anniversary itself. "Start a new hawl" records the old start's years that ended before the new date (choice 3), so a new hawl dated on an anniversary records nothing for the year that would have ended that day. Had it been recorded, the new date would be refused.
- `needs_recording?` waits on the provisional year's prices, not an earlier unknown row's (D12), when there is a provisional year. With none, the unknown row's own prices are still the ones it waits on, or a visit would queue the job every time. With two `unknown` rows, it checks each one's prices separately (Contracts, `Zakah::Report`, the bullet on an `unknown` row before a confirmed start).

**The seven points the draft proposed are agreed** (the owner, 2026-12-14), and written where they belong. Six are as recommended; P13 is as he chose after its run. The criteria name them by number. Batch 2 has P1 to P11.

- **P12**, the preview's lines: Contracts, Paying and correcting (a preview's lines) and The start-date form (the correction's preview). A year that stays the same keeps its line because leaving it out would hide that it was worked out again.
- **P13**, when no year's outcome or amount changes: Contracts, Paying and correcting, and `Zakah::YearRecorder` (the preview says whether each record differs). The dialog goes by what Save would write.
  - The draft had "Nothing changes." with Save always offered, because Save also writes each row's start and record (3.1, the apply).
  - The run, on Example B with both years recorded: with nothing touched, each stored record equals the one worked out again, Example G's unknown year included, so that Save would write nothing. With Example Y's account ticked, or Checking Account renamed, outcome, amount and start are equal and the records differ, so "Nothing changes." would be false.
  - Not picked: the draft as it was; the words alone ("No year's result changes. Saving updates what counted.", Save always offered), which still offers a save that does nothing; and no Save unless an outcome or amount changes, which leaves the record stale and an unknown year showing a reason the user has since fixed, since the reason is read from the record (Contracts, The year's row) and the job's re-check doesn't write it.
  - The cost: the preview compares each row's record with the one worked out again. A record in a second currency wasn't run.
- **P14**, the waits: Contracts, Paying and correcting (Recalculate's waits) and The start-date form (waiting for prices).
- **P15**, the question, one wording for all three cases: Contracts, The start-date form. The old one was false when the date implies no year (above, "Left to its criteria pass").
- **P16**, the notices: Contracts, Paying and correcting (after Recalculate saves) and The start-date form (notices).
- **P17**, the years that follow from a year: Design, "Paying, undoing, recalculating"; Failure modes, the job's re-check; above, "Also left to it, from D12".
- **P18**, an empty date: Design, "The start-date form"; Contracts, The start-date form; choice 2 of the split, with what was not picked and the cost.

The whole batch, from the user's side:

| # | Criterion | Checked by | Completed by |
|---|---|---|---|
| AC100 | **A forgotten account.** Example Q. Each year in the history has Recalculate. Opened for 2026-06-16, the dialog says "Recalculate with your answers today" and "Nothing changes.", with no Save these results (P13). After the accounts form is saved with New savings ticked, it lists "2026-06-16: $500.00 → $625.00" and "2027-06-06: $750.00 → $875.00", with Save these results, and the history still shows $500.00 and $750.00. After Save the history shows $625.00 and $875.00, both Due. What counted for 2026-06-16 lists Checking Account at $20,000.00 and New savings at $5,000.00, and the year says "197 of 355 days couldn't be checked." Opened for 2027-06-06 instead, the dialog lists that year alone. | `test/controllers/zakah/recalculations_controller_test.rb`: `GET /zakah/years/:anniversary_on/recalculation/new`, `PATCH /zakah/accounts`, `POST /zakah/years/:anniversary_on/recalculation`, `GET /zakah` | 3.2 |
| AC101 | **A drop found later.** Example R. The dialog says "2026-06-16: removed, because the hawl broke on 2025-10-01". Until Save nothing changes: the year is still Due at $500.00. After Save the history lists no year, and the page shows the hawl reset on 2025-10-01, with 2025-10-31 as the date found. | `recalculations_controller_test.rb`: the two routes, then `GET /zakah` | 3.2 |
| AC102 | **A paid year is never touched.** Example Q with New savings ticked. With 2027-06-06 marked paid, neither year has Recalculate, and `/zakah/years/2026-06-16/recalculation/new` answers 404. After that payment is undone, both have it again. With 2026-06-16 paid instead, Recalculate on 2027-06-06 lists that year alone. After Save it is $875.00, and 2026-06-16 is still $500.00, paid, with the record it had. | `recalculations_controller_test.rb`, with the payment routes | 3.2 |
| AC103 | **Something changed while the dialog was open.** Example Q with New savings ticked. The dialog is opened and lists the two lines of AC100. New savings is then unticked, as from another tab. Save saves nothing: the dialog shows again with "Something changed since you opened this. Check the new results." and "Nothing changes.", with no Save, and the history still shows $500.00 and $750.00. | `recalculations_controller_test.rb`: `PATCH /zakah/accounts`, `GET` new, `PATCH /zakah/accounts`, `POST` with the first digest, `GET /zakah` | 3.2 |
| AC104 | **An account never asked about.** Example A recorded at $500.00, then New savings added in Sure and not answered. Recalculate says "Choose for these accounts first: New savings." with Review accounts, and has no Save (P14). Posting it saves nothing. Once the accounts form is saved with New savings ticked, the dialog lists "2026-06-16: $500.00 → $625.00". | `recalculations_controller_test.rb` | 3.2 |
| AC105 | **A truthful old date.** A new user with Example G's account and no start, on 2026-06-17. The form's field is "Start of your current zakah year". Saving 2022-06-01 saves nothing and asks "What does this date mean for the zakah years that have already ended?" (P15), with the three answers. "I already paid those years" says "Your zakah year starts on 2026-04-19, its latest anniversary. Nothing earlier is recorded." Chosen, it stores 2026-04-19, confirmed, and the notice says "Your zakah year starts on 2026-04-19." (P16). The hawl step says the hawl completes on 2027-04-09, no year is listed, and opening the page queues no recording. Before this round the same date saved four years, three of which couldn't be paid (R2). | `test/controllers/zakah/hawl_controller_test.rb`: `PATCH /zakah/hawl` without and with `meaning`, then `GET /zakah` | 3.5 |
| AC106 | **Getting off a year that can't be worked out** (D12). Example G with 2023-05-22 recorded: "Not worked out yet", its reason, "Fixed this?" and Recalculate, which says "Nothing changes." and has no Save. The form with 2022-06-01 and "I already paid those years" stores 2026-04-19. The hawl step then says the hawl completes on 2027-04-09, and 2023-05-22 is still listed. Before this batch the page stayed on 2023-05-22 whatever start was saved (the run before the split). Opened on 2027-04-10, the history lists 2027-04-09 at $250.00, "Not recorded yet", above 2023-05-22. After the job it is recorded, with Mark as paid. | `hawl_controller_test.rb`: `PATCH /zakah/hawl`, `GET /zakah`, the queued job performed, `GET /zakah` | 3.5 |
| AC107 | **Correcting the date, with a preview.** Example U. The form with 2025-07-10 and "Correct my original date" saves nothing and lists "2026-06-16: removed, because your zakah years now count from 2025-07-10", "2026-06-30: new, $750.00" and "2027-06-06: removed, because your zakah years now count from 2025-07-10" (P12), with Save these results. After Save the notice says "Hawl start date corrected.", the history lists one year, 2026-06-30, Due at $750.00, and the hawl step says the hawl completes on 2027-06-20. With 2026-06-16 marked paid first, the form says "The year due 2026-06-16 is marked as paid. Undo that payment before you correct the date." and nothing is saved. After Undo the correction goes through. | `hawl_controller_test.rb`: `PATCH /zakah/hawl` with `meaning` `correct`, then with `preview_digest` | 3.5 |
| AC108 | **A new hawl keeps the year that ended.** Example A on 2026-06-17, before any job has run. The form with 2026-06-17 asks the question, because a year has ended under the current start. With "Start a new hawl" the history lists 2026-06-16 as Due at $500.00, without "Not recorded yet" and with What counted, and the hawl step says the hawl completes on 2027-06-07. Before this batch the year was dropped (Batch 1, above). In Example D, where New savings isn't answered, nothing is saved: "Choose for these accounts first: New savings. Your date hasn't changed." with Review accounts, the start is still 2025-06-26, and the year is still "Not recorded yet". | `hawl_controller_test.rb`: `PATCH /zakah/hawl` with `meaning` `new_hawl`, then `GET /zakah` | 3.5 |
| AC109 | **A date before a recorded year is refused, not ignored.** Example A recorded. The form with 2026-03-01 and "Start a new hawl" says "Choose a date after 2026-06-16, your latest recorded anniversary, or choose "Correct my original date"." and saves nothing: the start is still 2025-06-26. The same for 2025-06-01 with "I already paid those years", whose latest anniversary, 2026-05-22, is before 2026-06-16. With 2026-06-17 and "Start a new hawl" the start is saved, and the hawl step says the hawl completes on 2027-06-07. Before this round such a date was saved and then ignored (Assumptions). | `hawl_controller_test.rb`: `PATCH /zakah/hawl` | 3.5 |
| AC110 | **In a browser.** Example A's balances with no start, on 2026-06-17. Confirm this date saves 2025-06-26 with no question, and the history lists the year due 2026-06-16. In the start-date dialog, saving 2026-06-17 shows the question with its three answers. With "Start a new hawl" chosen and saved, the page lists that year as Due at $500.00, and the hawl step says the hawl completes on 2027-06-07. The year's Recalculate opens a dialog titled "Recalculate with your answers today" that says "Nothing changes." and has no Save these results. Once it is closed, the page still lists the year as Due at $500.00. | `test/system/zakah_test.rb` | 3.5 |

**By hand,** the owner's: how the two dialogs read. The PR carries a screenshot of the Recalculate dialog with changes, with a removed year, with "Nothing changes." and with the results staying the same, and of the form with the question, with a correction's preview and with each refusal.

Each sub-issue:

| # | Criterion | Checked by | Sub-issue |
|---|---|---|---|
| AC111 | The preview. Example Q with New savings ticked, for 2026-06-16: two changes, oldest first. 2026-06-16 is `due` 500.00 before and `due` 625.00 after, with the start 2025-06-26 on both sides. 2027-06-06 is 750.00 and 875.00, with the start 2026-06-16. For 2027-06-06: that year alone. With New savings unticked, each change has the same before and after. It answers nothing for a year Recalculate isn't offered on: Example A's year before it is recorded, 2026-06-16 once it is paid, and 2026-06-16 while 2027-06-06 is paid. Taking a preview changes no row. | `test/models/zakah/year_recorder_test.rb`: the recorder's "preview a recalculation" | 3.1 |
| AC112 | Each year is walked from its own row's start. Example A recorded, then a new hawl confirmed from 2026-08-01, with New savings ticked, read on 2027-06-07: the preview for 2026-06-16 is 500.00 → 625.00 with the start 2025-06-26, not the cycle from 2026-08-01. | `year_recorder_test.rb` | 3.1 |
| AC113 | A year that breaks, or comes out with nothing due or unknown. B recorded, with R's drop: both years are removed, each naming the break on 2025-10-01. Example S: 2026-06-16 is `due` 500.00 → `nothing_due`, and 2027-06-06 is removed because nothing was due on 2026-06-16. Example T: 2026-06-16 is `due` 500.00 → `unknown`, and 2027-06-06 is removed because 2026-06-16 can't be worked out. | `year_recorder_test.rb` | 3.1 |
| AC114 | Saving, each preview applied with its own digest. Example Q ticked: both rows keep their ids and `created_at`, and hold 625.00 and 875.00, with records whose nets are 25,000 and 35,000 and whose accounts include New savings at 5,000. B with R's drop: no row is left. Example S: 2026-06-16 is `nothing_due` with no amount and a record whose net is 400.00, and 2027-06-06 is gone. Example T: 2026-06-16 is `unknown` with no amount and the gap `before_history`, Late savings, 2026-06-17, and 2027-06-06 is gone. Once Late savings is unticked again, the job makes 2026-06-16 `due` at 500.00 and records 2027-06-06 again at 750.00. | `year_recorder_test.rb`: "apply that change", then "record what is pending" | 3.1 |
| AC115 | A preview is applied only if a fresh one has the same digest. Example Q: a preview taken while New savings is unticked, applied after it is ticked, saves nothing. Every row is as it was, `updated_at` included, and the answer is the new preview, 625.00 and 875.00. Applying that one saves. Applied a second time with the same digest, it saves nothing more and answers a preview whose before and after are equal. Example A recorded and a preview taken, then the family's currency changed to EUR, with USD to EUR at 1 and gold and silver priced in EUR as they are in USD: applying saves nothing, and the new preview is 500.00 USD → 500.00 EUR. | `year_recorder_test.rb` | 3.1 |
| AC116 | The waits. Example A recorded, with New savings added and not answered: the preview stops with `:never_asked`, naming New savings, and applying saves nothing. Example V: it stops with `:prices_importing`, and an import of EUR to USD covering 2025-06-26 to 2026-06-16 is queued. Once that import has run and stored nothing, the preview is 500.00 → `unknown`, with the gap `missing_fx_rate`, Euro savings, 2026-06-16: it doesn't wait for a retry. With 1.2 stored for every day it is 500.00 → 530.00. | `year_recorder_test.rb`, with `assert_enqueued_with` and the job performed | 3.1 |
| AC117 | Example W. The preview is 250.00 → 500.00, with no start before and 2025-06-26 after. Applied, the row has that start and a record whose net is 20,000, and keeps its `created_at`. With the stored start since moved to 2026-08-01, read on 2027-06-07, the walk no longer ends on 2026-06-16: before and after are equal, and applying leaves the row with no start and an empty record. | `year_recorder_test.rb` | 3.1 |
| AC118 | Only the years that follow from it (P17). Example X with 2027-04-09 recorded at 250.00 from the start 2026-04-19, read on 2027-04-10: the preview for 2023-05-22 has that year alone, `unknown` before and after, and applying leaves 2027-04-09 as it was. Example Q with New savings ticked and the second row's `start_on` emptied: that row still follows 2026-06-16, and is in its preview at 875.00. | `year_recorder_test.rb` | 3.1 |
| AC140 | Whether a record differs (P13). Example B, both years recorded and nothing touched: each change has the same before and after, and neither says its record differs. The same for Example Q recorded with New savings unticked, ticked and then unticked again, and for Example G's unknown year. Example Y: before and after are equal for both years, and both say their record differs; applied, both rows keep their amounts, ids and `created_at`, their records list Empty pot at 0.00, and 2026-06-16's days are 355 with 197 unchecked. With Checking Account renamed to "Main checking" in Sure: both say it, and applied, both records name Main checking. A preview taken after that rename, applied after a second rename to "Joint checking": nothing saved, and the answer is the new preview. | `year_recorder_test.rb` | 3.1 |
| AC119 | The dialog's words (Contracts, Paying and correcting; P12, P13). The title is "Recalculate with your answers today". Example Q ticked: the two lines of AC100 and the button "Save these results". Example Q unticked: "Nothing changes.", and no button. Example Y: "The results stay the same, but what counted for them has changed.", with the button and no line; after Save the history shows $500.00 and $750.00, 2026-06-16 says "197 of 355 days couldn't be checked.", and its What counted lists Empty pot at $0.00. B with R's drop: "2026-06-16: removed, because the hawl broke on 2025-10-01", and the same for 2027-06-06. Example S: "2026-06-16: $500.00 → Nothing due" and "2027-06-06: removed, because nothing was due on 2026-06-16". Example T: "2026-06-16: $500.00 → Not worked out yet" and "2027-06-06: removed, because 2026-06-16 can't be worked out yet". Example Q with New savings ticked and holding a recorded 0 until 5,000 from 2026-07-01: "2026-06-16: $500.00 → $500.00" and "2027-06-06: $750.00 → $875.00". | `recalculations_controller_test.rb`: `GET /zakah/years/:anniversary_on/recalculation/new`; for Example Y's save, `POST /zakah/years/:anniversary_on/recalculation`, then `GET /zakah` | 3.2 |
| AC120 | The routes. For Example A's year before it is recorded, a paid year, a year with a paid year after it, 2026-06-15 (no anniversary), "abc", and an anniversary only another user has a year for, `new` and `create` answer 404 and change nothing. With zakah turned off they redirect to the dashboard, as every zakah route does. `create` with the digest the dialog carried saves and goes back to the page with "Recalculated years saved." (P16). With another digest: 422, the dialog again with "Something changed since you opened this. Check the new results.", nothing saved. Example Q with the dialog opened for 2026-06-16 and 2027-06-06 then marked paid: `create` answers 404 and saves nothing. Example R, the dialog for 2026-06-16 opened in two tabs and saved from the first: the second `create` answers 404. | `recalculations_controller_test.rb` | 3.2 |
| AC121 | The waits' words (P14). Example A recorded with New savings not answered: "Choose for these accounts first: New savings.", Review accounts to the accounts form, and no Save these results. Example V while its import is queued: "Prices for these years are still coming in. Try again in a few minutes.", and no Save. In both, `create` saves nothing and shows the same. | `recalculations_controller_test.rb` | 3.2 |
| AC122 | Whether Recalculate is offered, as each of the report's years says (choice 5). Example Q: both years. With 2027-06-06 paid: neither. With 2026-06-16 paid: 2027-06-06 only. Example A's year before it is recorded: no. Example C's year with nothing due, and Example G's unknown year: yes. A row saved before this round as `unknown`, with a paid year after it: no. | `test/models/zakah/report_test.rb`: `Zakah::Report#years` | 3.2 |
| AC123 | The history. Each year Recalculate is offered on has Recalculate, which opens `/zakah/years/<its anniversary>/recalculation/new` in the modal frame, and no other year has it. Example G's year shows its reason, then "Fixed this?" and Recalculate. Example X's 2023-05-22, with 2027-04-09 recorded and paid, shows its reason alone. A row saved before this round as `unknown`, with a paid year after it, shows neither: it has no record. | `test/views/zakah/history_test.rb`: the `_history` partial given the report's years | 3.2 |
| AC141 | `earlier_year_unknown`'s way out on the card (Contracts, the blocker's way out), in AC74's two cases. Example G, with its history then fixed in Sure: the card's `incomplete` action is Recalculate, which opens `/zakah/years/2023-05-22/recalculation/new` in the modal frame. A row `unknown` at 2025-06-26 with a paid year at 2026-06-16, read on 2027-06-07: the action is Confirm your hawl start date, which opens `/zakah/hawl/edit` in the modal frame. Batch 2's AC97 test, which asserts no action for this reason, changes to these. | `test/views/zakah/summary_test.rb` for the card; `test/helpers/zakah_helper_test.rb`: `zakah_gap_action` | 3.2 |
| AC142 | Nisab reached on a lost anniversary (Contracts, `Zakah::Report`, and The card's words). Example C recorded on 2026-06-16, its anniversary, and read that day. With 400 still in Checking Account: `:below_nisab` and "$195.00 below nisab", as before. With Checking Account's balance for that day then corrected to 1,000: the walk finds no start, doesn't say below nisab today, and gives one gap, `nisab_on_lost_anniversary`, dated 2026-06-17. The report's state is `:incomplete`, that gap is its one blocker, and `amount_to_nisab` is nil. The card's headline is "Your last hawl year ended today with nothing due. A new start can be found from 2026-06-17.", and its action is Recalculate, which opens `/zakah/years/2026-06-16/recalculation/new` in the modal frame. That dialog says "2026-06-16: Nothing due → $25.00". The tool gives `incomplete`, that message first in `gaps`, and no `amount_to_nisab`. Read on 2026-06-17 with the year left as it is: `:start_found`, with 2026-06-17 found, as before. PR #71's test of an account with no settled ruling ticked that day passes with no edit. | `test/models/zakah/hawl_test.rb`: `Zakah::Hawl#status`; `test/controllers/zakah_controller_test.rb`: `GET /zakah` and `Assistant::Function::GetZakah#call`, beside PR #71's test of that day; `test/helpers/zakah_helper_test.rb`: `zakah_gap_action`; `recalculations_controller_test.rb` for the dialog's line | 3.2 |
| AC124 | The seam list. `test/architecture/zakah_seams_test.rb` passes with no edit: `config/routes.rb` still has 3 lines that mention zakah. | `zakah_seams_test.rb`, unchanged | 3.2 |
| AC125 | The report follows a start confirmed after an unknown year. Example X read on 2026-06-17: `hawl` starts on 2026-04-19 and ends on 2027-04-09, not complete, and `years` is 2023-05-22 alone. On 2027-04-10: `years` is 2027-04-09, provisional and `due` at $250.00, then 2023-05-22, `unknown`. | `report_test.rb`: `Zakah::Report#hawl` and `#years` | 3.3 |
| AC126 | What still holds back. With the stored start at 2023-05-22, the unknown year's own anniversary, or with the start not confirmed: `hawl.anniversary_on` is 2023-05-22 and nothing is provisional, on 2026-06-17 and on 2027-04-10. The tests of Example G as Batch 1 records it (AC28, AC32), and of the unknown row saved before this round with a paid year after it, pass with no edit. | `report_test.rb`; `year_recorder_test.rb`, those tests unchanged | 3.3 |
| AC127 | `needs_recording?` in Example X. Right after the start is saved it is true, for the unknown row's re-check. After the job has re-checked the row it is false on 2026-06-17. On 2027-04-10 it is true, and false while the import for 2026-04-19 to 2027-04-09 is pending. It is true on 2027-04-10 though the prices of 2022-06-01 to 2023-05-22 are missing and waiting to retry: the year it waits on is the provisional one. On 2026-06-17, with those prices missing and waiting to retry, it is false: with no provisional year, the unknown row's prices are the ones it waits on. With 2027-04-09 also recorded as `unknown`, from the start 2026-04-19, and an answer then saved: on 2027-04-10 it is true, though 2023-05-22's prices are missing and waiting to retry. After the job, with 2023-05-22 still waiting, it is false. | `report_test.rb`: `Zakah::Report#needs_recording?` | 3.3 |
| AC128 | The recorder. Example X on 2027-04-10: recording what is pending writes 2027-04-09 as `due`, 250.00, with the start 2026-04-19, 355 days and none unchecked, and stops for nothing; 2023-05-22 is still `unknown`. It writes that year too when the prices of 2022-06-01 to 2023-05-22 are missing and their import is waiting to retry. With 2027-04-09 recorded as `unknown` instead, from the start 2026-04-19, and those prices still waiting, the re-check makes it `due` at 250.00. Mark paid on 2027-04-09 before the job has run records the year and pays it. With the stored start at 2023-05-22, or not confirmed, it writes nothing and stops with `:unknown`, as before. | `year_recorder_test.rb`; `test/controllers/zakah/payments_controller_test.rb` for Mark paid | 3.3 |
| AC129 | The job's re-check, with a later start's row (P17). Example C under Hanafi, with 1,000 from 2026-06-20 and the start 2026-06-20 confirmed, read on 2027-06-11. The rows are 2026-06-16, `unknown`, counted from 2025-06-26, and 2027-06-10, `due` at 25.00, counted from 2026-06-20. The re-check makes 2026-06-16 `nothing_due`, because 2027-06-10 doesn't follow from it, and leaves 2027-06-10 as it was. Batch 1's test of a row that does follow (AC30) passes with no edit. | `year_recorder_test.rb`: "record what is pending" | 3.3 |
| AC130 | "I already paid those years". With Example G's account and no start, 2022-06-01 on 2026-06-17 stores 2026-04-19, confirmed, and writes no row. Example A before it is recorded, with 2025-06-26: the start is 2026-06-16, and no row is written for the year that had ended. 2026-06-01, which has no anniversary yet, is stored as itself. Example A recorded, with 2025-06-01: `:start_before_recorded`, naming 2026-06-16, and nothing saved; the same with 2025-06-26, whose latest anniversary is 2026-06-16 itself. Example G recorded, with 2022-06-01: 2026-04-19 is stored. In Example D it doesn't wait: the start is stored though New savings isn't answered. | `year_recorder_test.rb`: the recorder's "already paid" | 3.4 |
| AC131 | "Start a new hawl". Example A before it is recorded, with 2026-06-17: the row 2026-06-16 is written, `due`, 500.00, counted from 2025-06-26, with its record, and the start is 2026-06-17, confirmed. B with no rows, with 2027-06-07: both years are written, 500.00 and 750.00, then the start. With 2026-09-01 instead: 2026-06-16 alone. Example A with 2026-06-10, or with 2026-06-16 itself: no row, and the start saved (choice 3). Example A recorded: 2026-03-01 and 2026-06-16 are refused with `:start_before_recorded`, naming 2026-06-16, and 2026-06-17 is saved. | `year_recorder_test.rb`: the recorder's "start a new hawl" | 3.4 |
| AC132 | A corrected start, previewed and saved. Example U: the changes, oldest first, are 2026-06-16 removed, 2026-06-30 added as `due` 750.00 counted from 2025-07-10, and 2027-06-06 removed. The preview changes no row and not the start. Applied with its digest: one row, 2026-06-30, `due` 750.00, start 2025-07-10, with a record whose net is 30,000, and the stored start 2025-07-10, confirmed. Read on 2027-07-01, 2027-06-20 is added too, at 750.00, counted from 2026-06-30. With Example G's account, no start and 2022-06-01: 2023-05-22 is added as `unknown`, and no later year. | `year_recorder_test.rb`: "preview a corrected start" and its apply | 3.4 |
| AC133 | A corrected start's limits. Example U with 2026-06-16 paid: `:paid_year_in_the_way`, naming 2026-06-16, and nothing saved. Corrected to 2026-07-01 instead: 2026-06-16, paid and before the new date, is untouched; 2027-06-06 is removed; nothing is added, since 2027-06-21 hasn't come; and the start is 2026-07-01. Example A recorded on 2026-06-17 and corrected on 2026-07-20 to the same date, 2025-06-26: the year 2026-06-16 is a new row, 500.00, with a `created_at` on 2026-07-20 (D2, Cost). Applied a second time with the same digest, that correction saves nothing: the row keeps the first apply's id and `created_at`, and the answer is the new preview. A preview taken before New savings is ticked, applied after: nothing saved, and the answer is the new preview. Example A recorded, read on 2026-06-25: a preview of a correction to 2026-06-17 changes no row. Applied with 2026-06-18 and that preview's digest, it saves nothing, and the answer is 2026-06-18's preview. | `year_recorder_test.rb` | 3.4 |
| AC134 | The waits. Example D with "Start a new hawl" and 2026-06-17: `:never_asked`, naming New savings, no row, and the start still 2025-06-26. Example D read on 2026-07-01, corrected to 2025-07-10, whose year ends on 2026-06-30, stops the same way. Read on 2026-06-17, when that correction completes no year, it is saved. Example A before it is recorded, with Euro savings ticked as in Example V and its import queued, and "Start a new hawl": `:prices_importing`, nothing saved. B with no rows, with Euro savings as in Example V and 1.2 stored for every day through 2026-06-16 and none after, and "Start a new hawl" with 2027-06-07: `:prices_importing`, no row, and an import of EUR to USD covering 2026-06-16 to 2027-06-06 is queued, though the first year was written and rolled back before it. Example D with "Start a new hawl" and 2026-06-10, which needs no year: saved. | `year_recorder_test.rb` | 3.4 |
| AC135 | When the form asks. `PATCH /zakah/hawl` with a date and no `meaning` saves at once, with "Hawl start date saved.", for Example A's balances with no start and 2025-06-26, on 2026-06-15. It saves nothing and shows the form again, 422, with the question, the three answers and the date still in the field: on 2026-06-16, the day that date's year ends; for Example A recorded, with 2026-06-20 on 2026-06-25, because a year is on record; and for Example A before it is recorded, with 2026-06-17, because a year has ended under the current start. | `hawl_controller_test.rb`: `PATCH /zakah/hawl` | 3.5 |
| AC136 | The form's words (Contracts, The start-date form; P15). The field "Start of your current zakah year" and the description "The day your current hawl began. Zakah is due one Hijri year later." The question, and under it: "I already paid those years" with "Your zakah year starts on 2026-04-19, its latest anniversary. Nothing earlier is recorded." for 2022-06-01, and with "Your zakah year starts on 2026-06-17. Nothing earlier is recorded." for 2026-06-17; "Correct my original date" with "See which years change before anything is saved."; "Start a new hawl" with "Your recorded years stay as they are." Before a date is sent the form has no question. | `test/views/zakah/hawl_test.rb`; `hawl_controller_test.rb` for the two dates | 3.5 |
| AC137 | Each answer through the form. `already_paid` and `new_hawl` go back to the page with their notices (P16). `correct` shows the preview's lines with Save these results, and saves nothing; sent again with `preview_digest` it saves, and with another digest it shows "Something changed since you opened this. Check the new results." and the new lines. Example A recorded, with 2025-07-10 on 2026-06-17, where no year is added: "2026-06-16: removed, because your zakah years now count from 2025-07-10". The two refusals and the two waits show the form again with Contracts' words, the prices one as "Prices for these years are still coming in. Try again in a few minutes. Your date hasn't changed." (P14). | `hawl_controller_test.rb` | 3.5 |
| AC138 | Confirm (choice 1). The card's Confirm this date sends the date found with the report's `confirm_meaning`. For Example A's balances with no start, on 2026-06-17, it is `new_hawl`. Confirm saves 2025-06-26 with no question, though that date's year has ended, and the year is then listed as not recorded yet. Example R's drop, with 2026-06-16 recorded as `unknown` instead of due, on 2026-06-17: the card is `reset` with 2025-10-31 found, and `confirm_meaning` is `correct`. Confirm saves nothing and shows the correction's preview, "2026-06-16: removed, because your zakah years now count from 2025-10-31", with Save these results. Saved with its digest, the history lists no year, and the hawl step says the hawl completes on 2026-10-20. Example A recorded and paid, with its start then cleared as it could be before this batch (the setting's date and confirmation set to nil directly), on 2026-06-17: the card finds 2025-06-26, and `confirm_meaning` is `correct`. Confirm saves nothing, and the form says "The year due 2026-06-16 is marked as paid. Undo that payment before you correct the date." | `report_test.rb`: `Zakah::Report#confirm_meaning`; `test/views/zakah/summary_test.rb` for the button; `hawl_controller_test.rb` for the `PATCH` | 3.5 |
| AC139 | An empty date, and a bad one (P18). With no year on record and none completed, an empty date removes the start and its confirmation, with "Hawl start date removed.", and the form has the hint "Leave it empty to remove your date." For Example A recorded, and for Example A before it is recorded on 2026-06-17: nothing is saved, the form says "A zakah year has already ended, so your start date can't be removed. Choose a date.", and it has no hint. The existing tests of a malformed date, a future date and a missing date pass with no edit. | `hawl_controller_test.rb` | 3.5 |

**Review only,** each with its reason:

- **All or none, and the lock.** Each of Recalculate, "Correct my original date" and "Start a new hawl" saves its rows and the start in one transaction, under the lock on the user's `zakah_settings` row (Failure modes). The two applies lock the year rows before they work the preview out again (Contracts, `Zakah::YearRecorder`). A half-saved change shows only when a save fails midway, and the lock only with two connections racing. The reviewer reads the recorder's entry points. AC115 and AC133 cover a stale digest saving nothing.
- **Only the recorder writes.** The two controllers and their views work nothing out and write no year's row, and the start isn't saved outside the recorder while a year is at stake (3.2, 3.5, Don't). These are absences: the reviewer reads `recalculations_controller.rb` and `hawl_controller.rb`.
- **A row is removed only by a confirmed preview that showed it removed** (Failure modes). AC101 shows nothing changes before Save. That no other path removes one is a search for deletes of `zakah_years`.
- **No JavaScript for the question** (3.5, Don't): the reviewer checks the diff has none.
- **A dialog's error replaces the page behind it,** as the payment dialog's does (PR #50's A7, accepted).
- **One walk per affected year** (D6, Cost): nothing to test.
- **The records:** ADR-0018 to ADR-0020 and `docs/design-zakah/completed-years.md`.

**Size.** 3.1 has nine criteria, the most in the batch; 1.4 had ten and 2.1 nine. Its preview and its apply could be two sub-issues. It is left as one, because the apply is the preview worked out again and compared; the spec review's Readiness judges it.

#### 3.1 Recalculate in the recorder: the preview, and saving it (#66)

- **Needs:** none
- **Reserves:** ADR-0018.
- **Read first:**
  - Design, "Paying, undoing, recalculating"; D6; Contracts, `Zakah::YearRecorder` (the preview and apply rows); Failure modes (two tabs, and a later year marked paid between a preview and its confirm).
  - `Zakah::YearRecorder` (`app/models/zakah/year_recorder.rb`): `#locked` (`:59-64`); `#recheck` (`:92-107`), which already walks a recorded year again from its own start, or with `saved_before:` for a row that has none; `#assess` and its `paying:` (`:133-146`, `:151-156`); `#attributes_for` (`:170-180`).
  - `Zakah::Hawl#status` and `Drop` (`app/models/zakah/hawl.rb:78-101`, `:16`): the day a walk broke.
  - `test/models/zakah/year_recorder_test.rb`: how the examples are seeded (`:401-484`).
- **Don't:**
  - Chain the later years in memory: each is walked from its own row's `start_on` (D6).
  - Delete and create a row that stays. Recalculate updates it in place, so it keeps its `created_at` and its headline time (D2, Cost).
  - Wait for prices once their import has run: this is the user's own request (Failure modes). It does wait for accounts never asked about (choice 4).
- **Files:**
  - `app/models/zakah/year_recorder.rb` (change): "Preview a recalculation" and "Apply that change, with the digest" (Contracts).
    - **The preview,** for the recorded year that ends on a given date. It answers nothing for a year Recalculate isn't offered on: no row, paid, or a paid year after it (the route's 404).
    - One change for that year and for each unpaid year that follows from it (Design, "The years that follow from a year"), oldest first: its anniversary, and before and after its outcome, amount and start, or that it is removed. A removed year says why: the day the hawl broke, or the earlier year that came out with nothing due or unknown (the words under "Paying and correcting"). A year that stays says whether the record worked out now differs from the one stored (P13).
    - Each year is walked from its own row's `start_on` with the user's answers as they are now. A row with no `start_on` is walked with `saved_before:`, and is left as it is if that walk doesn't end on its anniversary (Design).
    - The year asked for is removed when its hawl broke, and stays with its new outcome otherwise. Once a year breaks, or comes out with nothing due or unknown, the years after it are removed.
    - It stops with `:prices_importing` or `:never_asked`, as Contracts give them, and then previews nothing.
    - **The digest** covers the changes and what Save would write: for each change, its before and after (each amount with its currency), the id of its row, and the record it would save (Contracts).
    - **Apply** locks the user's year rows, then works the preview out again under the lock (Contracts, `Zakah::YearRecorder`: Mark paid holds only the row's lock). With the same digest, every change is saved in one transaction: rows updated in place with their start and record, removed rows deleted. With another digest nothing is saved and the new preview is the answer.
  - `test/models/zakah/year_recorder_test.rb` (change)
  - `docs/adr-zakah/ADR-0018-*.md` (create); `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC111 to AC118, and AC140
- **Decisions built:** D6; `project.md` D6, Recalculate.
- **Records:** ADR-0018 for D6. The design doc gains the preview and the apply.
- **Check:** `test/models/zakah/year_recorder_test.rb`.

#### 3.2 The Recalculate dialog (#67)

- **Needs:** 3.1
- **Reserves:** none
- **Read first:**
  - `Zakah::PaymentsController` and `app/views/zakah/payments/new.html.erb`: the year found among the report's years by its anniversary, or 404 (`app/controllers/zakah/payments_controller.rb:43-46`); a `DS::Dialog` form in the modal frame that posts to `_top`; the dialog shown again with 422 (`:28-31`); back to the page with a flash (`:19`).
  - `app/views/zakah/_history.html.erb:28-44`: where Mark as paid and an unknown year's reason are drawn.
  - `test/controllers/zakah/payments_controller_test.rb`, `test/views/zakah/history_test.rb`.
  - As Batch 2 leaves them: `zakah_gap_action` in `app/helpers/zakah_helper.rb` and the card's `incomplete` action in `app/views/zakah/_summary.html.erb` (2.6), and AC97's tests in `test/helpers/zakah_helper_test.rb` and `test/views/zakah/summary_test.rb`.
  - For AC142: `Zakah::Hawl#discover_start` (`app/models/zakah/hawl.rb:153-161`), where the lost anniversary is today; the tests of a year with nothing due in `test/models/zakah/hawl_test.rb` (`:295-360`); and PR #71's test of that day, "an account ticked with no settled ruling on the anniversary of a year with nothing due", in `test/controllers/zakah_controller_test.rb`.
- **Don't:**
  - Write "zakah" in the new route's line: `config/routes.rb` is pinned at 3 lines that mention it (`test/architecture/zakah_seams_test.rb:17`).
  - Work anything out in the controller or the view: the preview is the recorder's.
  - Find a start on the lost anniversary itself, or change what the walk says that day for a net below nisab or one that can't be compared (`project.md` D6; PR #71's A1).
- **Files:**
  - `config/routes.rb` (change): `recalculation`, `new` and `create`, under a year (Contracts, Routes).
  - `app/controllers/zakah/recalculations_controller.rb` (create): `new` shows the preview in the modal frame. `create` takes `preview_digest`: saved, then back to the page; or the new preview with "Something changed since you opened this. Check the new results." A year Recalculate isn't offered on answers 404 on both.
  - `app/views/zakah/recalculations/new.html.erb` (create): the preview's words (Contracts, Paying and correcting).
  - `app/models/zakah/report.rb`, `app/models/zakah/report/year.rb` (change): each year says whether Recalculate is offered on it (choice 5).
  - `app/views/zakah/_history.html.erb`, `config/locales/views/zakah/en.yml` (change): the Recalculate button on each year it is offered on, and an unknown year's reason followed by "Fixed this? Recalculate".
  - `app/helpers/zakah_helper.rb`, `app/views/zakah/_summary.html.erb` (change): `earlier_year_unknown`'s way out, as the card's `incomplete` action. It is Recalculate on the blocker's year when the report's year says Recalculate is offered on it, else Confirm your hawl start date (Contracts, the blocker's way out). The helper is given that year, or the card draws the action from the report: the card works nothing out (2.4, Don't).
  - `test/controllers/zakah/recalculations_controller_test.rb` (create); `test/views/zakah/history_test.rb`, `test/models/zakah/report_test.rb` (change)
  - `test/helpers/zakah_helper_test.rb`, `test/views/zakah/summary_test.rb` (change): AC141. Batch 2's AC97 test asserts that `earlier_year_unknown` has no action, and changes to AC141's two actions.
  - `app/models/zakah/hawl.rb` (change): on the anniversary of the latest year recorded with nothing due, a net known and at or above nisab gives the gap `nisab_on_lost_anniversary`, dated the next day, in place of "below nisab today" (Contracts, `Zakah::Report`, nisab reached on a lost anniversary). The report's state follows from the gap with no change to `state`.
  - `config/locales/views/zakah/en.yml`, `app/helpers/zakah_helper.rb`, `app/views/zakah/_summary.html.erb` (change): that gap's message, its place in the hawl step (`GAP_OWNERS`), and its way out, Recalculate on the year that ended today, drawn the way `earlier_year_unknown`'s Recalculate is (Contracts, The card's words). The hawl step gets no new words: with no start found it says today's "No start date yet…" (`zakah.hawl.no_start_on`) and lists the gap.
  - `test/models/zakah/hawl_test.rb`, `test/controllers/zakah_controller_test.rb` (change), and the helper's and the dialog's test files above: AC142.
  - `docs/design-zakah/completed-years.md` (change); `docs/design-zakah/the-card.md` (change): the blocker's way out.
- **Criteria:** AC119 to AC124, AC141 and AC142; the batch's AC100 to AC104
- **Decisions built:** D6, from the user's side: J3's "The user can correct a recorded year while it is unpaid".
- **Records:** the design doc gains the routes, the dialog and the history's button, and what the walk says on a lost anniversary with wealth back at nisab; the card's design doc, `earlier_year_unknown`'s way out, and the blocker `nisab_on_lost_anniversary` with its own.
- **Check:** the five test files named above, `test/models/zakah/hawl_test.rb`, `test/controllers/zakah_controller_test.rb`, `test/i18n_test.rb` and `test/architecture/zakah_seams_test.rb`.

#### 3.3 A start confirmed after a year that can't be worked out (#68)

- **Needs:** none. It comes after 3.2 because it changes `report.rb` and the recorder.
- **Reserves:** ADR-0019.
- **Read first:**
  - D12; Contracts, `Zakah::Report` (an `unknown` row before a confirmed start); `project.md` D6, the paragraph on an unknown year.
  - `Zakah::Report#provisional_year`, `#walk_options`, `#first_year_to_record` and `#needs_recording?` (`app/models/zakah/report.rb:79-94`, `:65-72`, `:43-49`).
  - `Zakah::YearRecorder#record_next` (`app/models/zakah/year_recorder.rb:120-126`).
  - `Zakah::Hawl#saved_start_on` (`app/models/zakah/hawl.rb:64-70`).
  - The tests of today's rule: Example G in `test/models/zakah/report_test.rb`, and `test/models/zakah/year_recorder_test.rb:171-208`.
- **Don't:**
  - Remove or change the unknown row. It stays listed, is still re-checked, and is still offered Recalculate.
  - Loosen the rule for a row on or after the stored start, or while the start isn't confirmed. Example G as Batch 1 records it (AC28, AC32), and the row saved before this round with a paid year after it, stay as they are.
- **Files:**
  - `app/models/zakah/report.rb` (change): an `unknown` row whose anniversary is before the user's confirmed stored start doesn't keep the running cycle on its year and doesn't hide the provisional year. `needs_recording?` checks each year's prices separately (Contracts, `Zakah::Report`).
  - `app/models/zakah/year_recorder.rb` (change): such a row doesn't stop the recording of the years that follow the stored start. When its re-check stops, the run goes on: today `#record_pending` re-checks first and returns at the first stop (`:35`, `:68-75`). The job's re-check sets `nothing_due` when no row follows from the year (`#settles?`, `:109-115`, which today looks for any later row; Design, "The years that follow from a year").
  - `test/models/zakah/report_test.rb`, `test/models/zakah/year_recorder_test.rb` (change)
  - `docs/adr-zakah/ADR-0019-*.md` (create); `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC125 to AC129
- **Decisions built:** D12.
- **Records:** ADR-0019 for D12. The design doc's "Nothing follows an unknown year" and "It stops" say the rule as built.
- **Check:** the two test files named above, `test/controllers/zakah_controller_test.rb` and `test/controllers/zakah/payments_controller_test.rb`.

#### 3.4 The recorder's three answers to a new start (#69)

- **Needs:** 3.1 (the changes, their digest and saving them), 3.3
- **Reserves:** ADR-0020.
- **Read first:**
  - Design, "The start-date form"; D7; Contracts, `Zakah::YearRecorder` (the last four rows, and the stops); Failure modes.
  - 3.1's preview and apply.
  - `Zakah::Hawl#saved_anniversary_on` (`app/models/zakah/hawl.rb:72-75`): the anniversary of a start.
  - `ZakahSetting#confirm_hawl_start` and the date's validation (`app/models/zakah_setting.rb:25-29`, `:33-39`).
  - `Zakah::YearRecorder#record_new_years` (`app/models/zakah/year_recorder.rb:78-85`).
- **Don't:**
  - Save the start outside the lock, or outside the transaction that changes the rows (Failure modes).
  - Touch a paid row, or under "Correct my original date" a row before the new date.
  - Take the lock one year at a time here: that is the job's rule. Each answer is one transaction, saved whole or not at all.
- **Files:**
  - `app/models/zakah/year_recorder.rb` (change): the entry points the form calls (Contracts).
    - **Preview a corrected start, and apply it.** The years from the new date, each walked from the anniversary of the one before while that one is due, with the user's answers as they are now. The changes are 3.1's: an unpaid row on or after the new date changes or is removed, and a year with no row is added. A paid year on or after the new date refuses it with `:paid_year_in_the_way`. The digest covers the new start too (Contracts). Apply, with the digest, first locks the year rows, as 3.1's does: those rows are replaced, as new rows with a new `created_at` (D2, Cost), and the new start is saved as confirmed, in the one transaction.
    - **Start a new hawl.** The years under the old start that ended before the new date are recorded first (choice 3), then the new start is saved as confirmed. A start on or before the latest recorded anniversary is refused with `:start_before_recorded`, and nothing is saved.
    - **Already paid.** The start is set to the date's latest anniversary on or before today, the date itself when it has none yet, and confirmed. No row is written. `:start_before_recorded` as above.
    - Each stops with `:prices_importing` or `:never_asked` when a year it needs can't be settled, and then saves nothing.
  - `app/jobs/zakah/price_history_import_job.rb` (change): queued at once, so an import asked for by an answer that saves nothing outlives its rollback (Contracts, `Zakah::YearRecorder`, the last paragraph).
  - `test/models/zakah/year_recorder_test.rb` (change)
  - `docs/adr-zakah/ADR-0020-*.md` (create); `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC130 to AC134
- **Decisions built:** D7, the three answers; `project.md` D6, the request that changes the hawl start.
- **Records:** ADR-0020 for D7. The design doc gains the three entry points and the two new stops.
- **Check:** `test/models/zakah/year_recorder_test.rb`.

#### 3.5 The start-date form asks what a date means (#70)

- **Needs:** 3.4, and 3.2: AC110 opens its dialog, and the correction shows its preview rows.
- **Reserves:** none
- **Read first:**
  - `Zakah::HawlController` and `app/views/zakah/hawl/edit.html.erb`, as they are; 3.2's dialog, whose preview rows the correction shows again.
  - The card's Confirm this date, in `app/views/zakah/_summary.html.erb`, as Batch 2's 2.4 moves it there with `meaning` `new_hawl` (AC93), and its test in `test/views/zakah/summary_test.rb`. Line numbers below are `main`'s before Batch 2, whose 2.4 edits the same test files.
  - A radio group in a form of Sure's (`app/views/pending_duplicate_merges/new.html.erb:51`).
  - `test/controllers/zakah/hawl_controller_test.rb`, `test/views/zakah/hawl_test.rb:31-47`, and the flow at `test/system/zakah_test.rb:38-100`. On 2026-06-17 its found date's year has already ended, and its edit of the date comes while a completed year has no row, so both now go through D7. It answers only Checking Account (`test/support/zakah_walk_test_helper.rb:10-15`), so the recorder waits for the fixture user's other visible accounts (D5) until the test answers them, as `answer_other_accounts` does (`test/controllers/zakah_controller_test.rb:934`).
  - `test/controllers/zakah_controller_test.rb:426-454`: it patches 2025-06-26 with no `meaning` on 2026-06-17, which AC135 now answers with 422 and the question.
- **Don't:**
  - Let the date decide the meaning of a date the user typed (D7, Rejected). The card's Confirm is choice 1's exception: the date is one the app found, and the report picks its meaning.
  - Write a year's row, or move the start while a year is at stake, in the controller: those are the recorder's.
  - Add JavaScript for the question: the server shows the form again.
- **Files:**
  - `app/controllers/zakah/hawl_controller.rb` (change): `update` takes `meaning` and `preview_digest` (Contracts, Routes).
    - The question applies when the date implies a completed year, when a year is recorded, or when a year has completed under the current start and has no row (Design). Where it doesn't, the date is saved as today.
    - Where it applies and no `meaning` came, nothing is saved and the form is shown with the question.
    - `already_paid` and `new_hawl` save, or show the form with the refusal or the wait.
    - `correct` shows the preview. Sent again with `preview_digest`, it saves, or shows the new preview with "Something changed since you opened this. Check the new results."
    - An empty date removes the start and its confirmation while no year is on record and none has completed under the current start. Otherwise nothing is saved and the form says the start can't be removed (choice 2).
    - A malformed or future date is refused as today.
  - `app/views/zakah/hawl/edit.html.erb`, `config/locales/views/zakah/hawl/en.yml` (change): the field and its description, the question with its three answers, the correction's preview, the two refusals, the two waits, the notices, and the hint and the refusal for an empty date (Contracts, The start-date form).
  - `app/models/zakah/report.rb` (change): `confirm_meaning` (Contracts, `Zakah::Report`; choice 1).
  - `app/views/zakah/_summary.html.erb` (change): the card's Confirm this date sends `meaning` from `confirm_meaning`, in `start_found` and in `reset` (choice 1; Shared with Batch 2).
  - `test/controllers/zakah/hawl_controller_test.rb`, `test/views/zakah/hawl_test.rb`, `test/system/zakah_test.rb`, `test/models/zakah/report_test.rb` (change)
  - `test/views/zakah/summary_test.rb` (change): AC138's button. Batch 2's test of AC93 still expects `new_hawl` wherever its date found is after every recorded anniversary, and changes only for a case that has one on or before.
  - `test/controllers/zakah_controller_test.rb` (change): its patch of 2025-06-26 (at `:449` on `main` before Batch 2) sends `meaning` `new_hawl`, as Confirm does for that date (choice 1).
  - `docs/design-zakah/completed-years.md` (change)
- **Criteria:** AC135 to AC139; the batch's AC105 to AC110
- **Decisions built:** D7, the form; J4's start-date form.
- **Records:** the design doc gains the form: when it asks, and what each answer does.
- **Check:** the six test files named above and `test/i18n_test.rb`. `test/system/zakah_test.rb` needs selenium (the hackathon folder's `AGENTS.md`).

### Batch 4: The structure `project.md` promises

- **Status:** Merged
- **Approval:** at the PR. The owner, 2026-12-13: the batch adds no behaviour, only tests, records and two removed lines, so its criteria, its review and its approval don't wait for him, and he reads the finished PR. Anything that would change a decision or a contract still waits for him.
- **Parent issue:** #44
- **Planned at:** `c62d1dd3f` (`main`; the spec branch changes no app code)
- **Order:** 4.1 and 4.2 in parallel, then 4.3.

Once merged, a test fails when one of Sure's files in the eight folders 4.1 reads starts to mention zakah, or when a listed file's number of zakah lines changes. The two associations nothing reads are gone. And each of the seven rules zakah copies from Sure has a test that gets Sure's answer from Sure's own code, so it fails when the copy and the rule part ways.

It builds J6: `project.md` D3 and D5, and the removal of the two unused associations (`project.md`, Design).

**Spec review,** 2026-12-13, batch only: the design was reviewed with Batch 1, and no decision or contract has changed since. The Critic and Readiness ran on `gpt-6.3-astra`. Eleven findings, eight of them distinct, and all eight stood; a verifier checked each against the code and changed the spec, and no decision or contract changed. The reports and the outcome of each finding are in the owner's `audits/2026-12-13-journey-batch-4-*.md`. What changed:

- **Rule 2's copy differs from Sure in two cases, and an issue of its own fixes them (#49; the owner, 2026-12-13).** A price from before the account's history that Sure uses and zakah doesn't check, so zakah names no gap; and a trade price zakah checks though a stored price outranks it, so zakah names a gap Sure doesn't have (Assumptions, Batch 4's criteria). Neither is one of AC54's examples, so 4.2 isn't blocked, and 4.3's design doc records both as known limits until #49 is merged. Not picked: adding them to AC54 in this batch, which would fail the guard on today's code and stop 4.2 and 4.3; #49 adds them with the fix. AC49 and `project.md` D5's Confirmed by now say the copies match on the criteria's examples.
- **The rule 1 guard covers split entries.** AC53 gains a split entry, and AC47 a fourth change to Sure's code that must fail it: without the example, Sure could stop excluding split parents and every guard would pass.
- **AC47 no longer says that changing the five-day lookback fails nothing.** It fails AC52's examples and the boundary tests that exist. A guard asserts both that Sure and zakah agree and the values its criterion gives.
- **The examples take the price provider away too,** because a whole sync imports security prices when one is there.
- **The seam test's reach is said as it is.** It reads the eight folders and not the root, as the owner agreed with the split and confirmed after this review (2026-12-13), so the batch's opening line no longer says "one of Sure's files" without that limit, and 4.1's Don't records the choice. AC50 names the two untracked folders the test passes over: another ignored file where it reads fails it locally. `project.md` D3 still says the test fails "when another file starts to" mention zakah, without the limit: it is a decision's text, so it is left for the owner.
- **4.1 creates the design docs' index** (`docs/design-zakah/README.md`, ADR-0000). Batch 1's branch creates it too, so the second of the two to merge keeps one index with both lines (Sequence).

#### Criteria

Agreed by the owner on 2026-12-13, as drafted. The three points the draft marked stand: what the seam test's failure tells its reader to do (AC51), a linked account in rule 5's guard (AC57), and checking that a test fails when it should (AC44, AC45, AC47, AC48). That last check is the builder's, not the owner's: the builder makes the named change, runs the test and undoes the change, and the PR carries one short report of it, with each change, the test that failed and its failure line. The numbers continue from Batch 1's.

**The examples** the criteria use. Dates are in 2026 and today is 20 June. Amounts are in USD unless they say EUR, and rates are EUR to USD. No rate or price provider is configured (`ExchangeRate.stubs(:provider).returns(nil)` and `Security.stubs(:provider).returns(nil)`, as `test/models/demo/zakah_generator_test.rb:62-63`), so Sure answers from stored rates and prices alone: a whole sync imports security prices first when a provider is there (`app/models/account/syncer.rb:15`, `app/models/account/market_data_importer.rb:68-69`). "Synced" means a whole sync, `Sync.create!(syncable: account).perform` (`:72` of the same file). Every value was run through Sure's code and through zakah's on 2026-12-13, and the two agreed in every case (Assumptions). A guard asserts both: that Sure's answer and zakah's agree, and the values its criterion gives.

- **The list.** The 17 files D3's test pins, each with its number of lines that mention zakah:

  | File | Lines |
  |---|---|
  | `app/controllers/settings/preferences_controller.rb` | 3 |
  | `app/helpers/application_helper.rb` | 6 |
  | `app/models/assistant.rb` | 1 |
  | `app/models/user.rb` | 5 |
  | `app/views/layouts/application.html.erb` | 1 |
  | `app/views/settings/preferences/show.html.erb` | 1 |
  | `config/locales/breadcrumbs/en.yml` | 1 |
  | `config/locales/views/layout/en.yml` | 1 |
  | `config/routes.rb` | 3 |
  | `db/migrate/20261205140000_make_maliki_the_default_madhab.rb` | 3 |
  | `db/schema.rb` | 13 |
  | `docs/onboarding/guide.md` | 1 |
  | `lib/tasks/demo_data.rake` | 4 |
  | `test/controllers/settings/preferences_controller_test.rb` | 22 |
  | `test/migrations/make_maliki_the_default_madhab_migration_test.rb` | 4 |
  | `test/models/assistant_test.rb` | 4 |
  | `test/models/user_test.rb` | 16 |

  These are `main`'s numbers at `c62d1dd3f` (Assumptions) less the two association lines: `app/models/user.rb` was 6, and `app/models/account.rb`, at 1, leaves the list. If Batch 1 or 2 merges first, 4.1 pins the numbers it finds then (Sequence).
- **A linked brokerage.** An investment account in USD that a provider is linked to (an `AccountProvider`, as `test/models/holding/current_for_investment_accounts_test.rb:15-17`), with a current anchor of 1,000 today and two of the provider's holdings today: a fund worth 480 USD, and 100 EUR of cash held as the account's cash security (`Security.cash_for(account, currency: "EUR")`). Synced.

The whole batch, from the owner's side:

| # | Criterion | Checked by | Completed by |
|---|---|---|---|
| AC43 | **With nothing changed, the seam test passes on the list.** `test/architecture/zakah_seams_test.rb` passes, and what it pins is the 17 files above with those numbers. `app/models/account.rb` isn't among them. | `zakah_seams_test.rb`, which reads the folders 4.1 names | 4.1 |
| AC44 | **A new seam is noticed.** With the line `# zakah` added to `app/models/family.rb`, which mentions it nowhere today, the seam test fails, and its message names `app/models/family.rb` as not listed, with 1 line found. With the line taken out it passes. | By the builder: it makes the change, runs `zakah_seams_test.rb` and undoes it. In the PR's report | 4.1 |
| AC45 | **A seam added to a listed file, or one that goes, is noticed.** Each of these alone fails the test, with a message that names the file and both numbers: a line `# zakah` added to `config/routes.rb` (3 pinned, 4 found); `docs/onboarding/guide.md:332` deleted (1 pinned, 0 found); `lib/tasks/demo_data.rake` renamed to `lib/tasks/demo.rake` (the old path gone, and the new one not listed, with 4). | By the builder, as AC44 | 4.1 |
| AC46 | **Deleting an account or a user still deletes their zakah answers.** The member and the admin have each answered about the shared Checking Account. Destroying the member removes the member's answer and leaves the admin's and the account. Destroying the account removes the answers left about it. | `test/models/zakah_account_setting_test.rb`: `User#destroy` and `Account#destroy` | 4.1 |
| AC47 | **A guard fails when Sure changes the rule it copies: rates, and records sync couldn't convert.** Each of these changes to Sure's code, made alone, fails the test named, and with it undone the test passes. Rule 6: `app/models/exchange_rate/provided.rb:62` looks back without a limit (`..date` in place of `(date - NEAREST_RATE_LOOKBACK_DAYS)..date`), failing `test/models/zakah/rates_test.rb`. Rule 1: `app/models/balance/sync_cache.rb:144` without `.excluding_pending`, failing `test/models/zakah/net_wealth/missing_rates_test.rb`; the same line without `.excluding_split_parents`, failing the same file. Rule 2: `app/models/holding/portfolio_cache.rb:55` gives no price (`return nil` in place of `converted_amount = price.price`), failing the same file. Changing the number 5 itself can't part the copy from Sure, because zakah reads Sure's constant (`app/models/zakah/rates.rb:5`), but it still fails: AC52's five- and six-day examples, and the boundary tests `rates_test.rb` and `metal_price_test.rb` already have (`test/models/zakah/rates_test.rb:28-34`, `test/models/zakah/metal_price_test.rb:22-42`; ADR-0004 records the five days). | By the builder: it makes each change, runs the test and undoes it. In the PR's report, with the four failures. Afterwards `git diff` shows none of the three files | 4.2 |
| AC48 | **The same, for the balance rows sync writes.** Rule 3: `app/models/balance/sync_cache.rb:75` counts a holding it can't convert as nothing (`converted = 0`), failing `test/models/zakah/net_wealth_test.rb`. Rule 4: `app/models/balance/chart_series_builder.rb:218` reads the other currency's rows (`<>` in place of `=`), failing `test/models/zakah/net_wealth/history_test.rb`. Rule 5: `app/models/balance/forward_calculator.rb:117` removed, so the calculator starts from the anchor's balance though an entry is dated before it, failing `history_test.rb`. Rule 7: `app/models/balance/base_calculator.rb:76` leaves the holdings in the cash (`total_balance` alone), failing `net_wealth_test.rb`. | By the builder, as AC47, with the four failures in the PR's report | 4.3 |
| AC49 | **The seven copies match Sure as it is today.** The four guard files pass with nothing under `app/models/zakah/` changed: `rates_test.rb`, `net_wealth/missing_rates_test.rb`, `net_wealth/history_test.rb` and `net_wealth_test.rb`. Rule 2's copy differed from Sure in two cases, found in the spec review (Assumptions, Batch 4's criteria); #49 fixed both, and its guard tests them. What it still leaves out is in `docs/design-zakah/zakah-in-sure.md`, Known gaps. If a guard fails because a copy differs from Sure, its sub-issue stops as blocked with the case (4.2, Don't), and what to do about the difference is the owner's to decide. | The four files, each asking Sure's code and zakah's in the same test | 4.3 |

Each sub-issue:

| # | Criterion | Checked by | Sub-issue |
|---|---|---|---|
| AC50 | The seam test needs no git and passes over the two folders git doesn't track that hold files in the owner's checkout, `docs/reviews/` and `app/assets/builds/`. It passes in the dev container from a worktree, where git answers "not a git repository", and in CI. With a file `docs/reviews/note.md` that says "zakah" it still passes: the owner's main checkout has one there. Another file git ignores under the folders the test reads (`docs/superpowers/`, in `.gitignore`) fails it locally if it mentions zakah, and the failure names that file; none does today. | The sub-issue's Check for the container, the PR's CI run for CI, and by the builder for `docs/reviews/`, in the PR's report | 4.1 |
| AC51 | The failure says what to do. Its message has one line for each file at fault, all of them and not only the first, with the path, the number pinned and the number found. It ends by telling the reader to change the list in the test and in `docs/design-zakah/zakah-in-sure.md` if the seam is meant, as `test/architecture/ai_feature_guard_test.rb:44` tells its reader what to add. | By the builder: the outputs of AC44 and AC45, in the PR's report | 4.1 |
| AC52 | Rule 6. Asked for 10 June, `ExchangeRate.find_or_fetch_rate` and a `Zakah::Rates` loaded for that day give the same rate with the same date, or both give none. With 1.3 stored on the 10th and 1.2 on the 9th: 1.3, of the 10th. With 1.1 on the 5th alone: 1.1, of the 5th. With 1.1 on the 4th alone, six days back: none. With 1.1 on the 7th and 1.2 on the 9th: 1.2, of the 9th. With 1.1 on the 11th alone: none. With nothing stored: none. | `test/models/zakah/rates_test.rb`: `Zakah::Rates.load` then `#find_or_fetch_rate`, beside `ExchangeRate.find_or_fetch_rate` | 4.2 |
| AC53 | Rule 1. One USD depository for each case, with 1.1 stored on 1 June alone. `Zakah::NetWealth::MissingRates.since` gives the account a date exactly when `Balance::SyncCache#unconvertible_entry_count` is above zero. No date: a USD entry on the 3rd; a EUR entry on the 3rd, and one on the 6th, five days after the rate; a EUR entry on the 14th that carries its own rate of 1.1, and one that carries 0.00006; a pending EUR entry on the 14th, and a EUR entry dated the 25th, neither of which Sure reads; a EUR entry on the 3rd whose own rate is 0, written straight into `extra`, then split in two with `Entry#split!`, whose parts carry no rate of their own (`app/models/entry.rb:777-813`), so Sure reads the parts, converts them at 1.1 and drops none. A date: a EUR entry on the 7th, six days after the rate (the 7th); a EUR entry on the 3rd whose own rate is 0, written straight into `extra` because the model refuses it (the 3rd). With a pending EUR entry on the 10th, EUR entries on the 14th and the 16th and a USD one on the 12th, Sure drops two and the date is the 14th. | `test/models/zakah/net_wealth/missing_rates_test.rb`: `MissingRates.since`, beside `Balance::SyncCache#entries` and `#unconvertible_entry_count` | 4.2 |
| AC54 | Rule 2. A USD investment account with an opening anchor of 10,000 on 1 June and a purchase of 3 units at 200 on the 10th, synced. `MissingRates.since` gives a date exactly when `Holding::PortfolioCache#get_price` returns 200, the number unconverted. The purchase is in EUR with its own rate of 1.1 and no rate is stored: 200, the date is the 10th, and `SyncCache` drops no entry. The same with 1.1 stored on the 8th: 220, no date. The purchase is in USD and the security has a price of 200 EUR on the 12th with no rate: 200 for the 12th, and the date is the 12th. The same with 1.1 stored on the 11th: 220, no date. The purchase is in USD and the EUR price is dated 20 May, before the account's history: no price, no date. The two cases where the copy differed from Sure (Assumptions, Batch 4's criteria) are not examples here: #49 fixed them and added their own to the same file. | `missing_rates_test.rb`: `MissingRates.since`, beside `PortfolioCache#get_price` | 4.2 |
| AC55 | Rule 4. A depository created in EUR with an opening anchor of 1,000 on the 10th and an expense of 100 on the 15th, synced. Then 1.1 is stored for the 10th and 1.2 for the 15th, its currency is changed to USD, and it is synced again. Sure's own writes leave a EUR row and a USD row on each day from the 10th to the 15th. For every day from the 10th to the 20th, `History#row_on` gives the total the chart's `balance_series` gives in USD: 1,100 up to the 14th and 980 from the 15th, never the EUR rows' 1,000 or 900. | `test/models/zakah/net_wealth/history_test.rb`: `Zakah::NetWealth::History#row_on`, beside `Balance::ChartSeriesBuilder#balance_series` | 4.3 |
| AC56 | Rule 5. A manual depository, synced. "Sure's first row" is the earliest balance row the sync wrote. An opening anchor of 1,000 on the 10th and an expense of 50 on the 15th: Sure's first row is the 10th and starts at 1,000, and `History#first_row` gives the 10th with a start of 1,000. An opening anchor of 0 on the 10th and a deposit of 300 on the 12th: the 10th, starting at 0, and zakah's start is 0. An opening anchor of 1,000 on the 10th and an expense of 50 dated the 5th: Sure's first row is the 5th and starts at 0, not the anchor's 1,000, and zakah gives the 5th with no start. The same with a reconciliation of 800 dated the 5th in place of the expense: the same. No opening anchor and a deposit of 300 on the 12th: Sure's first row is the 11th and starts at 0, the account has no opening anchor, and zakah gives the 11th with no start. | `history_test.rb`: `History#first_row`, beside the rows a sync wrote and `Account#has_opening_anchor?` | 4.3 |
| AC57 | Rule 5, a linked account. The fixture's linked depository with a current anchor of 500 today and an expense of 100 on the 15th, synced: Sure's first row is the 14th and starts at 600, worked back from the anchor, and zakah gives the 14th with a start of 600. | `history_test.rb`, as AC56 | 4.3 |
| AC58 | Rule 3. The linked brokerage with no rate stored: `Balance::SyncCache#get_holdings_value` for today is 580, the EUR cash counted one to one, `#unconvertible_holding_count` is 1, and today's row has 420 of cash. Zakah's line for the account is unknown, with `missing_fx_rate` on today's date, whether its kind is trading or long-term shares. With 1.2 stored for today: 600, 0 and 400 of cash, and the line is 1,000 as trading, with no gap. | `test/models/zakah/net_wealth_test.rb`: `Zakah::NetWealth#on`, beside `SyncCache#get_holdings_value` and `#unconvertible_holding_count` | 4.3 |
| AC59 | Rule 7. The linked brokerage with 1.2 stored for today: the row Sure writes has a total of 1,000 and 400 of cash, so the 120 USD of EUR cash is with the holdings. Zakah's line as long-term shares, which count cash only, is 520: the row's 400 and the 100 EUR at 1.2, counted once. As trading it is 1,000. | `net_wealth_test.rb`: `Zakah::NetWealth#on`, beside the row a sync wrote | 4.3 |

**Review only,** each with its reason:

- **That a seam still does nothing with zakah off.** The test counts lines and can't tell what a line does (`project.md` D3, Cost). The reviewer reads the lines the diff changes in a listed file: here, one deleted line in `app/models/user.rb`.
- **Nothing of zakah's own code changes.** Under `app/`, the batch's diff is two deleted lines, `app/models/user.rb:45` and `app/models/account.rb:36`. It is an absence across the diff, so the reviewer reads `git diff --stat`.
- **How each guard gets Sure's answer:** from Sure's public methods, in the same test, with no `send` and no balance row written by hand (4.2 and 4.3, Don't). It is how the test is written, which a passing run doesn't show. AC47 and AC48 show the result.
- **Rule 8, the pension list.** Its guard exists (`test/models/zakah/classification_test.rb:42-54`) and the batch doesn't touch it.
- **The records:** ADR-0012, ADR-0013, `docs/design-zakah/README.md` and `docs/design-zakah/zakah-in-sure.md`, with the seams as built and the eight rules, each with where its copy is and the test that guards it.

#### 4.1 The seam list, pinned by a test (#45)

- **Needs:** none
- **Reserves:** ADR-0012.
- **Read first:**
  - `test/architecture/ai_feature_guard_test.rb`: how Sure pins a list in a test. A constant, a scan with `Dir[Rails.root.join(...)]`, and a failure message that says what to do (`:38-46`).
  - `project.md`, Design, "Where zakah sits in Sure": the list, and what each seam is.
- **Don't:**
  - Find the files with `git ls-files`: git doesn't run in the dev container from a worktree (Assumptions), so the test could only pass in CI.
  - Scan the repo's root: `.worktrees/`, `log/`, `tmp/` and `node_modules/` sit there untracked. That leaves the root's own files unread too, `README.md` among them: the owner agreed the folders the test reads, not the root and so not the README, with the split on 2026-12-13. The showcase's README replaces Sure's own (`project.md`, Features).
  - Replace `dependent: :destroy` with anything: the foreign keys already delete those rows (`db/schema.rb:3425-3426`).
- **Files:**
  - `test/architecture/zakah_seams_test.rb` (create): the pinned list, each file with its number of lines that mention zakah, and the scan.
    - It reads every file under `app`, `bin`, `config`, `db`, `lib`, `spec`, `test` and `docs`, except `docs/reviews/` and `app/assets/builds/`, which git doesn't track. The root's own files (`README.md` among them) and Sure's other folders (`.github/`, `public/`, `mobile/`, `desktop/`, `charts/`, `vendor/` and the rest) aren't read, as the owner agreed with the split (Don't): a seam there isn't noticed, and the design doc says so.
    - A line mentions zakah when it contains `zakah` in any case. A file whose path does is zakah's own and isn't read.
    - It fails, naming the file and both numbers, when an unlisted file mentions zakah, when a listed file's number differs, and when a listed file is gone or no longer mentions it.
    - After the removals below the list is 17 files: the 15 seams and the two Maliki migration files (`project.md`, Design).
  - `app/models/user.rb`, `app/models/account.rb` (change): `has_many :zakah_account_settings` goes from both (`:45`, `:36`).
  - `test/models/zakah_account_setting_test.rb` (change): deleting a user or an account still deletes their answers, now by the foreign key alone.
  - `docs/adr-zakah/ADR-0012-*.md`, `docs/design-zakah/zakah-in-sure.md` (create)
  - `docs/design-zakah/README.md` (create, or change if Batch 1 has merged): the index ADR-0000 asks for with the first design doc (`docs/adr-zakah/ADR-0000-record-each-decision-in-its-own-numbered-adr.md`, Decision, last line). It lists `zakah-in-sure.md`. Batch 1's branch creates the same file, listing `completed-years.md` (`zakah/journey-batch-1`, `910fbaf49`): if Batch 1 merges first, 4.1 adds its line to that index, keeping Batch 1's heading and line; if 4.1's batch merges first, Batch 1 rebases and adds its line to this one (Sequence).
- **Criteria:** AC50, AC51; the batch's AC43, AC44, AC45 and AC46
- **Decisions built:** `project.md` D3; the two unused associations removed.
- **Records:** ADR-0012 for `project.md` D3. Creates `docs/design-zakah/zakah-in-sure.md`: the seams as built, what the test pins and what it can't tell (the root's files and Sure's folders it doesn't read among them), and how a pull request changes the list. Creates `docs/design-zakah/README.md`, or adds the doc to it.
- **Check:** `test/architecture/zakah_seams_test.rb`, `test/models/zakah_account_setting_test.rb`, `test/models/user_test.rb`, `test/models/account_test.rb`.

#### 4.2 Guard tests for rates, and for what sync couldn't convert (#46)

- **Needs:** none
- **Reserves:** none
- **Read first:**
  - `project.md` D5, rules 1, 2 and 6, with the lines each one cites.
  - The guard that exists, for pensions (`test/models/zakah/classification_test.rb:42-54`): it compares zakah's answer with Sure's own list.
  - `Balance::SyncCache#entries` and `#unconvertible_entry_count` (`app/models/balance/sync_cache.rb:28-30`, `:13-16`): what Sure kept, and how many entries it dropped.
  - `Holding::PortfolioCache#get_price` (`app/models/holding/portfolio_cache.rb:35-64`).
  - `ExchangeRate.find_or_fetch_rate` (`app/models/exchange_rate/provided.rb:52-65`), and how a test takes the provider away (`test/models/demo/zakah_generator_test.rb:62`).
  - `LedgerTestingHelper#create_account_with_ledger` (`test/support/ledger_testing_helper.rb:2`) and `EntriesTestHelper`: how Sure's own tests build an account with entries, rates, prices and holdings.
- **Don't:**
  - Write Sure's answer by hand. Each guard gets it from Sure's code in the same test. The tests that exist write the rows themselves (`test/models/zakah/net_wealth_test.rb:153-171`), and they stay as they are.
  - Reach Sure's private methods with `send`: the methods named above are public.
  - Change zakah's code, or loosen a guard, to make it pass. A guard that fails because the copy differs from Sure is the finding `project.md` D5 expects: stop and report the sub-issue as blocked, with the case.
- **Files:**
  - `test/models/zakah/rates_test.rb` (change): rule 6. For the same stored rates, `Zakah::Rates#find_or_fetch_rate` and `ExchangeRate.find_or_fetch_rate` with no provider give the same rate, or both give none.
  - `test/models/zakah/net_wealth/missing_rates_test.rb` (create): rules 1 and 2.
    - Rule 1: `Zakah::NetWealth::MissingRates.since` gives an account a date exactly when `Balance::SyncCache` dropped one of its entries, and the date is the earliest dropped entry's.
    - Rule 2: for a trade and for a security price in another currency, on AC54's examples, it gives a date exactly when `PortfolioCache#get_price` returned the number unconverted. The account is synced first: zakah's copy counts a price only from the account's first balance row on (`app/models/zakah/net_wealth/missing_rates.rb:66`). Two cases where the copy differs from Sure today are not tested here (Assumptions, Batch 4's criteria).
- **Criteria:** AC52, AC53, AC54; the batch's AC47
- **Decisions built:** `project.md` D5, rules 1, 2 and 6.
- **Records:** none. 4.3 writes D5's ADR and lists every guard.
- **Check:** the two test files named above.

#### 4.3 Guard tests for the balance rows Sure's sync writes (#47)

- **Needs:** 4.1 (the design doc), 4.2 (its guards, which the doc lists)
- **Reserves:** ADR-0013.
- **Read first:**
  - `project.md` D5, rules 3, 4, 5 and 7, with the lines each one cites.
  - 4.2's guards.
  - `Balance::ForwardCalculator#calculate`, run on a ledger as its own test does (`test/models/balance/forward_calculator_test.rb:12-22`), and `#opening_starting_balances` (`app/models/balance/forward_calculator.rb:110-124`).
  - `Balance::SyncCache#get_holdings_value` and `#unconvertible_holding_count` (`app/models/balance/sync_cache.rb:36-38`, `:21-24`).
  - `Balance::BaseCalculator#derive_cash_balance_on_date_from_total` (`app/models/balance/base_calculator.rb:74-82`), and `Security.cash_for` (`app/models/security.rb:130`).
  - `Balance::ChartSeriesBuilder#balance_series` and its currency filter (`app/models/balance/chart_series_builder.rb:15`, `:218`).
  - A whole sync run in a test: `Sync.create!(syncable: account).perform` (`test/models/demo/zakah_generator_test.rb:72`).
  - What a sync keeps, checked on 2026-12-13 (Assumptions):
    - Rows in two currencies. The balance upsert is keyed by currency and the purge goes by date alone (`app/models/balance/materializer.rb:79-82`, `:118`), so an account whose currency was changed between two syncs has a row in each currency for the same days.
    - A holding in another currency, only as a provider's. A forward sync deletes the holdings no trade explains and calculates its own in the account's currency (`app/models/holding/materializer.rb:382-397`, `app/models/holding/forward_calculator.rb:81`). So rules 3 and 7 use an account a provider is linked to, as `test/models/holding/current_for_investment_accounts_test.rb:15-17` links one.
  - Zakah's line needs an account its user can open and has ticked: one in the user's own family with an owner, as `eur_account` makes (`test/models/zakah/net_wealth_test.rb:859-861`). `create_account_with_ledger` puts its account in another family (`test/support/ledger_testing_helper.rb:12`).
- **Don't:**
  - Write the balance rows with `create_balance`: the rows a guard reads are the ones Sure's calculator wrote.
  - The three in 4.2.
- **Files:**
  - `test/models/zakah/net_wealth/history_test.rb` (create): rules 4 and 5.
    - Rule 4: for an account with rows in two currencies, `Zakah::NetWealth::History#row_on` reads the row `ChartSeriesBuilder` charts.
    - Rule 5: after a sync of a manual account, which runs Sure's forward calculator, `History#first_row` has a start exactly when the calculator started from the opening anchor's balance, and none when it assumed zero.
  - `test/models/zakah/net_wealth_test.rb` (change): rules 3 and 7.
    - Rule 3: a holding in another currency with no rate is counted one to one by `get_holdings_value`, and zakah's line for that account is unknown, with `missing_fx_rate`. With the rate stored, neither happens.
    - Rule 7: cash held as a cash security is left out of the cash balance in the row Sure calculates, and a cash-only account's value in zakah counts it once.
  - `docs/adr-zakah/ADR-0013-*.md` (create); `docs/design-zakah/zakah-in-sure.md` (change)
- **Criteria:** AC55 to AC59; the batch's AC48 and AC49
- **Decisions built:** `project.md` D5, rules 3, 4, 5 and 7.
- **Records:** ADR-0013 for `project.md` D5. The design doc gains the eight rules: where each copy is, and the test that guards it, the pension one included. It also gains the known limits no guard covers (Assumptions, Batch 4's criteria): a linked account's rows before a day its holding was valued one to one; and the two cases where rule 2's copy differs from Sure, with the issue that fixes them (#49).
- **Check:** the two test files named above.

### Batch 5: The round's work shown in a demo, and the page's last polish

- **Status:** Planned

Added by the owner on 2026-12-13 as Journey's last batch. Once it is merged the work can be submitted, whether or not Extras are built. It adds no behaviour.

- **A recorded demo** that takes a viewer through what changed in this round and how each change makes the app better, with comments or pop-ups that explain what is on screen.
- **The README section** on what changed since the team round and why, which the organisers ask for (`project.md`, Problem).
- **The page's last polish.**

It builds none of J1 to J6. The polish is on what J1 and J5 built, and the demo and the README are brought forward from `project.md`'s showcase (`project.md`, G6 and Features).

Left to its design pass, which starts when Batches 1 to 3 are merged. Proposed on 2026-12-13 and not agreed:

- The polish comes from a list the owner picks, made by one walk through J1's seven states at desktop and phone width. Journey's Non-goals still hold (no rework of the five steps, no phone layout beyond the card), and a change to the card's words is a change to Contracts.
- A script makes the recording, so it can be made again if Extras change the page. The script adds the pop-ups, and nothing for the demo goes under `app/`.
- The demo follows the Problem section's ten points, each shown before (the `team-baseline` tag) and after.
- `docs/zakah-rules.md`'s Known limits lose what the code has passed: "desktop only" (`docs/zakah-rules.md:154`) and no "tracking payments already made" (`:148`).
- Whether it is approved at the PR, as Batch 4 is. Batch 4's reason was that it adds only tests, records and two removed lines, and polish changes what the user sees.

Not checked: how the video is captured. The dev selenium container can show its browser on VNC (`test/application_system_test_case.rb`, `E2E_BROWSER=chrome`), and nothing records it today.
