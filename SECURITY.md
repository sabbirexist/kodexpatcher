# Security policy

## Supported versions

Only the latest commit on `main` is supported.

## Reporting a vulnerability

Please report vulnerabilities privately through **Security > Report a vulnerability** on this repository (GitHub private vulnerability reporting) instead of opening a public issue.

In scope: leaking or mishandling of signing keys and secrets, workflow injection, and weaknesses in how stock APKs or Morphe artifacts are fetched and verified.

## Handling secrets

- `release.p12` and its password must never be committed. `.gitignore` excludes common keystore extensions.
- The workflow decodes the key into `$RUNNER_TEMP` and deletes it at the end of every run.
- If a key may have leaked, generate a new one with `scripts/gen-keystore.sh`; users will need to reinstall once.

## Supply chain notes

- Morphe CLI and patches are downloaded from the repositories in `config/apps.json`. Review them before trusting new sources.
- Stock APKs come from APKMirror via apkmd first and from APKPure via apkeep as a fallback. They are checked only for archive integrity, not against Google's signing certificate.
- apkmd is downloaded at build time from its latest GitHub release (or npm). Set `APKMD_VERSION` to pin it.
- Pin GitHub Actions to full commit SHAs if you need stricter guarantees; Dependabot keeps them updated.
