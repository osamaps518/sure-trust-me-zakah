# ADR-0016: Save the madhab that matches the chosen rules

## Status

Accepted, 2026-12-13

## Context

A user could select Hanafi, leave every rule unchanged and still see “My rules” on the page and in the assistant. The form saved every selection as custom. Each of the four supported madhabs has a distinct combination of rules for worn jewelry, debt deductions and what breaks a hawl.

## Decision

[Use the three choices](../../app/controllers/zakah/madhabs_controller.rb) the user submits to identify the madhab. If they match a named madhab, save its identifier and clear the previous custom rules. Otherwise, save the choices as custom rules with an optional name. Unnamed custom rules appear as “My rules”.

Maliki remains the default. The setting stores no separate indication of whether the user explicitly chose it.

## Alternatives considered

Saving the madhab the user started from would mislabel their rules if they changed one afterward. A separate form for named madhabs would give users two places to change the same setting and still leave the original form able to save Hanafi as custom.

## Consequences

Switching to a named madhab discards the previous custom combination. The app cannot distinguish someone who selected Maliki from someone who never opened the form, so the page always shows which rules it uses.

## Revisit when

Two supported madhabs share the same choices, or users need to confirm the default explicitly.
