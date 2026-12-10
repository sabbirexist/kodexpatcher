# YT Patch Builder

[![Build](../../actions/workflows/build.yml/badge.svg)](../../actions/workflows/build.yml)
[![CI](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Automated pipeline that patches **YouTube** and **YouTube Music** with [Morphe](https://morphe.software) and publishes signed APKs to GitHub Releases whenever Morphe ships new patches. It runs entirely on GitHub Actions, so there is nothing to host.

> **Unofficial.** Not affiliated with Google or the Morphe project. Read the [disclaimer](#disclaimer) before publishing anything.

## Features

- **Hands-off updates**: checks for new Morphe patches every 6 hours and only builds when something changed.
- **Right app version, automatically**: asks the patches which YouTube / YouTube Music version they target and fetches exactly that stock APK. Pin versions when you need to.
- **Stable signing identity**: every release is signed with your own key, so new builds install over old ones.
- **Verifiable output**: releases ship a `SHA256SUMS` file, and build logs are kept as workflow artifacts.
- **Config-driven**: apps, CPU architecture, release channel (stable or dev) and per-app patch options live in plain JSON.
- **Runs locally too**: the same scripts power `make build`.
- **Tested**: stub-based smoke tests run in CI without network access.

## How it works

```mermaid
flowchart LR
  A[Schedule or manual run] --> B{New Morphe patches?}
  B -- no --> Z[Exit]
  B -- yes --> C[Download Morphe CLI + patches]
  C --> D[Detect supported app version]
  D --> E[Fetch stock APK]
  E --> F[Patch and sign]
  F --> G[Publish GitHub release]
```

## Quick start

You need a GitHub account and the [GitHub CLI](https://cli.github.com) (`gh auth login`), plus a JDK for the keystore step.

```bash
git init -b main && git add . && git commit -m "Initial commit"
gh repo create yt-patch-builder --private --source . --push   # private is recommended, see Disclaimer
./scripts/gen-keystore.sh --upload                            # one-time signing key + Actions secrets
gh workflow run build.yml                                     # first build; later ones run on schedule
```

When the run finishes, your APKs are on the repository's **Releases** page. Full walkthrough: [docs/SETUP.md](docs/SETUP.md).

## Repository layout

```text
.
├── .github/
│   ├── workflows/
│   │   ├── build.yml            # scheduled build + release
│   │   └── ci.yml               # config validation, ShellCheck, smoke tests
│   ├── ISSUE_TEMPLATE/          # bug report form
│   ├── PULL_REQUEST_TEMPLATE.md
│   └── dependabot.yml           # keeps GitHub Actions versions current
├── config/
│   ├── apps.json                # apps, arch, channel, sources
│   └── options/                 # optional per-app Morphe options files
├── docs/
│   ├── SETUP.md                 # step-by-step setup and installing the APKs
│   ├── CONFIGURATION.md         # every setting and environment variable
│   └── TROUBLESHOOTING.md
├── scripts/
│   ├── build.sh                 # orchestrates detect -> fetch -> patch
│   ├── resolve-release.sh       # latest Morphe release + "already built?" check
│   ├── fetch-tools.sh           # Morphe CLI + patches bundle
│   ├── detect-version.sh        # supported app version via list-versions
│   ├── fetch-apk.sh             # stock APK via apkeep
│   ├── patch-app.sh             # patch + sign one APK
│   ├── publish.sh               # GitHub release with checksums
│   ├── gen-keystore.sh          # signing key helper
│   ├── options-create.sh        # generate a patch options file
│   ├── install-apkeep.sh
│   ├── config.py                # config reader/validator used by the scripts
│   └── lib.sh                   # shared helpers
├── tests/                       # smoke tests with stubbed gh/java/apkeep
├── CHANGELOG.md  CONTRIBUTING.md  SECURITY.md  LICENSE  Makefile
```

## Local builds

Requirements: bash 4.4+, Java 21, Python 3, `gh` (logged in), `unzip`, and apkeep (`make apkeep` installs it).

```bash
export KEYSTORE_FILE=./release.p12 KEYSTORE_PASSWORD='your-password'
make build               # all enabled apps -> dist/
make build APP=youtube   # a single app
make help                # all targets
```

Without `KEYSTORE_FILE`, local builds fall back to Morphe's throwaway key and the script warns you; never publish those.

## Configuration

Everything lives in [`config/apps.json`](config/apps.json). Common tweaks:

| Goal | How |
| --- | --- |
| Pin a stock version | Run the workflow with `pins` = `youtube=21.30.216`, or set the repo variable `PINS` |
| 32-bit devices | Set `"arch": "armeabi-v7a"` |
| Follow Morphe dev builds | Set `"channel": "dev"` |
| Choose which patches apply | `make options APP=youtube`, edit the JSON, commit it |
| Skip an app | Set `"enabled": false` on it |

See [docs/CONFIGURATION.md](docs/CONFIGURATION.md) for the full reference.

## Installing the patched apps

Non-root devices need **ReVanced GmsCore** or **Morphe MicroG-RE** installed first, then the APK from the release. Details and update options are in [docs/SETUP.md](docs/SETUP.md#installing-on-your-phone).

## Disclaimer

This repository contains only build tooling. It ships no Google or Morphe code and no APKs; those are produced by your own workflow runs.

- Patched versions of proprietary apps may violate the apps' terms of service or local law. You are responsible for how you use and distribute them.
- Publishing patched Google apps in a **public** repository can lead to takedown notices. Keep the repo **private** unless you know what you are doing.
- Stock APKs come from a third-party mirror (APKPure) and are not signature-checked by this project.
- No warranty. Use at your own risk.

## License

The code in this repository is released under the [MIT License](LICENSE). Morphe (CLI and patches) is licensed separately under GPL-3.0 and is downloaded at build time, not distributed here. All product names belong to their respective owners.
