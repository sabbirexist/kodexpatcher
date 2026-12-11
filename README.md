<div align="center">

<a id="top"></a>

<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=500&size=17&pause=1800&color=FF0000&center=true&vCenter=true&width=520&height=30&lines=Auto-patched+YouTube+%26+YouTube+Music;Built+by+Kodex;Signed+APKs%2C+always+up+to+date" alt="Kodex Patcher" width="100%">

# Kodex Patcher

### Auto-patched YouTube and YouTube Music, built by Kodex

[![Build](https://github.com/sabbirexist/kodexpatcher/actions/workflows/build.yml/badge.svg)](https://github.com/sabbirexist/kodexpatcher/actions/workflows/build.yml)
[![CI](https://github.com/sabbirexist/kodexpatcher/actions/workflows/ci.yml/badge.svg)](https://github.com/sabbirexist/kodexpatcher/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

![Android](https://img.shields.io/badge/Android-arm64--v8a_%7C_armeabi--v7a-3DDC84?style=flat-square&logo=android&logoColor=white)
![Java](https://img.shields.io/badge/Java-21-orange?style=flat-square&logo=openjdk&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-4.4+-4EAA25?style=flat-square&logo=gnubash&logoColor=white)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python&logoColor=white)

[![Download latest](https://img.shields.io/badge/Download-Latest_Release-red?style=for-the-badge&logo=github)](https://github.com/sabbirexist/kodexpatcher/releases/latest)

[Overview](#overview) &nbsp;•&nbsp; [Download](#download) &nbsp;•&nbsp; [Install](#installation) &nbsp;•&nbsp; [Verify](#verify-your-download) &nbsp;•&nbsp; [How it works](#how-it-works) &nbsp;•&nbsp; [Build your own](#build-your-own) &nbsp;•&nbsp; [FAQ](#faq) &nbsp;•&nbsp; [Disclaimer](#disclaimer)

</div>

---

> [!IMPORTANT]
> Unofficial project. Not affiliated with Google or Morphe. Please read the [disclaimer](#disclaimer) before use.

## Overview

Kodex Patcher is an automated pipeline that patches **YouTube** and **YouTube Music** with [Morphe](https://morphe.software) and publishes signed, ready-to-install APKs to GitHub Releases. When Morphe ships new patches, a fresh build is produced automatically, so the latest release is always current.

## Download

<div align="center">

| App | Included patches | arm64-v8a (64-bit) | armeabi-v7a (32-bit) |
|:---:|:---|:---:|:---:|
| **YouTube** | Ad hiding, SponsorBlock, background playback | [**Get APK**](https://github.com/sabbirexist/kodexpatcher/releases/latest) | [**Get APK**](https://github.com/sabbirexist/kodexpatcher/releases/latest) |
| **YouTube Music** | Ad hiding, SponsorBlock, background playback | [**Get APK**](https://github.com/sabbirexist/kodexpatcher/releases/latest) | [**Get APK**](https://github.com/sabbirexist/kodexpatcher/releases/latest) |

</div>

> [!NOTE]
> Most modern Android phones are **arm64-v8a**. Choose **armeabi-v7a** only for older 32-bit devices. Not sure which you have? Check your device info in Settings, or use an app like CPU-Z. File names end with the architecture, for example `youtube-<version>-arm64-v8a.apk`.

## Features

<table>
<tr>
<td width="50%" valign="top">

**Always up to date**<br>
New Morphe patches are checked every 6 hours, and a release is built as soon as one lands.

</td>
<td width="50%" valign="top">

**Compatible versions**<br>
Each build uses the newest app version that the patches support, for both 64-bit and 32-bit devices.

</td>
</tr>
<tr>
<td valign="top">

**Seamless updates**<br>
Every release is signed with the same key, so new builds install over old ones and keep your data.

</td>
<td valign="top">

**Verifiable downloads**<br>
Each release includes a `SHA256SUMS` file to confirm your download is intact.

</td>
</tr>
<tr>
<td valign="top">

**Transparent builds**<br>
Everything is built in the open on GitHub Actions, with logs kept as artifacts.

</td>
<td valign="top">

**Open and portable**<br>
The scripts that run in CI also run on your own machine.

</td>
</tr>
</table>

## Installation

| Step | What to do |
|:---:|:---|
| **1** | On non-rooted devices, install **ReVanced GmsCore** or **Morphe MicroG-RE**. Patched apps need it to sign in to your Google account. |
| **2** | Download the APK for your app from the [latest release](https://github.com/sabbirexist/kodexpatcher/releases/latest). |
| **3** | Open the file and allow installation from your browser or file manager when Android asks. |
| **4** | Launch the app and sign in. |

> [!TIP]
> Updating? Just install the new APK over the old one. Releases share one signing key, so no uninstall is needed.

More help: [install guide](docs/SETUP.md#installing-on-your-phone) · [troubleshooting](docs/TROUBLESHOOTING.md)

## Verify your download

Each release ships a `SHA256SUMS` file. Put it next to the APK and run:

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

A line ending in `OK` means the file matches what was built.

## How it works

```mermaid
flowchart LR
  A([Schedule / Manual]) --> B{New patches?}
  B -- no --> Z([Exit])
  B -- yes --> C[Morphe CLI + patches]
  C --> D[Select app version]
  D --> E[Fetch stock APK<br/>APKMirror, then APKPure]
  E --> F[Patch and sign]
  F --> G([GitHub release])
```

| Stage | What happens |
|:--|:--|
| **Check** | A scheduled workflow looks for new Morphe patches and exits if there are none. |
| **Prepare** | It fetches the Morphe CLI and patches, then picks the first supported app version that APKMirror or APKPure offers. |
| **Build** | The stock APK is downloaded from APKMirror (apkmd), falling back to APKPure (apkeep), then patched and signed with the project key. |
| **Publish** | The signed APK and its checksums are attached to a GitHub release. |

## Build your own

Want your own copy or a different patch set? Fork the repository and follow the [setup guide](docs/SETUP.md).

> [!NOTE]
> You need a GitHub account, the [GitHub CLI](https://cli.github.com) (`gh auth login`) and a JDK for the keystore step.

```bash
# 1. Create your repository from this one
gh repo fork sabbirexist/kodexpatcher --clone && cd kodexpatcher

# 2. Create the signing key and upload Actions secrets (one time)
./scripts/gen-keystore.sh --upload

# 3. Run the first build
gh workflow run build.yml
```

> [!WARNING]
> Back up `release.p12` and its password. Without them, installed builds can't be updated.

<details>
<summary><b>Local builds</b></summary>
<br>

Requires bash 4.4+, Java 21, Python 3, `curl`, `gh` (logged in), `unzip`, apkmd (`make apkmd`) and apkeep (`make apkeep`). Either downloader alone is enough if you set `apk_sources` to match.

```bash
export KEYSTORE_FILE=./release.p12 KEYSTORE_PASSWORD='your-password'
make build               # all enabled apps -> dist/
make build APP=youtube   # one app
make help                # all targets
```

Without `KEYSTORE_FILE`, builds fall back to Morphe's throwaway key, which isn't suitable for distribution.

</details>

### Configuration

Everything lives in [`config/apps.json`](config/apps.json).

| Goal | How |
|:--|:--|
| Pin a stock version | Run the workflow with `pins` = `youtube=<version>`, or set the `PINS` variable |
| Choose stock APK sources | `"apk_sources": ["apkmirror", "apkpure"]` (tried in order) |
| Choose architectures | `"archs": ["arm64-v8a", "armeabi-v7a"]` |
| Follow dev builds | `"channel": "dev"` |
| Choose patches | `make options APP=youtube`, edit the JSON, commit |
| Skip an app | `"enabled": false` |

Full reference: [docs/CONFIGURATION.md](docs/CONFIGURATION.md)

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
│   ├── fetch-apk.sh        downloads the stock APK (APKMirror, then APKPure)
│   ├── install-apkmd.sh    installs apkmd
│   ├── patch-app.sh        patches and signs
│   └── publish.sh          creates the release
└── tests/            offline smoke tests
```

</details>

## FAQ

<details>
<summary><b>Do I need to uninstall the original YouTube first?</b></summary>
<br>

Patched builds use a different package name, so they install alongside the original. You can keep both or remove the stock app.

</details>

<details>
<summary><b>Why can't I sign in?</b></summary>
<br>

On non-rooted devices, sign-in requires **ReVanced GmsCore** or **Morphe MicroG-RE** to be installed. See [troubleshooting](docs/TROUBLESHOOTING.md).

</details>

<details>
<summary><b>How do I get updates?</b></summary>
<br>

Watch the repository (Releases only) to get notified, then install each new APK over the old one.

</details>

<details>
<summary><b>The app says it isn't compatible with my device.</b></summary>
<br>

Download the other build. Releases include both **arm64-v8a** (most modern phones) and **armeabi-v7a** (older 32-bit devices), and the architecture is at the end of each file name.

</details>

## Disclaimer

> [!CAUTION]
> This project is unofficial and provided as is, without warranty. Use it at your own risk.

| Topic | Details |
|:--|:--|
| **Scope** | This repository contains build tooling and published builds only. It includes no Google or Morphe source code. |
| **Terms and law** | Patched proprietary apps may violate the original apps' terms of service or local law. You are responsible for how you use them. |
| **Stock APKs** | Original APKs come from third-party mirrors (APKMirror, then APKPure) and are not signature-checked by this project. apkmd is not affiliated with APKMirror. |

## License

Code is released under the [MIT License](LICENSE). Morphe is licensed separately under GPL-3.0 and is downloaded at build time. Product names belong to their respective owners.

---

<div align="center">

[Contributing](CONTRIBUTING.md) &nbsp;•&nbsp; [Security](SECURITY.md) &nbsp;•&nbsp; [Changelog](CHANGELOG.md) &nbsp;•&nbsp; [Back to top](#top)

</div>
