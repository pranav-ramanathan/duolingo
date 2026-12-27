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
Galaxy S24 profile and runs the [visual comparator](visual/README.md),
[layout measurement](layout/README.md) and [performance harness](performance/README.md) tests.
Missing checks, empty Python suites and test failures stop the run.

The host checks use synthetic inputs and run without an emulator or app build.
The layout tests generate shapes locally and never download screenshots.
Reserve app runs and real measurements for the dedicated `Duolingo_Galaxy_S24` emulator.
