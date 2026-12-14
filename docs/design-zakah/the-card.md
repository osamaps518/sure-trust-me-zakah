# The card

The summary card at the top of the zakah page leads with one answer: the one for the user's state. The card and the assistant read the state and its facts from `Zakah::Report` (`app/models/zakah/report.rb`), which works each of them out once and writes nothing. Why one state, in a fixed order: [ADR-0014](../adr-zakah/ADR-0014-the-report-names-one-state-the-first-of-seven-in-a-fixed-order-that-applies.md).

## The states

`Zakah::Report#state` is the first of these that applies (`Zakah::Report::STATES`):

| State | When |
|---|---|
| `year_due` | An unpaid due year is in its headline time (`headline_year`, below) |
| `setup` | The accounts form has never been saved: no account has an answer (`Zakah::NetWealth::NO_ACCOUNTS_CHOSEN`) |
| `reset` | The hawl broke since the confirmed start (`hawl.reset`) |
| `start_found` | A start was found and isn't confirmed |
| `incomplete` | Something blocks the estimate (`blockers`, below) |
| `below_nisab` | Net zakatable wealth is below nisab: today's, or the anniversary's for a completed hawl not recorded yet |
| `hawl_running` | The hawl runs towards its anniversary |

So a due year leads even with every answer deleted, and a reset waits until that year is paid or its time is up. The accounts form saved with nothing ticked is `below_nisab`, not `setup`. A year with nothing due never leads: after one, the start found next leads.

**The case with none of the seven.** While a row is `unknown`, no provisional year is listed (Completed years). If the running cycle has then completed with an amount due, no year leads, so the state is `incomplete`, and its one blocker is `earlier_year_unknown`, dated with the oldest unknown row's anniversary: "The year due %{date} isn't worked out yet, so later years wait for it." This happens when an unknown year's cause is fixed in Sure, and when a row saved before the record existed sits before a paid year.

## The headline year

`headline_year` is the newest year that is due, unpaid and in its headline time; nil when none is ([ADR-0015](../adr-zakah/ADR-0015-a-due-year-leads-the-card-for-28-days-from-its-rows-created-at-and-every-get-of-the-page-queues-the-recording-prefetches-included.md)). `Zakah::Report::Year#headline?` says whether a year is in its headline time:

- a provisional year always is;
- a recorded year is for 28 days (`Zakah::Report::HEADLINE_DAYS`) from the day its row was written, in the family's time zone: written on day D, from D to D + 27;
- a row saved before the record existed (no `start_on`) never is.

Two years recorded by one job are both in their headline time; the newer leads. `Year#created_at` is the row's, nil for a provisional year.

## The facts

Each is nil (or empty) outside its own state.

| Fact | State | What |
|---|---|---|
| `headline_year` | `year_due` | Above |
| `family_food` | `year_due` | How many families the headline year's amount could feed, priced on its anniversary (`Zakah::FamilyFood`) |
| `days_left` | `hawl_running` | The anniversary minus today |
| `amount_so_far` | `hawl_running` | The running net times the rate (`Zakah::Calculator.due_amount`), while the net is at or above nisab. Not final until the anniversary. Never in another state: before a start is confirmed nothing is worked out (ADR-0007) |
| `amount_to_nisab` | `below_nisab` | The nisab minus the net, as `Money` |
| `blockers`, `blocker` | `incomplete` | The result's gaps, in order, and the first of them. A day the walk couldn't compare is left out when that day is today, so its cause leads; an earlier day stays first |

These hold in every state, from today's answers:

- `madhab_name`: the madhab's name, or the user's own rules' name, "My rules" when unnamed.
- `counted_accounts_count`: every ticked account, debts and exempt ones included.
- `never_asked_accounts`: the visible accounts the user can open with no answer in the accounts form.
- `left_out_accounts`: the unticked accounts whose ruling is "review", or whose kind needs a gold weight (Journey's D9). Worked out from the ticks and rulings, with no column. An account the user unticked for another reason is listed too.

The recorder writes the same two lists into a year's record, from the same two methods (`Zakah::Report.never_asked_accounts`, `Zakah::Report.left_out_accounts`).

A recorded `Zakah::Report::Year` gives three of these from its own record: `madhab_name`, `counted_accounts_count` (its `accounts` lines) and `left_out_accounts` (the names in `left_out`). They are the answers the year was worked out under, which today's may no longer be. A year with no record gives nil.

## The assistant's tool

`get_zakah` (`app/models/assistant/function/get_zakah.rb`) reads the report and works nothing out of its own (`project.md` D4), so it names the same state as the card. A field that is nil is left out.

| Field | From the report |
|---|---|
| `state` | `state` |
| `days_left`, `amount_to_nisab`, `amount_so_far` | The facts of the same names, amounts formatted |
| `due_year` | `headline_year`, in `year_due`: `anniversary_on`, `due`, `currency`, and `record`, the year's stored record, once it has one |
| `counted_accounts` | `counted_accounts_count` |
| `never_asked`, `left_out` | The names of `never_asked_accounts` and `left_out_accounts` |
| `years`, `more_years` | `years`, newest first, up to 8, each with `anniversary_on`, `outcome`, `due`, `currency`, `paid_on` and `provisional`; whether more follow |
| `madhab` | `madhab_name` |
| `gaps` | `blocker`'s message first, then the running cycle's gaps |

The rest describes the running cycle, as before: `valued_on`, `currency` (the family's today), `hawl`, the net, debt and nisab figures, `accounts` (the counted lines), `more_accounts` and `sources`. A year's `currency` is its own, the one its record's amounts are in, and can differ from the top-level `currency`.

`blocker` leads `gaps` because, in the case with none of the seven states, the running cycle's result is due and its own gaps are empty.

The description tells the assistant to quote `days_left`, `amount_to_nisab` and `amount_so_far`; that an account in none of `accounts`, `never_asked` or `left_out` isn't counted, when the list isn't cut short or narrowed by name; and to explain a due year from `due_year.record`, since the other figures are the running cycle's. Replaced: `status` by `state`, `due` by `amount_so_far` and `due_year`, `net_minus_nisab` by `amount_to_nisab`; and the unticked accounts are no longer listed in `accounts`.
