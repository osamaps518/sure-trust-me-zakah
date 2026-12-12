# Journey

Milestone 1 of [`project.md`](project.md). Problem, Goals and Non-goals were drafted on 2026-12-12 and wait for the owner's agreement. The design (step 2) hasn't started. Line numbers were read at `c62d1dd3f`.

## Problem

The zakah page's user opens it a few times a year with one question: how long until my zakah is due, have I reached nisab, or what do I owe. The page is laid out in the order the estimate is computed, a summary card and then five steps, so in most states the answer has to be dug out, and in some the page gives a dead end or a figure the user can't trust. What a completed year is was added in the team round's last hours: opening the page saves it, it holds only an amount, and the page and the assistant read it differently. Round two is judged on the product and on fixing what is weak, and this page is where both show.

Along the user's way, in order:

1. **Turning it on.** The toggle reloads Preferences and doesn't link to the page (`app/controllers/settings/preferences_controller.rb:39`, `app/views/settings/preferences/_zakah.html.erb`).
2. **The first visit.** A dash, "Estimate incomplete" and five steps. Nothing says what to do first. Maliki applies unasked, and a named madhab can't be chosen: "Choose my madhab" opens "Your own rules" (`app/views/zakah/show.html.erb:9`, `config/locales/views/zakah/en.yml:119`), saving it always stores `custom` (`app/controllers/zakah/custom_madhabs_controller.rb:12`), and nothing in `app/` links to the endpoint that saves a named one (`app/controllers/zakah/madhabs_controller.rb:5-13`). A Hanafi user who goes through it is told by the assistant that they follow "My rules" (`app/models/assistant/function/get_zakah.rb:53-57`).
3. **Reaching nisab.** This is the moment the user came to check. The card says "Estimate incomplete" and "—", and the button that confirms the date found is in step 5 (`app/views/zakah/_summary.html.erb:22-23`, `:47-48`, `:101-107`; `app/views/zakah/_hawl.html.erb:67-70`).
4. **While the hawl runs.** The headline is the anniversary date, and the time left has to be worked out from a ring captioned "N of M days elapsed" (`app/views/zakah/_summary.html.erb:43-44`, `:119`; `config/locales/views/zakah/en.yml:163`). Below nisab the headline is "No zakah due", and the distance to nisab is never stated, though the assistant's tool has it (`app/models/assistant/function/get_zakah.rb:43`). The hawl step says wealth "must stay above the nisab" for the year under every madhab (`config/locales/views/zakah/hawl/en.yml:16`), which isn't the Hanafi rule the code applies (`app/models/zakah/madhabs/hanafi.rb:12`).
5. **A year completes.** Opening the page saves it, in a GET, up to ten years at once (`app/controllers/zakah_controller.rb:5`, `app/models/zakah/report.rb:4`, `:21-25`, `:96`). The card then shows last year's amount beside the new year's ring (`app/views/zakah/show.html.erb:12-16`), while the assistant reports the new cycle and never mentions that year (`project.md`, D4's evidence). The row holds an amount, a currency and `paid_at` (`db/schema.rb:3201-3210`): nothing says what counted.
6. **Paying.** Mark paid stores the time of the click (`app/models/zakah_year.rb:33`), which no screen shows. Undo is one tap with no question (`app/views/zakah/_history.html.erb:23-24`).
7. **Coming back months later.**
   - An account added since the user chose theirs is left out without a word. Only accounts with a saved tick count (`app/models/zakah/net_wealth.rb:95-99`), a new one starts unticked (`app/views/zakah/accounts/_table.html.erb:8`), and the page lists ticked accounts only (`app/views/zakah/_assets.html.erb:2-6`). Money moved into the new account lowers the counted wealth, and under three of the four madhabs one valued day below nisab resets the hawl (`app/models/zakah/hawl.rb:123-126`).
   - A reset is explained with two numbers and advice to correct the balance history in Sure (`config/locales/views/zakah/hawl/en.yml:25-26`).
   - The start-date form asks one question, "The day your wealth first reached the nisab", and takes any past date (`config/locales/views/zakah/hawl/en.yml:12`, `app/views/zakah/hawl/edit.html.erb:9`). Someone who has paid zakah for years answers truthfully and gets one saved year for each anniversary passed (`app/models/zakah/report.rb:21-25`). Where account history doesn't reach that far, those years have no amount and can't be marked paid (`app/models/zakah_year.rb:30-34`). A date before the latest saved year's anniversary is saved and then ignored, and the form still says saved (`app/models/zakah/hawl.rb:57`, `app/controllers/zakah/hawl_controller.rb:13-14`).
8. **An incomplete estimate.** "Review N items" goes to the first step with any warning, blocking or not (`app/helpers/zakah_helper.rb:57`). An account with no settled ruling, or one that needs a gold weight, says the estimate "stays incomplete while this account is ticked" and offers "View account", where nothing can be fixed (`config/locales/views/zakah/en.yml:92-93`, `app/helpers/zakah_helper.rb:63-65`).
9. **Asking the assistant.** Its tool returns the anniversary but not the days left, and is told never to calculate (`app/models/assistant/function/get_zakah.rb:10`, `:59-68`). The ask button sends the same question in every state (`config/locales/views/zakah/en.yml:9`).
10. **On a phone.** Nothing links to the page below the `lg` width (`app/helpers/application_helper.rb:193`; `project.md`, Assumptions), and nobody has opened it at that width.

Point 5's disagreement was run on 2026-12-12 (`project.md`, D4). The rest is read from the code. The false reset in point 7 and the years that can't be paid weren't reproduced: step 2 reproduces them.

## Goals

Journey builds G1, G2 and G3 of `project.md`, and the structure `project.md` gives it: D3's test, D4, D5's guard tests, D6 and the removal of two unused associations.

- **J1. In every state, the card leads with that state's answer** (G1).

  | State | The card leads with |
  |---|---|
  | Nothing chosen yet | What to do first, in order: the madhab the numbers will follow, the user's accounts, then the start date |
  | Not at nisab | How far, as an amount |
  | Reached nisab, start not confirmed | The date found, the anniversary it gives, and Confirm or "Use another date", in the card |
  | Hawl running | The time left, then the amount so far, marked as not final |
  | A year is due | The amount, due since when, and a pay button |
  | The hawl was reset | What happened in plain words, and what to do next |
  | Estimate incomplete | The first reason that blocks it, with that reason's way out |

  In every state the card names the madhab the numbers follow and how many accounts they count.
- **J2. A year's states are defined once, and a completed year is recorded in one place** (G2, D4, D6). The card, the history list and the assistant read the same report. The assistant's tool gets the state's name and the days left, the same fields the card prints, and the ask button names what it asks about. No GET and no assistant call writes a zakah table.
- **J3. A past year can be trusted and managed** (G3, D6). Its record shows what counted. Mark paid asks for the date paid, with today as the default, and the history shows it. Undo asks first. The user can correct a recorded year while it is unpaid. Years saved before this round keep their amounts and paid marks.
- **J4. The figure rests on answers the user gave, and says so where it doesn't.** Accounts the user was never asked about are counted and named on the card, with the way to answer. A named madhab can be chosen. An account the app can't rule on can be left out, and the figure then says "Left out: X". The start-date form asks what a date means when it implies completed years, or when years already exist.
- **J5. The card fits a phone's width, and a phone can reach the page.**
- **J6. The structure `project.md` promises is in place:** D3's test, D5's seven guard tests, and the two unused associations removed.

### How we'll know it worked

- Each row of J1's table has a test of what the card leads with.
- For the same user and day, the card and the assistant's tool name the same state. The case in D4's evidence (one saved year, the next hawl pending) no longer disagrees.
- A test shows that opening the page and calling the tool write no zakah row.
- The false reset and the unpayable years of point 7 are reproduced before the build, and can't be reproduced after it.

### Already decided

The owner's answers of 2026-12-12, from the ideas round held before this spec. Step 2 writes each as a decision; they are listed here so the design starts from them.

- **A due year on the card.** It is the headline, with a pay button, until a set time after the first visit that follows the anniversary (two to four weeks: step 2 picks the number). After that it is a line on the card: its amount, due since when, and the pay button. The line can't be skipped. Undoing a payment returns the year to the headline only while its time isn't up.
- **Several unpaid years** are listed oldest first. No order of payment is enforced: any due year can be marked paid.
- **The madhab is chosen in one dialog.** On save, three choices that equal a madhab's store that madhab, and anything else stores `custom`. The four madhabs give four different combinations (`app/models/zakah/madhabs/custom.rb:8-10`), so the match is never ambiguous.
- **Reaching nisab with a found start waiting for confirmation** is a card state of its own.
- **Accounts never asked about.** The card says how many were added since the user chose theirs and links to the form that exists. After a reset they are asked about before Confirm is offered, because confirming overwrites the only stored start (`app/models/zakah_setting.rb:25-29`).
- **An account the app can't rule on** has one way out: leave it out, shown as "Left out: X".
- **The start-date form asks.** The field is reworded to mean the start of the current zakah year. When the date implies completed years, or years exist, the form offers: "I already paid those years" (start from the latest anniversary and record nothing before it), "Correct my original date" (preview the years affected, with a paid year in the way named), or "Start a new hawl" (the earlier years are kept). If prices are still importing and an affected year can't be previewed, the old date stays and the form says when to retry.
- **The walk stops at a year whose outcome is unknown,** as it stops at a year with no row (`project.md`, D6).

## Non-goals

- A reminder that the anniversary has come (a calendar file, or a dot on the nav item).
- A payment ledger: part payments, payees, "remaining".
- Paying in advance (`project.md`, Extras).
- An enforced order of payment between unpaid years.
- Counting an account the app can't rule on by the user's own answer (Extras).
- Choosing which accounts counted in a past year (Extras; `project.md`, D6).
- Deducting an earlier year's unpaid zakah from the next year's wealth, as the Hanafi view does. The app values each year on its own, and the design doc says so as a known limit.
- Naming which account fell when a hawl is reset (Extras).
- The phone layout beyond the summary card: the five steps and the forms (Extras).
- A setup wizard, or a stored "setup finished" mark. The first visit's order comes from the card's own states.
- Reworking the five steps. They stay below the card as the working-out, and change only where the card takes something over from them.
- Performance work beyond what D4 and D6 remove (`project.md`, Non-goals).
- Year comparison, monthly savings and a printed report, from the team round's list of later features.

## Open questions

Step 2 decides these. None of them holds up step 1.

1. **Correcting a recorded, unpaid year:** D6's Recalculate as written (every affected year previewed before saving), or a preview of that one year, after which its row and the unpaid rows after it are deleted and the recording service writes them again. The walk can already run as if a year weren't saved (`app/models/zakah/hawl.rb:43-48`).
2. **How long a due year stays the headline:** two to four weeks from the first visit after its anniversary.
3. **Whether the recording service waits while there are accounts the user was never asked about,** as it waits for prices. Mark paid would still record.
4. **How a phone reaches the page.**
5. **What the year's row holds,** column by column (D6 says what, not how).
6. **Three assumptions `project.md` leaves to this design to check:** that Sure's layout is good enough at phone width for the page, the audit's findings about the year rollover, and whether recording several past years in one run can miss a drop below nisab between them.
