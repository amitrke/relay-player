#!/usr/bin/env python3
"""Search a line's live channels by name, from outside the app.

Why: What's on found "Comedy Central" in a guide and showed no channel of the
person's own under it. Before changing any matching, look at what the line
really lists: is the channel there at all, what is it called, and is it in a
category the app keeps (the app only reads the categories chosen in Live TV).

Credentials come from environment variables or the gitignored .env at the repo
root, never arguments (they would land in shell history), and are never
printed, nor is the host. Nothing is written to disk. CLAUDE.md section 1: this repo is public, so do not paste this
script's output anywhere that names the provider.

  IPTV_URL         the line's address; a full get.php or player_api.php link
                   is cut back to scheme, host and port (XTREAM_HOST also works)
  IPTV_USERNAME    (or XTREAM_USERNAME)
  IPTV_PASSWORD    (or XTREAM_PASSWORD)

  python tool/xtream_find.py comedy
  python tool/xtream_find.py "comedy central" --limit 40
"""

from __future__ import annotations

import argparse
import os
import re
import sys

from pathlib import Path
from urllib.parse import urlsplit

import requests

# The panel this was written against answers 403 to Python's default user
# agent while accepting curl's (docs/PHASE0_FINDINGS.md, Q6).
HEADERS = {"User-Agent": "curl/8.0"}


def load_dotenv():
    f = Path(__file__).resolve().parent.parent / ".env"
    if not f.exists():
        return
    for line in f.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$", line)
        if m and m.group(1) not in os.environ:
            os.environ[m.group(1)] = m.group(2).strip("'\"")


def first_env(*names: str) -> str:
    for n in names:
        if os.environ.get(n):
            return os.environ[n]
    return ""


def api(action: str, **extra):
    raw = first_env("IPTV_URL", "XTREAM_HOST").strip()
    user = first_env("IPTV_USERNAME", "XTREAM_USERNAME")
    pw = first_env("IPTV_PASSWORD", "XTREAM_PASSWORD")
    if raw and "://" not in raw:
        raw = "http://" + raw
    parts = urlsplit(raw)
    host = f"{parts.scheme}://{parts.netloc}" if parts.netloc else ""
    if not (host and user and pw):
        sys.exit("set IPTV_URL, IPTV_USERNAME and IPTV_PASSWORD (environment or .env)")
    try:
        r = requests.get(
            f"{host}/player_api.php",
            params={"username": user, "password": pw, "action": action, **extra},
            headers=HEADERS,
            timeout=120,
        )
    except requests.RequestException as e:
        # The exception's text names the URL, credentials included.
        sys.exit(f"could not reach the line ({type(e).__name__}); try again shortly")
    if r.status_code >= 400:
        # Not raise_for_status(): its message carries the whole request URL,
        # which here holds the username and password (seen 2026-11-29, when a
        # 522 from the panel printed them). Say the status and nothing else.
        sys.exit(f"the line answered HTTP {r.status_code} to {action}; try again shortly")
    return r.json()


def norm(s: str) -> str:
    s = re.sub(r"[\(\[\{][^\)\]\}]*[\)\]\}]", " ", s.lower())
    return re.sub(r"[^a-z0-9]+", "", s)


def main():
    # Channel names carry symbols a Windows console code page cannot print.
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    load_dotenv()
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("query", help="part of a channel name, e.g. comedy")
    ap.add_argument("--limit", type=int, default=25)
    a = ap.parse_args()

    cats = {str(c["category_id"]): c.get("category_name", "?") for c in api("get_live_categories")}
    streams = api("get_live_streams")
    print(f"{len(streams)} live channels in {len(cats)} categories")

    q = norm(a.query)
    hits = [s for s in streams if q in norm(s.get("name", ""))]
    print(f"{len(hits)} channels contain {a.query!r}")
    for s in hits[: a.limit]:
        cat = cats.get(str(s.get("category_id")), "?")
        print(f"  {s.get('name')!r:55}  category: {cat}")
    if len(hits) > a.limit:
        print(f"  ... {len(hits) - a.limit} more (use --limit)")

    # Which categories hold them: the app only reads the ones chosen in Live TV.
    by_cat: dict[str, int] = {}
    for s in hits:
        c = cats.get(str(s.get("category_id")), "?")
        by_cat[c] = by_cat.get(c, 0) + 1
    if by_cat:
        print("categories holding them:")
        for c, n in sorted(by_cat.items(), key=lambda x: -x[1]):
            print(f"  {n:4}  {c}")


if __name__ == "__main__":
    main()
