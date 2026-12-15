# Zakah design

| Question | Guide |
|---|---|
| Which data does Zakah read or change in Sure? | [Integration points, background jobs and tests](zakah-in-sure.md) |
| How do balances become an amount due? | [The calculation, with a worked example](the-calculation.md) |
| Which answer do the page and assistant show first? | [The card and its seven states](the-card.md) |
| What happens after the anniversary? | [Recording, paying and correcting completed years](completed-years.md) |

The [decision records](../adr-zakah/) explain the trade-offs behind these choices.

## Updating the diagrams

The completed-year lifecycle uses Mermaid directly in Markdown. The two diagrams in the project README use [D2](https://d2lang.com). After editing a source file, render it here with D2 0.11.0 and commit the SVG alongside it.

```sh
d2 zakah-in-sure.d2
d2 the-calculation.d2
```
