# ADR-0013: Zakah's reads of Sure's internals stay where they are, and each rule it copies has a guard test

## Status

Accepted, 2026-12-13 (`project.md` D5, [`docs/specs-zakah/project.md`](../specs-zakah/project.md)). Built in PR #TBD, for [issue 46](https://github.com/osamaps518/sure-trust-me-zakah/issues/46) (rules 1, 2 and 6) and [issue 47](https://github.com/osamaps518/sure-trust-me-zakah/issues/47) (rules 3, 4, 5 and 7). The rules, their copies and their guards as built are in [Zakah in Sure](../design-zakah/zakah-in-sure.md).

## Context

Zakah queries Sure's tables itself: balance rows, holdings, entries, trades, prices and rates. To read them right it copies eight of Sure's rules, most of them private to Sure's balance sync: which entries the sync reads and which it drops, which prices and holdings it leaves unconverted, which currency's rows count, where an account's first row starts, the nearest stored rate, where cash held as a security sits, and which accounts are pensions.

If Sure changes one of those rules, zakah shows a confident number that is wrong, with no error. Zakah's own tests can't notice: they write balance rows by hand and never run Sure's sync (`test/models/zakah/net_wealth_test.rb`). Before this decision only the pension rule was checked against Sure's own list (`test/models/zakah/classification_test.rb`), and nothing checked that the other copies matched Sure as it was.

## Decision

- **Each read stays beside the only zakah code that uses it.** No layer sits between zakah and Sure's tables.
- **Each copied rule has a guard test** that asks Sure's code and zakah's the same question on the same data, in the same test. It asserts both that the two agree and the values the criteria give, so it fails when Sure's rule changes, and it shows what Sure now answers.
- **Sure's answer comes from Sure's own code:** its public methods, and the rows its own sync wrote. A guard writes no balance row by hand and calls nothing with `send`. No rate or price provider is configured, so Sure answers from stored rates and prices alone. The guards for rules 1 and 6 call Sure's public methods directly; those for rules 2, 3, 4, 5 and 7 run a whole sync first; the pension guard reads `Investment::SUBTYPES`.
- **A guard that fails because the copy differs from Sure is a finding,** for the owner to decide on. It isn't loosened, and zakah's code isn't changed to make it pass.
- **Later code that copies one of Sure's rules writes its own guard.**

## Alternatives considered

- **An adapter layer:** one file that is the only zakah code allowed to query Sure's tables. Rejected: it wouldn't make the numbers right, because a copy inside it is still out of date until someone notices, and it would put unrelated questions (balances, dropped entries, prices, rates, pensions) in one file only because they all touch Sure.
- **Naming the rules in the design doc and nothing else.** Rejected: a manual recheck is easy to skip, and nothing would notice the day Sure changed.

## Consequences

- A change to Sure's sync that is right for Sure can fail a zakah test, and someone has to decide whether zakah follows it. That is the point, and it is also work each upstream merge brings.
- The guards cover the criteria's examples, not every case. Rule 2's copy differs from Sure in two cases outside them, which [issue 49](https://github.com/osamaps518/sure-trust-me-zakah/issues/49) fixes. A linked account's rows before a day its holding was valued one to one are a limit no guard covers, because zakah copies no rule for them. Both are listed in the design doc.
- The guards build their data with Sure's test helpers, and most of them run its sync, so they depend on how Sure's own tests set up accounts.
- Changing Sure's five-day rate lookback can't part rule 6's copy from Sure, because zakah reads Sure's constant (`app/models/zakah/rates.rb`), but the guard still fails on its five- and six-day examples.

## Revisit when

- Newer upstream Sure is merged into this copy.
