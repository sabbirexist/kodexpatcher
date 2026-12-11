# Changelog

All notable changes to this project are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed
- Stock APKs now come from APKMirror, downloaded by the new `scripts/apkmirror.py` (curl with a browser User-Agent, cookie jar and retries, following j-hc/revanced-magisk-module). apkeep and APKPure are removed, so `scripts/install-apkeep.sh` and `make apkeep` are gone. Each app now needs `apkmirror_org` and `apkmirror_repo` in `config/apps.json`.

### Added
- Multi-architecture builds: `archs` in `config/apps.json` (default `arm64-v8a` and `armeabi-v7a`) produces one APK per app and architecture in every release. The single `arch` key still works.

## [1.0.0] - 2026-12-11

### Added
- Scheduled GitHub Actions pipeline that patches YouTube and YouTube Music with Morphe and publishes signed APKs with checksums.
- Config-driven apps, architecture and release channel (`config/apps.json`), version pinning, per-app patch options.
- Helper scripts for keystore creation, options generation and local builds.
- Stub-based smoke tests, ShellCheck and config validation in CI.
