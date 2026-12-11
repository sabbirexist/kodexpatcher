#!/usr/bin/env python3
"""Read and validate config/apps.json for the shell scripts (standard library only)."""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]*$")
ARCHS = {"arm64-v8a", "armeabi-v7a", "x86", "x86_64"}
REPO_RE = re.compile(r"^[\w.-]+/[\w.-]+$")
SLUG_RE = re.compile(r"^[a-z0-9][a-z0-9-]*$")  # APKMirror org/repo path segments
APK_SOURCES = ("apkmirror", "apkpure")


def load(path: str) -> dict[str, Any]:
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except FileNotFoundError:
        sys.exit(f"config not found: {path}")
    except json.JSONDecodeError as exc:
        sys.exit(f"invalid JSON in {path}: {exc}")


def emit(value: Any) -> None:
    """Print a value the way shell scripts want it: bools lowercase, lists one per line."""
    if value is None:
        return
    if isinstance(value, bool):
        print("true" if value else "false")
    elif isinstance(value, list):
        for item in value:
            print(item)
    else:
        print(value)


def cmd_get(cfg: dict[str, Any], args: argparse.Namespace) -> int:
    node: Any = cfg
    for key in args.path.split("."):
        if isinstance(node, dict) and key in node:
            node = node[key]
        elif args.default is not None:
            print(args.default)
            return 0
        else:
            print(f"missing config key: {args.path}", file=sys.stderr)
            return 1
    emit(node)
    return 0


def cmd_apps(cfg: dict[str, Any], _args: argparse.Namespace) -> int:
    for app in cfg.get("apps", []):
        if app.get("enabled", True) is not False:
            print(app["id"])
    return 0


def cmd_archs(cfg: dict[str, Any], _args: argparse.Namespace) -> int:
    """List target architectures: 'archs' if set, otherwise the single 'arch'."""
    archs = cfg.get("archs")
    if archs is None and cfg.get("arch"):
        archs = [cfg["arch"]]
    for arch in archs or []:
        print(arch)
    return 0


def cmd_apk_sources(cfg: dict[str, Any], _args: argparse.Namespace) -> int:
    """List stock APK sources in the order they are tried (default: APKMirror, then APKPure)."""
    for source in cfg.get("apk_sources", list(APK_SOURCES)):
        print(source)
    return 0


def cmd_app(cfg: dict[str, Any], args: argparse.Namespace) -> int:
    for app in cfg.get("apps", []):
        if app.get("id") == args.id:
            emit(app.get(args.field))
            return 0
    print(f"unknown app id: {args.id}", file=sys.stderr)
    return 2


def cmd_validate(cfg: dict[str, Any], _args: argparse.Namespace) -> int:
    errors: list[str] = []

    if cfg.get("channel", "stable") not in ("stable", "dev"):
        errors.append("channel must be 'stable' or 'dev'")
    archs = cfg.get("archs", [cfg["arch"]] if "arch" in cfg else None)
    if (
        not isinstance(archs, list)
        or not archs
        or not all(isinstance(a, str) and a in ARCHS for a in archs)
        or len(set(archs)) != len(archs)
    ):
        errors.append(f"archs must be a non-empty list of unique values from {sorted(ARCHS)}")

    apk_sources = cfg.get("apk_sources", list(APK_SOURCES))
    if (
        not isinstance(apk_sources, list)
        or not apk_sources
        or not all(isinstance(x, str) and x in APK_SOURCES for x in apk_sources)
        or len(set(apk_sources)) != len(apk_sources)
    ):
        errors.append(f"apk_sources must be a non-empty list of unique values from {list(APK_SOURCES)}")

    sources = cfg.get("sources", {})
    for key in ("cli_repo", "patches_repo"):
        value = sources.get(key)
        if not isinstance(value, str) or not REPO_RE.match(value):
            errors.append(f"sources.{key} must look like 'owner/repo'")

    apps = cfg.get("apps")
    if not isinstance(apps, list) or not apps:
        errors.append("apps must be a non-empty list")
        apps = []

    seen: set[str] = set()
    for index, app in enumerate(apps):
        where = f"apps[{index}]"
        for key in ("id", "name", "package"):
            if not isinstance(app.get(key), str) or not app[key]:
                errors.append(f"{where}: '{key}' is required")
        app_id = app.get("id", "")
        if app_id and not ID_RE.match(app_id):
            errors.append(f"{where}: id '{app_id}' must be lowercase letters, digits and dashes")
        if app_id in seen:
            errors.append(f"{where}: duplicate id '{app_id}'")
        seen.add(app_id)

        if app.get("version", "auto") == "auto":
            regex = app.get("version_regex")
            if not regex:
                errors.append(f"{where}: 'version_regex' is required when version is 'auto'")
            else:
                try:
                    re.compile(regex)
                except re.error as exc:
                    errors.append(f"{where}: version_regex does not compile: {exc}")

        extra = app.get("extra_args", [])
        if not isinstance(extra, list) or not all(isinstance(x, str) for x in extra):
            errors.append(f"{where}: extra_args must be a list of strings")

        mirror = [app.get("apkmirror_org"), app.get("apkmirror_repo")]
        if any(m is not None for m in mirror):
            if not all(isinstance(m, str) and SLUG_RE.match(m) for m in mirror):
                errors.append(
                    f"{where}: apkmirror_org and apkmirror_repo must both be set, "
                    "as lowercase letters, digits and dashes (e.g. google-inc / youtube)"
                )

        options = app.get("options_file")
        if options is not None and (not isinstance(options, str) or options.startswith("/")):
            errors.append(f"{where}: options_file must be a path relative to the repo root")

    if errors:
        for line in errors:
            print(f"config error: {line}", file=sys.stderr)
        return 1
    print("config OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--file", default="config/apps.json", help="path to apps.json")
    sub = parser.add_subparsers(dest="command", required=True)

    p_get = sub.add_parser("get", help="print a top-level or dotted key, e.g. sources.cli_repo")
    p_get.add_argument("path")
    p_get.add_argument("--default")
    p_get.set_defaults(func=cmd_get)

    p_apps = sub.add_parser("apps", help="list enabled app ids")
    p_apps.set_defaults(func=cmd_apps)

    p_archs = sub.add_parser("archs", help="list target architectures")
    p_archs.set_defaults(func=cmd_archs)

    p_src = sub.add_parser("apk-sources", help="list stock APK sources in the order they are tried")
    p_src.set_defaults(func=cmd_apk_sources)

    p_app = sub.add_parser("app", help="print one field of one app")
    p_app.add_argument("id")
    p_app.add_argument("field")
    p_app.set_defaults(func=cmd_app)

    p_val = sub.add_parser("validate", help="check the config for mistakes")
    p_val.set_defaults(func=cmd_validate)

    args = parser.parse_args()
    return args.func(load(args.file), args)


if __name__ == "__main__":
    sys.exit(main())
