# Troubleshooting

The Actions run keeps a `build-logs` artifact for 7 days: the raw `list-versions` output (`versions-*.txt`) and the Morphe CLI output for each app (`*-patch.log`, `*-result.json`).

## Build pipeline

**"Could not detect a YouTube version"**
The output of `list-versions` was not in the shape `version_regex` expects. Open `versions-*.txt` in the build logs, adjust `version_regex` in `config/apps.json`, or pin the version: run the workflow with `pins` set to `youtube=<version>`.

**"Could not download ... from any source"**
Every source in `apk_sources` failed for that version. The log shows why for each one. Common causes: APKMirror blocked the request (Cloudflare), the version was never uploaded there, or APKPure no longer hosts it.

**APKMirror is always skipped**
The log says "apkmirror is unavailable" when `apkmd` or `curl` is missing. Run `make apkmd` (or `bash scripts/install-apkmd.sh`) and make sure `~/.local/bin` is on your `PATH`. The release binary is Linux x64 only; other platforms use the npm package and need Node 18+.

**APKMirror works locally but fails in Actions**
APKMirror may challenge datacenter IPs. The build falls back to APKPure automatically; to see what happened, check the `apkmd` lines in the run log.

**APKPure may not have this version**
APKPure only keeps recent versions. Pin a version that both the patches support (`java -jar morphe-desktop-*-all.jar list-versions --patches patches.mpp -f <package>`) and APKPure still hosts. As a last resort add `"extra_args": ["--force"]` to the app to patch a different version, but expect broken or skipped patches.

**Publishing fails with HTTP 403**
Allow write access: **Settings > Actions > General > Workflow permissions > Read and write**.

**"KEYSTORE_BASE64 secret is missing"**
Run `./scripts/gen-keystore.sh --upload`, or add the secrets manually ([SETUP.md](SETUP.md#2-create-the-signing-key)).

**A patch fails**
Look at `<app>-patch.log`. Things to try via `extra_args` in the config:

- `["--bytecode-mode", "FULL"]` if the app crashes on start or misses classes
- `["--continue-on-error"]` to skip a failing patch (the result may be missing features)

If a patch fails on the latest stable patches, report it to the Morphe project; they own the patches.

**Morphe moved its repositories**
Update `sources.cli_repo` and `sources.patches_repo` in `config/apps.json`.

**Scheduled builds stopped**
GitHub disables scheduled workflows in public repositories after 60 days without repository activity. Re-enable the workflow under the Actions tab, or run it once manually.

## On the device

**"App not installed" / signature conflict**
A build signed with a different key is already installed. Uninstall it (back up app data first), then install the new APK. Keep your keystore safe so this only happens once.

**Sign-in fails or playback features are missing**
Non-root builds need ReVanced GmsCore or Morphe MicroG-RE installed and allowed to run in the background.

**Crashes on launch**
Rebuild with `"extra_args": ["--bytecode-mode", "FULL"]`, or pin an older supported app version.

## Still stuck?

Open an issue using the bug report template and include the failing run URL. Never paste keystores, passwords or tokens.
