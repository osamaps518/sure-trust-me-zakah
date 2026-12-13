# ADR-0009: One service records completed years, one year at a time under a lock, in the family's time zone

## Status

Accepted, 2026-12-12 (`project.md` D6, [`docs/specs-zakah/project.md`](../specs-zakah/project.md); its shape in Journey's contracts, [`docs/specs-zakah/journey.md`](../specs-zakah/journey.md)). Built in PR #TBD, for [issue 39](https://github.com/osamaps518/sure-trust-me-zakah/issues/39): `Zakah::YearRecorder` and its "record what is pending". The job that calls it, Mark paid, Recalculate and the start-date form come later in Journey. What it writes is in [Completed years](../design-zakah/completed-years.md).

## Context

Once a hawl completes, its zakah is a debt (ADR-0007), so the year needs a record that later changes can't quietly alter or erase. Before Journey the page's GET saved it: the report rolled over up to ten years per load and wrote them (`app/models/zakah/report.rb` before ADR-0008's change), so a page request was a writer and the assistant's read of the same report wasn't.

Four things have to record a year: a job the page queues, Mark paid for a year with no row, Recalculate, and the start-date form. Two of them can run at once for one user, a job and a request, and the hawl walk anchors each year on the row before it (`app/models/zakah/hawl.rb`), so two writers could record from two different starts. A job doesn't get the zone a request has (`app/controllers/concerns/localize.rb`), so a family ahead of UTC would find nothing to record on the anniversary's first hours; the assistant's tool already sets the zone by hand (`app/models/assistant/function/get_zakah.rb`).

## Decision

- **`Zakah::YearRecorder` is the only code that creates a year's row or changes anything in it but `paid_on`** (`app/models/zakah/year_recorder.rb`). The report only reads.
- **The lock.** Every write holds a row lock on the user's `zakah_settings` row, created first if missing, as `zakah_setting!` creates it (`app/controllers/concerns/zakah_feature_guardable.rb`). The recorder takes it for one year at a time, so a request waits for at most one year's walk.
- **The family's time zone.** It works out today, and so which years have completed, in `Family#resolved_time_zone`.
- **Record what is pending.** It first re-checks each year recorded as `unknown`, then takes each completed year with no row, oldest first. It stops at a year whose outcome is `unknown`, and records nothing after it (`project.md` D6). While any row is still `unknown`, the oldest of them included, it records no new year: rows saved before the record existed can sit after an unknown one (Journey's Failure modes), and they stay as they are, payable. A year with nothing due is recorded and starts no other.
- **The re-check of an `unknown` year** walks it again from its own start (`Zakah::Hawl.new(user, start_on:)`), or, for a row saved before the record existed, as the latest year saved before it. It sets an outcome only when the row may take it: `due`, or `nothing_due` when no row follows. Otherwise it touches the row's `updated_at`. It never removes a row.

## Alternatives considered

- **The page's GET saving the year, as before.** Rejected (`project.md` D6): the write sits inside a page request, with up to ten walks when years were missed, and the report is a writer for the page and a reader for the assistant.
- **A scheduled job in Sure's `config/schedule.yml`** (Codex's pick). Rejected: a new seam in Sure's files, and it records for users who aren't looking.
- **Only the user's own requests recording it.** Rejected: someone who only reads would never have a year recorded.
- **Holding the lock across every pending year.** Rejected: a request would wait for the whole run, a walk of about a second per year (`journey.md`, Assumptions).

## Consequences

- Recording by itself needs Sure's worker. Without it a completed year stays unrecorded until the user's own request records it.
- A recorded year doesn't follow a later correction in Sure by itself: only Recalculate changes it, and a re-check of an `unknown` one.
- The job's re-check walks every `unknown` year on each run; touching the row is how the page knows the same answers were already checked.
- A request that needs the lock waits behind the job, with no timeout (`journey.md`, Assumptions).

## Revisit when

- A year has to be corrected after it is paid, or a run has so many years that one year per lock is too slow.
