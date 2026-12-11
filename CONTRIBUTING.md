# Contributing

Thanks for helping out. This project is small on purpose: a thin, well-tested pipeline around the Morphe CLI.

## Development setup

You need bash 4.4+, Python 3, Java 21, [ShellCheck](https://www.shellcheck.net), and the GitHub CLI for anything that talks to GitHub.

```bash
make lint   # config validation + ShellCheck
make test   # smoke tests with stubbed gh/java/apkeep, no network
```

## Guidelines

- Shell scripts use `set -euo pipefail`, source `scripts/lib.sh`, and must pass `shellcheck -x -S warning`.
- Scripts print data on stdout and logs on stderr, so they compose (`apk=$(scripts/fetch-apk.sh ...)`).
- Pass untrusted values (release tags, inputs) to scripts through `env:`, never by interpolating `${{ }}` into `run:`.
- New behaviour needs a case in `tests/smoke.sh`; new settings need an entry in `docs/CONFIGURATION.md`.
- Add a line under **Unreleased** in `CHANGELOG.md`.
- Keep commits focused, with imperative subjects such as `Add dev channel support`.

## Adding another app

Add an entry to `apps` in `config/apps.json` (see [docs/CONFIGURATION.md](docs/CONFIGURATION.md); include `apkmirror_org` and `apkmirror_repo` from the app's APKMirror URL), run `python3 scripts/config.py validate`, and make sure the Morphe patches actually target that package.

## Reporting problems

Use the issue templates. Patch behaviour belongs to the Morphe project.
