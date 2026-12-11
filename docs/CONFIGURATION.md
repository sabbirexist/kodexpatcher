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
| `enabled` | no | `false` skips the app (default `true`). |
| `version` | no | `auto` asks the patches for the supported version; or give an exact version to pin. |
| `version_regex` | when `auto` | Extended regex (as used by `grep -E`) that extracts the first version from `list-versions` output. |
| `options_file` | no | Path (from the repo root) to a Morphe options JSON. Used only if the file exists. |
| `extra_args` | no | Extra arguments passed to `morphe patch`, for example `["--bytecode-mode", "FULL"]`. |

Check your edits with `python3 scripts/config.py validate` (also run by CI).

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
