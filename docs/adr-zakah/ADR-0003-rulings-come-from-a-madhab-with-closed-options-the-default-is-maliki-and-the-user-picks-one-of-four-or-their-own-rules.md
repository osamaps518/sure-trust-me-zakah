# ADR-0003: Rulings come from a madhab with a closed set of options per ruling; the default is Maliki, and the user picks one of four madhabs or their own rules

## Status

Accepted, 2026-12-04 ([Madhabs](../zakah-rules.md#madhabs), [PR 6](https://github.com/osamaps518/sure/pull/6)). Renamed from "profile" to "madhab" in [PR 12](https://github.com/osamaps518/sure/pull/12) (team round notes, not in the repo). Changed on 2026-12-05 in [PR 31](https://github.com/osamaps518/sure/pull/31) (commit `c547b92c9`): Maliki became the default, Islamweb stopped being offered, and the user picks one of four madhabs or their own rules. Updated on 2026-12-12, when the ADRs moved into the repo, to record the decision as it stands.

## Context

Schools differ on the debt rule, combining wealth, worn jewelry and when the hawl breaks, and Islamweb's own fatwas conflict in places (Claude Islamweb report, team round notes, not in the repo: nisab basis, jewelry, debts). The first plan was "Default Malkey, can extend to any other" (team round notes, not in the repo), and its core path deducted debts "under the Maliki rule".

Islamweb names Imam Malik's view only for debts ([en/298531](https://www.islamweb.net/en/fatwa/298531/)). For combining cash, gold and silver it follows the majority view ([en/401332](https://www.islamweb.net/en/fatwa/401332/)), and it makes its own choice on the nisab ([en/470932](https://www.islamweb.net/en/fatwa/470932/)). It is a fatwa site, not a madhab, and it has no single fatwa comparing the four schools on debts or on a drop below nisab ([Sources](../zakah-rules.md#sources)).

## Decision

- Every ruling comes from a madhab. `Zakah::Madhab` (`app/models/zakah/madhab.rb`) is a registry of four schools: Hanafi, Maliki, Shafi'i and Hanbali (`app/models/zakah/madhabs/{hanafi,maliki,shafii,hanbali}.rb`). The rulings they share are in `Zakah::Madhabs::Base` (`app/models/zakah/madhabs/base.rb`) and cite Islamweb fatwas. Each school gives the three rules they differ on: worn jewelry, the debt method, and whether a drop below nisab breaks the hawl ([Madhabs](../zakah-rules.md#madhabs)).
- **Maliki is the default** (`zakah_settings.madhab`, default `"maliki"`). Until the user picks, the Maliki view applies ([Assumptions](../zakah-rules.md#assumptions)).
- **Islamweb is a cited source, not a choice.** Its fatwas stay as the sources of the shared rulings and of Maliki's debt rule.
- **The user picks one of the four madhabs, or their own rules** ([Choose your madhab](../onboarding/zakah.md#2-choose-your-madhab)). Their own rules are a name and one choice for each of the three rules. Each option is a view one of the madhabs holds and keeps that madhab's sources; a rule left unchosen follows the default madhab. The rate, nisab and calendar can't be changed (`app/models/zakah/madhabs/custom.rb`; `zakah_settings.custom_madhab_name` and `custom_rules`).
- Each ruling's value is one of a closed set of options the code implements, written as symbols. For example, `debts[:method]` is `:surplus_first`, `:full` or `:none`; `nisab[:basis]` is `:lower`, `:gold` or `:silver`; `hawl[:break_below_nisab]` is `:any_day` or `:at_ends`. A new madhab is one `Zakah::Madhabs::Base` subclass that picks options, plus a registry entry. A new option is a new branch in the code that reads it, plus a test.
- Every ruling links its sources (`Zakah::Ruling`, `Zakah::Source`). Where Islamweb has no fatwa comparing the schools, the school's rule cites Dar al-Ifta al-Misriyya, IslamOnline or IslamicPortal ([Sources](../zakah-rules.md#sources)).
- **The debt method is set per madhab** ([Debts you owe](../zakah-rules.md#debts-you-owe)). Maliki uses `:surplus_first`: debt is first set against surplus non-zakatable assets, and only the part they don't cover is deducted ([en/298531](https://www.islamweb.net/en/fatwa/298531/), [en/116828](https://www.islamweb.net/en/fatwa/116828/)). Hanafi and Hanbali use `:full`, and Shafi'i `:none`. `Zakah::Calculator.net` (`app/models/zakah/calculator.rb`) reads the method. The debts form asks about personal need or surplus only when the method needs the answer ([PR 14](https://github.com/osamaps518/sure/pull/14)). An example from the team round notes (not in the repo): $20,000 cash, a $15,000 loan and a $10,000 car the user doesn't need leave $15,000 zakatable under `:surplus_first`, $5,000 under `:full` and $20,000 under `:none`.
- Each step whose rule differs from the Maliki default shows one line naming the view and its sources.
- `madhab` is checked in Ruby, with no database check, so adding a madhab needs no migration (`app/models/zakah_setting.rb`).

## Alternatives considered

- **Islamweb as the default.** This was first decided on 2026-12-04 ([PR 6](https://github.com/osamaps518/sure/pull/6)): the default was called Islamweb, because calling it "Maliki" "would be mislabeled", since Islamweb follows Malik only on debts. It was meant as the interim default until actual madhabs were added (team round notes, not in the repo). Dropped in [PR 31](https://github.com/osamaps518/sure/pull/31): Islamweb is a fatwa site, not a school of fiqh, so it is no longer a madhab to pick, the default, or the baseline the steps compare against (commit `c547b92c9`; [Sources](../zakah-rules.md#sources)). Maliki holds the same three rulings the Islamweb profile did, so settings that followed Islamweb moved to Maliki and their figures didn't change (`db/migrate/20261205140000_make_maliki_the_default_madhab.rb`).
- **Hard-code one set of rules, called Maliki.** This was the first plan's direction (team round notes, not in the repo). Rejected in [PR 6](https://github.com/osamaps518/sure/pull/6) because the label would be wrong: the rules then were Islamweb's, which are Maliki only for debts. The first plan also asked to "extend to any other", and users now pick their school.
- **Let users set each rule freely.** The Claude Islamweb report said the app "should expose them as settings" (`nisab_basis`, `debt_mode` and others), and the Claude data report proposed family settings with `nisab_basis`, `madhhab` and `deduct_debts` (team round notes, not in the repo). Not chosen, and the sources don't record why. (not recorded as discussed) What the recorded rules implied then: modern questions "still need a cited authority inside each madhab", and a set of rules the user mixes has no single authority to cite (team round notes, not in the repo). What was built instead is narrower: the user's own rules pick only among views a madhab holds, on the three rules the schools differ on, and each choice keeps that madhab's sources. The form notes that mixing views (talfiq) is allowed only for a real need ([Madhabs](../zakah-rules.md#madhabs)).

## Consequences

- Under every madhab, pensions and crypto stay "needs review", so "anyone with a pension or crypto never gets a result" while they are ticked ([Known limits](../zakah-rules.md#known-limits)).
- A user who follows a school gets that school's view on three rules and the shared, Islamweb-cited rulings on everything else. For example, gold and silver are always combined for nisab, though the Shafi'i school doesn't combine them ([Known limits](../zakah-rules.md#known-limits)).
- Each new madhab needs every ruling sourced as carefully as the four (team round notes, not in the repo). A ruling the options can't express, such as the Maliki "one year on receipt", needs new code, not just a new class.
- A rule left unchosen in the user's own rules follows the default madhab, so changing the default changes those users' figures.
- The default is Maliki for everyone, not chosen by country ([Known limits](../zakah-rules.md#known-limits)).
- `test/models/zakah/madhabs/maliki_test.rb` pins the exact values and URLs, and `test/models/zakah/madhabs/four_madhabs_test.rb` that the schools differ only on the three rules, so changing a ruling means changing its test.

## Revisit when

- A madhab needs a ruling the closed options can't express.
- Users need a madhab or a source beyond the four schools, or a default other than Maliki.
