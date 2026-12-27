# Host verification

From the repository root with Node.js (tested on 22) and uv installed, run

```sh
uv run --no-project --python 3.12 --with-requirements verification/visual/requirements.txt ./scripts/verify
```

With Python 3.12+ in an active virtual environment, install the pinned dependency once with
`python -m pip install -r verification/visual/requirements.txt` and run `./scripts/verify`.

The runner checks the pinned pstack files and requires exactly the expected
skill links in both clients. A Node.js test checks that neither client can
expose `setup-pstack` through an alias. The runner then lints the checked-in
Galaxy S24 profile and runs tests for the [visual comparator](visual/README.md),
[layout measurement](layout/README.md), [performance](performance/README.md),
[content](content/README.md), and [audio and release checks](release/README.md).
Missing checks, empty Python suites, and test failures stop the run.

The runner validates the bundled Spanish course and conversations on every run.
It also validates `assets/library/es.json` when that file exists. The episode
tests always run. The audio and release tests use synthetic APKs. Run the
[release checks](release/README.md) separately against a built APK.

Host checks run without an emulator or app build.
The layout tests generate shapes locally and never download screenshots.
Reserve app runs and real measurements for the dedicated `Duolingo_Galaxy_S24` emulator.

## Check a Spanish episode library

From the repository root, pass a UTF-8 JSON file or omit the argument to
check `assets/library/es.json`.

```sh
python3 -B verification/content/episodes.py
python3 -B verification/content/episodes.py path/to/es.json
```

The library needs both `story` and `radio` episodes. Each episode needs a
unique ID, a title, a subtitle, a level of A1, A2, or B1, and at least four
lines with a speaker, text, and translation. At least two lines per episode
must include a question with a prompt, an explanation, three distinct choices,
and an integer answer index from 0 to 2. Choice comparisons ignore case,
normalize Unicode to NFC, and collapse whitespace.

The command prints the episode count on success. It exits with status 1 for
a missing file, invalid JSON, or a validation error. Paths use zero-based
indices. The checks cannot judge translation quality or answer correctness.
