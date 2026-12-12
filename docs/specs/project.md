# Zakah for Sure: round two

Problem, Goals, Non-goals and the feature order were agreed on 2026-12-12. Design and Decisions are not started.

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

Sure's own files know about zakah at six places. Each follows the pattern Sure uses for its own optional pages, and each does nothing while zakah is off:

1. **Routes:** `resource :zakah` (`config/routes.rb:510`).
2. **Navigation:** `zakah_nav_item` (`app/helpers/application_helper.rb:183`), listed in the layout (`app/views/layouts/application.html.erb:18`).
3. **The toggle:** a card in Preferences (`app/views/settings/preferences/show.html.erb:349`) and the line that saves it (`app/controllers/settings/preferences_controller.rb:33`).
4. **The user:** `zakah_enabled?`, `zakah_setting_or_default` and the associations to zakah's tables (`app/models/user.rb:44`, `:1045`).
5. **The assistant:** `get_zakah` joins the tool list only for a user with zakah on (`app/models/assistant.rb:113`).
6. **The demo task:** `demo_data:zakah` (`lib/tasks/demo_data.rake:53`).

Beside those are what any feature adds in shared files: the schema, the locale keys for the lines above, their tests, and one link in the onboarding guide.

Every zakah controller checks two switches before it does anything: preview features, then the user's own zakah toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`). The assistant tool checks both again when it is called (`app/models/assistant/function/get_zakah.rb:25-26`).

Today there is a seventh place, and it is the one that changes Sure for people who never open the page: zakah's demo data sits inside Sure's default demo generation. #29 takes it out.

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
5. **The nisab.** `Zakah::Nisab` values 85 g of gold and 595 g of silver on that day from stored prices and takes the lower.
6. **The calculator.** `Zakah::Calculator` is arithmetic with no database behind it. It deducts debts the way the madhab says, compares the net with the nisab, and takes 2.5% of the whole net once a hawl has completed.
7. **The hawl.** `Zakah::Hawl` walks the days with the calculator. It finds the day wealth first reached nisab, which the user confirms; counts one Hijri year from it in the Umm al-Qura table (ADR-0002); and applies the madhab's rule on days below nisab (ADR-0007).
8. **The report.** `Zakah::Report` puts it together as one answer in two parts: the cycle running now, and the years already completed. The page, the history list and the assistant read the report and nothing behind it. The report reads and never writes.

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

Not started: step 2. Already decided by the owner this round:

### D1. Zakah's records live in `docs/adr-zakah/` and `docs/design-zakah/`

- **Why:** the names say these are the zakah feature's records and not upstream Sure's, whose docs sit beside them in `docs/`.
- **Rejected:** `docs/adr/` and `docs/design/` because a reader would take them for Sure's own.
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

## Contracts

Not started: step 2.

## Failure modes and invariants

Not started: step 2.

## Assumptions

- The database side is separate already: the team round added three tables (`zakah_settings`, `zakah_account_settings`, `zakah_years`) and changed no existing one (`git diff fc0565524..team-baseline -- db/schema.rb`).
- Every zakah controller is behind the preview-features flag and the user's own toggle (`app/controllers/concerns/zakah_feature_guardable.rb:9-10`, included by 8 controllers).
- The trade-import changes in the diff against `fc0565524` are upstream's own pull request #6062 (`c236d951e`), brought in by a fork sync (`1ea3e3f90`). What the team added is measured from `c236d951e`.
- [UNVERIFIED] Sure's web layout is good enough on a phone for the zakah page to be used there. The layout has a phone top bar, drawer and bottom nav (`app/views/layouts/application.html.erb:55`, `:234`) and zakah is in its nav list (`:18`), but nobody has opened the zakah page at phone width. Checked when Journey's design starts.
- [UNVERIFIED] The audit's findings about the demo generator and the year rollover. They come from reading the code with the database down. #29 reproduces the first; Journey's design checks the second.
- [UNVERIFIED] How far upstream has moved since 4 December. The local `upstream` remote was last fetched then.

## Open questions

- Does the phone-width layout belong to Journey, designed narrow first, or to Extras as a late addition?
- Where is a completed year recorded, if not in the page's GET? Journey's design answers it; it is here because G2 depends on it.

## Features

- **Status:** Planned

Before the features, one batch with no spec: green CI and the records in the repo (#21).

1. **Journey** (milestone at approval): the page answers the user's first question in every state, a year's states are defined once, and past years can be trusted and managed. Covers G1, G2 and G3.
2. **Extras** (milestone at approval), started only if Journey is merged by 15 December: paying in advance, and the assistant answering madhab questions from sources instead of from memory. Each is weighed against the brief's "not about new features" before it is designed.

After the features, one batch with no spec: the showcase. The README, the two diagrams and the demo video. The README most likely replaces Sure's own, so a reader sees this round's work first, and says briefly where the specs, ADRs and design docs are. 16-17 December are kept for it.
