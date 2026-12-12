# ADR-0001: The app finds the hawl start date from account data, and the user confirms it

## Status

Accepted, 2026-12-04 ([Hawl](../zakah-rules.md#hawl), [PR 6](https://github.com/osamaps518/sure/pull/6)). The date-finding part was built in [PR 23](https://github.com/osamaps518/sure/pull/23): `Zakah::Hawl#status` walks about a year of account history and proposes a start date (`found_start_on`). ADR-0007 settles how the found date is used.

## Context

Zakah is due once wealth has stayed at or above nisab for a full Hijri year, the hawl. The app needs the day that year started. Sure already has dated balances for every account, so the app can look for the first day the user's net zakatable wealth reached nisab.

Balance history can't be trusted on its own ("Hawl from balance history is unreliable", [Assumptions](../zakah-rules.md#assumptions)):
- An account counts as 0 before its first balance row (`app/models/balance/chart_series_builder.rb`).
- Opening balances default to two years back (`app/models/account/opening_balance_manager.rb`).
- The history can use an exchange rate dated after the day (`app/models/balance/chart_series_builder.rb`).
- Balance rows stop at the last entry or holding, so the last balance is carried forward (`app/models/balance/forward_calculator.rb`).

Codex's review (team round notes, not in the repo): the result "can show either a false break or a false year of continuous wealth".

## Decision

- The user isn't asked for a Hijri date. The app walks the account data and proposes the first date the net, after debts, reached nisab.
- The app shows the date it found. The user confirms it or enters another, saved as `zakah_settings.hawl_start_on`, with `hawl_confirmed_at` set by the server.
- The app converts the date to Hijri itself and counts to the Hijri anniversary (ADR-0002). A solar year shortchanges the poor ([en/49483](https://www.islamweb.net/en/fatwa/49483/)).

Where it lives: `app/models/zakah/hawl.rb`, `app/models/zakah_setting.rb` (`confirm_hawl_start`), `app/controllers/zakah/hawl_controller.rb`, `app/views/zakah/_hawl.html.erb`. The walk reads `Zakah::NetWealth#between` (`app/models/zakah/net_wealth.rb`) and `Zakah::Nisab#between` (`app/models/zakah/nisab.rb`).

## Alternatives considered

- **The user enters the date.** This was the first plan (team round notes, not in the repo, core path step 3: "Enter the date your wealth first reached nisab"), and Codex recommended a "user-confirmed lunar anniversary" because rebuilding one from Sure's charts is unreliable (team round notes, not in the repo). [PR 6](https://github.com/osamaps518/sure/pull/6) replaced it with a found date the user confirms. The sources give no reason for the switch beyond the app "using the dates it already has for each account" ([Hawl](../zakah-rules.md#hawl)). Typing a date is still the fallback: the user can always change the date, and must when none is found (ADR-0007).
- **A fixed 354-day timer.** It was in the Claude data report's skeleton (`LUNAR_YEAR_DAYS 354`), and Grok proposed a "roughly 354-day daily check". Rejected: Codex ruled "Don't use a fixed 354-day timer", because it "can mature early". Islamweb gives no day count, and the Claude Islamweb report recommends a real Hijri conversion (these reports and Codex's: team round notes, not in the repo).
- **Use the found date without asking.** Rejected because of the unreliable history above (see ADR-0007).

## Consequences

- The user has to take one more step and confirm the date. Until they do, the result says "estimate incomplete" (ADR-0007).
- The walk covers about a year of days on every page load, with no SQL or HTTP per day ([issue 9](https://github.com/osamaps518/sure/issues/9)). `NetWealth#between` and `Nisab#between` load everything in bulk so this is possible.
- Anything doubtful in the history becomes a gap: `before_history`, `no_balance_history`, `missing_fx_rate`, `missing_asset_kind`, `unclassified_asset` (`Zakah::Hawl::HISTORY_GAP_REASONS`). Users with backfilled or older accounts may get no proposed date and must type theirs.
- Until the walk was built, every user without a confirmed date saw "Not built yet" in step 5. [PR 23](https://github.com/osamaps518/sure/pull/23) replaced it with a proposed date when the history establishes one, and a manual date entry when it does not ([Confirm your hawl start](../onboarding/zakah.md#6-confirm-your-hawl-start)).

## Revisit when

- Sure's balance history can tell a real opening balance from an assumed one, so a found date could be trusted without confirmation.
- The walk's cost on each page load shows up in timings.
