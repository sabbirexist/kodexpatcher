#!/usr/bin/env python3
"""Post the built APKs to a Telegram channel as one album."""
import asyncio
import hashlib
import os
import re
import sys
import time
from datetime import datetime, timezone
from html import escape
from pathlib import Path

NAME_RE = re.compile(
    r"^(?P<app>.+?)-(?P<ver>\d+(?:\.\d+)+)-(?P<arch>arm64-v8a|armeabi-v7a|x86_64|x86)\.apk$"
)
TITLES = {"youtube": "YouTube", "youtube-music": "YouTube Music"}
REQUIRED = ("BOT_TOKEN", "API_ID", "API_HASH", "CHANNEL_ID")


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def build_caption(files, env):
    apps = {}
    for f in files:
        m = NAME_RE.match(f.name)
        if not m:
            continue
        title = TITLES.get(m["app"], m["app"])
        size = f.stat().st_size / 1048576
        apps.setdefault((title, m["ver"]), []).append(f"{m['arch']} · {size:.1f} MB")

    patches = escape(env.get("PATCHES_TAG") or "-")
    cli = escape(env.get("CLI_TAG") or "-")
    built = datetime.now(timezone.utc).strftime("%d %b %Y")

    lines = [f"<b>KODEX PATCHER | {patches}</b>", ""]
    for (title, version), rows in apps.items():
        body = "\n".join(rows)
        lines.append(f"<blockquote><b>{escape(title)}</b> <code>{version}</code>\n{body}</blockquote>")
    lines.append(f"<blockquote>Patches <code>{patches}</code> · CLI <code>{cli}</code>\nBuilt {built}</blockquote>")

    repo, tag = env.get("GITHUB_REPOSITORY"), env.get("RELEASE_TAG")
    if repo and tag:
        lines += ["", f'<a href="https://github.com/{repo}/releases/tag/{tag}">Release page</a>']
    return "\n".join(lines)


def chunks(items):
    """Albums hold 2-10 files; avoid leaving a single file at the end."""
    out = [items[i:i + 10] for i in range(0, len(items), 10)]
    if len(out) > 1 and len(out[-1]) == 1:
        out[-1].insert(0, out[-2].pop())
    return out


async def send(files, caption):
    from pyrogram import Client, enums
    from pyrogram.types import InputMediaDocument

    chat = os.environ["CHANNEL_ID"].strip()
    if chat.lstrip("-").isdigit():
        chat = int(chat)
    md = enums.ParseMode.HTML

    async with Client(
        "publisher",
        api_id=int(os.environ["API_ID"]),
        api_hash=os.environ["API_HASH"],
        bot_token=os.environ["BOT_TOKEN"],
        in_memory=True,
        no_updates=True,
    ) as app:
        groups = chunks(files)
        for index, group in enumerate(groups):
            final = index == len(groups) - 1
            if len(group) == 1:
                await app.send_document(chat, str(group[0]), caption=caption, parse_mode=md)
                continue
            media = [InputMediaDocument(str(f)) for f in group]
            if final:
                media[-1] = InputMediaDocument(str(group[-1]), caption=caption, parse_mode=md)
            await app.send_media_group(chat, media)


def main():
    missing = [k for k in REQUIRED if not os.environ.get(k)]
    if missing:
        print(f"::warning::Telegram publish skipped, missing: {', '.join(missing)}")
        return 0
    files = sorted(Path(os.environ.get("DIST_DIR") or "dist").glob("*.apk"))
    if not files:
        print("::error::No APKs found to publish")
        return 1
    caption = build_caption(files, os.environ)
    attempts = int(os.environ.get("TG_ATTEMPTS") or 3)
    for attempt in range(1, attempts + 1):
        try:
            asyncio.run(send(files, caption))
        except Exception as exc:  # noqa: BLE001 - network and Telegram errors are all retried
            print(f"::warning::Telegram attempt {attempt}/{attempts} failed: {exc!r}")
            if attempt == attempts:
                print("::error::Telegram upload failed. Re-run the Build workflow with 'repost' enabled.")
                return 1
            delay = getattr(exc, "value", None)  # FloodWait carries the required wait
            time.sleep(min(int(delay), 300) if isinstance(delay, int) else float(os.environ.get("TG_DELAY") or 20) * attempt)
        else:
            print(f"Posted {len(files)} APK(s) to Telegram")
            return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
