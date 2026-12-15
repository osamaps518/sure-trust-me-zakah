# Zakah for Sure

A zakah calculator built into [Sure](https://github.com/we-promise/sure), an open-source personal finance app. Sure already knows your accounts, their daily balances and your investments, so the zakah page can answer the questions people open it with: have I reached nisab, how long until my zakah is due, and how much is it?

You tick the accounts that are yours and pick your madhab. The app finds the day your wealth first reached nisab, counts one Hijri year from it once you confirm it, and says what is due. When it is missing something it needs, it says what, instead of guessing.

> It gives an estimate, not a fatwa. The rulings it applies, their sources and its known limits are in [`docs/zakah-rules.md`](docs/zakah-rules.md).

A team of three built the first version in a 24-hour hackathon on 4-5 December 2026 ([the team's fork](https://github.com/osamaps518/sure)). This repo is my individual second round. Everything after the tag `team-baseline` is mine.

## Demo

<!-- TODO: the demo video goes here once the UI cleanup is merged. -->

## What I changed, and why

This round asked for a stronger solution, not a bigger one. I started from what a user would find wrong with the page, then from what a maintainer of Sure would.

| What was weak | What I changed |
|---|---|
| **The page followed the order of the calculation, not the user's question.** With the hawl running, it led with a date and left you to work out the days. Below nisab, it never said how far. | The card at the top leads with the answer for the state you are in: how far from nisab, the days left, the amount due with its pay button, or what is missing and how to fix it ([#71](https://github.com/osamaps518/sure-trust-me-zakah/pull/71), [#93](https://github.com/osamaps518/sure-trust-me-zakah/pull/93)). |
| **The page and the AI assistant could disagree.** For the same user, the page said $16,722.68 was due while the assistant said the hawl was still running. | One report works out the state. The page, the history and the assistant all read it, and none of them works anything out again ([#50](https://github.com/osamaps518/sure-trust-me-zakah/pull/50), [#71](https://github.com/osamaps518/sure-trust-me-zakah/pull/71)). |
| **A completed year couldn't be trusted.** Opening the page is what saved it, and it kept an amount with nothing to say how it was reached. | A background job records each year once, with the accounts, rules and nisab behind the amount. Opening the page changes no zakah record ([#50](https://github.com/osamaps518/sure-trust-me-zakah/pull/50)). |
| **A mistake in a past year couldn't be fixed.** A start date before a saved year was accepted, then ignored. | An unpaid year can be recalculated, with a preview before anything is saved. The start-date form asks what a date means when it reaches back over a completed year ([#73](https://github.com/osamaps518/sure-trust-me-zakah/pull/73)). |
| **Sure could break zakah without anyone noticing.** Zakah copies eight of Sure's own rules to read its balances correctly, and only one copy was checked against Sure. | Each copied rule has a test that asks Sure and zakah the same question and fails when they differ ([#51](https://github.com/osamaps518/sure-trust-me-zakah/pull/51)). |
| **Zakah leaked into Sure.** Its demo data was part of Sure's default demo data, which also loads for people who never open the page. | Sure's demo data is its own again. A test pins every line in Sure's files that mentions zakah, so a new one can't slip in ([#30](https://github.com/osamaps518/sure-trust-me-zakah/pull/30), [#51](https://github.com/osamaps518/sure-trust-me-zakah/pull/51)). |
| **No link led to the page on a phone.** | It is in the phone's account drawer, and the card is designed for a phone's width ([#71](https://github.com/osamaps518/sure-trust-me-zakah/pull/71)). |
| **The team round's last three pull requests were merged with failing checks,** and the reasons behind its decisions were on one laptop. | The failing tests are fixed, and the decisions are in the repo ([#30](https://github.com/osamaps518/sure-trust-me-zakah/pull/30)). |

**What I left out on purpose:** new rulings, new asset types, zakah for a whole family, and an Arabic layout. Each would make the page bigger before it was right. The gaps I know about and haven't closed are in the [open issues](https://github.com/osamaps518/sure-trust-me-zakah/issues).

## Where zakah fits in Sure

Zakah reads Sure's books and keeps its own. It never edits an account, a balance or a transaction. All it writes to Sure's data is exchange rates, gold and silver among them, through Sure's own importer. With zakah turned off, the lines it adds to Sure's files do nothing.

![Where zakah fits in Sure: zakah reads Sure's accounts, balances and exchange rates, keeps its answers and recorded years in its own tables, and writes back only exchange rates](docs/design-zakah/zakah-in-sure.svg)

The lines in Sure's files that lead to zakah, and the tests that guard them, are in [Zakah in Sure](docs/design-zakah/zakah-in-sure.md).

### How zakah is worked out

The rulings come from the madhab, and the code follows whichever one you picked. When something can't be worked out, the result is incomplete and says why. It never counts as zero.

![How zakah is worked out: accounts, the madhab's rules and metal prices become net wealth and nisab, the hawl compares them day by day, and the result goes to the report and the year recorder](docs/design-zakah/the-calculation.svg)

Each part, and the code behind it, is in [The calculation](docs/design-zakah/the-calculation.md).

## How I worked

Each batch of features went through five steps:

1. **Spec design.** Agree on the problem, choose a design and write down what was rejected, then split it into small issues with criteria that can be tested.
2. **Spec review.** Other AI models try to break the spec before any code exists. Each finding is checked against the code, then fixed or rejected with evidence.
3. **Test-driven implementation.** Each issue is built test-first against its criteria.
4. **Review.** The whole batch is checked against its spec for scope, simplicity and bugs.
5. **Pull request.** CI runs the full test suite, and the pull request matches each criterion to the test that proves it.

Two batches of small fixes had no spec, only issues that say what done means: the first one ([#30](https://github.com/osamaps518/sure-trust-me-zakah/pull/30)) and the page's polish ([#93](https://github.com/osamaps518/sure-trust-me-zakah/pull/93)).

The specs are in [`docs/specs-zakah/`](docs/specs-zakah/): [`project.md`](docs/specs-zakah/project.md) for the round and [`journey.md`](docs/specs-zakah/journey.md) for the page. I would normally delete a spec once its work is merged. These are kept only so you can review how the work was planned. They aren't documentation, and the code may have moved on from them.

## The documentation

| To find out | Read |
|---|---|
| How to use the page | [Estimating your Zakah](docs/onboarding/zakah.md) |
| Which rulings apply, and their sources | [Zakah rules](docs/zakah-rules.md) |
| What was built | [The design docs](#design-docs) |
| Why it was built that way | [The decision records (ADRs)](#decision-records) |

### Design docs

In [`docs/design-zakah/`](docs/design-zakah/):

- [The calculation](docs/design-zakah/the-calculation.md): how the accounts, the madhab's rules, the nisab and the hawl become one result.
- [The card](docs/design-zakah/the-card.md): the seven states, the order they are chosen in, and what each one shows.
- [Completed years](docs/design-zakah/completed-years.md): what a year's record holds, and how it is recorded, paid, recalculated and corrected.
- [Zakah in Sure](docs/design-zakah/zakah-in-sure.md): every place zakah touches Sure's files, the rules it copies, and the tests that guard both.

### Decision records

In [`docs/adr-zakah/`](docs/adr-zakah/). 0000 to 0007 record the team round's decisions, and 0008 to 0020 are this round's.

| Topic | Decisions |
|---|---|
| The records themselves | [0000](docs/adr-zakah/ADR-0000-record-each-decision-in-its-own-numbered-adr.md) one decision per file |
| The calculation | [0002](docs/adr-zakah/ADR-0002-hijri-dates-come-from-an-umm-al-qura-table-and-dates-outside-it-are-a-gap.md) the Hijri calendar, [0003](docs/adr-zakah/ADR-0003-rulings-come-from-a-madhab-with-closed-options-the-default-is-maliki-and-the-user-picks-one-of-four-or-their-own-rules.md) where rulings come from, [0004](docs/adr-zakah/ADR-0004-a-value-the-app-cant-know-makes-the-estimate-incomplete-never-zero.md) an unknown value is never zero, [0005](docs/adr-zakah/ADR-0005-the-user-ticks-their-accounts-each-at-100-percent-for-the-current-user-only.md) whose accounts count, [0006](docs/adr-zakah/ADR-0006-metal-prices-come-from-imported-xau-xag-rates-never-fetched-by-the-page-and-never-typed.md) gold and silver prices |
| The hawl's start | [0001](docs/adr-zakah/ADR-0001-the-app-finds-the-hawl-start-from-account-data-and-the-user-confirms-it.md) the app finds it and the user confirms it, [0007](docs/adr-zakah/ADR-0007-zakah-is-calculated-only-from-a-confirmed-start-and-a-real-drop-below-nisab-resets-the-hawl.md) what resets it, [0020](docs/adr-zakah/ADR-0020-the-start-date-form-asks-what-a-date-means-and-only-correct-my-original-date-can-go-before-a-recorded-year.md) what changing it means |
| Completed years | [0008](docs/adr-zakah/ADR-0008-a-years-row-gains-start-on-outcome-and-one-json-record-and-paid-on-replaces-paid-at.md) what a year stores, [0009](docs/adr-zakah/ADR-0009-one-service-records-completed-years-one-year-at-a-time-under-a-lock-in-the-familys-time-zone.md) the one service that writes it, [0010](docs/adr-zakah/ADR-0010-the-recorder-imports-every-days-prices-of-a-year-before-recording-it-and-the-record-counts-the-days-still-unchecked.md) and [0011](docs/adr-zakah/ADR-0011-the-recorder-waits-while-there-are-accounts-the-user-was-never-asked-about-and-mark-paid-records-anyway.md) what it waits for, [0018](docs/adr-zakah/ADR-0018-recalculate-previews-every-affected-year-and-saves-all-of-them-in-one-transaction-or-none.md) recalculating, [0019](docs/adr-zakah/ADR-0019-an-unknown-year-holds-back-only-the-cycle-that-chains-from-it-a-start-the-user-confirmed-after-its-anniversary-is-followed.md) a year that can't be worked out |
| The card and its forms | [0014](docs/adr-zakah/ADR-0014-the-report-names-one-state-the-first-of-seven-in-a-fixed-order-that-applies.md) one state at a time, [0015](docs/adr-zakah/ADR-0015-a-due-year-leads-the-card-for-28-days-from-its-rows-created-at-and-every-get-of-the-page-queues-the-recording-prefetches-included.md) how long a due year leads, [0016](docs/adr-zakah/ADR-0016-the-madhab-is-chosen-in-one-dialog-the-three-choices-decide-what-is-stored-and-nothing-records-whether-it-was-chosen.md) choosing a madhab, [0017](docs/adr-zakah/ADR-0017-leave-it-out-unticks-the-account-and-left-out-is-worked-out-from-ticks-and-rulings.md) leaving an account out |
| Living inside Sure | [0012](docs/adr-zakah/ADR-0012-a-seam-stays-in-sures-file-when-it-follows-sures-own-pattern-and-a-test-pins-the-list.md) where zakah may touch Sure's files, [0013](docs/adr-zakah/ADR-0013-zakahs-reads-of-sures-internals-stay-where-they-are-and-each-rule-it-copies-has-a-guard-test.md) guarding the rules it copies |

## Try it

You need the Ruby version in `.ruby-version`, Node, PostgreSQL and Redis. Sure's [setup guides](https://github.com/we-promise/sure#setup-guides) cover each system.

```sh
cp .env.local.example .env.local
bin/setup
bin/rails demo_data:default   # Sure's own demo data, about two minutes
bin/rails demo_data:zakah     # the zakah families, with made-up gold and silver prices
bin/dev
```

Open http://localhost:3000, log in, and click **Zakah** in the sidebar. Each login opens in a different state. The password is always `Password1!`.

| Login | What the page shows |
|---|---|
| `user@example.com` | A year's zakah is due, on Sure's full demo family |
| `zakah-pending@example.com` | The hawl is running |
| `zakah-found-start@example.com` | Nisab was reached, and the date found waits to be confirmed |
| `zakah-debts-exceed-assets@example.com` | Below nisab |
| `zakah-confirmed-start-resets@example.com` | A drop below nisab reset the hawl |

With your own data, gold and silver prices come from Twelve Data, and silver needs one of its paid plans.

## Sure, Maybe and the licence

This is a copy of [Sure](https://github.com/we-promise/sure), itself a community fork of the archived [Maybe Finance](https://github.com/maybe-finance/maybe). It isn't affiliated with or endorsed by either. For Sure itself, including how to host it, read [its README](https://github.com/we-promise/sure#readme). "Maybe" is a trademark of Maybe Finance, Inc.

Distributed under the [AGPLv3 licence](LICENSE), as Sure and Maybe are.
