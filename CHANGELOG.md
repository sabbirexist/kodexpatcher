# Changelog

All notable changes to this project are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- APKMirror as the first stock APK source, using [apkmd](https://github.com/tanishqmanuja/apkmirror-downloader). Version selection checks APKMirror first and then APKPure, and each download tries APKMirror before falling back to APKPure (apkeep). Order and availability are set with `apk_sources`; each app maps to APKMirror with `apkmirror_org` and `apkmirror_repo`. New helper `scripts/install-apkmd.sh` and `make apkmd`.
- Multi-architecture builds: `archs` in `config/apps.json` (default `arm64-v8a` and `armeabi-v7a`) produces one APK per app and architecture in every release. The single `arch` key still works.

## [1.0.0] - 2026-12-11

### Added
- Scheduled GitHub Actions pipeline that patches YouTube and YouTube Music with Morphe and publishes signed APKs with checksums.
- Config-driven apps, architecture and release channel (`config/apps.json`), version pinning, per-app patch options.
- Helper scripts for keystore creation, options generation and local builds.
- Stub-based smoke tests, ShellCheck and config validation in CI.
