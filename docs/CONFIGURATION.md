# Configuration

## `config/apps.json`

### Top-level fields

| Field | Required | Default | Description |
| --- | --- | --- | --- |
| `archs` | yes | none | List of CPU architectures to build, e.g. `["arm64-v8a", "armeabi-v7a"]`. Each app is built once per entry, with other native libraries stripped, and every APK is attached to the release as `<id>-<version>-<arch>.apk`. Allowed values: `arm64-v8a` (most phones), `armeabi-v7a` (older 32-bit), `x86`, `x86_64`. |
| `arch` | no | none | Legacy single-architecture form. Used only when `archs` is absent. |
| `channel` | no | `stable` | `stable` follows normal Morphe releases; `dev` follows the newest release including pre-releases. |
| `release_prefix` | no | `patches-` | Prefix of the release tag in this repo; the Morphe patches tag is appended. |
| `apk_sources` | no | `["apkmirror", "apkpure"]` | Where stock APKs come from, in the order they are tried. `apkmirror` uses [apkmd](https://github.com/tanishqmanuja/apkmirror-downloader); `apkpure` uses apkeep. Use one entry to restrict to a single source. |
| `sources.cli_repo` | yes | none | GitHub repo providing the Morphe CLI jar (`owner/repo`). |
| `sources.patches_repo` | yes | none | GitHub repo providing the patches `.mpp`. |
| `apps` | yes | none | List of apps to build. |

### Per-app fields

| Field | Required | Description |
| --- | --- | --- |
| `id` | yes | Short lowercase name used in file names, `PINS` and `make build APP=...`. |
| `name` | yes | Display name for logs and release notes. |
| `package` | yes | Android package name. |
| `apkmirror_org` | no | APKMirror organisation in the app's URL, e.g. `google-inc` for `apkmirror.com/apk/google-inc/youtube/`. Set together with `apkmirror_repo`; without both, the app skips APKMirror. |
| `apkmirror_repo` | no | APKMirror app slug, e.g. `youtube` or `youtube-music`. |
| `enabled` | no | `false` skips the app (default `true`). |
| `version` | no | `auto` asks the patches for the supported version; or give an exact version to pin. |
| `version_regex` | when `auto` | Extended regex (as used by `grep -E`) that extracts the first version from `list-versions` output. |
| `options_file` | no | Path (from the repo root) to a Morphe options JSON. Used only if the file exists. |
| `extra_args` | no | Extra arguments passed to `morphe patch`, for example `["--bytecode-mode", "FULL"]`. |

Check your edits with `python3 scripts/config.py validate` (also run by CI).

## Stock APK sources

For every app and architecture the build tries each entry of `apk_sources` in order and uses the first valid download:

1. **APKMirror** (`apkmd download <org> <repo> --version <v> --arch <arch> --type apk --dpi nodpi`). apkmd picks the variant matching the architecture and falls back to the universal variant when none matches.
2. **APKPure** (`apkeep`), exactly as before, including its retry without the architecture filter.

A source is skipped if its tool is missing, and a download counts as failed when no valid archive appears (apkmd reports failures only in its output, not through its exit code). Failures are retried 3 times before the next source is tried.

**Version choice** follows the same order. `list-versions` gives the versions the patches support, newest first. The first one that APKMirror has (checked with a request to its release page, because apkmd has no listing command) or that APKPure lists is used. The same version is then built for every architecture. A pinned version (`PINS` or `version`) skips this check and goes straight to the download fallback chain.

> APKMirror sits behind Cloudflare and apkmd's own README warns that downloads can fail at random. The APKPure fallback exists for that reason.

## Environment variables

| Variable | Used by | Description |
| --- | --- | --- |
| `PINS` | `build.sh` | Comma-separated `id=version` pairs. Beats the `version` field. In Actions it comes from the workflow input `pins` or the repo variable `PINS`. |
| `FORCE` | `resolve-release.sh`, `publish.sh` | `true` rebuilds and replaces the release for the current patches version. |
| `CHANNEL` | all | `stable` or `dev`; overrides the config. |
| `KEYSTORE_FILE` | `patch-app.sh` | Path to the PKCS12/JKS/BKS keystore. **Required in CI.** |
| `KEYSTORE_PASSWORD` | `patch-app.sh` | Keystore password (also used for the key entry). |
| `KEY_ALIAS` | `patch-app.sh` | Key alias; defaults to `morphe`. |
| `CONFIG_FILE` | all | Alternative config path. |
| `WORK_DIR`, `DIST_DIR` | all | Scratch (`.work`) and output (`dist`) directories. |
| `RETRY_DELAY` | fetch scripts | Seconds between download retries. |
| `APKMD_VERSION` | `install-apkmd.sh` | Pin the apkmd release (default: latest). |
| `APKMD_BIN_DIR` | `install-apkmd.sh` | Where to install apkmd (default `~/.local/bin`). |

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
