# ADR-0002: Hijri dates come from an Umm al-Qura table in the code; dates outside it are a gap, not a guess

## Status

Accepted, 2026-12-04 (built in [PR 15](https://github.com/osamaps518/sure/pull/15); recorded by [PR 18](https://github.com/osamaps518/sure/pull/18) on 2026-12-05, see [Hawl](../zakah-rules.md#hawl)). It replaces the plan in [issue 9](https://github.com/osamaps518/sure/issues/9), "a small PORO with a named civil-tabular convention and no new gem". Issue 9's text still says civil-tabular.

## Context

The hawl is a Hijri year ([en/49483](https://www.islamweb.net/en/fatwa/49483/)). The app has to turn a Gregorian start date into a Hijri date, add one Hijri year, and turn that back into a Gregorian anniversary. Sure has no Hijri calendar and no Hijri library (Claude data report, team round notes, not in the repo). The day-count shortcut is ruled out in ADR-0001.

## Decision

- The calendar is **Umm al-Qura**, read from a table of month start dates, `config/zakah/umm_al_qura.yml`. It covers 1356–1500 AH (1937-03-14 to 2077-11-16). `bin/zakah-umm-al-qura.mjs` generates the table from Node's ICU calendar. No gem.
- Code: `app/models/zakah/calendars/umm_al_qura.rb`, behind the registry in `app/models/zakah/calendar.rb` and the interface in `app/models/zakah/calendars/base.rb`. The madhab's hawl ruling names the calendar (`calendar: :umm_al_qura` in `app/models/zakah/madhabs/base.rb`).
- A date outside the table gives an `outside_calendar_range` gap (`app/models/zakah/hawl.rb`), so the estimate is incomplete (ADR-0004). The app never guesses.
- When the anniversary month has no day 30, the hawl ends on that month's last day, the 29th (`missing_day: :last_day_of_month`). **This is an app convention, not a fiqh ruling, and it still needs a scholar's confirmation** ([Assumptions](../zakah-rules.md#assumptions); [PR 17](https://github.com/osamaps518/sure/pull/17)).

## Alternatives considered

- **The arithmetic (civil-tabular) calendar.** This was the plan in [issue 9](https://github.com/osamaps518/sure/issues/9). [PR 15](https://github.com/osamaps518/sure/pull/15) dropped it: Umm al-Qura follows the Saudi authorities' published dates, "which no arithmetic rule reproduces". A formula would cover every date, but it can disagree with the published calendar.
- **A Hijri gem.** Issue 9 ruled out a new gem, and the generator says it reads ICU "so the table never depends on a Ruby gem". The sources don't record which gems were looked at, or any reason beyond that. (not recorded as discussed)

## Consequences

- A start date before 1937-03-14, or one whose anniversary falls on or after 2077-11-17, can't be placed, and the estimate stays incomplete. Widening the range means running the script again.
- The table is only as right as the ICU data it came from. Reference dates are checked in `test/models/zakah/calendars/umm_al_qura_test.rb`.
- A user who follows another Hijri calendar still gets Umm al-Qura dates. Adding a calendar means writing a `Zakah::Calendars::Base` subclass, adding a registry entry, and having a madhab name it.
- Until a scholar confirms the day-30 convention, the team must present it as an app convention. It moves the date by one day at most and never delays the zakah (`app/models/zakah/madhabs/base.rb`).
- A Hijri day starts at sunset, but the app maps whole Gregorian dates, so a start after maghrib may count from the day before (`app/models/zakah/calendars/base.rb`).

## Revisit when

- A scholar answers the day-30 question.
- A user needs a date outside 1356–1500 AH, or by 2076 at the latest.
- A madhab or a user needs a different Hijri calendar.
