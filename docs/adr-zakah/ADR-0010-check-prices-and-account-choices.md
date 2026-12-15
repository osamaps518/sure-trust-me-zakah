# ADR-0010: Check prices and account choices before recording a year

## Status

Accepted, 2026-12-13

## Context

A missing price can hide a day when wealth fell below nisab. A transfer to an account the user has never reviewed can make wealth appear to fall when it stayed the same. Either mistake can change whether the hawl completed.

## Decision

Before recording a year automatically, the [recorder](../../app/models/zakah/year_recorder.rb) checks gold, silver and the required exchange rates from the start through the anniversary. It requests a fresh import for missing prices and waits until the full range is available. Sure's usual import can skip older dates once it has recent prices.

The job also waits for a choice on every visible account the user can access. Saving the accounts form records a choice even for an unchecked account.

Someone who has already paid can use Mark paid without reviewing new accounts first. It waits only while prices are importing and lists unanswered accounts in the snapshot. Every snapshot counts days after the start through the anniversary when missing data prevented a comparison with nisab.

## Alternatives considered

Saving automatically with a warning would leave users to spot a wrong amount and recalculate it. Requiring a balance for every day could block a year forever if an account's history starts too late.

## Consequences

An account opened after the anniversary can delay automatic recording. So can a price the provider never supplies. A fresh import can replace prices already stored for that year.

## Revisit when

Users routinely have to review newer accounts to finish older years, or the provider limits historical imports.
