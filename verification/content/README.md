# Spanish content checks

Run from the repository root with Python 3.12 or later. Both commands use
only the standard library.

```sh
python3 -B -m unittest discover -s verification/content -v
python3 -B verification/content/validate.py
```

The tests check the Flutter asset declarations, the bundled Spanish content and
temporary examples. Keep `assets/course/es.json` and
`assets/conversations/es.json` as explicit entries in `pubspec.yaml`. The
validator rejects any other JSON under those two directories. It expects the
course identity `es`, `es-ES`, `Spanish`. Use `--assets PATH` to check another
directory with the same layout.

Exit status 1 indicates a file, schema or content error. Paths use zero-based
indices. The validator counts units, lessons, items, scenes and turns from the
files. Each lesson needs at least three distinct English choices and three
distinct Spanish targets. Optional alternatives cannot duplicate an answer or
count toward that minimum. Reuse across lessons is allowed. Scene titles must
be unique and each turn needs two distinct replies.

The checker flags copied translations, conflicting drink orders and alternatives
that reverse a statement or change its quantity. It compares complete phrases
so that `pan tostado` can mean “toast” and `un café sin leche` can mean “a black
coffee.” Review new translations and acceptable replies for meaning in context.
These checks catch specific mistakes and cannot establish fluency or accuracy.

The separate 360dp report samples up to two long strings per file. Its character
budgets approximate the space available to each field. These warnings suggest
what to review on the phone and never affect the exit status.
