# Comment practices (house standard)

Source: Stack Overflow blog, "Best practices for writing code comments"
(https://stackoverflow.blog/2021/12/23/best-practices-for-writing-code-comments/).
This file is the house style for ALL comments in ALL Bankee Doodle code —
Python, JS, and any future language. If any other doc contradicts it on
comment style, this file wins. Style changes happen here, never in other
docs.

## The practices (one sentence each)

1. Comments are an expense — writing them and keeping them in sync with the
   code is ongoing work, so every comment must earn its keep.
2. The compiler never checks comments, so they silently rot — the code is
   guaranteed to do what it says; a comment is only as true as its last edit.
3. Rule 1 — comments must not duplicate the code; a comment that adds no
   information has negative value (visual clutter, reading time, staleness).
4. No comment-every-line policies — that is a training-wheels rule for
   beginners, not for this codebase.
5. Rule 2 — comments do not excuse unclear code; bad names and structure get
   rewritten, not commented over ("Don't comment bad code — rewrite it").
6. Rule 3 — if you can't write a clear comment, there's a problem with the
   code; "you are not expected to understand this" is a hazard light —
   rewrite instead of warn.
7. Rule 4 — comments should dispel confusion, not cause it; a comment that
   confuses gets removed.
8. Rule 5 — explain unidiomatic or apparently redundant code so nobody
   "simplifies" it away; write down why the code is needed.
9. Don't comment common idioms — idiomatic code documents itself.
10. Rule 6 — link the original source of copied code (and never paste code
    you don't understand).
11. Rule 7 — link external references (RFCs, standards, design docs) where
    they are most helpful to the reader.
12. Rule 8 — add a comment when fixing bugs, especially quirks, workarounds,
    and ordering constraints; tracker IDs live in commit messages, not comments.
13. Rule 9 — mark incomplete implementations with standard-format TODOs (and
    tracker references) so the debt is measurable.
14. The headline: code tells you how; comments tell you why.
15. House form: a comment is one sentence, or a sentence fragment if a full
    sentence isn't needed.
16. New comments are at most two lines. The total may grow with the
    codebase — the guardrail is that every comment earns its keep under the
    rules above, not a fixed ceiling.

## How this applies here

- **A comment is a one-sentence why (or fragment).** Self-evident
  restatements of names, signatures, or the line's own behavior do not exist
  in this codebase.
- **Kept classes** (these survive every cleanup pass): security rationale
  (e.g. hash-only token storage, 404-not-500 fail-closed), format/wire specs
  (BNKD1/BNKB1, on-disk layouts, check lists), ordering constraints
  (decorator order, lock nesting, route-registration order), non-obvious
  workarounds and browser quirks, test-design notes.
- **Always cut:** docstrings duplicating names/signatures, narrative labels
  ("# run as a background job"), section subtitles duplicating a docstring,
  decorative dividers, trailing comments redundant with a nearby block note.
- **Stale text is a bug:** when code changes, the comments describing it
  change in the same commit.
- **The measure (what counts):** full-line `#`/`//` comments + docstring
  lines; trailing comments on a code line don't count (they're part of the
  line). The 1.5 pre-release pass cut `app/` + `tests/` + `app.js` from 915
  to 712 comment lines — that density is the bar, not a ceiling; the count
  may rise with the code as long as each comment clears the rules above and
  new comments stay within two lines.
