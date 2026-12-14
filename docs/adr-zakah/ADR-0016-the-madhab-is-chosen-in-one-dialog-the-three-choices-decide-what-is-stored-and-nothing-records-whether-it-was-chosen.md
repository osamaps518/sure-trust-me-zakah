# ADR-0016: The madhab is chosen in one dialog, the three choices decide what is stored, and nothing records whether it was chosen

## Status

Accepted, 2026-12-13 (Journey's D8, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD: the dialog and what it stores for [issue 59](https://github.com/osamaps518/sure-trust-me-zakah/issues/59), and the card's madhab line, with Change, for [issue 62](https://github.com/osamaps518/sure-trust-me-zakah/issues/62). Refines [ADR-0003](ADR-0003-rulings-come-from-a-madhab-with-closed-options-the-default-is-maliki-and-the-user-picks-one-of-four-or-their-own-rules.md), which says what the user can pick; this one says how. How to use it: [Madhabs](../zakah-rules.md#madhabs).

## Context

"Choose my madhab" opened a dialog titled "Your own rules". It required a name, and whatever was saved stored `custom`, even the four choices of a named madhab picked in "Start from". A user who picked Hanafi there and saved was told they follow "My rules", and the assistant said the same. A second, update-only route stored a named madhab, but nothing linked to it.

The four madhabs differ on three rules (`Zakah::Madhabs::Custom::OPTIONS`, `app/models/zakah/madhabs/custom.rb`), and each holds a different combination of them, so three choices name at most one madhab.

## Decision

- **One dialog, "Your madhab",** at `GET /zakah/madhab/edit`, saved by `PATCH /zakah/madhab` (`Zakah::MadhabsController`). It replaces `/zakah/custom_madhab` and the update-only route. Its params are the ones the old dialog posted: `zakah_setting[custom_madhab_name]` and `zakah_setting[custom_rules]`.
- **"Start from" fills the three choices,** which stay editable. It shows the stored madhab, and nothing when the user's own rules are stored.
- **The three choices decide what is stored.** Equal to a madhab's (`Zakah::Madhabs::Custom.choices_of`), they store that madhab, and the saved own rules are cleared, so the dialog opens on that madhab's choices next time. Anything else stores `custom` with those choices and the name. A `zakah_setting[madhab]` param is ignored.
- **The name is optional,** labelled "Name for your own rules", and used only when the choices match no madhab. Left empty, the rules are called "My rules". The column keeps its name, `custom_madhab_name`: it is the name of the user's own rules.
- **It saves holding the lock on the user's `zakah_settings` row,** as the year recorder takes it ([ADR-0009](ADR-0009-one-service-records-completed-years-one-year-at-a-time-under-a-lock-in-the-familys-time-zone.md)), so an answer saved while a year is recorded is never older than that year's row (Journey, Contracts, `needs_recording?`).
- **Nothing records whether the user chose.** Maliki stays the default.

## Alternatives considered

- **A separate picker for the named madhabs** (the ideas round's report). Rejected: two places to change one setting.
- **A stored mark that the user chose** (Codex's design). Rejected: Journey's non-goals rule out a stored "setup finished" mark, and Maliki is a choice the user can see and change.

## Consequences

- The app can't tell a user who chose Maliki from one who never looked, so the card names the madhab in every state.
- A user who saves a named madhab's choices loses the own rules they had saved before; the dialog's choices are what they last saw.

## Revisit when

- The default madhab stops being a sound answer for a user who never chose.
