# ADR-0017: "Leave it out" unticks the account, and "Left out" is worked out from ticks and rulings

## Status

Accepted, 2026-12-13 (Journey's D9, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD: "Left out" for [issue 58](https://github.com/osamaps518/sure-trust-me-zakah/issues/58) and [issue 62](https://github.com/osamaps518/sure-trust-me-zakah/issues/62), "Leave it out" for [issue 63](https://github.com/osamaps518/sure-trust-me-zakah/issues/63). How the card shows both: [The card](../design-zakah/the-card.md). Builds on [ADR-0004](ADR-0004-a-value-the-app-cant-know-makes-the-estimate-incomplete-never-zero.md), which makes such an account block the estimate, and [ADR-0005](ADR-0005-the-user-ticks-their-accounts-each-at-100-percent-for-the-current-user-only.md), which makes ticking the one way an account counts.

## Context

Some accounts have no ruling the app can apply: a crypto account's ruling is "review" in every madhab, and gold kept as savings is valued by its pure gold weight, which the user can't enter yet. While such an account is ticked, the estimate is incomplete (ADR-0004), and the card said so with a "View account" link, which led to Sure's account page, where nothing settles it. The message told the user the estimate "stays incomplete while this account is ticked", so the way out was to find the accounts form and untick it there.

An unticked account isn't counted (`app/models/zakah/net_wealth.rb`), so leaving one out and unticking it are the same thing.

## Decision

- **"Leave it out" unticks that one account.** It is the way out of `needs_review` and `needs_gold_weight`, on the card and in the step's list of reasons: a button that sends `PATCH /zakah/accounts` with that account alone, `included` "0". The accounts form saves the accounts it is sent and no other, so every other account's tick and kind stay as they were.
- **"Left out" is worked out on the read,** from the ticks and the rulings: the unticked accounts whose ruling is "review", or whose kind needs a gold weight (`Zakah::Report.left_out_accounts`). The recorder writes the same list into a year's record. Nothing is stored for it.
- **The messages say what the account lacks:** "%{account} has no settled ruling in this madhab yet." and "%{account} is valued by its pure gold weight, which you can't enter yet." The button says what to do.

## Alternatives considered

- **A stored "left out" flag on the account's answer.** Rejected: a second way to say the account isn't counted, which can disagree with the tick.

## Consequences

- An account the user unticked for another reason, whose ruling is "review" or a gold weight, is listed as left out too. The statement is still true: it isn't counted.
- No column is added, and no migration.
- Ticking the account again in the accounts form brings it back, and the estimate is incomplete again.

## Revisit when

- Counting such an account by the user's own answer is built (Journey's Extras).
