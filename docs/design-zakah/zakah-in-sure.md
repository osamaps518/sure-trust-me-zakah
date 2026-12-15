# Zakah in Sure

A seam is a line in one of Sure's own files that mentions zakah. Each follows the pattern Sure uses for its own optional pages and does nothing while zakah is off. Why they stay in Sure's files and how the list is kept true: [ADR-0012](../adr-zakah/ADR-0012-a-seam-stays-in-sures-file-when-it-follows-sures-own-pattern-and-a-test-pins-the-list.md).

Zakah also reads Sure's tables itself, and copies eight of Sure's rules to read them right. Each copy has a guard test ([below](#the-rules-zakah-copies-from-sure)).

![Where zakah fits in Sure: zakah reads Sure's accounts, balances and exchange rates, keeps its answers and recorded years in its own tables, and writes back only exchange rates](zakah-in-sure.svg)

The arrows show where data goes. Zakah reads Sure's accounts, balances and rates, and keeps the user's answers and the recorded years in its own tables. All it writes to Sure's data is exchange rates, through Sure's own importer (`ExchangeRate.import_provider_rates`). As after any import, Sure then syncs the accounts whose balances had no rate until now (`ExchangeRate::BalanceRefresh`), so a rate zakah asked for can correct a balance. What the calculation does is in [The calculation](the-calculation.md).

## The seams

| What | File | Lines |
|---|---|---|
| The route, `resource :zakah` | `config/routes.rb` | 3 |
| The navigation item, `zakah_nav_item` | `app/helpers/application_helper.rb` | 6 |
| The item in the sidebar's list | `app/views/layouts/application.html.erb` | 1 |
| The same item at the top of the phone's account drawer, which has no other way to the page | `app/views/layouts/application.html.erb` | 1 |
| The toggle's card in Preferences | `app/views/settings/preferences/show.html.erb` | 1 |
| The toggle's save | `app/controllers/settings/preferences_controller.rb` | 3 |
| The user: `zakah_enabled?`, `zakah_setting_or_default`, the setting and the years | `app/models/user.rb` | 5 |
| The assistant's tool list, `get_zakah` for a user with zakah on | `app/models/assistant.rb` | 1 |
| The demo task, `demo_data:zakah` | `lib/tasks/demo_data.rake` | 4 |
| The sidebar's label | `config/locales/views/layout/en.yml` | 1 |
| The breadcrumb's label | `config/locales/breadcrumbs/en.yml` | 1 |
| Zakah's three tables | `db/schema.rb` | 16 |
| The link in the onboarding guide | `docs/onboarding/guide.md` | 1 |
| The toggle's tests | `test/controllers/settings/preferences_controller_test.rb` | 22 |
| The user's methods' tests | `test/models/user_test.rb` | 16 |
| The tool list's tests | `test/models/assistant_test.rb` | 4 |

Two of zakah's own files mention it without saying so in their path, so the list holds them too: the migration that made Maliki the default madhab, `db/migrate/20261205140000_make_maliki_the_default_madhab.rb` (3), and its test, `test/migrations/make_maliki_the_default_madhab_migration_test.rb` (4).

Neither `User` nor `Account` has an association to `zakah_account_settings`: the foreign keys delete a user's or an account's answers with them (`db/schema.rb`).

## The test

`test/architecture/zakah_seams_test.rb` holds the list above as `SEAMS`: 17 files, each with its number of lines that contain `zakah` in any case (a file with two rows above is pinned at their sum). It reads every file under `app`, `bin`, `config`, `db`, `lib`, `spec`, `test` and `docs`, with no git, and skips:

- a file whose path contains `zakah`: it is zakah's own;
- `docs/reviews/` and `app/assets/builds/`, which git doesn't track.

It fails when an unlisted file mentions zakah, when a listed file's number differs, and when a listed file is gone or no longer mentions it. The message has one line per file at fault, for example:

```
  app/models/family.rb: not listed, 1 found
  config/routes.rb: 3 pinned, 4 found
```

## What it can't tell

- **What a line does.** It counts lines. That a changed seam still does nothing with zakah off is the reviewer's to check.
- **Files it doesn't read.** The root's own files, `README.md` among them, and Sure's other folders (`.github/`, `public/`, `mobile/`, `desktop/`, `charts/`, `vendor/` and the rest). A seam there isn't noticed.
- **A line moved within a file,** or one swapped for another in the same file: the number stays the same.

Locally it also reads files git ignores under its folders, such as `docs/superpowers/`. One that mentions zakah fails the test on that machine only.

## Changing the list

A pull request that adds, removes or moves a seam changes `SEAMS` in the test and the table above in the same commit, and the reviewer reads the changed lines. A file renamed shows as two lines in the failure: the old path pinned with none found, and the new one not listed.

## A fix in Sure that isn't a seam

`app/controllers/pwa_controller.rb` has one line that changes Sure for everyone, with zakah on or off: its two responses, `/service-worker` and `/manifest`, no longer send the session cookie back. It doesn't mention zakah, so it isn't in `SEAMS` and no number moves. It is an exception to [ADR-0012](../adr-zakah/ADR-0012-a-seam-stays-in-sures-file-when-it-follows-sures-own-pattern-and-a-test-pins-the-list.md), for [issue 92](https://github.com/osamaps518/sure-trust-me-zakah/issues/92).

- **The bug.** Sure keeps the session in a cookie, and almost every response sends it back as it was when that request started. Login empties it, and the first page puts the token its forms need in it. A request that starts before that page has answered, and answers after it, puts back a cookie without the token. The page's forms are then refused with a 422 until it is reloaded. The browser's check for a new service worker is such a request.
- **What the line closes.** The service worker's request only. Neither response needs the session, so nothing is lost. `test/controllers/pwa_controller_test.rb` checks that neither sets the cookie.
- **What stays open.** Every other request still sends its cookie back. One that starts before the first page has answered, from another open tab for example, can still cause the same 422. `/release_highlight` can spread a lost token to the next page: the first click asks for it, at the same time as the page that click opens. It is asked for by a page that has already answered, so it does no harm while the cookie still holds that page's token. The bug is less likely, not gone, and the fix hasn't been replayed in a browser.

## The rules zakah copies from Sure

Each guard asks Sure's code and zakah's copy the same question on the same data, in the same test, and asserts that they agree and give the values the criteria give (`journey.md`, Batch 4). No rate or price provider is configured, so Sure answers from stored rates and prices alone. The guards for rules 1 and 6 call Sure's public methods directly. Those for rules 2, 3, 4, 5 and 7 (AC54 to AC59) run a whole sync first, then read Sure's public methods and the rows its sync wrote. The pension guard reads `Investment::SUBTYPES` directly. So a guard fails when Sure changes the rule, and its message shows what Sure now answers. Why: [ADR-0013](../adr-zakah/ADR-0013-zakahs-reads-of-sures-internals-stay-where-they-are-and-each-rule-it-copies-has-a-guard-test.md).

| # | Rule | Zakah's copy | Sure's rule | Guard |
|---|---|---|---|---|
| 1 | Which entries the balance sync reads (settled, no split parents, none after today), and which it drops for lack of a rate | `MissingRates.entries_since`, `app/models/zakah/net_wealth/missing_rates.rb` | `Balance::SyncCache#entries_scope` and its conversion, `app/models/balance/sync_cache.rb` | `test/models/zakah/net_wealth/missing_rates_test.rb` |
| 2 | A trade's or a security's price that can't be converted keeps its number | `MissingRates.trades_since` and `prices_since`, the same file | `Holding::PortfolioCache#get_price`, `app/models/holding/portfolio_cache.rb` | `test/models/zakah/net_wealth/missing_rates_test.rb` |
| 3 | A holding with no rate is valued one to one inside the balance row | `Zakah::NetWealth#unconverted_holding_gaps`, `app/models/zakah/net_wealth.rb` | `Balance::SyncCache#get_holdings_value` and `#unconvertible_holding_count`, `app/models/balance/sync_cache.rb` | `test/models/zakah/net_wealth_test.rb` |
| 4 | Balance rows are read in the account's own currency | `Zakah::NetWealth::History#row_on` (its `balances`), `app/models/zakah/net_wealth/history.rb` | `Balance::ChartSeriesBuilder#balance_series`'s currency filter, `app/models/balance/chart_series_builder.rb` | `test/models/zakah/net_wealth/history_test.rb` |
| 5 | An account's first row starts from a recorded balance (a linked account's, or a manual one's opening anchor on or before it), or else from an assumed zero | `History#first_row`, the same file | For a manual account, `Balance::ForwardCalculator#opening_starting_balances`, `app/models/balance/forward_calculator.rb`; for a linked one, `Balance::ReverseCalculator#calculate`, `app/models/balance/reverse_calculator.rb` | `test/models/zakah/net_wealth/history_test.rb` |
| 6 | The nearest stored rate within the five-day lookback | `Zakah::Rates#find_or_fetch_rate`, `app/models/zakah/rates.rb`, which reads Sure's `NEAREST_RATE_LOOKBACK_DAYS` | `ExchangeRate.find_or_fetch_rate`, `app/models/exchange_rate/provided.rb` | `test/models/zakah/rates_test.rb` |
| 7 | Cash an investment account holds as a cash security is counted with its holdings, not its cash | `Zakah::NetWealth#cash_holdings`, and `History`'s positions | `Balance::BaseCalculator#derive_cash_balance_on_date_from_total`, `app/models/balance/base_calculator.rb` | `test/models/zakah/net_wealth_test.rb` |
| 8 | Which accounts are pensions: every tax-deferred subtype, and five exceptions | `Zakah::Classification.pension?`, `app/models/zakah/classification.rb` | `Investment::SUBTYPES`' tax treatments, `app/models/investment.rb` | `test/models/zakah/classification_test.rb`, "the pension list" |

Code that copies another of Sure's rules adds a row here and a guard of its own.

## Known limits no guard covers

- **Rule 2's copy differs from Sure in two cases,** outside the guard's examples. [Issue 49](https://github.com/osamaps518/sure-trust-me-zakah/issues/49) fixes both and adds them to the guard.
  - A price Sure uses that zakah doesn't check. A trade with no price of its own takes the security's nearest stored price, including one from before the account's first balance row. If that price is in another currency with no rate, Sure values the holding at the number unconverted, and zakah names no gap: it checks prices only from the first row on.
  - A trade price zakah checks that Sure doesn't use. A stored security price outranks a trade's own price on its date. With a foreign trade and a stored price in the account's currency on the same day, Sure's value is right, but zakah names a gap for the trade, so the estimate is incomplete when it needn't be.
- **A linked account's rows before a day its holding was valued one to one.** Sure works a linked account's history back from the provider's balance, so a holding valued one to one on the anchor's day moves each earlier row by the same amount, back to an earlier opening anchor or reconciliation, which resets the cash on its own date (`Balance::ReverseCalculator#calculate`). Zakah checks each row against the holdings of its own date only, so it names no gap on those earlier days. Zakah copies no rule for this, so no guard can test it, and nothing fixes it yet (`journey.md`, Assumptions, Batch 4's criteria).
