# Configuration

## `config/apps.json`

### Top-level fields

| Field | Required | Default | Description |
| --- | --- | --- | --- |
| `archs` | yes | none | List of CPU architectures to build, e.g. `["arm64-v8a", "armeabi-v7a"]`. Each app is built once per entry, with other native libraries stripped, and every APK is attached to the release as `<id>-<version>-<arch>.apk`. Allowed values: `arm64-v8a` (most phones), `armeabi-v7a` (older 32-bit), `x86`, `x86_64`. |
| `arch` | no | none | Legacy single-architecture form. Used only when `archs` is absent. |
| `channel` | no | `stable` | `stable` follows normal Morphe releases; `dev` follows the newest release including pre-releases. |
| `release_prefix` | no | `patches-` | Prefix of the release tag in this repo; the Morphe patches tag is appended. |
| `sources.cli_repo` | yes | none | GitHub repo providing the Morphe CLI jar (`owner/repo`). |
| `sources.patches_repo` | yes | none | GitHub repo providing the patches `.mpp`. |
| `apps` | yes | none | List of apps to build. |

### Per-app fields

| Field | Required | Description |
| --- | --- | --- |
| `id` | yes | Short lowercase name used in file names, `PINS` and `make build APP=...`. |
| `name` | yes | Display name for logs and release notes. |
| `package` | yes | Android package name. |
| `apkmirror_org` | yes | Organisation in the app's APKMirror URL, e.g. `google-inc` for `apkmirror.com/apk/google-inc/youtube/`. |
| `apkmirror_repo` | yes | App slug in that URL, e.g. `youtube` or `youtube-music`. |
| `enabled` | no | `false` skips the app (default `true`). |
| `version` | no | `auto` asks the patches for the supported version; or give an exact version to pin. |
| `version_regex` | when `auto` | Extended regex (as used by `grep -E`) that extracts the first version from `list-versions` output. |
| `options_file` | no | Path (from the repo root) to a Morphe options JSON. Used only if the file exists. |
| `extra_args` | no | Extra arguments passed to `morphe patch`, for example `["--bytecode-mode", "FULL"]`. |

Check your edits with `python3 scripts/config.py validate` (also run by CI).

## How stock APKs are fetched

`scripts/apk-mirror.py` downloads stock APKs from APKMirror with `curl` (browser User-Agent, cookie jar, retries), the same approach as [j-hc/revanced-magisk-module](https://github.com/j-hc/revanced-magisk-module).

- **Version choice (`version: auto`):** the patches list their supported versions, newest first. The first one with an APKMirror release page (`/apk/<org>/<repo>/<repo>-<version>-release/`) is used. A pinned version (`PINS` or `version`) skips this check.
- **Variant choice:** per architecture, the first APK variant that matches the architecture, or is universal, with `nodpi`/`anydpi`. Bundles (APKM) are not used.
- **Failures:** each request is retried 3 times. If APKMirror blocks the request (Cloudflare) or the version does not exist, the build stops with a clear message.

## Environment variables

| Variable | Used by | Description |
| --- | --- | --- |
| `PINS` | `build.sh` | Comma-separated `id=version` pairs. Beats the `version` field. In Actions it comes from the workflow input `pins` or the repo variable `PINS`. |
| `FORCE` | `resolve-rel.sh`, `publish-gh.sh` | `true` rebuilds and replaces the release for the current patches version. |
| `CHANNEL` | all | `stable` or `dev`; overrides the config. |
| `KEYSTORE_FILE` | `patch-apk.sh` | Path to the PKCS12/JKS/BKS keystore. **Required in CI.** |
| `KEYSTORE_PASSWORD` | `patch-apk.sh` | Keystore password (also used for the key entry). |
| `KEY_ALIAS` | `patch-apk.sh` | Key alias; defaults to `morphe`. |
| `CONFIG_FILE` | all | Alternative config path. |
| `WORK_DIR`, `DIST_DIR` | all | Scratch (`.work`) and output (`dist`) directories. |
| `RETRY_DELAY` | fetch scripts | Seconds between retries (also scales the waits in `apk-mirror.py`). |

## Repository secrets and variables

| Name | Kind | Purpose |
| --- | --- | --- |
| `KEYSTORE_BASE64` | secret | Base64 of the keystore file. |
| `KEYSTORE_PASSWORD` | secret | Its password. |
| `KEY_ALIAS` | secret (optional) | Only if you did not use `morphe`. |
| `PINS` | variable (optional) | Permanent version pins. |

## Patch options

Morphe patches have toggles and settings (for example which patches are enabled). To manage them:

```bash
make options APP=youtube
```

This writes `config/options/youtube.json` from the current patches bundle. Edit it (set `"enabled": false` on patches you don't want, adjust option values), commit it, and the next build uses it. Re-running the command later merges new patches into the file and keeps your settings.

## Release channels

`stable` is the default and the safe choice. `dev` tracks pre-releases, which gain support for new app versions sooner but may be less stable. Dev builds are published as GitHub pre-releases.
