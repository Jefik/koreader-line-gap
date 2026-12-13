# koreader-line-gap

KOReader plugin for Japanese text in [koreader-tategumi](https://github.com/m-tky/koreader-tategumi) with fonts that declare a line gap: normal column spacing in vertical text, and ruby (furigana) next to its base in both directions.

## The problem

When a book leaves the line height to the reader (or embedded styles are off), crengine uses the font's natural line height, and FreeType includes in it the `lineGap` the font declares. Many Japanese fonts declare a large one: DNP Shuei Mincho declares 1 em, so in vertical text, where koreader-tategumi already widens the spacing, every column takes about twice the usual space. Lowering the line spacing narrows the columns, but the ruby sits in the gap between columns and ends up over the next one. In horizontal text, crengine puts the whole gap above the glyphs, so ruby floats about a third of a character above its base and lines with ruby get taller.

## What it does

For fonts that declare a line gap (others are left alone):

- Vertical text: it sets the line height of the root elements to what crengine would use if the font declared no gap. On a Kindle the result matches a copy of the font with the gap removed, pixel for pixel at the default spacing.
- Horizontal text keeps the font's line spacing, as in stock KOReader, and the ruby text box is shrunk so the ruby sits where it would with a font without a gap (12 px from its base instead of 28 on a Kindle Paperwhite with DNP Shuei Mincho, the same as Noto Sans JP), and lines with ruby keep the same spacing as the others.

The bottom-menu line spacing keeps working, and line heights set by the book still apply.

## Install

Copy the `linegap.koplugin` folder to `koreader/plugins/` and restart KOReader.
