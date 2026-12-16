# The zakah summary card

A user can owe zakah for last year even if their wealth has since fallen below nisab. [Zakah::Report](../../app/models/zakah/report.rb) chooses which answer comes first. The [summary card](../../app/views/zakah/_summary.html.erb) and the [assistant](../../app/models/assistant/function/get_zakah.rb) both use that answer.

## Which state comes first

`Report#state` returns the first matching state in this table. For example, after a reset the user sees why the old hawl ended before confirming a new start.

| State | What the card shows | Main action |
| --- | --- | --- |
| `year_due` | The newest eligible unpaid year's amount and anniversary | Mark that year as paid |
| `setup` | No visible account has a saved answer | Review the madhab and choose accounts |
| `reset` | When wealth fell below nisab, the previous start and any new start | Confirm the new date or, if none was found, enter one unless wealth is below nisab today |
| `start_found` | A suggested start and its anniversary | Confirm the date or choose another |
| `incomplete` | The first reason the estimate cannot be completed | Resolve that issue where possible |
| `below_nisab` | The shortfall on the valuation date | None |
| `hawl_running` | Days left and the end date. While wealth meets nisab, the first of three tiles is an estimate at current figures, marked as one that can change. Otherwise there are two tiles and no placeholder | None |

Saving all accounts unticked counts as answering. After a reset, the card asks users to review unanswered accounts before offering a date change. A transfer into a new account could explain the apparent drop. When a reset finds no new start, the card says only what is known: a new hawl starts when wealth reaches nisab again, only while below nisab today; that wealth could not be compared with nisab today, when it couldn't; otherwise that the day it reached nisab again can't be found. The Hawl step follows the same rule. Confirming a suggested date on or before a recorded anniversary opens a correction preview.

## How long a due year takes priority

An unpaid [completed year](completed-years.md) takes priority while provisional and for 28 calendar days starting on the day it was recorded, in the family's time zone. Four weeks gives users time to return around their next payday. Counting from recording gives the same time to someone who first visits months after the anniversary.

A [browser prefetch](../adr-zakah/ADR-0009-record-years-in-the-background.md) can queue recording because a click can reuse that response. Hovering over the link can therefore start the 28 days. Waiting for prices or account answers can delay the start.

Older records without a start date never take priority. Other unpaid amounts appear below the card with links to history. Users may pay in any order. Undoing payment or recalculating a year keeps its original recording date. Correcting the start creates replacement records with new dates.

## When the estimate is incomplete

[The action for each gap](../../app/helpers/zakah_helper.rb) depends on what the user can change.

| Problem | Action |
| --- | --- |
| Missing asset kind or debt treatment | Review accounts or debts |
| Missing account history, currency conversion issues or negative cash | Inspect the account in Sure |
| Incomplete hawl history or a date outside the calendar | Check the start date |
| An unresolved earlier year | Recalculate that year, or confirm a later independent start if a payment prevents recalculation |
| Wealth now meets nisab on an anniversary recorded with nothing due | Recalculate that year or wait until tomorrow, the earliest possible new start |
| Missing metal price | No manual entry. The card shows when an import is running |
| An account needs review or a pure gold weight the user cannot enter | Leave the account out |

**Leave it out** unticks only that account. Selecting it again brings the issue back. The report lists unticked accounts that need review or a gold weight under **Left out**, whatever the reason for unticking them. It derives this list from the answers and rulings. A separate exclusion flag could disagree with the account selection. Accounts without an answer appear separately.

## Which figures explain the amount

A recorded amount uses that year's currency, rules, account count and figures. The steps below the card and the warning about unanswered accounts always reflect today's answers. A provisional year uses today's answers with balances and prices from its anniversary. Account counts include debts and exempt accounts.

The card's footer says what the figures rest on:

| Headline | Footer |
| --- | --- |
| A year with a saved record | That year's rules, with the saved name of custom rules, and its account count. **View this year's record** opens that year's **What counted** in history and focuses it |
| A provisional year or any other state after setup | The valuation date, the madhab with **Change**, and how many accounts count. A due year already gives its date, and wealth below nisab today hides the valuation date |

The saved footer shows no current settings, so nobody reads **Change** as editing that year. The madhab form stays available from **Change my madhab** at the top of the page. What the year left out is in its record, since today's Assets may list other accounts. ([PR 105](https://github.com/osamaps518/sure-trust-me-zakah/pull/105))

Elsewhere the footer names the accounts **Left out** lists, or with three or more counts them and links to Assets. It calls them some of the accounts not counted, as other unticked accounts may need no review.

While a year is due, **Mark as paid** sits at the footer's bottom right, so the amount has its own line. On narrow screens it stacks below the footer's text at full width. ([Issue 106](https://github.com/osamaps518/sure-trust-me-zakah/issues/106))

The assistant gets the same state, days left, shortfall and estimate from `get_zakah`. To explain a recorded amount it uses `due_year.record`. The top-level figures describe the current hawl and may even use a different currency. The tool returns up to eight years, accounts and gaps each, with flags indicating more. Filtering by account name leaves the totals unchanged.
