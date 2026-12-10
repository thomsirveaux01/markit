# GFM extension coverage (on-target probe input)

Companion to gfmref.md: the five GFM extension features plus the G1-G4 code
paths, in forms the kitchen-sink reference does not exercise. The on-target
check (tests/expcheck.pas) asserts byte-identity with the native export, not
the expected HTML - conformance for these shapes is the gfm_test gate's job.

## Strikethrough

Single ~tilde~ and double ~~tilde~~. Intraword: foo~bar~baz and
~~foo bar~~. Not struck: ~single, ~one two~, ~~one, two~~. In code: `~not~`
and `~~not~~`.

## Autolinks

Bracketed: <https://example.com> and <mailto:foo@example.com>. Bare URL:
https://www.example.com/a?b=c#d and bare www: www.example.com. Bare email:
foo+bar@example.co.uk. Angle-bracket email: <foo@example.com>. Suppression:
[https://example.com](https://example.com) is a link, not an autolink, and
<https://example.com> inside [brackets] must not autolink either.

## Task lists

- [ ] unchecked item
- [x] checked item
  - [ ] nested unchecked
1. [x] ordered checked

## Tables and row continuation

A table, then a blockquote line: the blockquote marker must close the table,
and the following pipe line must start fresh (it has no delimiter row, so it
is a paragraph, not a row of the first table):

| a | b |
|---|---|
| 1 | 2 |
> bar
| c | d |

Contrast: a pipe-less line and a no-space heading line ARE one-cell rows and
continue the table, while a spaced heading closes it:

| a | b |
|---|---|
| 1 | 2 |
foo
#no space
| c | d |
# spaced heading

## Emphasis flattening

**a *b* c** and ***a b*** and **a **b**** - GFM flattens redundant same-type
nesting that CommonMark 0.31.2 keeps nested.

## Disallowed raw HTML

<script>alert(1)</script>
<style>p { color: red }</style>
<iframe src="x"></iframe>
<plaintext>hi
<noscript>ok</noscript>
<noembed>ne</noembed>
<noframes>nf</noframes>
<xmp>x</xmp>
<textarea>ta</textarea>
<title>t</title>

A comment keeps its own `<` but a disallowed tag inside it is escaped, a
multi-line type-1 block escapes both ends, and a non-blacklisted type-1 block
(`<pre>`) passes through with its stray `<` intact:

<!-- <script> -->

<style>
p { color: red }
</style>

<pre>
code < b
</pre>
