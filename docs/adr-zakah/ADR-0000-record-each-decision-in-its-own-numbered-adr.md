# ADR-0000: Record each decision in its own numbered ADR

## Status

Accepted, 2026-12-05. Updated on 2026-12-12, when the ADRs moved into the repo.

## Context

The team demoed a zakah calculator built into a fork of Sure, and reviewers ask "why this and not that". In the team round the answers were spread across the working notes (team round notes, not in the repo), the issue texts ([issue 7](https://github.com/osamaps518/sure/issues/7), [8](https://github.com/osamaps518/sure/issues/8), [9](https://github.com/osamaps518/sure/issues/9), [11](https://github.com/osamaps518/sure/issues/11)) and the PR bodies ([PR 6](https://github.com/osamaps518/sure/pull/6), [12](https://github.com/osamaps518/sure/pull/12)–[18](https://github.com/osamaps518/sure/pull/18)). Some of these were overtaken by later decisions: issue 9 still names a civil-tabular calendar (ADR-0002), and the research notes said a drop after the user's date is only reported (ADR-0007). Reading one source alone can mislead.

These ADRs were first kept outside the repo as notes for the demo. They now live in the repo, under `docs/adr-zakah/`: the name says they are the zakah feature's records, not upstream Sure's. The working notes stay out of the repo. What they established is in [Zakah: rules, sources, assumptions and known limits](../zakah-rules.md) and [Estimating your Zakah](../onboarding/zakah.md).

## Decision

- **One decision per file.**
- **When to write one:** only when there was a real alternative and changing the decision later would cost something (a migration, rework, or results users already relied on). A choice nobody would question, or one that's cheap to undo, gets no ADR.
- **Naming and numbering:** `ADR-NNNN-<the-decision-as-a-slug>.md`, numbered in order with four digits, never reused. Use a short title that states the decision. Keep the [topic index](README.md) up to date.
- **Sections, in order:** Status, Context, Decision, Alternatives considered, Consequences, Revisit when. Aim for 150–300 words. Keep implementation details in the design docs. At least one real alternative and at least one real cost.
- **Status flow:** Proposed → Accepted or Rejected. Rejected ADRs are kept. Except for the one-time consolidation below, an accepted ADR is never edited. To change the decision, write a new ADR and mark the old one `Superseded by ADR-NNNN`, changing nothing else in it. This holds from the commit that brought the ADRs into the repo.
- **Never undo an ADR silently.** Code or docs that go against an accepted ADR need a new ADR first.
- **Sources:** every claim comes from the project's sources. Fatwas are cited by language and number and linked, as the [Sources](../zakah-rules.md#sources) list does. Code is cited by repo-relative path, without line numbers. Team-round issues and pull requests are linked in the team repo, `osamaps518/sure`, because this repo's numbers name other things. A point from a working note links to where the same point is in `docs/zakah-rules.md` or `docs/onboarding/zakah.md`; where neither has it, its source reads "team round notes, not in the repo". An alternative the sources don't show being discussed is marked "(not recorded as discussed)".
- **Docstrings cite the ADR behind them** in code written or changed from now on. Existing code gets no pass to add them.
- **Design docs** go in `docs/design-zakah/`. Its index, `docs/design-zakah/README.md`, comes with the first design doc.

### One-time editorial consolidation, 2026-12-15

The owner approved this amendment and a rewrite of the second round's records for clarity. The original decisions stand. The [index](README.md) maps the three retired numbers to their new locations so earlier references in source comments and specs still make sense. The [original records](https://github.com/osamaps518/sure-trust-me-zakah/tree/6d70939645c31fb1060acde6577eddf582bad96e/docs/adr-zakah) remain in Git. Future changes to a decision still require a superseding ADR.

## Alternatives considered

- **Keep relying on the research notes' Decisions section.** It was the main record in the team round, but it lists rules, not the options turned down, and it is edited in place ([PR 17](https://github.com/osamaps518/sure/pull/17) and [PR 18](https://github.com/osamaps518/sure/pull/18) changed it), so the earlier reasoning disappears (team round notes, not in the repo). (not recorded as discussed)
- **Keep the ADRs outside the repo.** This was the team round's choice: they were notes for the demo, not part of the submission. Dropped because someone with only the repo couldn't read them.
- **Put them in `docs/adr/`.** Not chosen: that name reads as upstream Sure's records, and these are the zakah feature's.

## Consequences

- Code written before this commit doesn't point to an ADR, so someone changing it won't see the ADR that explains it unless they look in `docs/adr-zakah/`.
- There are two records, the ADRs and `docs/zakah-rules.md`, and they can disagree. The ADRs say why a decision was made when it was; `docs/zakah-rules.md` says what the app does now.
- The ADRs are in git and reviewed by PR. Because an accepted ADR is never edited, a decision that changes needs a new ADR.

## Revisit when

- Existing code is changed often enough that the missing ADR citations in its docstrings get in the way.
