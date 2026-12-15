# The card

The summary card at the top of the zakah page leads with one answer: the one for the user's state. The card and the assistant read the state and its facts from `Zakah::Report` (`app/models/zakah/report.rb`), which works each of them out once and writes nothing. Why one state, in a fixed order: [ADR-0014](../adr-zakah/ADR-0014-the-report-names-one-state-the-first-of-seven-in-a-fixed-order-that-applies.md).

## The states

`Zakah::Report#state` is the first of these that applies, in this order:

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

**The case with none of the seven.** While an `unknown` row still holds the years after it back, no provisional year is listed (Completed years). If the running cycle has then completed with an amount due, no year leads, so the state is `incomplete`, and its one blocker is `earlier_year_unknown`, dated with the anniversary of the oldest unknown row that still holds them back: "The year due %{date} isn't worked out yet, so later years wait for it." This happens when an unknown year's cause is fixed in Sure, and when a row saved before the record existed sits before a paid year.

**Nisab reached on a lost anniversary.** On the anniversary of the latest year recorded with nothing due, the walk has no day to look at for a start. When today's net is known and at or above nisab, it gives the one gap `nisab_on_lost_anniversary`, dated the next day: "Your last hawl year ended today with nothing due. A new start can be found from %{date}." So the state is `incomplete`, that gap is the blocker, and `amount_to_nisab` is nil, where the card used to say "below nisab" with a negative amount. The gap belongs to the hawl step, which says "No start date yet…" and lists it. The next day the start is found as usual (Completed years, The next hawl; #73).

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
| `family_food` | `year_due` | How many families the headline year's amount could feed, priced on its anniversary (`Zakah::FamilyFood`). A page read queues that day's food-pack rate in the year's own currency when it is missing, without showing prices as preparing |
| `days_left` | `hawl_running` | The anniversary minus today |
| `amount_so_far` | `hawl_running` | The running net times the rate (`Zakah::Calculator.due_amount`), while the net is at or above nisab. Not final until the anniversary. Never in another state: before a start is confirmed nothing is worked out (ADR-0007) |
| `amount_to_nisab` | `below_nisab` | The nisab minus the net, as `Money` |
| `blockers`, `blocker` | `incomplete` | The result's gaps, in order, and the first of them. A day the walk couldn't compare is left out when that day is today, so its cause leads; an earlier day stays first |

These hold in every state, from today's answers:

- `madhab_name`: the madhab's name, or the user's own rules' name, "My rules" when unnamed.
- `counted_accounts_count`: every ticked account, debts and exempt ones included.
- `visible_accounts_count`: every visible account the user can open, debts included, ticked or not.
- `never_asked_accounts`: the visible accounts the user can open with no answer in the accounts form.
- `left_out_accounts`: the unticked accounts whose ruling is "review", or whose kind needs a gold weight (Journey's D9, [ADR-0017](../adr-zakah/ADR-0017-leave-it-out-unticks-the-account-and-left-out-is-worked-out-from-ticks-and-rulings.md)). Worked out from the ticks and rulings, with no column. An account the user unticked for another reason is listed too when its ruling is one of these; any other unticked account is not. `left_out_treatments` gives the same accounts, each with its ruling.

The recorder writes the same two lists into a year's record, from the same two methods (`Zakah::Report.never_asked_accounts`, `Zakah::Report.left_out_accounts`).

A recorded `Zakah::Report::Year` gives three of these from its own record: `madhab_name`, `counted_accounts_count` (its `accounts` lines) and `left_out_accounts` (the names in `left_out`). They are the answers the year was worked out under, which today's may no longer be. A year with no record gives nil.

## What the card shows

`app/views/zakah/_summary.html.erb` takes the report and nothing else, and names its state in `data-zakah-summary`. Each state has a pill, a headline, a line under it and its actions; the words are under `zakah.summary` in `config/locales/views/zakah/en.yml`.

| State | Headline | Under it | Actions |
|---|---|---|---|
| `setup` | Three steps to your first estimate | The three steps; the first names `madhab_name` and links to the madhab dialog | Choose accounts |
| `below_nisab` | `amount_to_nisab` below nisab | When the hawl starts; for a completed hawl not recorded yet, that it was below nisab on its anniversary | |
| `start_found` | The date found | Its anniversary | Confirm this date; Use another date |
| `hawl_running` | `days_left` | When the hawl ends, and `amount_so_far` when there is one | |
| `year_due` | The headline year's amount | Since when it is due, and the rate | Mark as paid, for that year |
| `reset` | Your hawl started again, when a date was found; else Your hawl year no longer counts | When a date was found, that the wealth fell below nisab; then, always, the facts as tiles (below) | Confirm this date when a date was found; the start-date form when none can be |
| `incomplete` | `blocker`'s message | "N more to review", the rest of `blockers`, as text | The blocker's way out (below) |

Confirm this date sends `PATCH /zakah/hawl` with the date found and `meaning` from `Zakah::Report#confirm_meaning`: `new_hawl`, or `correct` when the date found is on or before the latest recorded anniversary, which shows the correction's preview first. It is on the card only: the hawl step keeps the date found, its anniversary and the link to the start-date form, and has no button of its own, so the card's rules for Confirm are written once. That link says "Change your start date" once a start is confirmed, "Use a different date" while a date found waits, and "Confirm your hawl start date" otherwise. After a reset the step says "A new hawl starts when your wealth reaches nisab again." only when no date was found; how to correct a wrong history, always. The step shows its dates as tiles, each with its Hijri date under it when the calendar has one: the date found, the confirmed start, and the day the hawl completes, completed or, with no start confirmed, would complete.

While prices import and the blocker is a missing metal price, the card shows the preparing pill and message instead, with no action and no count. The state is still `incomplete`.

### The blocker's way out

`zakah_gap_action` (`app/helpers/zakah_helper.rb`) gives each reason its way out, and the card's `incomplete` action and the step's list of reasons (`app/views/zakah/_gaps.html.erb`) both draw it: as a button when it sends, as a link when it opens a page or a form.

| Reason | Way out |
|---|---|
| `needs_review`, `needs_gold_weight` | Leave it out: a button that sends `PATCH /zakah/accounts` with that account alone, unticked ([ADR-0017](../adr-zakah/ADR-0017-leave-it-out-unticks-the-account-and-left-out-is-worked-out-from-ticks-and-rulings.md)). The card then lists it under "Left out" |
| `missing_debt_offset` | Review your debts: the debts form, in the modal |
| `hawl_history_limit`, `hawl_day_unknown`, `missing_anniversary`, `outside_calendar_range` | Confirm your hawl start date: the start-date form, in the modal |
| `missing_asset_kind`, `unclassified_asset` | Choose a kind: the accounts form, in the modal |
| `before_history`, `no_balance_history`, `missing_fx_rate`, `negative_cash`, `unsupported_currency` | View account: Sure's page for the account |
| `earlier_year_unknown` | Recalculate on that year, its dialog in the modal, when Recalculate is offered on it; else a paid year follows it, and it is Confirm your hawl start date: a start confirmed after the unknown year frees the cycle (Journey's D12) |
| `nisab_on_lost_anniversary` | Recalculate on the year that ended today, the day before the gap's date, in the modal. It is always offered there: that year is unpaid and no row follows it |
| `missing_metal_quote`, `missing_amount`, and any other | None: nothing the user does brings a price or a missing amount |

The two Recalculate ways out need the year the blocker names, which `zakah_gap_action` takes as `year:`. The card gives it `Zakah::Report#blocker_year`: the year in `years` dated with the blocker for `earlier_year_unknown`, or the day before it for `nisab_on_lost_anniversary`. Whether Recalculate is offered is that year's `recalculable?` (Completed years, #73). The step's list of reasons gives no year, so it offers neither Recalculate.

The two forms' links also end their own steps, so the debts step and the hawl step can show the same link twice: once under the reason, once as the step's own. The debts step ends with its link only when the form has a question: debts are set against surplus assets first, and a ticked asset isn't zakatable. The link stays once the question is answered, so the answer can be changed.

A step opens by itself when it has a reason of its own. In `setup`, with no account chosen yet, the hawl step leaves `hawl_day_unknown` out, also while prices import: the cause is step 1's, so the hawl step stays closed and says "Incomplete: See step 1", as Total does. Any other reason of its own still opens it.

The accounts form and the debts form save holding the lock the year recorder takes on the user's `zakah_settings` row (created first if missing), as the madhab dialog does. A refused save, in either form or the dialog, leaves no `zakah_settings` row behind: a row created for it is rolled back with it. An empty submission of either form redirects before creating one. An answer saved while the recorder walks a year waits for that year's row, so its `updated_at` is later than the row's and the next visit re-checks a year recorded `unknown` from the old answer (Completed years).

The ask button beside the pill asks the state's question, under `zakah.ask`. In `year_due` it names the headline year's anniversary; in `incomplete` it quotes the blocker's message; in `reset` it asks why the hawl started again when a new start date was found, and otherwise why the hawl year no longer counts, as the headline says.

The actions sit beside the headline and its text, and under them where the card is too narrow for both, as on a phone. In `year_due`, Mark as paid sits right after the amount instead, and the text under them has the card's full width.

A reset's facts are three tiles (`app/views/zakah/_stat.html.erb`), always on the card and before its action: Confirm this date overwrites the only stored start, so the reason is read first. "Fell below nisab" is `hawl.reset.on`, with the net and the nisab of that day; "Year that no longer counts" is the broken hawl's start, labelled "That hawl year" when no date was found; "Reached nisab again" is the date found. With no date found, the headline already says the year no longer counts, so there is no line under it: the first tile says what happened. A sentence takes the third tile's place: that a new hawl starts when the wealth reaches nisab again, while below nisab today; or that the day can't be found, with "Above nisab since at least" when known. Each date has its Hijri date under it.

Under the headline, in every state but `setup`: the net and the nisab as two tiles, smaller than a headline amount (`app/views/zakah/_stat.html.erb`: a label, the value and an optional small line, which for the nisab holds its metal and its ask button), the bar, and "Valued on" (not in `year_due`, nor while below nisab today). The bar shows only when that net is below that nisab, whatever the state, so also after a reset while still below nisab. It ends a tenth past nisab, so the nisab's mark can be seen (`zakah_wealth_bar`). The "How this amount was calculated" popover shows in `year_due`, and "Why no zakah is due" in `below_nisab` or `reset` when the running result is below nisab; never in `incomplete`, whose running result can be due while the card says it can't be worked out yet. The families estimate is `family_food`.

In `year_due` with a recorded headline year, the net, nisab and popover, and the rate under the headline, are the year's, from its record (`zakah_card_figures`). The record keeps no eligible debt, so that popover has no debt-and-surplus rows. A provisional year was worked out from the running cycle, so it shows the running cycle's figures.

### The answers behind the figure

In every state but `setup`, the card ends with up to three lines (`app/views/zakah/_summary_answers.html.erb`, words under `zakah.summary_answers`), each only when it has something to say:

- "Your numbers follow %{madhab}." with Change, which opens the madhab dialog. Always shown: the app can't tell a user who chose Maliki from one who never looked (Journey's D8).
- "Counting %{counted} of %{count} accounts": `counted_accounts_count` of `visible_accounts_count`, so "Counting 0 of 10 accounts" when the form was saved with nothing ticked. Both count debts, so neither is the Assets step's number. It is text, not a ring: an account left unticked on purpose, such as a spouse's, isn't progress still to make.
- "Left out: %{names}" for one or two `left_out_accounts`. For more, "Left out: %{count} accounts" with See them, which opens the Assets step: under the counted assets, its table "Left out" lists each with its ruling, however many there are.

In `year_due` with a recorded headline year, the madhab, the count and Left out are the year's, from its record, since its amount was worked out under them. Change still opens the dialog, which changes the running cycle and later years, not that one. A provisional year shows today's. A recorded year says "Counting %{count} accounts", with no "of": its record holds what counted, not how many accounts there were. The Assets step always lists today's left-out accounts, so under a recorded year its table can differ from the card's count, or be missing.

### The accounts never asked about

While there are any `never_asked_accounts`, every state but `setup` names them in a warning directly under the headline: "New since you chose your accounts: %{names}. It isn't counted until you choose." (or "They aren't" for several), with Review accounts, which opens the accounts form. They are always today's. It is a warning because no visit records a year while there is one ([ADR-0011](../adr-zakah/ADR-0011-the-recorder-waits-while-there-are-accounts-the-user-was-never-asked-about-and-mark-paid-records-anyway.md)).

In `reset`, the warning says the reset's own sentence instead: "%{names} was added since you chose your accounts. If money moved into it, the drop may not be real. Choose for it first." (or "were added", "one of them", "for them" for several), with no Confirm this date or start-date form. Confirming overwrites the only stored start, so it is offered only once every account is answered, ticked or not.

### The other unpaid years

Below the card, in every state, `setup` included, each unpaid due year that isn't the headline has a line, newest first: "%{amount} due since %{date}." with See in zakah history, which scrolls to that year's row in the history, where Mark as paid, Recalculate and What counted are together. A year past its 28 days is one, and so is the older of two years recorded by one job, both inside their time. A paid year, a year with nothing due and an unknown year have none. Any of them can be paid first: no order is enforced.

Only the headline year has its pay button on the card. Both lists come from `report.years`, so every line has its row, a provisional year's included. Every in-page link of the card and the steps leaves the page's URL as it is (`zakah_disclosures_controller.js`, `open`): with a hash added to it, Turbo takes the reload that closing Recalculate's "Nothing changes." asks for as a jump within the page, and fetches nothing.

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

## Reaching the page

- **On a phone.** Below `lg` the sidebar is hidden, and the bottom bar, which is Sure's and already has six entries, leaves the zakah item out. So the layout draws `zakah_nav_item`, with its gate (zakah on, and preview features) and its preview dot, at the top of the account drawer that the top bar's left button opens. It is one more line in the layout, listed in [Zakah in Sure](zakah-in-sure.md). Where it sits is the owner's to judge on a phone (Journey's D10). At 390 x 844 the card is no wider than the screen while the hawl runs, with a second year's line and with a reset's longest text (`test/system/zakah_test.rb`); the five steps and the forms aren't fitted to a phone (Journey's Non-goals).
- **From Preferences.** Once the toggle is on, zakah's card in Preferences links to the page: "Open the Zakah page" (`app/views/settings/preferences/_zakah.html.erb`). The toggle's save is Sure's and still returns to Preferences, so a user turning several preferences on isn't taken away (Journey's D11).
