# ADR-0013: Test copied rules against Sure

## Status

Accepted, 2026-12-13

## Context

Zakah reads balances that Sure calculates during account sync. If Sure drops a withdrawal because it cannot convert the currency, the balance may look complete. Zakah needs to recognize the missing withdrawal. A test that inserts a balance by hand cannot tell us which withdrawals Sure actually drops.

## Decision

Keep each query beside the calculation that uses it. For every rule zakah copies, test both implementations on the same data and check the expected result.

The [missing rate tests](../../test/models/zakah/net_wealth/missing_rates_test.rb) check that zakah flags the date of the first entry Sure drops. Where the result depends on how Sure builds balances, the tests run an account sync. The [exchange rate tests](../../test/models/zakah/rates_test.rb) call both lookups directly. Each should accept a rate from five days earlier and reject one from six days earlier.

## Alternatives considered

Putting every query in one adapter would make them easier to find. It would still duplicate Sure's rules and give no warning when they change. A written list would depend on someone checking each rule after every update.

## Consequences

The tests depend on Sure's account setup and cover only the examples they exercise. An intentional change in Sure can break a test even if both implementations agree, because the expected result also needs review.

## Revisit when

An upstream update changes how Sure calculates balances, selects rates or classifies accounts.
