# ADR-0014: The report names one state: the first of seven, in a fixed order, that applies

## Status

Accepted, 2026-12-13 (Journey's D1, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD: `Zakah::Report#state` and each state's facts for [issue 58](https://github.com/osamaps518/sure-trust-me-zakah/issues/58), the assistant's fields for [issue 60](https://github.com/osamaps518/sure-trust-me-zakah/issues/60), and the card that leads with them for [issue 61](https://github.com/osamaps518/sure-trust-me-zakah/issues/61). What each state means is in [The card](../design-zakah/the-card.md).

## Context

The user opens the zakah page a few times a year with one question: how long until zakah is due, whether they have reached nisab, or what they owe. The card was laid out in the order the estimate is worked out, so in most cases the answer had to be dug out. The assistant answered from its own reading of the same figures, and the two could disagree (`project.md` D4's evidence: one saved year and the next hawl pending).

More than one answer can apply at once: a year can be due while the hawl after it has reset, or while the user has unticked every account.

## Decision

- **`Zakah::Report#state` is one of seven,** and the first that applies wins, in this order:
  1. `year_due`: an unpaid due year inside its headline time ([ADR-0015](ADR-0015-a-due-year-leads-the-card-for-28-days-from-its-rows-created-at-and-every-get-of-the-page-queues-the-recording-prefetches-included.md)). If several are, the newest.
  2. `setup`: no accounts chosen yet.
  3. `reset`: the hawl broke since the confirmed start.
  4. `start_found`: a start was found and isn't confirmed.
  5. `incomplete`: something blocks the estimate.
  6. `below_nisab` or `hawl_running`.
- **A due year comes first.** Once a year completes its zakah is owed (ADR-0007), so it leads even if the user has since unticked every account.
- **`reset` comes before `start_found`.** After a reset the finder proposes a new start (`app/models/zakah/hawl.rb`), and a user shown only "start found" wouldn't know the old one broke.
- **Each state's headline facts are worked out once, in the report:** the days left, the amount so far, the amount still needed to reach nisab, the reasons that block the estimate, the madhab's name, and the accounts counted, never asked about and left out. The card and the assistant print them; neither works them out again.
- **The case with none of the seven.** While a row is `unknown`, no provisional year is listed (`project.md` D6). If the running cycle has then completed with an amount due, there is no year to lead with, so the state is `incomplete`, and its one blocker is `earlier_year_unknown`, dated with the oldest unknown row's anniversary: the year the recorder stops at.

## Alternatives considered

- **A state for each combination,** a due year and a reset, say. Rejected: seven card layouts become dozens, and the assistant gets the same mix to explain.
- **Each reader deciding for itself,** as before. Rejected by `project.md` D4: the card and the assistant disagreed.
- **For the case with none: an eighth state.** Rejected: it is an estimate that can't be finished yet, which `incomplete` already says.
- **For the case with none: listing the completed cycle as a provisional year.** Rejected: Mark paid could then record a year past an unknown one, which the recorder never does.

## Consequences

- When two states apply, the second waits. A due year hides a reset until it is paid or its headline time is up; the reset is still in the steps below the card.
- What the other states would add appears as lines under the headline in every state: other unpaid years, accounts never asked about, accounts left out, the madhab.
- The case with none has no way out until Recalculate is offered on the unknown year (Journey's Batch 3).

## Revisit when

- A state needs the headline at the same time as another.
