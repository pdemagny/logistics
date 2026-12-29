Mode: assess
Assessment: @TOP@/specs/x/assessment.md
Slug: ok
Verdict: valid
Is a bug: yes
Several bugs: no
Reasoning: plain off-by-one
Report author: OWNER
Title: Off-by-one on the last page
Symptom: the last item is missing
Root cause: < instead of <=
Confidence: high
Severity: medium
Files in scope: src/page.sh, src/list.sh
Remediations: 2
Preferred remediation: use <= — why: the loop stops one item short
Alternatives: count from zero
Reproduction: reproduced
Reproduction detail: bash tests/page.sh
Would run: none
Public behaviour change: yes (the last page grows by one)
Risk area: none
Performance bug: no
Open questions:
- which page? — recommended: the last
- the order? — recommended: by date
Assumptions:
- an empty list → prints nothing — why: src/list.sh already does
- where the test goes → tests/page.sh — why: the other paging tests are there
Proposed size: medium — two files, high confidence, no risk area
Sections: ok
Skipped hooks: none
Wrote:
- @TOP@/specs/x/assessment.md
- @REPORT@
