<div align="center">

<a id="top"></a>

<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=500&size=17&pause=1800&color=FF0000&center=true&vCenter=true&width=520&height=30&lines=Auto-patched+YouTube+%26+YouTube+Music;Built+by+Kodex;Signed+APKs%2C+nothing+to+host" alt="YT Patch Builder" width="100%">

### Auto-patched YouTube and YouTube Music, built by Kodex

[![Build](https://github.com/sabbirexist/kodexpatcher/actions/workflows/build.yml/badge.svg)](https://github.com/sabbirexist/kodexpatcher/actions/workflows/build.yml)
[![CI](https://github.com/sabbirexist/kodexpatcher/actions/workflows/ci.yml/badge.svg)](https://github.com/sabbirexist/kodexpatcher/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

![Android](https://img.shields.io/badge/Android-arm64--v8a-3DDC84?style=flat-square&logo=android&logoColor=white)
![Java](https://img.shields.io/badge/Java-21-orange?style=flat-square&logo=openjdk&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-4.4+-4EAA25?style=flat-square&logo=gnubash&logoColor=white)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python&logoColor=white)

[![Download latest](https://img.shields.io/badge/Download-Latest_Release-red?style=for-the-badge&logo=github)](https://github.com/sabbirexist/kodexpatcher/releases/latest)

[Features](#features) &nbsp;•&nbsp; [How it works](#how-it-works) &nbsp;•&nbsp; [Quick start](#quick-start) &nbsp;•&nbsp; [Configuration](#configuration) &nbsp;•&nbsp; [Install](#installation) &nbsp;•&nbsp; [Disclaimer](#disclaimer)

</div>

---

> [!IMPORTANT]
> Unofficial project. Not affiliated with Google or Morphe. Read the [disclaimer](#disclaimer) before publishing anything.

An automated pipeline that patches **YouTube** and **YouTube Music** with [Morphe](https://morphe.software) and publishes signed APKs to GitHub Releases when Morphe ships new patches. Nothing to host.

<div align="center">

| YouTube | YouTube Music |
|:---:|:---:|
| Ad hiding, SponsorBlock, background playback | Ad hiding, SponsorBlock, background playback |
| [**Download**](https://github.com/sabbirexist/kodexpatcher/releases/latest) | [**Download**](https://github.com/sabbirexist/kodexpatcher/releases/latest) |

</div>

## Features

<table>
<tr>
<td width="50%" valign="top">

**Hands-off updates**<br>
Checks for new Morphe patches every 6 hours and builds only when needed.

</td>
<td width="50%" valign="top">

**Smart version selection**<br>
Picks the first patch-supported version that APKPure actually offers.

</td>
</tr>
<tr>
<td valign="top">

**Stable signing**<br>
Signed with your own key, so new builds install over old ones.

</td>
<td valign="top">

**Verifiable output**<br>
Releases include `SHA256SUMS`; build logs are kept as artifacts.

</td>
</tr>
<tr>
<td valign="top">

**Config-driven**<br>
Apps, architecture, channel and patch options live in JSON.

</td>
<td valign="top">

**Tested and portable**<br>
Offline smoke tests in CI; the same scripts run locally.

</td>
</tr>
</table>

## How it works

```mermaid
flowchart LR
  A([Schedule / Manual]) --> B{New patches?}
  B -- no --> Z([Exit])
  B -- yes --> C[Morphe CLI + patches]
  C --> D[Select app version]
  D --> E[Fetch stock APK]
  E --> F[Patch and sign]
  F --> G([GitHub release])
```

## Quick start

> [!NOTE]
> Requires a GitHub account, the [GitHub CLI](https://cli.github.com) (`gh auth login`) and a JDK for the keystore step.

```bash
# 1. Create a private repository
git init -b main && git add . && git commit -m "Initial commit"
gh repo create yt-patch-builder --private --source . --push

# 2. Create the signing key and upload Actions secrets (one time)
./scripts/gen-keystore.sh --upload

# 3. Run the first build
gh workflow run build.yml
```

APKs appear on the **Releases** page. Full walkthrough: [docs/SETUP.md](docs/SETUP.md).

> [!WARNING]
> Back up `release.p12` and its password. Without them you cannot update installed builds.

## Configuration

Everything lives in [`config/apps.json`](config/apps.json).

| Goal | How |
|:--|:--|
| Pin a stock version | Run the workflow with `pins` = `youtube=<version>`, or set the `PINS` variable |
| 32-bit devices | `"arch": "armeabi-v7a"` |
| Follow dev builds | `"channel": "dev"` |
| Choose patches | `make options APP=youtube`, edit the JSON, commit |
| Skip an app | `"enabled": false` |

Full reference: [docs/CONFIGURATION.md](docs/CONFIGURATION.md)

## Installation

1. Non-root devices: install **ReVanced GmsCore** or **Morphe MicroG-RE**.
2. Download the APK from the [latest release](https://github.com/sabbirexist/kodexpatcher/releases/latest).
3. Open it and allow installation.

More: [install guide](docs/SETUP.md#installing-on-your-phone) · [troubleshooting](docs/TROUBLESHOOTING.md)

## Development

<details>
<summary><b>Local builds</b></summary>
<br>

Requires bash 4.4+, Java 21, Python 3, `gh` (logged in), `unzip` and apkeep (`make apkeep`).

```bash
export KEYSTORE_FILE=./release.p12 KEYSTORE_PASSWORD='your-password'
make build               # all enabled apps -> dist/
make build APP=youtube   # one app
make help                # all targets
```

Without `KEYSTORE_FILE`, builds use Morphe's throwaway key. Never publish those.

</details>

<details>
<summary><b>Repository layout</b></summary>
<br>

```text
.
├── .github/          workflows, templates, Dependabot
├── config/           apps.json and patch options
├── docs/             setup, configuration, troubleshooting
├── scripts/
│   ├── build.sh            orchestrates the build
│   ├── resolve-release.sh  checks for new patches
│   ├── fetch-tools.sh      Morphe CLI and patches
│   ├── detect-version.sh   selects the app version
│   ├── fetch-apk.sh        downloads the stock APK
│   ├── patch-app.sh        patches and signs
│   └── publish.sh          creates the release
└── tests/            offline smoke tests
```

</details>

## Disclaimer

This repository contains only build tooling. It ships no Google or Morphe code and no APKs.

- Patched proprietary apps may violate terms of service or local law. You are responsible for use and distribution.
- Publishing patched Google apps in a public repository can lead to takedowns. Keep it private.
- Stock APKs come from a third-party mirror (APKPure) and are **not** signature-checked.
- No warranty. Use at your own risk.

## License

Code is released under the [MIT License](LICENSE). Morphe is licensed separately under GPL-3.0 and downloaded at build time. Product names belong to their owners.

---

<div align="center">

[Contributing](CONTRIBUTING.md) &nbsp;•&nbsp; [Security](SECURITY.md) &nbsp;•&nbsp; [Changelog](CHANGELOG.md) &nbsp;•&nbsp; [Back to top](#top)

</div>
