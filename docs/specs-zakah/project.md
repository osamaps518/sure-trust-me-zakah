# Zakah for Sure: round two

Problem, Goals, Non-goals and the feature order were agreed on 2026-12-12. D4 and D5 were agreed the same day. D6 was agreed that day too, then replaced after the spec review found it didn't hold: the version here is the second. The owner approved the whole spec on 2026-12-12, after two spec reviews. One question from the second review is left to Journey's design (Open questions).

## Problem

Sure is a self-hosted personal finance app: families, accounts, daily balances, holdings and exchange rates. In a 24-hour hackathon on 4-5 December 2026, a team of three added a zakah page to it. The user ticks the accounts that are theirs, the app finds the day their wealth first reached nisab, counts one Hijri year from it, and says what is due under their madhab.

It works end to end, but it was built to be delivered on time, and it shows in four places:

1. **The page is laid out the way the estimate is computed, not the way its user thinks.** Someone opens it a few times a year with one of two questions: "how long until my zakah is due?", or "I added money: have I reached nisab?". While the hawl runs, the headline is the anniversary date, and the time left has to be worked out from a ring captioned "N of M days elapsed" (`app/views/zakah/_summary.html.erb:44`, `config/locales/views/zakah/en.yml:163`). Below nisab, the headline is "No zakah due", and the distance to nisab is two numbers and a bar to compare by eye. The page never states the difference, though the assistant tool does (`app/models/assistant/function/get_zakah.rb:43`).
2. **What a completed year is was added in the last hours and never settled.** The last three pull requests of the team round (years history, and starting the next hawl) were merged with failing checks, and two zakah tests failed on `main` when this round began. Once a year completes, one card shows last year's amount beside the new year's progress ring (`app/views/zakah/show.html.erb:12-16`). Opening the page is what saves a completed year, in a GET request (`app/models/zakah/report.rb:21-25`, `:96`). An audit of the code found more in the same place: the year walk runs twice on every load from the second year on, and a year caught up late can miss a drop below nisab. Neither was measured or reproduced.
3. **The feature leaks into Sure in one place.** Zakah's demo data was put inside Sure's default demo generation, which also runs for people who never open the zakah page (#29). Everything else the team round touched in Sure's own files is small and follows Sure's own patterns.
4. **Why it is built this way can't be read in the repo.** Eight ADRs were written during the team round and kept on one laptop. No document shows where zakah sits in Sure's architecture.

Round two is individual and due 17 December 2026. The organisers ask for a stronger solution, not a bigger one: understand the architecture, find and fix the gaps, focus on the product and its user, and improve what exists before building anything new. They judge how the work was thought through, and ask for a README section on what changed and why.

## Goals

- **G1. The page answers its user's first question first, in every state.** Not yet at nisab: how far. Hawl running: how long is left, and that the amount isn't final until the anniversary. Year complete: how much, due since when, paid or not. Estimate incomplete: what is missing and where to fix it.
- **G2. A zakah year's states are defined once.** Running, complete (due, nothing due or unknown), paid, reset: the summary card, the history list and the assistant read the same definition, and a completed year is recorded in one known place that isn't a page view.
- **G3. Past years can be trusted and managed.** What a year's record holds, when it can change and what the user can do with it (mark paid, undo) are decided, not left as they fell.
- **G4. With zakah off, Sure behaves as upstream does.** The zakah code reaches into Sure's own files at a short list of places, each one named.
- **G5. Every pull request passes CI,** starting with the two failing tests, each fixed for the reason it fails.
- **G6. The repo explains itself.** The decisions and their reasons, a diagram of where zakah fits in Sure, a second diagram of how zakah's own parts fit together (what counts as zakatable and what doesn't, the debts, the nisab, the hawl and the calculator), and a README on what changed since the team round and why.

## Non-goals

- New rulings, asset types or madhabs.
- Zakah for a whole family or per-account shares. It stays the current user's own accounts at 100% (ADR-0005).
- The Flutter app in `mobile/`, and any API endpoint for zakah.
- Arabic and a right-to-left layout.
- Performance work that no measurement asks for. The audit's findings that fall inside G2 are handled there; the rest wait for a number.
- Merging newer upstream Sure into this copy, or proposing zakah to upstream.

## Design

Two views: where zakah sits in Sure, and how zakah's own parts fit together. Both describe the code as it stands when this round ends. Where that differs from `main` today, the text says so.

### Where zakah sits in Sure

Zakah reads Sure's books and keeps its own. Sure already holds, for every account, a balance for each day, the holdings behind an investment account, and exchange rates between currencies. Zakah reads those for the accounts the signed-in user can open and has ticked as theirs. Gold and silver are read as exchange rates too: Sure's currency list has XAU and XAG (`config/currencies.yml:1275`, `:1289`), so a gram of gold is priced the way a euro is.

For a user, zakah writes in four places only:

- **Its own three tables.** `zakah_settings` holds one user's madhab and hawl start, `zakah_account_settings` one user's answers about one account, and `zakah_years` one user's completed years. The page queues a job that records a completed year (D6).
- **Sure's `exchange_rates`,** only through Sure's own importer (`ExchangeRate.import_provider_rates`), from a background job. The page queues that job when a price it needs isn't stored, and never calls a provider itself (ADR-0006).
- **One key in the user's preferences,** `zakah_enabled`, saved by Sure's own preferences form (`app/controllers/settings/preferences_controller.rb:33-34`).
- **Sure's debug log,** one row when a price import fails, through Sure's own `DebugLogEntry.capture` (`app/jobs/zakah/price_history_import_job.rb:12`).

Nothing zakah does for a user changes an account, a balance or an entry. The demo task is a developer's command and the one exception: `demo_data:zakah` creates demo accounts and entries and inserts rates directly (`app/models/demo/zakah_generator.rb:178`, `:293`, `:306`).

A seam is a line in one of Sure's own files, a file that existed before the zakah work, that mentions zakah. Each seam follows the pattern Sure uses for its own optional pages, and each does nothing while zakah is off. These are all of them:

- **Code, 8 files:**
  - **Routes:** `resource :zakah` (`config/routes.rb:510`).
  - **Navigation:** `zakah_nav_item` (`app/helpers/application_helper.rb:183`), listed in the layout (`app/views/layouts/application.html.erb:18`).
  - **The toggle:** a card in Preferences (`app/views/settings/preferences/show.html.erb:349`) and the line that saves it (`app/controllers/settings/preferences_controller.rb:33`).
  - **The user:** `zakah_enabled?`, `zakah_setting_or_default`, and the associations to the user's setting and years (`app/models/user.rb:44`, `:46`, `:1045-1050`).
  - **The assistant:** `get_zakah` joins the tool list only for a user with zakah on (`app/models/assistant.rb:113`).
  - **The demo task:** `demo_data:zakah` (`lib/tasks/demo_data.rake:53`).
- **Labels, 2 files:** the word "Zakah" for the sidebar and the breadcrumb (`config/locales/views/layout/en.yml:23`, `config/locales/breadcrumbs/en.yml:97`).
- **Database, 1 file:** `db/schema.rb`, where zakah's three tables are listed.
- **Docs, 1 file:** one link in the onboarding guide (`docs/onboarding/guide.md:332`).
- **Tests, 3 files:** the tests for the preferences toggle, the user's methods and the assistant's tool list (`test/controllers/settings/preferences_controller_test.rb`, `test/models/user_test.rb`, `test/models/assistant_test.rb`).

That is 15 files. The zakah classes they reach are `ZakahSetting` and `ZakahYear` (the user's associations and `app/models/user.rb:1050`), the assistant's tool, `Function::GetZakah` (`app/models/assistant.rb:113`), and `Demo::ZakahGenerator` (`lib/tasks/demo_data.rake:58`).

Two of zakah's own files mention zakah without saying so in their path: the migration that made Maliki the default madhab and its test (`db/migrate/20261205140000_make_maliki_the_default_madhab.rb`, `test/migrations/make_maliki_the_default_madhab_migration_test.rb`). They are not seams, but D3's test finds files by path, so its list holds them too.

Every zakah controller checks two switches before it does anything: preview features, then the user's own zakah toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`). The assistant tool checks both again when it is called (`app/models/assistant/function/get_zakah.rb:25-26`).

`main` differs from this list today in one way: two associations that nothing reads, `has_many :zakah_account_settings` on the user and on the account (`app/models/user.rb:45`, `app/models/account.rb:36`). Nothing in `app/` or `lib/` reads either, and the database already deletes those rows (`db/schema.rb:3425-3426`, `on_delete: :cascade`). Journey removes both, which takes Sure's `Account` model out of the list. With them, the list is 16 files.

The other difference is gone: zakah's demo data sat inside Sure's default demo generation, the one place that changed Sure for people who never open the page, and #29 took it out (PR #30).

```mermaid
flowchart LR
  subgraph Sure
    acc[Accounts the user can open]
    bal[Daily balances and holdings]
    fx[Exchange rates, with gold and silver]
    seams[Routes, navigation, toggle, assistant tool list]
  end
  subgraph Zakah
    page[Zakah page]
    tool[Assistant tool]
    report[Zakah::Report]
    tables[(Zakah's three tables)]
    job[Price import job]
    record[Year recording job]
  end
  seams --> page
  seams --> tool
  page --> report
  tool --> report
  acc --> report
  bal --> report
  fx --> report
  tables --> report
  page -. queues .-> job
  job -- Sure's importer --> fx
  page -. queues .-> record
  record --> tables
```

### How zakah's parts fit together

The estimate is built in a line, each part reading only the ones before it:

1. **The user's answers.** Their madhab or own rules, which accounts are theirs, what kind each asset is, and the day their hawl started.
2. **The rulings.** A madhab is an object that gives every ruling with its sources (`app/models/zakah/madhabs/base.rb`). No other code states a ruling: it asks the madhab (ADR-0003).
3. **What counts.** `Zakah::Classification` puts each account under one ruling: by its type for deposits, vehicles, crypto and pensions, and by the kind the user gave for other investments, property and other assets. The ruling says how the account counts: its full balance, its market value, its cash only, not at all, or "needs review".
4. **Net wealth.** `Zakah::NetWealth` values every ticked account on a day in the family's currency and gives a breakdown: the zakatable total, the debts that may be deducted, and the surplus assets a Maliki sets against debt.
5. **The nisab.** `Zakah::Nisab` values 85 g of gold and 595 g of silver on that day from stored prices and takes the lower. When a price a day needs isn't stored, `Zakah::PriceHistory` works out which ones are missing and queues the import job, and the page says prices are being prepared until they arrive (`app/models/zakah/price_history.rb:31-39`, `:120`).
6. **The calculator.** `Zakah::Calculator` is arithmetic with no database behind it. It deducts debts the way the madhab says, compares the net with the nisab, and takes 2.5% of the whole net once a hawl has completed.
7. **The hawl.** `Zakah::Hawl` walks the days with the calculator. It finds the day wealth first reached nisab, which the user confirms; counts one Hijri year from it in the Umm al-Qura table (ADR-0002); and applies the madhab's rule on days below nisab (ADR-0007).
8. **The report.** `Zakah::Report` puts it together as one answer in two parts: the cycle running now, and the years already completed. The years already completed are every completed year, whether the user has marked it paid or not. A recorded year is read from its saved row. A year that has completed but has no row yet is worked out on that read and marked provisional (D6). The page, the history list and the assistant read the report and nothing behind it. The report reads and never writes.

Beside a due amount the page shows a charity estimate: how many families the amount could feed for a month, priced from one food pack (`app/models/zakah/family_food.rb:7-14`). It is an illustration, not a ruling, and nothing else reads it.

One rule runs through all of it: an input that is missing makes the amount unknown, with the reason named, and never zero (`Zakah::Figure`, `Zakah::Gap`, ADR-0004).

Today the report differs from point 8 in two ways. It saves a completed year when the page is opened (`app/models/zakah/report.rb:96`), and it has no single answer for a completed year: the page takes last year's amount from `last_year` (`app/views/zakah/show.html.erb:13`) while the assistant reads `result` (`app/models/assistant/function/get_zakah.rb:32`). Run against the demo user on 2026-12-12 with one saved year and the next hawl pending, the page's card said due, $16,722.68, and the tool said `hawl_pending` with no mention of that year. Two readers also reach past the report: the page's helper asks `Zakah::FamilyFood` itself (`app/helpers/zakah_helper.rb:189`), and the assistant's tool lists the unticked accounts with its own query (`app/models/assistant/function/get_zakah.rb:74-78`). Journey fixes all four.

```mermaid
flowchart TD
  answers[The user's answers]
  rules[Madhab rulings, with sources]
  classify[Classification: account to ruling]
  wealth[Net wealth per day: total, debts, surplus]
  nisab[Nisab per day, from gold and silver prices]
  calc[Calculator: net after debts, against nisab, 2.5%]
  hawl[Hawl: start, Hijri anniversary, breaks]
  report[Report: this cycle and completed years]
  readers[Page, history list, assistant]
  answers --> rules
  answers --> classify
  rules --> classify
  classify --> wealth
  wealth --> calc
  nisab --> calc
  rules --> calc
  calc --> hawl
  hawl --> report
  report --> readers
```

## Decisions

These are the project's decisions.

### D1. Zakah's records live in `docs/adr-zakah/`, `docs/design-zakah/` and `docs/specs-zakah/`

- **Why:** the names say these are the zakah feature's records and not upstream Sure's, whose docs sit beside them in `docs/`.
- **Rejected:** `docs/adr/`, `docs/design/` and `docs/specs/` because a reader would take them for Sure's own.
- **Cost:** 3mal's skills name the other paths, so the project's rules have to say so.
- **Confirmed by:** review only
- **Revisit when:** never in this round.
- **Built:** PR #30 (#23)

### D2. The specs stay in the repo when their feature is done

- **Why:** the round is judged on how the work was thought through, and the specs are where that is written down. The README points to them briefly.
- **Rejected:** deleting each spec in its feature's last pull request, as 3mal does, because the reasoning would then only be in git history, where a judge won't look.
- **Cost:** a finished spec can drift from the code. The ADRs and design docs stay the record of what was built; the spec is the record of how it was planned.
- **Confirmed by:** review only
- **Revisit when:** never in this round.
- **Built:** -

### D3. A seam stays in Sure's file when it follows Sure's own pattern and does nothing with zakah off, and a test pins the list

- **Why:** G4. The list in the Design section is the answer to "where does zakah touch Sure", and a test keeps it true: a test in `test/architecture/` holds the list of files that mention zakah without having it in their path, with the number of lines in each that do. It fails when another file starts to, and when a listed file's number changes, so a new seam in a file that already has one is noticed too. Sure tests itself this way already: `test/architecture/ai_feature_guard_test.rb` scans controller source against a list that "may only shrink" (`test/architecture/ai_feature_guard_test.rb:13`).
- **Rejected:** a Rails engine, because it would still need Sure's users, account permissions, balances, navigation and assistant, and the one real leak (the demo data) is removed directly by #29. Both designs rejected it.
- **Rejected:** listing the seams in a document only, because nothing would notice a new one.
- **Rejected:** pinning the files without the numbers, because 8 of the 15 are Sure's own code files, where a new seam is most likely to go, and a new line in one of them would pass.
- **Cost:** a pull request that adds or removes a zakah line in a listed file has to change the test's number too. That is the point. The test counts lines; it can't tell that a changed line still does nothing with zakah off, which stays a reviewer's job.
- **Confirmed by:** `journey.md`, Batch 4: AC43 (the list, with the two associations gone), AC44 and AC45 (a new seam, a changed number and a missing file each fail it), AC50 and AC51. That a seam still does nothing with zakah off: review only.
- **Revisit when:** zakah is proposed to upstream Sure.
- **Built:** PR #51 (#45): ADR-0012, `docs/design-zakah/zakah-in-sure.md`

### D4. `Zakah::Report` is the only thing the page, the history list and the assistant read, and it never writes

- **Why:** three places show zakah's state, and each puts it together its own way today. Evidence, run on 2026-12-12 against the demo user with one saved year and the next hawl pending: the page's card said due, $16,722.68 (`app/views/zakah/show.html.erb:13`), and the assistant's tool said `hawl_pending` and never mentioned that year (`app/models/assistant/function/get_zakah.rb:32`). Each reader takes what it needs from the one report. The completed years are part of this report, not a second one: the running hawl starts at the last completed year's anniversary (`app/models/zakah/hawl.rb:51-58`), and the card needs both the running hawl and the unpaid years, so the two parts can't be worked out apart.
- **Rejected:** a separate report for the history, for that reason. Nothing reads the history without the running hawl.
- **Cost:** the report's answer grows, and readers must not reach behind it.
- **Confirmed by:** `journey.md` AC14 (it never writes) and AC32 (the completed years are part of it). That the tool reads only the report: `journey.md` AC64 (the card and the tool name the same state and amounts) and AC84 to AC87 (every new field is one of the report's, and the tool's own account query is gone); that it works nothing out itself is review only.
- **Revisit when:** something needs the years without the running hawl.
- **Built:** PR #50 (#36, #40): the report never writes, and lists the completed years. PR #71 (#58, #60, #61): the families estimate and the assistant's tool read the report alone.

### D5. Zakah's direct reads of Sure's internals stay where they are, and each rule it copies gets a guard test that asks Sure and zakah the same question

- **Why:** zakah queries Sure's tables itself and copies eight of Sure's private rules:
  1. Which entries the balance sync reads, and drops for lack of a rate: `MissingRates.entries_since` (`app/models/zakah/net_wealth/missing_rates.rb:26-38`, copying `app/models/balance/sync_cache.rb:143-146`).
  2. A trade's or a security's price that can't be converted keeps its number: `MissingRates.trades_since` and `prices_since` (`app/models/zakah/net_wealth/missing_rates.rb:40-70`, copying `app/models/holding/portfolio_cache.rb:52-56`).
  3. A holding with no rate is valued one to one inside the balance row (`app/models/zakah/net_wealth.rb:208-217`, copying `app/models/balance/sync_cache.rb:67-77`).
  4. Balance rows are read in the account's own currency (`app/models/zakah/net_wealth/history.rb:45-48`, which says it follows `Balance::ChartSeriesBuilder`).
  5. When an account's first row starts from a recorded balance and when from an assumed zero (`app/models/zakah/net_wealth/history.rb:71-87`, copying `Balance::ForwardCalculator#opening_starting_balances`, `app/models/balance/forward_calculator.rb:110`).
  6. The nearest stored rate within the lookback (`app/models/zakah/rates.rb:5`, `:63-70`, copying `app/models/exchange_rate/provided.rb:38`, `:61-64`).
  7. Cash an investment account holds as a cash security is counted with its holdings, not its cash (`app/models/zakah/net_wealth.rb:201-206`, `app/models/zakah/net_wealth/history.rb:95-99`, relying on `app/models/balance/base_calculator.rb:74-76`).
  8. Which accounts are pensions: `Zakah::Classification.pension?` (`app/models/zakah/classification.rb:6`, `:34-36`).

  If Sure changes one of those rules, zakah would show a confident number that is wrong, with no error. The tests of these classes can't notice: they write balance rows by hand and never run Sure's sync (`test/models/zakah/net_wealth_test.rb:153-171`). The demo generator's test does run it (`test/models/demo/zakah_generator_test.rb:72`), but it checks the demo's holdings and balances, not these rules. Only the pension rule is checked against Sure's own list today (`test/models/zakah/classification_test.rb:42-54`). The guard tests also check something nobody has checked yet: that the copies match Sure as it is now. Any later code that copies one of Sure's rules writes its own guard test.
- **Rejected:** an adapter layer, one file that is the only zakah code allowed to query Sure's tables. It would not make the numbers right: a copy inside it is still out of date until someone notices. And it would put unrelated questions (balances, dropped entries, prices, rates, pensions) in one file only because they all touch Sure, when each read now sits beside the only code that uses it.
- **Rejected:** naming the rules in the design doc and nothing else, because a manual recheck is easy to skip.
- **Cost:** seven tests to write (the pension one exists), and one of them may fail and show a real difference to fix.
- **Confirmed by:** `journey.md`, Batch 4: AC49 (the seven copies match Sure today; #49 fixed the two cases where rule 2's differed, and what it still leaves out is in `docs/design-zakah/zakah-in-sure.md`, Known gaps), AC47 and AC48 (each guard fails when Sure's rule is changed), and AC52 to AC59, one or two for each rule. Rule 8's guard exists (`test/models/zakah/classification_test.rb:42-54`).
- **Revisit when:** newer upstream Sure is merged into this copy.
- **Built:** PR #51 (#46, #47): ADR-0013, `docs/design-zakah/zakah-in-sure.md`

### D6. A completed year is a saved row with its own record, written by one service that the page queues as a job

- **Why:** G2 and G3. Once a hawl completes, its zakah is a debt (ADR-0007), so the year needs a record that later changes can't quietly alter or erase. A saved row is that record, and the code already leans on one: the hawl chains from the latest saved year (`app/models/zakah/hawl.rb:54-58`, `:94-100`), and paying finds a year by its row (`app/controllers/zakah/payments_controller.rb:22`).

  **What a row holds.** The year's outcome (due, nothing due, or unknown), its amount, and how the amount was reached: the rules applied, the nisab, the net, the debts deducted, and each counted account's name, kind, treatment and value. These are copies, not links, so an account deleted later keeps its line in the year. Today a row holds only the amount, its currency and `paid_at` (`db/schema.rb:3201-3210`); the columns are Journey's to shape.

  **What writes it.** One service. It takes each completed year that has no row, oldest first, values it from the stored balances and prices of its anniversary day (`app/models/zakah/net_wealth.rb:184-189`) with the user's answers as they are when it runs, and saves it. The unique index makes a second run harmless (`db/schema.rb:3209`). It works in the family's time zone, as the assistant's tool does by hand (`app/models/assistant/function/get_zakah.rb:28`): a job doesn't get the zone a request has (`app/controllers/concerns/localize.rb:114-116`), and without it a family ahead of UTC would find nothing to record on the anniversary's first hours. It doesn't record a year while the prices its days need are being imported, as today (`app/models/zakah/report.rb:89-93`). Four things call it:
  1. A job the page queues when its read finds a completed year with no row, the way the page already queues the price import (`app/models/zakah/price_history.rb:104-120`). Any read of the page queues it, Turbo's prefetch included, which loads a link when the pointer enters it ([Turbo handbook](https://turbo.hotwired.dev/handbook/drive); turbo-rails 2.0.16, `Gemfile.lock:874`; `app/views/layouts/shared/_nav_item.html.erb:3` doesn't turn it off). That is accepted, because the year is valued as of its anniversary whenever the job runs, and the visit that follows would have queued it a moment later.
  2. The request that changes the hawl start. The start is one overwritten date (`app/models/zakah_setting.rb:25-29`), so a completed year with no row can't be worked out once the date has changed. Whether the request records such a year first, or walks the unpaid years again from the new date, depends on what the change means. Journey's design decides that (Open questions). Today a date before the latest saved year's anniversary is saved and then ignored, because the walk takes the later of the user's date and the latest saved year (`app/models/zakah/hawl.rb:57`), and the form still says saved (`app/controllers/zakah/hawl_controller.rb:13-14`).
  3. Mark paid, when the year isn't recorded yet. If the recorded amount differs from the one the user was shown, the page asks again instead of marking it.
  4. Recalculate, below.

  **Until it is recorded,** the report works the year out on the read and marks it provisional, and the page and the assistant say so. The report doesn't go past a year with no row, or past a recorded year whose outcome is unknown (below). It shows the oldest one as provisional and works out what follows only once that year is recorded, which is how the walk behaves today before a year is saved (`app/models/zakah/hawl.rb:54-58`, `:94-100`). Mark paid names a year by its anniversary, so it works for a year with no row; today the route takes a row id (`config/routes.rb:517-519`, `app/controllers/zakah/payments_controller.rb:22`).

  **Once recorded, it is fixed.** A change to the user's ticks, kinds or madhab, or to balances in Sure, doesn't change it. Two things do: the paid mark, and Recalculate. Recalculate is the user's own action on an unpaid year, and how a forgotten account gets into a year already recorded. It walks that year again from its start with their answers as they are now, and the unpaid years after it, and shows the result before saving it. The result is a new amount, nothing due, unknown, or that the hawl broke on a day (under three of the madhabs any valued day below nisab breaks it, `app/models/zakah/madhabs/base.rb:109`). In that last case the year and the unpaid years after it are removed and the page shows the reset. If the year comes out as nothing due, the unpaid years after it are removed too, because such a year never starts the next one (below). Recalculate isn't offered for a year that has a paid year after it: the user undoes that payment first. A paid year is locked: its amount never changes (`app/models/zakah_year.rb:14`), and undoing the payment clears `paid_at` and keeps the record.

  **A year recorded as unknown isn't fixed yet.** While it is unpaid, a later run of the service gives it its outcome once that can be worked out, as rows do today (`app/models/zakah_year.rb:10-14`), and the page queues the job for such a year as it does for one with no row. Otherwise a year first read before its prices arrived would stay unknown until the user found Recalculate.

  **Nothing is worked out past a year whose outcome is unknown,** by the report or by the service, the same way neither goes past a year with no row. The next hawl is anchored on the latest saved year (`app/models/zakah/hawl.rb:54-58`, `:94-99`), and an unknown year can still come out as nothing due, which never starts the next one (below). Recording the year after it could give the user a year to mark paid, and so lock, from a start the earlier year later withdraws. The page says which year is waiting and for what, and that later years aren't assessed yet. Someone with an account the app can't rule on stays on that year until they leave the account out (`journey.md`). Agreed by the owner on 2026-12-12, after Journey's ideas round found the case. One exception, agreed by the owner on 2026-12-14 (`journey.md` D12): a start the user confirmed after that year's anniversary is followed, because it doesn't depend on that year's outcome. The unknown year stays listed.

  **Rows saved before this decision** keep their amounts and paid marks. They have no record of what counted, and the page says so. The dev database holds one such row, unpaid with an amount (checked on 2026-12-12).

  **A year that completes with nothing due.** Under the Hanafi rule a year can reach its anniversary below nisab (`test/models/zakah/hawl_test.rb:266-278`). Today it is never saved, so the page stays on that anniversary (`app/models/zakah/report.rb:94`). The project's own Hanafi source says the anniversary is then lost and a new one starts when nisab is next reached ([IslamicPortal 175831](https://islamqa.org/hanafi/islamicportal/175831/wealth-decreases-to-less-than-nisab-during-the-year/)). So the year is recorded as nothing due, with no pay button, it never starts the next year, and the page goes back to finding a start for the user to confirm. The finder looks only at days after that anniversary. Today it passes over a low that doesn't break the hawl (`app/models/zakah/hawl.rb:134-156`), so it would propose a start from before the lost anniversary, the opposite of the source.

  Codex reviewed the question on 2026-12-12, free to keep the first version or propose another, and also picked the fixed year with its record.
- **Rejected:**
  - Worked out until paid, with no row for an unpaid year (this decision's first version). The spec review found that an unpaid year vanished when the start date changed; that every unpaid year had to be chained in memory on every read, where the code chains through rows; that an account removed in Sure lowered the year without a word (`app/models/zakah/net_wealth.rb:96`); and that an undone payment and the rows already saved made a second kind of unpaid year it had no rule for.
  - The page view saving the year, as today (`app/models/zakah/report.rb:91-96`): G2. It puts the write inside a page request, with up to ten walks when years were missed (`app/models/zakah/report.rb:4`, `:21-25`), and it makes the report a writer for the page and a reader for the assistant.
  - A scheduled job in Sure's `config/schedule.yml` (Codex's pick): it adds a 16th file to the seam list and records for users who aren't looking. The page-queued job adds no seam and records at the first visit after the anniversary, which is the first time the figure is read.
  - Only the user's own requests recording it, with no job: saving the accounts form is one of those requests, so the year would be fixed with the old ticks a moment before the user's correction applied. And for someone who only reads, no year would ever be recorded.
  - Letting the user choose which accounts counted in each past year (the owner's idea), in this round: each year would need its own stored set of accounts and kinds, a screen to edit it, and a walk that reads that set instead of the user's answers. Recalculate covers the forgotten account with the answers and the walk that exist. It is listed under Extras.
  - No correction at all, the figure shown "as recorded" (Codex's pick): this page's user opens it a few times a year, so their ticks are most likely out of date on the day a year is recorded.
  - A separate "record this year" button (Codex's first design): the user shouldn't have to ask for the record of a debt.
  - A date on each tick: when an account was ticked doesn't say when the money was held. A forgotten account and a new one are both ticked late.
- **Cost 1:** a recorded year doesn't follow a later correction in Sure by itself. The user recalculates an unpaid year, and has to undo a paid one first. Accepted by the owner on 2026-12-12.
- **Cost 2:** recording by itself needs Sure's worker (its example compose file runs one, `compose.example.yml:131-133`). Without it a completed year stays provisional, and the page stays on it, until the user marks it paid or starts a new hawl.
- **Cost 3:** a provisional year still follows the user's current answers and accounts, because ticks and kinds carry no dates (`db/schema.rb:3175-3187`). An account removed in Sure between the anniversary and the first visit is missing from the record. Accepted: the first visit closes that gap.
- **Cost 4:** Recalculate can turn a known amount into an unknown one. An account ticked since, whose history in Sure starts after the anniversary from a balance and not from a recorded zero, has no known value that day (`app/models/zakah/net_wealth.rb:226-237`), and a year with an unknown amount can't be marked paid (`app/models/zakah_year.rb:30-34`). The app can't tell a new account from an old one entered late, and its rule is never to assume zero (ADR-0004). The user sees that result before it replaces the old one.
- **Confirmed by:** `journey.md`, Batch 1: AC1, AC3, AC4, AC8 and AC10 from the user's side; AC19 to AC21 for a year with nothing due; AC22 to AC31 for the service; AC32 to AC35 for the report and the job; AC39 to AC42 for paying. Recalculate and the start-date form: `journey.md`, Batch 3, drafted and not agreed yet: AC100 to AC110 from the user's side, AC111 to AC139 for the parts.
- **Revisit when:** there is time left in this round for per-year accounts, or a year has to be corrected after it is paid.
- **Built:** PR #50 (#38, #39, #40, #41). PR #73 (#66, #67, #68, #69, #70), Recalculate and the start-date form.

## Contracts

The shapes are Journey's. These are the project-level contracts:

- **The report:** `Zakah::Report` answers in two parts, the running cycle and the completed years, and is the only thing the page, the history list and the assistant read (D4). It writes nothing.
- **The year record:** one service writes a completed year's row and what it holds, and nothing else does. Mark paid and undo change `paid_at` only (D6).
- **The gates:** every zakah controller and every assistant call checks preview features, then the user's own toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`, `app/models/assistant/function/get_zakah.rb:25-26`).
- **The database:** zakah owns three tables (`zakah_settings`, `zakah_account_settings`, `zakah_years`) and changes none of Sure's. Every foreign key from them cascades on delete (`db/schema.rb:3425-3428`). The table keeps the name `zakah_years`: one row is one completed year, and "history" is the list of them on screen.
- **The routes:** everything sits under `resource :zakah` (`config/routes.rb:510`).
- **The seams:** the list in the Design section, pinned by D3's test.

## Failure modes and invariants

What always holds:

- An unknown amount is never zero (ADR-0004).
- No GET and no assistant call writes a zakah table. Queueing a job from the page stays, for the price import (ADR-0006) and for recording a year (D6): it writes cache keys and a job, not a table (`app/models/zakah/price_history.rb:104-120`). Not true on `main` today; Journey makes it true.
- A year is saved once per user and anniversary (unique index, `db/schema.rb:3209`), a paid year's amount never changes (`app/models/zakah_year.rb:14`), and paying never moves a hawl date (`app/models/zakah/hawl.rb:51-58`).
- A recorded year with a known outcome changes only by its paid mark, or by the user's own Recalculate while it is unpaid (D6). Whether a change of the hawl start can change one too is Journey's to decide (Open questions).
- Sure's files outside the pinned list don't mention zakah, and a listed file's number of zakah lines changes only together with the test (D3).
- No migration touches a table zakah didn't create.

| Situation | Behaviour |
|---|---|
| Zakah or preview features is off | Every zakah controller redirects to the dashboard with a notice, the nav entry is hidden, and the assistant has no zakah tool; a direct tool call returns an error (`app/controllers/concerns/zakah_feature_guardable.rb:16-28`, `app/helpers/application_helper.rb:184`, `app/models/assistant.rb:113`, `app/models/assistant/function/get_zakah.rb:25-26`). |
| A price or rate the estimate needs isn't stored | The amount is unknown with the reason named, the import is queued, and the page says prices are being prepared. It never calls a provider itself (ADR-0006). |
| The background worker isn't running | Prices stay missing and the estimate stays incomplete; the page stops saying "preparing" after 15 minutes and may queue again after 6 hours (`app/models/zakah/price_history.rb:4-7`). A completed year stays provisional, and the page stays on it, until the user marks it paid or starts a new hawl, each of which records it in that request (D6, cost 2). |
| The user changes the hawl start while a completed year has no row, or to a date on or before a completed year's anniversary | Not decided here: Journey's design decides it (Open questions). A paid year's amount doesn't change either way. |
| A year is first read before the prices of its days have arrived | It isn't recorded while they are importing. If it is recorded as unknown, a later run gives it its outcome (D6). |
| An account that counted in a recorded year is deleted, disabled or unshared | The year keeps its amount and that account's saved line (D6). |
| The same happens before the year is recorded | The account is missing from the record. Accepted (D6, cost 3). |
| The user recalculates an unpaid year after ticking an account with no known balance on its anniversary | That year's amount becomes unknown and can't be marked paid until the account's earlier history is entered in Sure. Accepted (D6, cost 4). |
| A manual account is added with Sure's default opening date, two years back | It counts in the running cycle and in a provisional year from that date on (`app/models/account/opening_balance_manager.rb:68-75`; the form's default is described at `app/models/account.rb:316-317`). A recorded year changes only if the user recalculates it. Accepted: the user corrects the date in Sure. |
| Sure changes a rule zakah copies | The guard test for that rule fails (D5). |

## Assumptions

- The database side is separate already: the team round added three tables (`zakah_settings`, `zakah_account_settings`, `zakah_years`) and changed no existing one (`git diff fc0565524..team-baseline -- db/schema.rb`).
- Every zakah controller is behind the preview-features flag and the user's own toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`, included by 7 controllers).
- The trade-import changes in the diff against `fc0565524` are upstream's own pull request #6062 (`c236d951e`), brought in by a fork sync (`1ea3e3f90`). What the team added is measured from `c236d951e`.
- Sure's web layout carries the zakah page at a phone's width, except the accounts form. The layout has a phone top bar, drawer and bottom nav (`app/views/layouts/application.html.erb:55`, `:234`). Opened in headless Chrome at 390 x 844 on 2026-12-12, the page doesn't scroll sideways and the summary card fits; the accounts form's table is wider than its box (`journey.md`, Assumptions). Not checked on a real phone.
- No visible link leads to the zakah page below the `lg` width today, confirmed in the same browser check. Its nav entry is `desktop_only` (`app/helpers/application_helper.rb:193`), so the bottom nav leaves it out (`app/views/layouts/application.html.erb:236`); the sidebar that lists it is hidden (`:84`); and the drawer lists only accounts (`:37-50`). Journey's design decides how a phone reaches the page.
- The audit's findings about the year rollover came from reading the code with the database down. Journey's design checked two of them on 2026-12-12 (`journey.md`, Assumptions): one read does save several years, and a drop below nisab in a year older than the price window isn't seen. The second walk on every load wasn't measured, because D6 removes it. [UNVERIFIED] That hovering the nav link prefetches the page; D6 accepts it either way. The audit's finding about the demo generator was handled by #29.
- [UNVERIFIED] How far upstream has moved since 4 December. The local `upstream` remote was last fetched then.
- Measured in dev on 2026-12-12: one read of `Zakah::Report` takes 30 to 130 ms across eight users with a confirmed hawl, nearly all of it the hawl walk over about a year of days. The demo user, with 10 ticked accounts, took 130 ms, of which the walk was 114 ms, in 24 queries.
- A recorded year is read from its row, so a read walks the running cycle and at most the years not yet recorded. Those are recorded by the job the first read queues.
- Recording several past years in one run can miss a drop below nisab between them. Reproduced on 2026-12-12 on today's rollover: with prices stored only for the last year and the old anniversary, a year with a month below nisab was recorded as due, and with a price for every day the same data gave a reset (`journey.md`, Assumptions). What a recorded year says about days that couldn't be valued is Journey's to decide (`journey.md`, Open questions).
- In the dev database, 22 of 31 accounts with an opening balance have a first balance row that starts from that balance, and 9 start from zero (the case in D6's cost 4).

## Open questions

None is open for the project. The owner agreed on 2026-12-12 to five of the six behaviours the second spec review added to D6, and left the sixth to Journey's design:

1. **What a change of the hawl start does to completed years.** Today a year can be recorded from a start the user then corrects, and a date before the latest saved year's anniversary is saved and ignored (`app/models/zakah/hawl.rb:57`). Two answers were looked at:
   - The date decides. After the latest completed anniversary it is a new hawl, and the years with no row are recorded first. On or before it, it is a correction, and the unpaid years are walked again from the new date.
   - The form asks the user which they mean.

   The first goes wrong when a date after the anniversary means the year never happened, for example when an account took Sure's default opening date of two years back (`app/models/account/opening_balance_manager.rb:68-75`). The answer also has to say what a date before a paid year's anniversary does, and what happens when the start changes while a year's prices are still importing, when the service doesn't record (D6).

   Answered in part on 2026-12-12: the form asks (`journey.md`, Already decided). What each of the user's answers does to the years is `journey.md` D7, agreed on 2026-12-13.

## Features

- **Status:** Approved

Before the features, one batch with no spec: green CI and the records in the repo (#21). Done, in PR #30.

1. **Journey** ([milestone 1](https://github.com/osamaps518/sure-trust-me-zakah/milestone/1)): the page answers the user's first question in every state, a year's states are defined once, and past years can be trusted and managed. Covers G1, G2 and G3. Its summary card is designed for a phone's width first. Its last batch, added on 2026-12-13, polishes the page and brings the README section and the demo video forward from the showcase below, so the work can be submitted once Journey is merged (`journey.md`, Batch 5).

   Already decided for Journey:

   - A due year is the card's headline, with a pay button. Paying moves it to the history list and the headline returns to the running hawl; undoing brings it back, but only while the set time below isn't up.
   - A set time after the first visit that follows the anniversary (two to four weeks; Journey picks the number) an unpaid year moves to the history list, and the card keeps one line for each unpaid year: its amount, due since when, and a link to its row in the history, where its pay button is (the owner, 2026-12-15, #82). There is no way to skip that line; this can be looked at again if it proves a nuisance. The time was first counted from the anniversary itself. The owner changed it on 2026-12-12: this user opens the page a few times a year, so most would first see a due year after the time had run, and for them it would never be the headline.
   - A year not yet recorded is labelled provisional. A recorded year shows what counted in it, read-only, and an unpaid one can be recalculated (D6).
   - It builds D3's test, D4, D5's seven guard tests, D6, and the removal of the two unused associations.
   - Its design decides how a phone reaches the page (Assumptions), and what a change of the hawl start does to completed years (Open questions).
2. **Extras** ([milestone 2](https://github.com/osamaps518/sure-trust-me-zakah/milestone/2)), started only if Journey is merged by 15 December: choosing which accounts counted in a past year (D6), counting an account the app can't rule on by the user's own answer (Journey only lets the user leave it out), paying in advance, the assistant answering madhab questions from sources instead of from memory, and the rest of the phone layout, beyond Journey's summary card. Each is weighed against the brief's "not about new features" before it is designed.

After the features, one batch with no spec: the showcase. It was the README, the two diagrams and the demo video. On 2026-12-13 the owner moved the README section and the demo video into Journey's last batch (`journey.md`, Batch 5). The showcase keeps the two diagrams, and brings the README and the video up to date if Extras changed what they show. The README most likely replaces Sure's own, so a reader sees this round's work first, and says briefly where the specs, ADRs and design docs are. 16-17 December are kept for it.
