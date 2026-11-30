# The Time Keeper's Notebook

> "Write it down while it is fresh, or lose it forever." — every note-taker, eventually

This file is a **sample document** for the *Time to Mark It!* editor. It carries the
elements you will use most, so you can open it, poke at it, break it, and export it.
Everything below is plain text with a few conventions.

## Why Markdown at All

Markdown lets you write **fast** and read *clean*. A paragraph like this one is just
text with light decoration: two asterisks make words **bold**, one asterisk makes
words *italic*, and a pair of backticks sets `inline code` apart without shouting.

When a phrase needs both at once you can write ***bold and italic***, though at that
point you might want to ask yourself what the phrase is doing that is so urgent.

The point of the format is that the file stays readable when you open it in any
editor, on any machine, in any decade. No private container, no metadata, no
fingerprint. The document is the document.

### Lists of Things

Unordered lists collect items that share a category but have no order:

- Plain text editors that respect your time
- Floppy disks that respect your patience
- A monochrome glow that respects your eyes
- A parser that respects the specification

Ordered lists are for steps that must happen in sequence:

1. Write the thought down
2. Give it a heading
3. Link it to something related
4. Export it as HTML and call the day done

### Links and Images

A [link](https://commonmark.org) is written with brackets and parentheses. The text
inside the brackets is what the reader sees; the address inside the parentheses is
where the reader goes.

Reference-style links keep the line cleaner when the address is long:

This sentence points at [the CommonMark specification][spec] without cluttering the
line it lives in.

[spec]: https://commonmark.org/specification/

Images use the same shape with a bang in front:

![A green phosphor glow in a dark room](https://example.com/images/monochrome.png)

The text in the brackets is the *alt text* — what a reader gets if the image cannot
load, and what a screen reader announces in its place.

## Quotations and Rules

Blockquotes are for words that are not yours:

> The best documentation is the kind you can type in the dark, on a machine that
> fits in a briefcase, and still read in the morning.

A horizontal rule separates big sections when the headings are not enough:

---

## Code

An indented code block preserves spacing and indentation exactly as typed:

    PROCEDURE SaveTheWorld;
    BEGIN
      Write('It is done.');
    END.

A fenced block does the same, and some flavors will annotate it with a language:

```pascal
function TimeToMarkIt: Boolean;
begin
  Result := True;
end;
```

## The Long Part

The rest of this file is plain prose, with no structure at all, so you can scroll,
wrap, and edit without the formatting getting in the way. It exists to give the
editor something long enough to behave with: to push the viewport, to stretch the
line counter, to make the scrollbars earn their keep.

There was a time when a word processor was a piece of furniture. It sat on the
desk next to the telephone, it had its own power switch, and it typed onto a ribbon
that had to be replaced when it went grey. If you wanted to carry a document from
one room to another you carried paper, because paper was the only format that
traveled. The file was the printout. The printout was the file. Nobody thought this
was strange, because nobody had seen the alternative.

Then the alternative arrived, and it was a text file. A text file is a sequence of
characters with no opinions about what they mean. It does not know that a heading
is a heading; it only knows that the line begins with a number and a space. The
meaning is supplied by the reader, and by the small grammar that readers agree to
share. That grammar is Markdown, and it is small on purpose. A format that fits in
a pocket page of notes can survive a format war, because nobody can lose a war over
something so cheap to learn.

Writing in a plain text editor is a different posture from writing in a word
processor. The page is not there. The margins are not there. The font is not
there. What is there is the cursor and the next word, and the knowledge that
nothing you type can be lost to a crash, because saving is a key and not a
ceremony. The discipline is on you: you choose when the document becomes a file,
and you choose what the file is called. In exchange, the machine stops decorating
your thoughts and starts carrying them.

This editor is built for that posture. It shows you the text and nothing else, in
the same unlit green that a monochrome terminal gives you for free. The menu is
one key away. The file browser knows the drives and the directories and nothing
else. When you ask for HTML, the parser walks the document once, the way the
specification says it must, and hands you a clean file with no editor metadata and
no fingerprint. The document leaves the machine the way it entered it: plain,
portable, and yours.

So poke at this file. Rename a heading. Break a link on purpose and watch the
export survive it. Add a paragraph at the end and save under a new name. The
specification has six hundred and fifty-two examples, and this editor passes all of
them, which is a better promise than any brochure. The rest is up to the person
with the cursor.
