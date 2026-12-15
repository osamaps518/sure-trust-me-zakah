# Zakah design docs

What zakah's parts are, as built. Why they are that way is in the ADRs, in [`docs/adr-zakah/`](../adr-zakah/).

- [The calculation](the-calculation.md): how the accounts, the madhab's rules, the nisab and the hawl become one result, and which class does each part.
- [Completed years](completed-years.md): a completed year's row and the record of what counted.
- [The card](the-card.md): the state the zakah page's card leads with, the order the states are chosen in, and each fact the report gives for them.
- [Zakah in Sure](zakah-in-sure.md): the lines in Sure's own files that mention zakah, and the test that pins them; a fix in Sure that isn't one of them; the eight rules zakah copies from Sure, each with the test that guards it; and the known limits no guard covers.

## The diagrams

Each diagram is a [D2](https://d2lang.com) file with its SVG beside it. The repo's README shows the same SVGs. After changing a `.d2` file, render it again from this folder (D2 0.11.0) and commit both:

```sh
d2 zakah-in-sure.d2
d2 the-calculation.d2
```
