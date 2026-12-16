# Zakah in Sure

Sure owns the accounts, balances, holdings and exchange rates. Zakah stores each user's account selections, settings and completed years in three tables of its own. [The calculation](the-calculation.md) reads both sets of data.

The page and the assistant read the same report. Only the page lets the user change their answers. A page request can also queue work in the background, even when the browser is prefetching the page. The dashed arrows show those requests.

![The page and read-only assistant share a report. The page can queue price imports and year recording.](zakah-in-sure.svg)

Zakah never edits accounts, transactions or balances directly. It imports exchange rates, including gold and silver prices, through Sure's `ExchangeRate.import_provider_rates`. Sure can then update balances that depended on a missing rate through `ExchangeRate::BalanceRefresh`.

Sure also stores the feature toggle in the user's preferences (`zakah_enabled`). The [price import job](../../app/jobs/zakah/price_history_import_job.rb) logs failures through Sure's `DebugLogEntry.capture`.

Two kinds of tests protect this integration. One flags changes to the places where Sure mentions Zakah. The others compare [eight rules](#the-rules-zakah-copies-from-sure) that Zakah relies on when it reads Sure's data.

## Integration points

Zakah follows Sure's conventions for optional pages. The test calls each line that mentions Zakah in a shared file a *seam* ([ADR-0012](../adr-zakah/ADR-0012-limit-integration-points.md)). The navigation and assistant entries stay hidden when Zakah is off.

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
| Default madhab migration | `db/migrate/20261205140000_make_maliki_the_default_madhab.rb` | 3 |
| Migration test | `test/migrations/make_maliki_the_default_madhab_migration_test.rb` | 4 |

Foreign keys delete account selections when a user or account is deleted. Neither model needs an association to `zakah_account_settings`.

### Updating the list

`test/architecture/zakah_seams_test.rb` counts lines containing “zakah” in each file, ignoring case. It adds the two layout entries together. Update the table and the test's `SEAMS` list in the same commit when an integration point changes.

The test scans `app`, `bin`, `config`, `db`, `lib`, `spec`, `test` and `docs`. It skips paths containing “zakah”, `docs/reviews/` and `app/assets/builds/`. Other local files in those folders count even if Git ignores them.

A new file mentioning Zakah, a missing listed file or a changed count fails the test. Changes outside those folders or edits that leave the count unchanged can pass. Reviewers still need to check what changed and how Sure behaves with Zakah disabled.

### One change that affects everyone

After login, a delayed service worker response could overwrite the new session cookie with an older copy. Forms on the first page then failed with HTTP 422 until the user reloaded it.

Sure's `PwaController` now omits the session cookie from both `/service-worker` and `/manifest`. Neither needs it. This [exception to the integration policy](https://github.com/osamaps518/sure-trust-me-zakah/issues/92) applies even with Zakah disabled. `test/controllers/pwa_controller_test.rb` checks both responses. Other concurrent requests, including those from another tab, can still cause the same race.

## The rules zakah copies from Sure

Each test checks both implementations against the same example and expected result ([ADR-0013](../adr-zakah/ADR-0013-test-copied-rules.md)). Rules 1 and 6 use Sure's public methods directly. Rules 2–5 and 7 run a sync first, using stored prices and rates. Rule 8 reads Sure's pension classifications.

| # | Rule | Zakah's copy | Sure's rule | Guard |
|---|---|---|---|---|
| 1 | Which entries the balance sync reads (settled, no split parents, none after today), and which it drops for lack of a rate | `MissingRates.entries_since`, `app/models/zakah/net_wealth/missing_rates.rb` | `Balance::SyncCache#entries_scope` and its conversion, `app/models/balance/sync_cache.rb` | `test/models/zakah/net_wealth/missing_rates_test.rb` |
| 2 | A trade's or a security's price that can't be converted keeps its number. A price stored for a trade's day outranks the trade's, and units at no price take the security's nearest price | `MissingRates.trades_since` and `prices_since`, the same file | `Holding::PortfolioCache#get_price`, `#load_prices` and `#price_unpriced_trade_days`, `app/models/holding/portfolio_cache.rb` | `test/models/zakah/net_wealth/missing_rates_test.rb` |
| 3 | A holding with no rate is valued one to one inside the balance row | `Zakah::NetWealth#unconverted_holding_gaps`, `app/models/zakah/net_wealth.rb` | `Balance::SyncCache#get_holdings_value` and `#unconvertible_holding_count`, `app/models/balance/sync_cache.rb` | `test/models/zakah/net_wealth_test.rb` |
| 4 | Balance rows are read in the account's own currency | `Zakah::NetWealth::History#row_on` (its `balances`), `app/models/zakah/net_wealth/history.rb` | `Balance::ChartSeriesBuilder#balance_series`'s currency filter, `app/models/balance/chart_series_builder.rb` | `test/models/zakah/net_wealth/history_test.rb` |
| 5 | An account's first row starts from a recorded balance (a linked account's, or a manual one's opening anchor on or before it), or else from an assumed zero | `History#first_row`, the same file | For a manual account, `Balance::ForwardCalculator#opening_starting_balances`, `app/models/balance/forward_calculator.rb`; for a linked one, `Balance::ReverseCalculator#calculate`, `app/models/balance/reverse_calculator.rb` | `test/models/zakah/net_wealth/history_test.rb` |
| 6 | The nearest stored rate within the five-day lookback | `Zakah::Rates#find_or_fetch_rate`, `app/models/zakah/rates.rb`, which reads Sure's `NEAREST_RATE_LOOKBACK_DAYS` | `ExchangeRate.find_or_fetch_rate`, `app/models/exchange_rate/provided.rb` | `test/models/zakah/rates_test.rb` |
| 7 | Cash an investment account holds as a cash security is counted with its holdings, not its cash | `Zakah::NetWealth#cash_holdings`, and `History`'s positions | `Balance::BaseCalculator#derive_cash_balance_on_date_from_total`, `app/models/balance/base_calculator.rb` | `test/models/zakah/net_wealth_test.rb` |
| 8 | Which accounts are pensions: every tax-deferred subtype, and five exceptions | `Zakah::Classification.pension?`, `app/models/zakah/classification.rb` | `Investment::SUBTYPES`' tax treatments, `app/models/investment.rb` | `test/models/zakah/classification_test.rb`, "the pension list" |

Code that copies another of Sure's rules adds a row here and a guard of its own.

## Known gaps in test coverage

For units added at no price, such as a transfer in, zakah doesn't repeat Sure's search for the nearest price (rule 2). It flags the day when the security has any stored price in another currency, no price stored for that day, and no exchange rate for that day. This differs from Sure in two ways:

- **A valid estimate can be blocked.** The nearest price may be in the account's currency while another stored price, or the trade itself, is not.
- **A missing rate can go unnoticed.** The nearest price may come from another trade or from the provider's holdings, not from a stored price. If it had an exchange rate on its own day but there is none on the day the units arrived, zakah flags nothing.

There is a separate risk for linked accounts. Sure reconstructs earlier balances from the provider's balance. If it valued a holding at a one-to-one exchange rate there, the error can carry back to an earlier opening balance or reconciliation (`Balance::ReverseCalculator#calculate`). Zakah checks each day's holdings in isolation and can miss the effect on earlier days.
