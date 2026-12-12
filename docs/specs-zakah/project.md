# Zakah for Sure: round two

Problem, Goals, Non-goals and the feature order were agreed on 2026-12-12. D4, D5 and D6 were agreed the same day. The Design section, D3, Contracts, and Failure modes and invariants are written and wait for the owner's yes.

## Problem

Sure is a self-hosted personal finance app: families, accounts, daily balances, holdings and exchange rates. In a 24-hour hackathon on 4-5 December 2026, a team of three added a zakah page to it. The user ticks the accounts that are theirs, the app finds the day their wealth first reached nisab, counts one Hijri year from it, and says what is due under their madhab.

It works end to end, but it was built to be delivered on time, and it shows in four places:

1. **The page is laid out the way the estimate is computed, not the way its user thinks.** Someone opens it a few times a year with one of two questions: "how long until my zakah is due?", or "I added money: have I reached nisab?". While the hawl runs, the headline is the anniversary date, and the time left has to be worked out from a ring captioned "N of M days elapsed" (`app/views/zakah/_summary.html.erb:44`, `config/locales/views/zakah/en.yml:163`). Below nisab, the headline is "No zakah due", and the distance to nisab is two numbers and a bar to compare by eye. The page never states the difference, though the assistant tool does (`app/models/assistant/function/get_zakah.rb:43`).
2. **What a completed year is was added in the last hours and never settled.** The last three pull requests of the team round (years history, and starting the next hawl) were merged with failing checks, and two zakah tests still fail on `main`. Once a year completes, one card shows last year's amount beside the new year's progress ring (`app/views/zakah/show.html.erb:12-16`). Opening the page is what saves a completed year, in a GET request (`app/models/zakah/report.rb:21-25`, `:96`). An audit of the code found more in the same place: the year walk runs twice on every load from the second year on, and a year caught up late can miss a drop below nisab. Neither was measured or reproduced.
3. **The feature leaks into Sure in one place.** Zakah's demo data was put inside Sure's default demo generation, which also runs for people who never open the zakah page (#29). Everything else the team round touched in Sure's own files is small and follows Sure's own patterns.
4. **Why it is built this way can't be read in the repo.** Eight ADRs were written during the team round and kept on one laptop. No document shows where zakah sits in Sure's architecture.

Round two is individual and due 17 December 2026. The organisers ask for a stronger solution, not a bigger one: understand the architecture, find and fix the gaps, focus on the product and its user, and improve what exists before building anything new. They judge how the work was thought through, and ask for a README section on what changed and why.

## Goals

- **G1. The page answers its user's first question first, in every state.** Not yet at nisab: how far. Hawl running: how long is left, and that the amount isn't final until the anniversary. Year complete: how much, due since when, paid or not. Estimate incomplete: what is missing and where to fix it.
- **G2. A zakah year's states are defined once.** Running, complete and due, paid, reset: the summary card, the history list and the assistant read the same definition, and a completed year is recorded in one known place that isn't a page view.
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

Zakah writes in two places only:

- **Its own three tables.** `zakah_settings` holds one user's madhab and hawl start, `zakah_account_settings` one user's answers about one account, and `zakah_years` one user's completed years.
- **Sure's `exchange_rates`,** only through Sure's own importer (`ExchangeRate.import_provider_rates`), from a background job. The page queues that job when a price it needs isn't stored, and never calls a provider itself (ADR-0006).

Nothing zakah does changes an account, a balance or an entry.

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

That is 15 files. The only zakah classes they name are `ZakahSetting` (`app/models/user.rb:1050`) and the assistant's tool, `Function::GetZakah` (`app/models/assistant.rb:113`).

Two of zakah's own files mention zakah without saying so in their path: the migration that made Maliki the default madhab and its test (`db/migrate/20261205140000_make_maliki_the_default_madhab.rb`, `test/migrations/make_maliki_the_default_madhab_migration_test.rb`). They are not seams, but D3's test finds files by path, so its list holds them too.

Every zakah controller checks two switches before it does anything: preview features, then the user's own zakah toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`). The assistant tool checks both again when it is called (`app/models/assistant/function/get_zakah.rb:25-26`).

`main` differs from this list today in two ways:

- **Zakah's demo data sits inside Sure's default demo generation** (`app/models/demo/generator.rb`). It is the one place that changes Sure for people who never open the page. #29 takes it out (PR #30).
- **Two associations that nothing reads:** `has_many :zakah_account_settings` on the user and on the account (`app/models/user.rb:45`, `app/models/account.rb:36`). Nothing in `app/` or `lib/` reads either, and the database already deletes those rows (`db/schema.rb:3425-3426`, `on_delete: :cascade`). Journey removes both, which takes Sure's `Account` model out of the list. With them, the list is 16 files once PR #30 is merged.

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
8. **The report.** `Zakah::Report` puts it together as one answer in two parts: the cycle running now, and the years already completed. The years already completed are every completed year, whether the user has marked it paid or not. A paid year is read from its saved row; an unpaid one is worked out on that read (D6). The page, the history list and the assistant read the report and nothing behind it. The report reads and never writes.

Beside a due amount the page shows a charity estimate: how many families the amount could feed for a month, priced from one food pack (`app/models/zakah/family_food.rb:7-14`). It is an illustration, not a ruling, and nothing else reads it.

One rule runs through all of it: an input that is missing makes the amount unknown, with the reason named, and never zero (`Zakah::Figure`, `Zakah::Gap`, ADR-0004).

Today the report differs from point 8 in two ways. It saves a completed year when the page is opened (`app/models/zakah/report.rb:96`), and it has no single answer for a completed year: the page takes last year's amount from `last_year` (`app/views/zakah/show.html.erb:13`) while the assistant reads `result` (`app/models/assistant/function/get_zakah.rb:32`). Run against the demo user on 2026-12-12 with one saved year and the next hawl pending, the page's card said due, $16,722.68, and the tool said `hawl_pending` with no mention of that year. Journey fixes both.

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
- **Built:** - (#23)

### D2. The specs stay in the repo when their feature is done

- **Why:** the round is judged on how the work was thought through, and the specs are where that is written down. The README points to them briefly.
- **Rejected:** deleting each spec in its feature's last pull request, as 3mal does, because the reasoning would then only be in git history, where a judge won't look.
- **Cost:** a finished spec can drift from the code. The ADRs and design docs stay the record of what was built; the spec is the record of how it was planned.
- **Confirmed by:** review only
- **Revisit when:** never in this round.
- **Built:** -

### D3. A seam stays in Sure's file when it follows Sure's own pattern and does nothing with zakah off, and a test pins the list

- **Why:** G4. The list in the Design section is the answer to "where does zakah touch Sure", and a test keeps it true: a test in `test/architecture/` holds the list of files that mention zakah without having it in their path, and fails when another one starts to. Sure tests itself this way already: `test/architecture/ai_feature_guard_test.rb` scans controller source against a list that "may only shrink" (`test/architecture/ai_feature_guard_test.rb:13`).
- **Rejected:** a Rails engine, because it would still need Sure's users, account permissions, balances, navigation and assistant, and the one real leak (the demo data) is removed directly by #29. Both designs rejected it.
- **Rejected:** listing the seams in a document only, because nothing would notice a new one.
- **Cost:** a pull request that adds a seam has to add it to the test's list too. That is the point.
- **Confirmed by:** review only
- **Revisit when:** zakah is proposed to upstream Sure.
- **Built:** -

### D4. `Zakah::Report` is the only thing the page, the history list and the assistant read, and it never writes

- **Why:** three places show zakah's state, and each puts it together its own way today. Evidence, run on 2026-12-12 against the demo user with one saved year and the next hawl pending: the page's card said due, $16,722.68 (`app/views/zakah/show.html.erb:13`), and the assistant's tool said `hawl_pending` and never mentioned that year (`app/models/assistant/function/get_zakah.rb:32`). Each reader takes what it needs from the one report. The completed years are part of this report, not a second one: the running hawl starts at the last completed year's anniversary (`app/models/zakah/hawl.rb:51-58`), and the card needs both the running hawl and the unpaid years, so the two parts can't be worked out apart.
- **Rejected:** a separate report for the history, for that reason. Nothing reads the history without the running hawl.
- **Cost:** the report's answer grows, and readers must not reach behind it.
- **Confirmed by:** review only
- **Revisit when:** something needs the years without the running hawl.
- **Built:** -

### D5. Zakah's four direct reads of Sure's internals stay where they are, and each gets a guard test that asks Sure and zakah the same question

- **Why:** in four places zakah queries Sure's tables itself and copies one of Sure's private rules:
  - `Zakah::NetWealth::MissingRates`: which entries the balance sync drops (`app/models/zakah/net_wealth/missing_rates.rb:28-38`, copying `app/models/balance/sync_cache.rb:144`).
  - `Zakah::NetWealth::History`: how daily balance rows are read (`app/models/zakah/net_wealth/history.rb:45-87`).
  - `Zakah::Rates`: the nearest stored rate within the lookback (`app/models/zakah/rates.rb:5`, `:63-70`, copying `app/models/exchange_rate/provided.rb:38`, `:61-64`).
  - `Zakah::Classification.pension?` (`app/models/zakah/classification.rb:6`, `:34-36`).

  If Sure changes one of those rules, zakah would show a confident number that is wrong, with no error. Zakah's own tests can't notice: they write balance rows by hand and never run Sure's sync (`test/models/zakah/net_wealth_test.rb:153-171`). Only the pension rule is checked against Sure's own list today (`test/models/zakah/classification_test.rb:42-54`). The guard tests also check something nobody has checked yet: that the copies match Sure as it is now. Any later code that copies one of Sure's rules writes its own guard test.
- **Rejected:** an adapter layer, one file that is the only zakah code allowed to query Sure's tables. It would not make the numbers right: a copy inside it is still out of date until someone notices. And it would put four unrelated questions (balances, dropped entries, rates, pensions) in one file only because they all touch Sure, when each read now sits beside the only code that uses it.
- **Rejected:** naming the four places in the design doc and nothing else, because a manual recheck is easy to skip.
- **Cost:** three tests to write (the pension one exists), and one of them may fail and show a real difference to fix.
- **Confirmed by:** review only
- **Revisit when:** newer upstream Sure is merged into this copy.
- **Built:** -

### D6. A completed year is saved only when the user marks it paid. Until then it is worked out on every read

- **Why:** G2 asks that a completed year is recorded in one known place that isn't a page view. The pay button is already the user's own action on a year (`config/routes.rb:517-519`, `app/controllers/zakah/payments_controller.rb`), and for someone who opens the page a few times a year it is the one moment they have seen and accepted the figure. An unpaid year stays an estimate: it is valued from the stored balances and prices of its anniversary day (`app/models/zakah/net_wealth.rb:188-189`), with the user's current answers, so ticking a forgotten account corrects it. A paid year is fixed.

  That a year is due, and where it shows on the page, needs no write: both follow from its anniversary, today's date and `paid_at`. The next hawl starts on the anniversary whether or not the year is paid (`app/models/zakah/hawl.rb:51-58`).

  Today the first page view after the anniversary saves the year (`app/models/zakah/report.rb:91-96`). The saved amount is never updated once known (`app/models/zakah_year.rb:12-16`) while the card values the year again (`app/models/zakah/report.rb:72-86`), so the card and the history row can differ for one year. Read from the code, not reproduced.

  Codex reviewed this question on 2026-12-12 with the facts and the candidates, without this design's pick, and chose the same.
- **Rejected:**
  - The page view, as today: G2, and the stale saved amount above.
  - A separate "record this year" button (Codex's first design): the owner's point is that the pay button already is that action.
  - Fixed a few weeks after the anniversary (the owner's first idea): something has to save it when nobody has the page open, which means a scheduled job and a line in Sure's `config/schedule.yml`. Sure's own config says hosts sleep and miss runs (`config/initializers/sidekiq.rb:98-103`), and a job that runs late saves with the answers as they are then, because ticks and kinds carry no dates (`db/schema.rb:3175-3187`). It also fixes a figure the user may not have seen yet and can't correct.
  - Saved on the first page view and refreshed when a zakah form is saved: still a page view that writes, and a change made in Sure itself would not refresh it.
  - A date on each tick: when an account was ticked doesn't say when the money was held. A forgotten account and a new one are both ticked late.
  - Calculating the amount only when the user asks: listing the years already needs the walk, to find a drop below nisab (`app/models/zakah/hawl.rb:80-82`), and the amount is arithmetic on a day the walk has loaded.
- **Cost 1:** each unpaid year is worked out again on every read. The measurement is in Assumptions.
- **Cost 2:** an account ticked later can change an unpaid year. If its history in Sure starts after the anniversary from a balance, not from a recorded zero, that day is unknown for it and the year's amount becomes unknown until the earlier history is entered in Sure (`app/models/zakah/net_wealth.rb:229-237`). A year with an unknown amount can't be marked paid (`app/models/zakah_year.rb:30-34`). The app can't tell a new account from an old one entered late, and its rule is never to assume zero (ADR-0004). Accepted.
- **Confirmed by:** review only (Journey's criteria pass sets the tests).
- **Revisit when:** a measurement shows the read is slow for a user with several unpaid years.
- **Built:** -

## Contracts

The shapes are Journey's. These are the project-level contracts:

- **The report:** `Zakah::Report` answers in two parts, the running cycle and the completed years, and is the only thing the page, the history list and the assistant read (D4). It writes nothing.
- **The gates:** every zakah controller and every assistant call checks preview features, then the user's own toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`, `app/models/assistant/function/get_zakah.rb:25-26`).
- **The database:** zakah owns three tables (`zakah_settings`, `zakah_account_settings`, `zakah_years`) and changes none of Sure's. Every foreign key from them cascades on delete (`db/schema.rb:3425-3428`). The table keeps the name `zakah_years`: one row is one completed year, and "history" is the list of them on screen.
- **The routes:** everything sits under `resource :zakah` (`config/routes.rb:510`).
- **The seams:** the list in the Design section, pinned by D3's test.

## Failure modes and invariants

What always holds:

- An unknown amount is never zero (ADR-0004).
- No GET and no assistant call writes a zakah table. Queueing a price import from the page stays (ADR-0006): it writes cache keys and a job, not a table (`app/models/zakah/price_history.rb:104-120`). Not true on `main` today; Journey makes it true.
- A year is saved once per user and anniversary (unique index, `db/schema.rb:3209`), a paid year's amount never changes (`app/models/zakah_year.rb:14`), and paying never moves a hawl date (`app/models/zakah/hawl.rb:51-58`).
- Sure's files outside the pinned list don't mention zakah (D3).
- No migration touches a table zakah didn't create.

| Situation | Behaviour |
|---|---|
| Zakah or preview features is off | Every zakah controller redirects to the dashboard with a notice, the nav entry is hidden, and the assistant has no zakah tool; a direct tool call returns an error (`app/controllers/concerns/zakah_feature_guardable.rb:16-28`, `app/helpers/application_helper.rb:184`, `app/models/assistant.rb:113`, `app/models/assistant/function/get_zakah.rb:25-26`). |
| A price or rate the estimate needs isn't stored | The amount is unknown with the reason named, the import is queued, and the page says prices are being prepared. It never calls a provider itself (ADR-0006). |
| The background worker isn't running | Prices stay missing and the estimate stays incomplete; the page stops saying "preparing" after 15 minutes and may queue again after 6 hours (`app/models/zakah/price_history.rb:4-7`). Nothing else in zakah waits on a job (D6). |
| An account ticked later has no known balance on an unpaid year's anniversary | That year's amount becomes unknown and can't be marked paid until the account's earlier history is entered in Sure. Accepted (D6, cost 2). |
| A manual account is added with Sure's default opening date, two years back | It counts in every year since that date, including an unpaid earlier one (`app/models/account/opening_balance_manager.rb:68-75`; the form's default is described at `app/models/account.rb:316-317`). Accepted: the user corrects the date in Sure. |
| Sure changes a rule zakah copies | The guard test for that place fails (D5). |

## Assumptions

- The database side is separate already: the team round added three tables (`zakah_settings`, `zakah_account_settings`, `zakah_years`) and changed no existing one (`git diff fc0565524..team-baseline -- db/schema.rb`).
- Every zakah controller is behind the preview-features flag and the user's own toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`, included by 8 controllers).
- The trade-import changes in the diff against `fc0565524` are upstream's own pull request #6062 (`c236d951e`), brought in by a fork sync (`1ea3e3f90`). What the team added is measured from `c236d951e`.
- [UNVERIFIED] Sure's web layout is good enough on a phone for the zakah page to be used there. The layout has a phone top bar, drawer and bottom nav (`app/views/layouts/application.html.erb:55`, `:234`) and zakah is in its nav list (`:18`), but nobody has opened the zakah page at phone width. Checked when Journey's design starts.
- [UNVERIFIED] The audit's findings about the demo generator and the year rollover. They come from reading the code with the database down. #29 reproduces the first; Journey's design checks the second.
- [UNVERIFIED] How far upstream has moved since 4 December. The local `upstream` remote was last fetched then.
- Measured in dev on 2026-12-12: one read of `Zakah::Report` takes 30 to 130 ms across eight users with a confirmed hawl, nearly all of it the hawl walk over about a year of days. The demo user, with 10 ticked accounts, took 130 ms, of which the walk was 114 ms, in 24 queries.
- [UNVERIFIED] Each unpaid year adds about one walk to a read, so about 0.6 s after five unpaid years at that size. The walk over several years isn't built, so this is a straight-line guess. Journey's design measures it.
- [UNVERIFIED] Whether working out several past years in one read can miss a drop below nisab between them (the audit's finding). Journey's design checks it.
- In the dev database, 22 of 31 accounts with an opening balance have a first balance row that starts from that balance, and 9 start from zero (the case in D6's cost 2).

## Open questions

None.

## Features

- **Status:** Planned

Before the features, one batch with no spec: green CI and the records in the repo (#21).

1. **Journey** (milestone at approval): the page answers the user's first question in every state, a year's states are defined once, and past years can be trusted and managed. Covers G1, G2 and G3. Its summary card is designed for a phone's width first.

   Already decided for Journey:

   - A due year is the card's headline, with a pay button. Paying moves it to the history list and the headline returns to the running hawl; undoing brings it back.
   - A set time after the anniversary (two to four weeks; Journey picks the number) an unpaid year moves to the history list, and the card keeps one line for each unpaid year: its amount, due since when, and the pay button. There is no way to skip that line; this can be looked at again if it proves a nuisance.
   - An unpaid year's amount is labelled as an estimate.
   - It builds D3's test, D4, D5's three guard tests, D6, and the removal of the two unused associations.
   - PROPOSED, from Codex's review, not yet agreed: undoing a payment clears `paid_at` and keeps the amount that was fixed at payment; Mark paid saves the amount the user was shown and asks again if it changed in between; rows the team round saved keep their known amounts.
2. **Extras** (milestone at approval), started only if Journey is merged by 15 December: paying in advance, the assistant answering madhab questions from sources instead of from memory, and the rest of the phone layout, beyond Journey's summary card. Each is weighed against the brief's "not about new features" before it is designed.

After the features, one batch with no spec: the showcase. The README, the two diagrams and the demo video. The README most likely replaces Sure's own, so a reader sees this round's work first, and says briefly where the specs, ADRs and design docs are. 16-17 December are kept for it.
