# ADR-0007: Zakah is calculated only from a start date the user confirmed, and a real drop below nisab resets the hawl

## Status

Accepted, 2026-12-05. Built in [PR 23](https://github.com/osamaps518/sure/pull/23), which closed [issue 9](https://github.com/osamaps518/sure/issues/9): the hawl walk, the proposed start, the wait for confirmation and the reset.

This reverses the earlier line in the research notes (Decisions → Hawl; team round notes, not in the repo) that a drop after the user's date is only reported. [Issue 9](https://github.com/osamaps518/sure/issues/9) ("warn and ask the user to confirm again") and the remaining-work notes for M1, §1, item 4 (team round notes, not in the repo), say the same and are reversed too. [PR 23](https://github.com/osamaps518/sure/pull/23) updated the research notes' line.

Point 2 below also changes the research notes' line that the start the app proposes "comes after" a day it can't value (repeated in the remaining-work notes for M1, §1, item 2; team round notes, not in the repo). Now, when the run starts next to such a day, no date is proposed at all.

## Context

Under ADR-0001 the app proposes a start date found in account history, and the user confirms or changes it. Three questions were left open (remaining-work notes for M1, §1; team round notes, not in the repo): can the amount use a date nobody confirmed; what does the app propose when the run of days above nisab starts next to a day it can't value; and what happens when real data shows a drop after the confirmed date.

The rules: if net wealth drops below nisab during the year, the hawl breaks and starts again once nisab is reached ([en/151353](https://www.islamweb.net/en/fatwa/151353/), [[AR] 364963](https://www.islamweb.net/ar/fatwa/364963/)). Once the hawl completes, the zakah is a debt ([[AR] 140241](https://www.islamweb.net/ar/fatwa/140241/)), and paying late never cancels it ([[AR] 288091](https://www.islamweb.net/ar/fatwa/288091/)).

## Decision

1. **The amount waits for confirmation.** The app walks the account history and proposes the first day of the current unbroken run at or above nisab. Until the user confirms a date, the result is "estimate incomplete".
2. **A day the app can't value never proves a start.** If the run is bounded by such a day, including the edge of the roughly one year of price data (`Zakah::PriceHistory`), no date is proposed. The page says "above nisab since at least <date>", and the user enters theirs.
3. **A real drop resets the hawl.** After confirmation, a valued day below nisab between the confirmed date and its anniversary resets the hawl, and it starts again on the next day at or above nisab. The reset is final: there is no "keep my date anyway". If the history is wrong, the user fixes the account's history in Sure. On days the app can't value, the user's date is still trusted.
4. **A drop after the anniversary changes nothing**, because the zakah is already a debt.
5. The break follows the madhab's ruling (`hawl[:break_below_nisab]`, `:any_day` for Islamweb), not a hard-coded rule.

Where it lives: `app/models/zakah/hawl.rb` (the walk and `Status`), reading `Zakah::NetWealth#between` and `Zakah::Nisab#between`. The confirmed date is in `app/models/zakah_setting.rb`, the ruling in `app/models/zakah/madhabs/base.rb`, and the result in `Zakah::Calculator.result` (`app/models/zakah/calculator.rb`).

## Alternatives considered

- **Calculate on the found date without confirmation.** The remaining-work notes for M1, §1, item 7 (team round notes, not in the repo), raised it and recommended against it, "so the amount never rests on an unconfirmed date". History can show a false year of wealth (ADR-0001).
- **Warn about a drop but keep the user's date.** This was the earlier rule (the research notes and the remaining-work notes for M1, team round notes, not in the repo; [issue 9](https://github.com/osamaps518/sure/issues/9)). Replaced: a drop that real data shows breaks the hawl ([en/151353](https://www.islamweb.net/en/fatwa/151353/)), and the user's date is still trusted wherever the data has nothing to say.
- **Let the user override a break.** Rejected: the app would have to store which break the user dismissed, and since the walk runs on every page load, the same break would come back on each load. This reason comes from the 2026-12-05 decision; the written sources don't record it.

## Consequences

- If the history is wrong, the user can't get past a false break on the zakah page. They have to fix the account's history in Sure.
- Anyone above nisab for longer than the price data reaches (about a year), or with a gap at the start of their run, gets no proposed date and must type theirs.
- Every user sees "estimate incomplete" until they confirm, even when the found date is right.
- New data can move the start after confirmation, so the anniversary shown can change between visits.
- The walk runs on every page load and isn't stored. It must make one bulk `between` call, never call `on(date)` in a loop, and have a query-count test (remaining-work notes for M1, "Cost to watch"; team round notes, not in the repo).
- `hawl_confirmed_at` was meant to let the page "warn and ask again" (team round notes, not in the repo). Now it only marks the date as confirmed.

## Revisit when

- Price history goes back more than a year.
- Users report false breaks they can't fix in Sure's account history.
- A madhab with `break_below_nisab: :ends_only` is added.
- Later hawl years are built (M2 plan, R1; team round notes, not in the repo): the reset and "a debt after the anniversary" rules must carry into each year.
