<div align="center">

<a id="top"></a>

<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=500&size=17&pause=1800&color=FF0000&center=true&vCenter=true&width=520&height=30&lines=Auto-patched+YouTube+%26+YouTube+Music;Built+by+Kodex;Signed+APKs%2C+always+up+to+date" alt="Kodex Patcher" width="100%">

### Auto-patched YouTube and YouTube Music, built by Kodex

[![Build](https://github.com/sabbirexist/kodexpatcher/actions/workflows/build.yml/badge.svg)](https://github.com/sabbirexist/kodexpatcher/actions/workflows/build.yml)
[![CI](https://github.com/sabbirexist/kodexpatcher/actions/workflows/ci.yml/badge.svg)](https://github.com/sabbirexist/kodexpatcher/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

![Android](https://img.shields.io/badge/Android-arm64--v8a-3DDC84?style=flat-square&logo=android&logoColor=white)
![Java](https://img.shields.io/badge/Java-21-orange?style=flat-square&logo=openjdk&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-4.4+-4EAA25?style=flat-square&logo=gnubash&logoColor=white)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python&logoColor=white)

[![Download latest](https://img.shields.io/badge/Download-Latest_Release-red?style=for-the-badge&logo=github)](https://github.com/sabbirexist/kodexpatcher/releases/latest)

[About](#about) &nbsp;•&nbsp; [Download](#download) &nbsp;•&nbsp; [Installation](#installation) &nbsp;•&nbsp; [How it works](#how-it-works) &nbsp;•&nbsp; [Build your own](#build-your-own) &nbsp;•&nbsp; [Disclaimer](#disclaimer)

</div>

---

> [!IMPORTANT]
> Unofficial project. Not affiliated with Google or Morphe. Please read the [disclaimer](#disclaimer) before use.

## About

Kodex Patcher is an automated pipeline that patches **YouTube** and **YouTube Music** with [Morphe](https://morphe.software) and publishes ready-to-install, signed APKs to GitHub Releases. Whenever Morphe ships new patches, a fresh build is produced automatically, so the latest release is always current.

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

**Always up to date**<br>
New Morphe patches are checked every 6 hours, and a release is built as soon as one lands.

</td>
<td width="50%" valign="top">

**Compatible versions**<br>
Each build uses the newest app version that the patches support.

</td>
</tr>
<tr>
<td valign="top">

**Seamless updates**<br>
Every release is signed with the same key, so new builds install right over old ones without losing your data.

</td>
<td valign="top">

**Verifiable downloads**<br>
Each release includes a `SHA256SUMS` file so you can confirm your download is intact.

</td>
</tr>
<tr>
<td valign="top">

**Transparent builds**<br>
Everything is built in public on GitHub Actions, and build logs are available as artifacts.

</td>
<td valign="top">

**Open and portable**<br>
The same scripts that run in CI can be run on your own machine.

</td>
</tr>
</table>

## Download

Grab the latest APK for YouTube or YouTube Music from the [Releases page](https://github.com/sabbirexist/kodexpatcher/releases/latest). Builds target **arm64-v8a** devices, which covers most modern Android phones.

## Installation

Install **ReVanced GmsCore** or **Morphe MicroG-RE** first if your device isn't rooted, since patched apps need it to sign in to your Google account. Then download the APK from the latest release, open it, and allow installation from your browser or file manager when Android asks.

To check your download, compare its checksum with the `SHA256SUMS` file attached to the release:

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

Having trouble? See the [install guide](docs/SETUP.md#installing-on-your-phone) and [troubleshooting](docs/TROUBLESHOOTING.md).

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

A scheduled workflow checks Morphe for new patches. If there are any, it downloads the Morphe CLI and patches, picks the first supported app version that APKPure offers, patches and signs the APK, and publishes it as a release.

## Build your own

Want to run your own copy or tweak the patch set? Fork the repository and follow the [setup guide](docs/SETUP.md). In short, you create a signing key with `./scripts/gen-keystore.sh --upload`, then trigger the first build with `gh workflow run build.yml`. Keep a backup of your keystore and its password, because without them installed builds can't be updated.

To build locally you need bash 4.4+, Java 21, Python 3, the GitHub CLI, `unzip` and apkeep (`make apkeep`):

```bash
export KEYSTORE_FILE=./release.p12 KEYSTORE_PASSWORD='your-password'
make build               # all enabled apps -> dist/
make build APP=youtube   # one app
make help                # all targets
```

Without `KEYSTORE_FILE`, builds fall back to Morphe's throwaway key, which isn't suitable for distribution.

### Configuration

Everything lives in [`config/apps.json`](config/apps.json). Common changes:

| Goal | How |
|:--|:--|
| Pin a stock version | Run the workflow with `pins` = `youtube=<version>`, or set the `PINS` variable |
| 32-bit devices | `"arch": "armeabi-v7a"` |
| Follow dev builds | `"channel": "dev"` |
| Choose patches | `make options APP=youtube`, edit the JSON, commit |
| Skip an app | `"enabled": false` |

The full reference is in [docs/CONFIGURATION.md](docs/CONFIGURATION.md).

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

This repository contains build tooling and published builds only. It ships no Google or Morphe source code. Patched proprietary apps may violate the terms of service of the original apps or local law, and you are responsible for how you use them. Stock APKs are fetched from a third-party mirror (APKPure) and are not signature-checked. The project is provided as is, without warranty, so use it at your own risk.

## License

Code is released under the [MIT License](LICENSE). Morphe is licensed separately under GPL-3.0 and is downloaded at build time. Product names belong to their respective owners.

---

<div align="center">

[Contributing](CONTRIBUTING.md) &nbsp;•&nbsp; [Security](SECURITY.md) &nbsp;•&nbsp; [Changelog](CHANGELOG.md) &nbsp;•&nbsp; [Back to top](#top)

</div>
