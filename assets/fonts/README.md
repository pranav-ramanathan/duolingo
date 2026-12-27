# Nunito for Android

[Nunito](https://fonts.google.com/specimen/Nunito) has rounded stroke endings
that distinguish it from [Nunito Sans](https://fonts.google.com/specimen/Nunito+Sans).
This directory contains one upright variable TrueType font,
[Nunito-Variable.ttf](Nunito-Variable.ttf) (276,932 bytes).

## Flutter typography

Use the family name `Nunito` and set a weight explicitly. The file's default
is **200 (ExtraLight)**. [Flutter 3.41 and later](https://docs.flutter.dev/release/breaking-changes/font-weight-variation)
apply `TextStyle.fontWeight` to the variable weight axis. For earlier versions,
also set the matching `FontVariation.weight(...)` in `fontVariations`.

| Role | Font size | Line height | Weight |
| --- | ---: | ---: | ---: |
| Lesson title | 26 | 34 | 900 |
| Prompt | 21 | 28 | 800 |
| Answer choice | 18 | 25 | 700 |
| Explanation | 17 | 24 | 600 |
| Primary action | 15 | 20 | 900 |
| Progress label | 14 | 20 | 800 |

Sizes are logical pixels before text scaling. For Flutter's `TextStyle.height`,
divide line height by font size. Allow wrapping and leave room above capitals
for stacked accents. The font covers extended Latin, Vietnamese and Cyrillic.
Keep system fallback available for other scripts, including Greek, Arabic,
Chinese, Japanese and Korean, and for emoji.

## Source and license

Copyright 2014 The Nunito Project Authors (https://github.com/googlefonts/nunito)

The [SIL Open Font License 1.1](OFL.txt) applies to this font. Include the
complete `OFL.txt` with every app distribution, including the copyright notice.
See the [OFL guidance for mobile apps](https://openfontlicense.org/ofl-faq/).

The [Google Fonts metadata](https://raw.githubusercontent.com/google/fonts/main/ofl/nunito/METADATA.pb)
identifies upstream revision `8c6a9bb9732545b9ed53f29ec5e1ab0ff53c4e6f`.
The [original `Nunito[wght].ttf`](https://raw.githubusercontent.com/googlefonts/nunito/8c6a9bb9732545b9ed53f29ec5e1ab0ff53c4e6f/fonts/variable/Nunito%5Bwght%5D.ttf)
was renamed locally without changing its contents. The local copy of the
[upstream license](https://raw.githubusercontent.com/googlefonts/nunito/8c6a9bb9732545b9ed53f29ec5e1ab0ff53c4e6f/OFL.txt)
omits one trailing space after `embedded,` on line 21. To restore these files,
download the pinned sources, use the local filenames and remove that space.
Verify both SHA-256 hashes from the project root.

```sh
shasum -a 256 -c - <<'SHA256'
bb55a5ca5c2042335b3991af27c4d0705d0ef41cac6164ac737fd8f2a1e85207  assets/fonts/Nunito-Variable.ttf
ee9491ad3ea5d390878695bd6cce49beb3cacd5c4312f8ab574b541e9f7afa21  assets/fonts/OFL.txt
SHA256
```

FontTools reports version 3.602, 1,103 glyphs and 938 Unicode mappings.
The sole axis, `wght`, spans 200–1000. Named weights run from 200 through
900 in steps of 100. HarfBuzz shaped both composed and decomposed samples
including “¿Dónde está el pingüino?”, “Zażółć gęślą jaźń”, “tiếng Việt”
and “Україна” without missing glyphs.
