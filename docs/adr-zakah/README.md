# Zakah decision records

These records explain the alternatives and costs behind each choice. For current behaviour, see the [design docs](../design-zakah/) and [rules](../zakah-rules.md).

## Individual round

### Recording and correcting years

- [0008 · Store a snapshot of each completed year](ADR-0008-snapshot-completed-years.md)
- [0009 · Record completed years in the background](ADR-0009-record-years-in-the-background.md)
- [0010 · Check prices and account choices before recording a year](ADR-0010-check-prices-and-account-choices.md)
- [0018 · Preview and save all affected years together](ADR-0018-recalculate-years-atomically.md)
- [0019 · Let an unresolved year block only years that depend on it](ADR-0019-block-only-dependent-years.md)
- [0020 · Ask what a change of hawl start means](ADR-0020-ask-what-a-new-start-means.md)

### Integration with Sure

- [0012 · Track where zakah touches Sure](ADR-0012-limit-integration-points.md)
- [0013 · Test copied rules against Sure](ADR-0013-test-copied-rules.md)

### The page and assistant

- [0014 · Use one report for the page and assistant](ADR-0014-share-one-report.md)
- [0016 · Save the madhab that matches the chosen rules](ADR-0016-identify-madhabs-by-rules.md)

## Team round

- [0000 · How decisions are recorded](ADR-0000-record-each-decision-in-its-own-numbered-adr.md)
- [0001 · Find and confirm the hawl start](ADR-0001-the-app-finds-the-hawl-start-from-account-data-and-the-user-confirms-it.md)
- [0002 · Use the Umm al-Qura calendar](ADR-0002-hijri-dates-come-from-an-umm-al-qura-table-and-dates-outside-it-are-a-gap.md)
- [0003 · Keep rulings in the madhab](ADR-0003-rulings-come-from-a-madhab-with-closed-options-the-default-is-maliki-and-the-user-picks-one-of-four-or-their-own-rules.md)
- [0004 · Treat missing amounts as unknown](ADR-0004-a-value-the-app-cant-know-makes-the-estimate-incomplete-never-zero.md)
- [0005 · Count accounts selected by the current user](ADR-0005-the-user-ticks-their-accounts-each-at-100-percent-for-the-current-user-only.md)
- [0006 · Import metal prices through Sure](ADR-0006-metal-prices-come-from-imported-xau-xag-rates-never-fetched-by-the-page-and-never-typed.md)
- [0007 · Confirm the start and handle resets](ADR-0007-zakah-is-calculated-only-from-a-confirmed-start-and-a-real-drop-below-nisab-resets-the-hawl.md)

## Earlier references

The specs and source comments still use three numbers retired in the editorial consolidation. Their decisions now live here.

- **ADR-0011** on unanswered accounts is part of [0010 · Check prices and account choices before recording a year](ADR-0010-check-prices-and-account-choices.md).
- **ADR-0015** covered both [the 28-day display period](../design-zakah/the-card.md#how-long-a-due-year-takes-priority) and [why a prefetch can trigger recording](ADR-0009-record-years-in-the-background.md).
- **ADR-0017** on how the page identifies excluded accounts is in [The card](../design-zakah/the-card.md#when-the-estimate-is-incomplete).

The original records are available [before consolidation](https://github.com/osamaps518/sure-trust-me-zakah/tree/6d70939645c31fb1060acde6577eddf582bad96e/docs/adr-zakah).
