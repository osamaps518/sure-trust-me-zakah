# Zakah for Sure

[Sure](https://github.com/we-promise/sure) already tracks your accounts, investments and daily balances. Its Zakah page uses that history to answer three questions. Have I reached the minimum wealth threshold (*nisab*)? How long until I complete a Hijri year (*hawl*)? How much do I owe?

Choose the accounts you own and the school of law (*madhab*) you follow. Sure suggests a start date when your history supports one. You confirm it, and the page shows your progress, any amount due or the missing information it needs.

> This is an estimate. See the [rulings, sources and limitations](docs/zakah-rules.md) and consult a trusted scholar if you're unsure.

Three of us built the [first version](https://github.com/osamaps518/sure) in a 24-hour hackathon on 4–5 December 2026. This fork contains my individual second round, starting from [`team-baseline`](https://github.com/osamaps518/sure-trust-me-zakah/tree/team-baseline).

[Try the demo](#try-it) · [User guide](docs/onboarding/zakah.md) · [Design](docs/design-zakah/) · [Decision records](docs/adr-zakah/)

## Start with the demo (3:55)

The demo walks through the problems I found in our original solution, compares both versions side by side, and explains the reasoning behind my changes. It follows real user scenarios, from conflicting answers and missed payments to correcting past calculations, and shows how those decisions shaped both the user experience and the underlying architecture.

[![Zakah for Sure, round two. The team build showed 203 of 355 days elapsed. The new page shows 152 days left.](docs/screenshots/zakah-demo.png)](https://osamaps518.github.io/sure-trust-me-zakah/)

**[Watch the demo (3:55)](https://osamaps518.github.io/sure-trust-me-zakah/)** · Arabic narration with English subtitles

## What I changed and why

The page once showed **$16,722.68 due** while the assistant told the same user their hawl was still running. Last year's unpaid amount and this year's countdown were both correct. The assistant had missed the debt.

| Problem | What changed |
|---|---|
| Users had to interpret dates and figures themselves. | The card shows the shortfall, days left, amount due or next action. The page is also accessible from the phone's bottom bar. |
| The page and assistant could disagree. | [One report](docs/adr-zakah/ADR-0014-share-one-report.md) decides which answer comes first for both. |
| Users couldn't explain or correct a past amount. | Each new record preserves the accounts, rules and figures behind it. Users can record payments and preview corrections. |
| A Sure update could silently change the estimate. | Tests track where Zakah touches Sure and compare eight shared rules on representative examples. |
| The team finished with failing checks and decisions stored on one laptop. | I [fixed the failing tests and brought the decisions into the repo](https://github.com/osamaps518/sure-trust-me-zakah/pull/30). |

I kept the scope to one user's accounts and the existing rulings. New asset types, family-wide calculations and an Arabic layout remain outside this round.

## Five design decisions

- [Record years in the background](docs/adr-zakah/ADR-0009-record-years-in-the-background.md) so a page request can queue work without writing financial history itself.
- [Limit changes to Sure](docs/adr-zakah/ADR-0012-limit-integration-points.md) so reviewers can see which shared files an optional feature affects.
- [Test copied rules against Sure](docs/adr-zakah/ADR-0013-test-copied-rules.md) because a missing currency conversion can make an incomplete balance look valid.
- [Preview and save corrections together](docs/adr-zakah/ADR-0018-recalculate-years-atomically.md) because changing one year can invalidate the next.
- [Ask what a new start date means](docs/adr-zakah/ADR-0020-ask-what-a-new-start-means.md) so starting a new hawl doesn't silently rewrite earlier years.

## Where Zakah fits in Sure

Zakah reads Sure's accounts, balances and holdings. It keeps user choices and completed years in its own tables. The page can queue jobs to record years and import missing rates through Sure's importer. The assistant only reads the report.

![Sure supplies balances and rates to the calculation. The report serves the page and assistant. Only the page accepts changes.](docs/design-zakah/zakah-in-sure.svg)

### How the estimate works

The selected madhab determines which assets count, how debts reduce wealth and what breaks a hawl. The calculator compares net wealth with nisab and values a completed year on its anniversary.

![Account classifications and debts determine net wealth. Metal prices determine nisab. The hawl compares the two and the calculator produces a result.](docs/design-zakah/the-calculation.svg)

## How I worked

I used AI agents to review designs and help implement and test changes. For example, a proposed fix for past years had to handle a balance correction that could invalidate several years at once. I made the preview cover every affected year and required the save to check that the preview was still current. The [tests](test/models/zakah/year_recorder_test.rb) cover what happens when the data changes between those steps.

## Documentation

| Guide | What you'll find |
|---|---|
| [User guide](docs/onboarding/zakah.md) | Setup, estimates, payments and corrections |
| [Rules and sources](docs/zakah-rules.md) | Rulings by madhab, assumptions and known limits |
| [Design](docs/design-zakah/) | The implementation, including a worked example |
| [Decision records](docs/adr-zakah/) | Alternatives considered and their costs |

## Try it

Use a fresh development database. The demo tasks can clear data and write fictional exchange rates shared by all users.

You need the Ruby version in `.ruby-version`, Node, PostgreSQL and Redis. Sure's [setup guides](https://github.com/we-promise/sure#setup-guides) cover each system.

```sh
cp .env.local.example .env.local
bin/setup
bin/rails demo_data:default   # Sure's own demo data, about two minutes
bin/rails demo_data:zakah     # the zakah families, with made-up gold and silver prices
bin/dev
```

Zakah is opt-in, and the sidebar only shows it once it's on. The demo task turns it on for the logins below. For any other account, go to **Settings → Preferences**, turn on **Enable preview features**, then turn on **Zakah**.

Open http://localhost:3000, log in, and click **Zakah** in the sidebar. These are the starting states on a fresh demo. The password is always `Password1!`.

| Login | What the page shows |
|---|---|
| `user@example.com` | A year's zakah is due, on Sure's full demo family |
| `zakah-pending@example.com` | The hawl is running |
| `zakah-found-start@example.com` | A suggested start date awaits confirmation |
| `zakah-debts-exceed-assets@example.com` | Below nisab |
| `zakah-confirmed-start-resets@example.com` | A drop below nisab reset the hawl |

With your own data, gold and silver prices come from Twelve Data, and silver needs one of its paid plans.

## Sure, Maybe and the licence

This is a copy of [Sure](https://github.com/we-promise/sure), itself a community fork of the archived [Maybe Finance](https://github.com/maybe-finance/maybe). It isn't affiliated with or endorsed by either. For Sure itself, including how to host it, read [its README](https://github.com/we-promise/sure#readme). "Maybe" is a trademark of Maybe Finance, Inc.

Distributed under the [AGPLv3 licence](LICENSE), as Sure and Maybe are.
