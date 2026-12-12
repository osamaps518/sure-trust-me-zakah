# ADR-0005: The user ticks which accounts are theirs, each counting at 100%; zakah is for the current user only

## Status

Accepted, 2026-12-04 ([Assumptions](../zakah-rules.md#assumptions); [issue 8](https://github.com/osamaps518/sure/issues/8); built in [PR 12](https://github.com/osamaps518/sure/pull/12) and [PR 14](https://github.com/osamaps518/sure/pull/14)).

## Context

Zakah is individual: a husband's wealth and a wife's are assessed separately ([en/516292](https://www.islamweb.net/en/fatwa/516292/)). Sure is built around a family. Accounts have an `owner_id` and `account_shares`, and `Current.user.accessible_accounts` includes accounts shared with the user that aren't theirs (team round notes, not in the repo).

`owner_id` can't be trusted. A migration (`db/migrate/20260324100001_backfill_account_owners_and_shares.rb`) made the admin (or the first user) the owner of every older account, and gave the other members full access with `include_in_finances: true`. Codex (team round notes, not in the repo): "An owner-only query can assign a spouse's entire balance to the admin. An accessible-account sum can count it for both."

## Decision

- The page is for `Current.user` only. Settings are per user: `zakah_settings` has one row per user, and `zakah_account_settings` one row per user and account, so two people sharing an account can answer differently.
- The user ticks which of their accessible, visible accounts are theirs (`included`). A ticked account counts at 100%. `owner_id` is never read.
- Every read and write checks the account against `accessible_accounts` again (`ZakahAccountSetting.accessible_for`), so revoked access drops the account, and a share revoked mid-save gives a 404.
- A user who never answered gets a `no_accounts_chosen` gap. A user who saved with nothing ticked gets 0, because that is an answer (ADR-0004).

Where it lives: `app/models/zakah_account_setting.rb`, `app/models/zakah_setting.rb`, `app/controllers/zakah/accounts_controller.rb`, `app/models/zakah/net_wealth.rb`, `db/migrate/20261204120000_create_zakah_settings.rb`.

## Alternatives considered

- **Use `owner_id`.** The Grok report proposed it (team round notes, not in the repo) ("a **person** (`owner_id` …)"). Rejected: after the backfill it names the wrong person for older accounts.
- **Per-account ownership shares.** The team round's findings ("Ask the user for their share"; its MVP plan says "Let the user adjust their share") and Codex ("ask how much belongs to the person", "including on accounts nominally owned by them") both recommended it (team round notes, not in the repo). The team chose whole-account ticks. The sources record the choice ([Assumptions](../zakah-rules.md#assumptions), [issue 8](https://github.com/osamaps518/sure/issues/8)) but not the reason. (not recorded as discussed)
- **Family-wide zakah.** The Claude data report proposed family-level settings, and Grok a household hawl anchor (team round notes, not in the repo). Rejected: Islamweb assesses spouses separately ([en/516292](https://www.islamweb.net/en/fatwa/516292/)), and Codex ruled "The family is the access boundary. The individual is the assessment unit." (team round notes, not in the repo) Family zakah through `AccountShare` is "Deferred by decision. The backfilled `owner_id` blurs who owns older accounts" (team round notes, not in the repo).

## Consequences

- A joint account counts in full or not at all. A user who owns half of one has to leave it out or overstate their wealth, because there is no field for a share.
- Two family members can both tick the same account, and each then pays on all of it. Nothing warns them.
- Each family member sets up zakah separately: ticks, asset kinds, debt answers and the hawl date.
- Adding shares later means a migration (`zakah_account_settings` has no share column) and changes everywhere lines are summed.

## Revisit when

- A user needs to count only part of an account, such as joint savings.
- Family zakah through `AccountShare` is taken up (M2 plan, "Not in M2"; team round notes, not in the repo).
- Sure corrects the backfilled `owner_id`.
