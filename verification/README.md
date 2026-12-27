# Host verification

From the repository root with Node.js and uv installed, run

```sh
uv run --no-project --python 3.12 --with-requirements verification/visual/requirements.txt ./scripts/verify
```

With Python 3.12+ in an active virtual environment, install the pinned dependency once with
`python -m pip install -r verification/visual/requirements.txt` and run `./scripts/verify`.

The gate checks vendored pstack files and links, lints the checked-in Galaxy S24
profile, then runs the visual comparator and performance harness unit tests.
Missing checks, empty suites and test failures stop the run.

CI never starts an emulator or runs the app. The tests use synthetic inputs.
Reserve app runs and real measurements for the dedicated `Duolingo_Galaxy_S24` emulator.
