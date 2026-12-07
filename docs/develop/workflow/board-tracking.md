---
title: Board tracking
weight: 60
---

# Board tracking

**For**: contributors. It answers when a run moves its issue on the board, and how.

Optional, and off unless the repo's `.logistics.yml` has a `tracker:`
section (a file with only `gates:` leaves it off); setup, scope and
the board's own workflows are in [Board tracking](../../use/configure/board-tracking.md).
The skills run `.apm/skills/feat/scripts/tracker.sh` (no agent does): one
`check` at the start of each run, which prints the board it will write to,
then one move per moment, only when the brief has an `Issue:` line.

| Moment                                                                                  | Status      |
| --------------------------------------------------------------------------------------- | ----------- |
| `/brief` writes the brief (from an idea: once confirmed at the gate, after creating the issue) | Brief       |
| `/feat` setup; resume in phases 2–6; "back to N" (2–6) from 7 or 8                      | In progress |
| Phase 7 starts; resume in phases 7–8                                                    | In review   |
| The PR is merged and closes the issue                                                   | Done, by the board's "Item closed" workflow |

A failed move never stops the run: it is logged as a `[!]` line in the
state file and flagged at the next gate. A failed `check` stops it.
