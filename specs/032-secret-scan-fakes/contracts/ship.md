# Contract: `ship.sh` and the state file's listing

No flag is added, so the shipper's calls don't change. `tracker.sh` is the
one next to the `--secret-scan` script.

## `scan <arguments>`

Runs the scan with `--test-paths` when there are patterns, and sorts its
output into `STOPS` and `LET` (`<file>:<line>: <rule>`, appended as read).
Exit 2 blocks as today (`could not run`).

Entries for the state file whose line (in the index for `staged`, in
`<to>` for `range`) is a listing line are dropped from both. A listing line
is one only the scripts write there. All three must hold (FR-031):

- its form, in the state file:

  ```text
  ^    - (let through|blocked): (.+):[0-9]+: ([a-z-]+)$
  ```

- the last field is one of the scanner's own rule names: a `SECRET_VENDOR`
  name or `key-literal`;
- the file is a path in the index, in `HEAD` or in the merge base
  (`git cat-file -e`).

Such a line holds a path of the branch, a number and a rule name, nothing
else. A path that looks like a vendor prefix would otherwise make the
listing stop the ship. Any other line of the same shape (a key and a value
where the path should be) is scanned as usual. The exception is applied by
`ship.sh`, to that one file; the scanner has no such marker (FR-025).

`STOPS` not empty blocks with every hit on the one `!` line:

```text
! secret scan: <file>:<line> matches <rule>[; <file>:<line> matches <rule>]...
```

One hit reads exactly as today. The report format doesn't change.

## `prepare`, ship and fix mode

`commit_notes <base>` scans once for the whole ship, before any commit:

1. Stage the paths of every notes commit. Nothing staged: return, as today.
2. Back up the state file, drop its earlier listing (`state.sh let-through
   <state file>`), stage again.
3. `scan staged <base>` (no merge base: `staged`). Every hit in the files
   as they will be pushed is in this one scan, whichever commit it goes in.
   A value that an earlier commit of the branch added and the files no
   longer hold is not: `pre_push` looks for it. Stops: block.
4. `state.sh let-through <state file> <hit>...` with `LET`; unstage.
5. Commit each notes commit as today, with no scan of its own.

A block, here or later in `prepare`, puts the state file back: `undo`
restores its backups last to first, so the oldest copy of a file wins.

## `publish`, ship and fix mode

- `commit_notes` runs the same steps on the check fixes. With none, nothing
  is staged and the committed listing stays, with the numbers found at
  `prepare` (FR-017).
- `fixup_renumbered` keeps its own `scan staged`; its `LET` is not used.
- `pre_push`'s `scan range <base> HEAD` stays the guard on the files, and
  its `LET` (numbers of the pushed commits) is what the PR body lists.
- Then `pre_push` scans the history (FR-029): each commit of
  `<base>..HEAD`, oldest first, against its parent (`range <commit>^
  <commit>`), sorted the same way; its `LET` is not used. The branch is
  linear here (`rebase_onto` has run). Any stop blocks, nothing pushed,
  with every one of them on the line:

  ```text
  ! secret scan: history: commit <hash7> holds <file>:<line> (<rule>)[; commit <hash7> holds …]; rewrite the history of <branch>, editing the file doesn't remove it
  ```

  It is worded so that neither `step.sh`'s file-hit form
  ([gate.md](gate.md)) nor the shipper's `commit <k>` form (a message hit,
  fixed in the notes) matches it: `changed` can't fix a commit already
  made.

PR body, between `Points to look at` and `Not verified`, only when `LET`
is not empty:

```markdown
### Let through by the secret scan

These match a secret rule but look fake. Check them:

- `tests/login_test.go:12` — key-literal
```

At most 50 items (FR-016). Past that, the first 50 in the scan's order,
then one last item, `- … and <n> more, all listed in the state file`. The
state file's list has no cap. A backtick in a path is written `'`.

`build_body` builds this section apart, and `secret_rule` checks the body
without it: its lines are the scan's own output. Everything else in the
body, the notes' text included, is checked as today.

## Rebase mode

Same rules, same stops, nothing listed: neither the PR body nor the state
file gets a line for what a rebase lets through (FR-018). `LET` is not
used, and the handoff and `add_note` don't change.

- `prepare`, after its fetch, reads the setting from `origin/<default>`
  ([config.md](config.md)). Refused: `! origin/<default>:.logistics.yml
  line <n>: …`, nothing committed or pushed.
- Its two `scan staged` calls (the `--check-fix` paths, then the state
  file) stay where they are; each names all its stops.
- `publish` reads the setting again from the handoff's `Base:` and runs
  the range scan. No history scan: the PR's own commits are on GitHub
  already, and the ones the rebase adds were scanned when staged.
- The edited body is checked with `secret_rule`, minus the items an
  earlier ship published in the section above. A fetched line, a trailing
  CR removed, is one of them when it matches

  ```text
  ^- `([^`]+):[0-9]+` — ([a-z-]+)$
  ```

  and its rule name and path pass the two checks of `scan`, the merge base
  being the handoff's `Base:`. Any other line is checked as today.

## `state.sh let-through <state file> [<file>:<line>: <rule>]...`

Drops the Log's `- [x] secret scan — let through:` entry and its
sub-lines, then, with hits, appends it again at the end:

```markdown
- [x] secret scan — let through:
    - let through: tests/login_test.go:12: key-literal
```

Nothing to drop and no hit: no write. Prints nothing; errors as `log`'s.
The entry carries no gate tag, so the readers of gate lines skip it.

## Cases for `tests/ship`

Besides the ones in [quickstart.md](../quickstart.md):

- a commit made before the ship adds a secret that a later one removes:
  blocked, the line names the first commit, nothing pushed;
- 51 let-through hits: 50 items and the `… and 1 more` item in the PR body,
  51 lines in the state file;
- a listing-shaped line of the state file with a key and a value for its
  path: a stop; the same with an unknown rule name: a stop;
- a rebase that lets a fake value through: pushed, no new line about it in
  the PR body or the state file;
- a rebase whose fetched body, with CR line ends, lists a path that looks
  like a vendor prefix: pushed; a listing-shaped body line whose path is
  not in the branch and matches a rule: blocked.
