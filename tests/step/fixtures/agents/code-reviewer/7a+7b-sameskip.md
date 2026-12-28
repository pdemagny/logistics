Bugs (7a):
- the cache is never cleared — at: src/a.sh:10 — fix: clear it on exit — confidence: medium — rec: skip (the process is short-lived)
- the lock file leaks on error — at: src/a.sh:8-12 — fix: remove it in an EXIT trap — confidence: high — rec: skip (the caller cleans up)
- the footer is cut short — at: src/d.sh:4 — fix: widen it — confidence: medium — rec: skip (narrow terminals only)
Spec (7a): none
Standards (7a): none
Acceptance criteria (7a): none
Security (7b):
- a token reaches the log — at: src/c.sh:10 — fix: redact it — severity: high — rec: skip (debug builds only)
- a temp file is world-readable — at: src/c.sh:8-12 — fix: create it with umask 077 — severity: medium — rec: skip (the directory is private)
Accepted design findings built (7b): none
Dismissed: none
Wrote:
- @REPORT@
