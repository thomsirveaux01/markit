# The Kitchen Sink

> A stress-test document for *Time to Mark It!* — every construct in
> CommonMark 0.31.2 plus the current GFM extensions, in one file.
> If the editor can open, edit, and export this without dropping a
> construct, it can handle almost anything a human will hand it.

A plain paragraph that wraps, with a hard break forced by two
trailing spaces at the end of this line  
and a hard break forced by a backslash at the end of this line\
then the rest of the paragraph.

## Headings, all six ATX levels

### Level three

#### Level four

##### Level five

###### Level six

Setext style, level one:

Setext One
==========

Setext style, level two:

Setext Two
----------

A setext heading may carry *emphasis* and `code` in its text.
An ATX heading may be indented three spaces and end with a closing
hash run:

   # Indented heading with a closing run ##

---

## Emphasis and its neighbours

Single asterisks make *emphasis*; double asterisks make **strong**;
together they make ***strong emphasis***. Underscores do the same job:
_emphasis_ and __strong__ and ___both at once___. Nesting works too:
**a phrase with *emphasis* inside** and *a phrase with **strong**
inside*. Intra-word rules differ: snake_case_names stay literal,
while asterisks do fire mid-word like this*word*because that is
allowed. And the full set of backslash escapes, all thirty-two:
\! \" \# \$ \% \& \'\( \) \* \+ \, \- \. \/ \: \; \< \= \> \? \@
\[ \\ \] \^ \_ \` \{ \| \} \~

## Code, every flavour

Inline code spans: `printf`, ``two `backticks` inside``, and a lone
backtick written as `` ` ``. A backslash inside a code span stays
literal: `a \* b`.

An indented block needs four leading spaces:

    PROCEDURE Hello;
    BEGIN
      WriteLn('Hi.');
    END.

A fenced block may carry a language:

```pascal
program Sink;
begin
  WriteLn('fenced');
end.
```

Tildes fence too, and a longer fence can hold a shorter one:

~~~~pascal
writeln('inside a four-tilde fence');
```
these lines are still code
```
~~~~

An empty fence, and a fence with no info string:

```
```

A fence may be longer than three ticks:

````pascal
a five-tick fence
```
still code
```
````

Fences work inside list items:

- an item with a fence
  ```
  indented code
  ```
- another item

## Quotes, nested and lazy

> A first-level quote.
>
> > A nested quote inside the first.
>
> The first quote continues after the nested one ends, and the
next line is a lazy continuation with no marker at all.

## Lists, every marker

- Dash item
* Asterisk item
+ Plus item

1. First, dot style
2. Second
3. Third

1) First, paren style
2) Second

7. A list may start at any number; this first item is seven.
8. The next is eight.

10. Long padding still counts as a list.
    The item continues on this indented line.

Nested:

- outer one
  - inner one
    - inner two
      - inner three
- outer two
  1. ordered inside unordered
  2. second

Loose lists:

- first loose item

- second loose item

- third loose item

Multi-paragraph items:

- first paragraph of the item
  still the first paragraph

- second paragraph of the item
  still the second paragraph

A quote may live inside a list item:

- an item
  > a quote inside the item
- the next item

Unordered under ordered:

1. step one
   - detail a
   - detail b
2. step two

## Links and images

Inline: [CommonMark](https://commonmark.org) with a plain
destination, [titled](https://spec.commonmark.org/ "The 0.31 spec")
with a title, and [angled](<https://example.com/a b/c>) with a
destination in angle brackets. A link may hold *emphasis* in its
text: [an *emph* link](https://example.com/emph), and a link may
wrap an image: [![a picture](https://example.com/pic2.png)](https://example.com/).
A link may have no text at all: [](https://example.com/empty),
and an image may have no alt text:
![](https://example.com/empty.png). A destination may hold a
character reference: [ampersand](https://example.com/?a=1&amp;b=2).

Reference style:

The [specification][spec] lives at its own URL, the [collapsed][]
form omits the label, and the [shortcut] form omits both. Images
follow the same shape: ![alt text][img] by reference, and a bare
![imgshortcut] needs no label at all. Nested brackets are legal:
[a [b] c](https://example.com).

[spec]: https://spec.commonmark.org/0.31/
[]: https://commonmark.org/
[shortcut]: https://example.com/shortcut "a title here"
[img]: https://example.com/pic.png "a picture"
[imgshortcut]: https://example.com/pic3.png

## Tables (GFM)

| Left  | Centre | Right |
|:------|:------:|------:|
| a     | b      | c     |
| 1     | 2      | 3     |

A cell may hold *emphasis*, `code`, ~~struck~~ text, and an
escaped pipe like this \| without ending the cell. A table can
even sit inside a list item:

- item with a table
  | a | b |
  |---|---|
  | 1 | 2 |

Cells may hold links, images, and a hard break:

| [a link](https://example.com) | ![pic](https://example.com/p.png) | two lines  
  in one cell |
|-------------------------------|-----------------------------------|-------------|
| an empty cell follows         |                                   |             |

## Strikethrough (GFM)

~~obsolete~~, ~~a whole phrase~~, and mixed ~~**strong and struck**~~.

## Autolinks (GFM)

Bare addresses link themselves: www.example.com,
https://example.org/path?q=1, and mail to user@example.com.
CommonMark's angle-bracket autolinks:
<https://commonmark.org> and <mailto:andrew@example.com>.

## Task lists (GFM)

- [x] first task, done
- [ ] second task, open
- [X] third task, done with a capital
  - [ ] a nested open task
- [ ] fourth task

## HTML, raw and block

Inline HTML passes through: <em>emphasis</em>, <sub>sub</sub>,
<sup>sup</sup>, <kbd>Ctrl</kbd>+<kbd>S</kbd>, <mark>marked</mark>,
and <details><summary>more</summary>hidden detail</details>.

Block HTML, all seven CommonMark types:

<script>
var x = 1;
</script>

<!-- a type two comment -->

<?php echo 'type three'; ?>

<!DOCTYPE html>

<![CDATA[ type five <not a tag> ]]>

<div>
  type six, a block-level tag
</div>

<br>

## Character references

Named: &amp; &copy; &hearts; &nbsp; &mdash;
Decimal: &#35; is a number sign. Hex: &#x263A; is a smiley.
Invalid references render literally: &zzz; &123456789; &#x110000;

## Non-ASCII and UTF-8

Disk and buffer are UTF-8 (no BOM); the DOS screen is CP437 and
converts per character, so every byte below must round-trip a save
unchanged.

Two-byte: café, naïve, über, façade, señor.
Three-byte, below U+8000: кофе, καφές, قهوة, 咖啡, हिन्दी.
Three-byte, at or above U+8000 (the old T26 range): Korean 한국어.
Four-byte, astral: 😀 and 𠀀.
No exact CP437 glyph, so the screen substitutes but the file keeps
the bytes: — ' ' " " → ⇒.
A high-byte char touching emphasis (IsPunct is ASCII-only in v1):
café*star* and ，*star*.
The same marks as entities: &mdash; &copy; vs — ©.

## Tabs and edges

   This paragraph starts with three leading spaces, which are
   allowed, and the next line starts with a tab, which expands to
	the next tab stop and stays inside the paragraph.

1234567890. ten digits is too long to be a list marker, so this
line is a paragraph.

    Four leading spaces make indented code, as shown here.

A thematic break in every remaining style:

***

___

and spaces between the markers are allowed:

 - - -

## Flow: paragraphs meeting blocks

A list may interrupt a paragraph with no blank line:

Text right before a list, no blank line:
- item one
- item two

After a blank line, a fresh paragraph:

This is a new paragraph.

## Why this file exists

The editor must survive documents not written for it. This one is
written against the specification, not the editor: each section
names the construct it exercises, so a broken export shows exactly
which construct failed, and a human can check each section by eye.
It is deliberately not pure ASCII: a file saved by a modern editor
is UTF-8, and the section below exercises the decode, case-fold,
display, and lossless-save paths a real document hits.

## Deep nesting

> A quote containing a list:
>
> 1. one
> 2. two
>    - a sublist
>    - with a fence
>      ```
>      code inside everything
>      ```
>
> And a table at the end of the quote:
>
> | a | b |
> |---|---|
> | 1 | 2 |

The end. If every construct above survived the round trip, the
editor has earned the right to be trusted.
