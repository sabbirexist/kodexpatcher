# Setup

## Prerequisites

- A GitHub account and the [GitHub CLI](https://cli.github.com) (`gh auth login`)
- A JDK (any recent one) for `keytool`, used once to create the signing key
- For local builds: [apkmd](https://github.com/tanishqmanuja/apkmirror-downloader) (`make apkmd`) for APKMirror and apkeep (`make apkeep`) for APKPure. The workflow installs both itself.
- An Android device (arm64-v8a or armeabi-v7a; the default config builds both)

## 1. Create the repository

```bash
git init -b main
git add . && git commit -m "Initial commit"
gh repo create yt-patch-builder --private --source . --push
```

Private is recommended; see the [disclaimer](../README.md#disclaimer).

> If you unpacked this project from a zip on Windows, the scripts may have lost their executable bit. Fix it before committing: `git update-index --chmod=+x scripts/*.sh tests/smoke.sh tests/stubs/*`. The pipeline itself calls scripts through `bash`, so only CI's stub-based tests and running scripts directly (`./scripts/...`) need it.

## 2. Create the signing key

Android only updates an app in place when the new APK is signed with the same key, so create one key and keep it forever.

```bash
./scripts/gen-keystore.sh --upload
```

This creates `release.p12` (git-ignored) and stores two Actions secrets: `KEYSTORE_BASE64` and `KEYSTORE_PASSWORD`. If you chose a custom `KEY_ALIAS` it also stores that.

Prefer to do it by hand?

```bash
./scripts/gen-keystore.sh
base64 < release.p12 | tr -d '\n' | gh secret set KEYSTORE_BASE64
gh secret set KEYSTORE_PASSWORD
```

**Back up `release.p12` somewhere safe and offline.** If you lose it, users must uninstall the app before installing builds signed with a new key.

## 3. Check workflow permissions

The workflow requests `contents: write` itself. If publishing fails with a 403, open **Settings > Actions > General > Workflow permissions** and choose **Read and write permissions**.

## 4. Run the first build

```bash
gh workflow run build.yml
gh run watch
```

Or use **Actions > Build > Run workflow** in the browser. After that, the schedule takes over: every 6 hours it checks for new Morphe patches and builds only when there is one. While idle it uses a minute or so per run.

Releases are tagged `patches-<Morphe patches version>`, for example `patches-v2.0.0`.

## Installing on your phone

1. **Non-root only:** install **ReVanced GmsCore** or **Morphe MicroG-RE** first. The patched apps rely on it for sign-in and playback features.
2. Download the APK for your app from the release (`youtube-*.apk`, `youtube-music-*.apk`) and install it.
3. Optionally verify it against `SHA256SUMS`: `sha256sum -c SHA256SUMS`.
4. If Android reports a conflict, you probably have a build signed with a different key installed. Uninstall it first.

Keeping up to date: install new releases manually, or follow the repository's releases with a tracker such as Obtainium (private repositories need a GitHub token in its settings).

## Changing what gets patched

Generate an options file, edit it, commit it:

```bash
make options APP=youtube
```

See [CONFIGURATION.md](CONFIGURATION.md#patch-options).
