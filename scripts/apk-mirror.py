#!/usr/bin/env python3
"""Fetch stock APKs from APKMirror for the build scripts (standard library + curl only).

The method follows j-hc/revanced-magisk-module (utils.sh): curl with a browser
User-Agent and a cookie jar, walking
  release page -> variant page -> download page -> final file.

Usage:
  apk-mirror.py check    <org> <repo> <version>
  apk-mirror.py download <org> <repo> <version> <arch> <output.apk>

Exit codes: 0 ok, 1 error, 2 blocked by Cloudflare, 3 version not found.
Logs go to stderr. Env: RETRY_DELAY (seconds, default 3) scales the wait between retries.
"""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import tempfile
import time
import zipfile
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urljoin

BASE = "https://www.apkmirror.com"
UA = "Mozilla/5.0 (X11; Linux x86_64; rv:108.0) Gecko/20100101 Firefox/108.0"
UNIVERSAL = {"universal", "noarch"}
DPI_OK = {"nodpi", "anydpi"}
BLOCK_MARKERS = ("Enable JavaScript and cookies to continue", "Just a moment...", "cf-chl")
MARK = "\n__CURL__"

EXIT_ERROR, EXIT_BLOCKED, EXIT_NOT_FOUND = 1, 2, 3


class Blocked(Exception):
    """Cloudflare (or similar) refused the request."""


class NotFound(Exception):
    """The page does not exist on APKMirror."""


def log(msg: str) -> None:
    print(f"[apkmirror] {msg}", file=sys.stderr, flush=True)


# ------------------------------------------------------------------ HTTP via curl
class Client:
    def __init__(self, workdir: Path) -> None:
        self.jar = workdir / "cookies.txt"
        self.delay = float(os.environ.get("RETRY_DELAY", "3"))

    def _curl(self, url: str, out: str | None, referer: str | None) -> tuple[int, str, bytes]:
        cmd = [
            "curl", "-sS", "-L", "--compressed",
            "--connect-timeout", "15", "--max-time", "900" if out else "60",
            "-c", str(self.jar), "-b", str(self.jar),
            "-H", f"User-Agent: {UA}",
            "-H", "Accept-Language: en-US,en;q=0.5",
            "-w", MARK + "%{http_code} %{url_effective}",
        ]
        if referer:
            cmd += ["-e", referer]
        if out:
            cmd += ["-o", out]
        cmd.append(url)
        proc = subprocess.run(cmd, capture_output=True, check=False)
        if proc.returncode != 0:
            raise RuntimeError(f"curl exit {proc.returncode}: {proc.stderr.decode(errors='replace').strip()}")
        body, _, tail = proc.stdout.rpartition(MARK.encode())
        code, _, final = tail.decode().partition(" ")
        return int(code or 0), final.strip(), body

    def get(self, url: str, referer: str | None = None, out: str | None = None, tries: int = 3) -> tuple[str, str]:
        """Return (text, final_url). With out=..., the body goes to that file and text is empty."""
        last = ""
        for attempt in range(1, tries + 1):
            blocked = False
            try:
                status, final, body = self._curl(url, out, referer)
            except RuntimeError as exc:
                last = str(exc)
            else:
                text = "" if out else body.decode("utf-8", errors="replace")
                head = text[:20000]
                if status == 404:
                    raise NotFound(url)
                if status == 200 and not any(m in head for m in BLOCK_MARKERS):
                    return text, final
                blocked = status in (403, 429, 503) or any(m in head for m in BLOCK_MARKERS)
                last = f"HTTP {status}" + (" (Cloudflare challenge)" if blocked else "")
            log(f"{url}: {last} (attempt {attempt}/{tries})")
            if attempt < tries:
                time.sleep(self.delay * attempt)
        if blocked:
            raise Blocked(f"{url}: {last}")
        raise RuntimeError(f"{url}: {last}")


# ------------------------------------------------------------------ HTML parsing
class Rows(HTMLParser):
    """The variants table: one entry per div.table-row.headerFont."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.depth = 0
        self.row_depth: int | None = None
        self.cell_depth: int | None = None
        self.cells: list[str] = []
        self.href: str | None = None
        self.rows: list[dict] = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        cls = (a.get("class") or "").split()
        if tag == "div":
            self.depth += 1
            if self.row_depth is None and "table-row" in cls and "headerFont" in cls:
                self.row_depth = self.depth
                self.cells, self.href = [], None
            elif self.row_depth is not None and self.depth == self.row_depth + 1 and "table-cell" in cls:
                self.cell_depth = self.depth
                self.cells.append("")
        elif tag == "a" and self.row_depth is not None and self.href is None and a.get("href"):
            if len(self.cells) <= 1 and "/apk/" in a["href"]:
                self.href = a["href"]

    def handle_endtag(self, tag):
        if tag != "div":
            return
        if self.cell_depth == self.depth:
            self.cell_depth = None
        if self.row_depth == self.depth:
            self._finish_row()
            self.row_depth = None
        self.depth -= 1

    def handle_data(self, data):
        if self.cell_depth is not None and self.cells:
            self.cells[-1] += " " + data

    def _finish_row(self) -> None:
        cells = [" ".join(c.split()) for c in self.cells]
        if self.href and len(cells) >= 4:
            first = cells[0].upper()
            kind = "BUNDLE" if "BUNDLE" in first else "APK" if "APK" in first else "?"
            self.rows.append(
                {"type": kind, "arch": cells[1], "min_android": cells[2], "dpi": cells[3], "url": urljoin(BASE, self.href)}
            )


class Links(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.links: list[dict] = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            a = dict(attrs)
            if a.get("href"):
                self.links.append({"href": a["href"], "class": (a.get("class") or "").split(), "rel": a.get("rel") or ""})


def parse_rows(html: str) -> list[dict]:
    p = Rows()
    p.feed(html)
    return p.rows


def parse_links(html: str) -> list[dict]:
    p = Links()
    p.feed(html)
    return p.links


# ------------------------------------------------------------------ steps
def release_url(org: str, repo: str, version: str) -> str:
    return f"{BASE}/apk/{org}/{repo}/{repo}-{version.replace('.', '-')}-release/"


def arch_matches(label: str, arch: str) -> bool:
    """True when an APKMirror arch label ("arm64-v8a", "arm64-v8a + armeabi-v7a", "universal") covers arch."""
    tokens = {t.strip() for t in label.split("+")}
    return arch in tokens or bool(tokens & UNIVERSAL)


def pick_variant(rows: list[dict], arch: str) -> dict | None:
    """First APK variant that runs on arch. Never falls back to a variant built for another architecture."""
    for row in rows:
        if row["type"] == "APK" and arch_matches(row["arch"], arch) and row["dpi"] in DPI_OK:
            return row
    return None


def find_download_page(html: str) -> str:
    links = parse_links(html)
    for link in links:
        if "downloadButton" in link["class"]:
            return urljoin(BASE, link["href"])
    for link in links:
        if "btn" in link["class"] and "/download" in link["href"]:
            return urljoin(BASE, link["href"])
    raise RuntimeError("download button not found (APKMirror page layout may have changed)")


def find_file_url(html: str) -> str:
    links = [link for link in parse_links(html) if "nofollow" in link["rel"]]
    for link in links:
        if "download.php" in link["href"] or "/wp-content/" in link["href"]:
            return urljoin(BASE, link["href"])
    if links:
        return urljoin(BASE, links[0]["href"])
    raise RuntimeError("final download link not found (APKMirror page layout may have changed)")


def is_release_page(html: str, final_url: str) -> bool:
    return "-release" in final_url and (bool(parse_rows(html)) or any("downloadButton" in l["class"] for l in parse_links(html)))


def cmd_check(client: Client, org: str, repo: str, version: str) -> int:
    url = release_url(org, repo, version)
    try:
        html, final = client.get(url)
    except NotFound:
        log(f"{repo} {version}: not on APKMirror")
        return EXIT_NOT_FOUND
    if not is_release_page(html, final):
        log(f"{repo} {version}: page exists but is not a release page ({final})")
        return EXIT_NOT_FOUND
    log(f"{repo} {version}: found on APKMirror")
    return 0


def cmd_download(client: Client, org: str, repo: str, version: str, arch: str, out: Path) -> int:
    rel = release_url(org, repo, version)
    try:
        page, final = client.get(rel)
    except NotFound:
        log(f"{repo} {version}: not on APKMirror")
        return EXIT_NOT_FOUND
    rows = parse_rows(page)
    if rows:
        row = pick_variant(rows, arch)
        listing = "; ".join(f"{r['type']} {r['arch']} {r['dpi']}" for r in rows)
        if not row:
            raise RuntimeError(f"no APK variant for {arch} among: {listing}")
        log(f"variants: {listing}")
        log(f"chosen: {row['type']} {row['arch']} {row['dpi']}")
        variant_url = row["url"]
        page, _ = client.get(variant_url, referer=final)
    else:
        log("single-variant release")
        variant_url = final

    dl_page_url = find_download_page(page)
    dl_page, _ = client.get(dl_page_url, referer=variant_url)
    file_url = find_file_url(dl_page)

    out.parent.mkdir(parents=True, exist_ok=True)
    part = out.with_name(out.name + ".part")
    part.unlink(missing_ok=True)
    log(f"downloading {repo} {version} ({arch})")
    client.get(file_url, referer=dl_page_url, out=str(part))
    if not part.exists() or not zipfile.is_zipfile(part):
        part.unlink(missing_ok=True)
        raise RuntimeError("downloaded file is not a valid APK (probably an HTML error page)")
    part.replace(out)
    sha = hashlib.sha256(out.read_bytes()).hexdigest()
    log(f"saved {out.name} ({out.stat().st_size / 1_048_576:.1f} MiB, sha256 {sha[:16]}...)")
    return 0


def main(argv: list[str]) -> int:
    usage = __doc__ or ""
    if len(argv) < 5 or argv[1] not in ("check", "download"):
        print(usage, file=sys.stderr)
        return EXIT_ERROR
    cmd, org, repo, version = argv[1:5]
    with tempfile.TemporaryDirectory() as tmp:
        client = Client(Path(tmp))
        try:
            if cmd == "check":
                return cmd_check(client, org, repo, version)
            if len(argv) != 7:
                print(usage, file=sys.stderr)
                return EXIT_ERROR
            return cmd_download(client, org, repo, version, argv[5], Path(argv[6]))
        except Blocked as exc:
            log(f"blocked by Cloudflare: {exc}")
            return EXIT_BLOCKED
        except NotFound as exc:
            log(f"not found: {exc}")
            return EXIT_NOT_FOUND
        except Exception as exc:  # noqa: BLE001 - report any failure as an exit code for the shell
            log(f"error: {exc}")
            return EXIT_ERROR


if __name__ == "__main__":
    sys.exit(main(sys.argv))
