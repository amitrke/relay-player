#!/usr/bin/env python3
"""Replay What's on lookups outside the app (#50, architecture.md §21.6).

Why this exists: the first pass in the app (docs/WHATS_ON_TEST_RESULTS.md)
gave 4 empty answers and 1 wrong one out of 5, on one weak model, and every
change since has been tested by rebuilding the app and typing queries. This
runs the same prompt and the same checks against several providers and
models in one go, so a prompt or model change can be judged on a dozen
queries before it goes into lib/.

What it mirrors, and how closely:
- The rules text is read from lib/data/whats_on/whats_on.dart at run time,
  not copied, so the prompt cannot drift from the app's.
- The system prompts, user messages and checks (offset required, strict
  time parsing, source must be a returned page, 3 h past window, 31 day
  horizon, "finished" dropped, dedupe) are ported by hand. If you change
  them in Dart, change them here.
- The Gemini path calls generateContent with google_search grounding, as
  gemini_grounded.dart does, and ties sources the same way.

Keys come from environment variables only, never arguments (they would land
in shell history) and never printed:
  GEMINI_API_KEY    Gemini grounded path
  BRAVE_API_KEY     Brave path (any OpenAI-compatible model reads results)
  OPENROUTER_API_KEY, NVIDIA_API_KEY, OPENAI_API_KEY   per --model below

A .env file next to the repo root is read if present (it is gitignored).

Output goes to tool/whats_on_eval_out/ (gitignored): one JSONL of every raw
answer, and a markdown table to paste into WHATS_ON_TEST_RESULTS.md. Mind
CLAUDE.md §1 before pasting: source pages are public sports and network
sites, but check nothing provider-shaped slipped in.

Examples:
  python tool/whats_on_eval.py --model gemini2:gemini-3.8-flash
  python tool/whats_on_eval.py --model gemini2:gemini-3.8-flash@nvidia:nvidia/nemotron-3-ultra-550b-a55b
  # The brave+ path still works but is not used for testing any more: on
  # Nemotron Ultra it listed nothing for 10 of 12 default queries
  # (2026-11-29). guide+ is the path to compare models on.
  WHATS_ON_GUIDE_URLS=<guide-url> python tool/whats_on_eval.py \
      --model guide+nvidia:nvidia/nemotron-3-ultra-550b-a55b --query "Maple Leafs"
  python tool/whats_on_eval.py --list-models nvidia
"""

from __future__ import annotations

import argparse
import datetime as dt
import functools
import json
import os
import re
import sys
import time
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parent.parent
DART = ROOT / "lib" / "data" / "whats_on" / "whats_on.dart"
OUT = ROOT / "tool" / "whats_on_eval_out"

# OpenAI-compatible endpoints, keyed by the prefix used in --model.
ENDPOINTS = {
    "openrouter": ("https://openrouter.ai/api/v1", "OPENROUTER_API_KEY"),
    "nvidia": ("https://integrate.api.nvidia.com/v1", "NVIDIA_API_KEY"),
    "openai": ("https://api.openai.com/v1", "OPENAI_API_KEY"),
    "geminicompat": (
        "https://generativelanguage.googleapis.com/v1beta/openai",
        "GEMINI_API_KEY",
    ),
    "ollama": ("http://localhost:11434/v1", None),
}

# The first pass's five, plus the two section 7 of the results doc asks
# for, plus a few shapes a person is likely to type. Mix of "is it on now",
# "when next", a weekly show, a one-off final, and nonsense.
DEFAULT_QUERIES = [
    "Canada NHL",
    "Maple Leafs next game",
    "USA Meet the Press",
    "asdfgh",
    "NFL games this Sunday",
    "Champions League final",
    "Saturday Night Live",
    "Premier League this weekend",
    "NBA games tonight",
    "India cricket next match",
    "Formula 1 next race",
    "Jeopardy",
]

STARTED_WITHIN = dt.timedelta(hours=3)
MAY_BE_OVER = dt.timedelta(minutes=90)
HORIZON = dt.timedelta(days=31)


# --- prompts, read from the Dart source ------------------------------------

def load_rules() -> str:
    src = DART.read_text(encoding="utf-8")
    m = re.search(r"const whatsOnRules = '''\n?(.*?)''';", src, re.S)
    if not m:
        sys.exit(f"could not find whatsOnRules in {DART}")
    return m.group(1)


def system_numbered(rules: str) -> str:
    return (
        "You read web search results and list upcoming TV airings they describe.\n"
        + rules.replace("SOURCE", '"source": number', 1)
        + "\n- \"source\": the number of the result the time came from."
    )


def system_grounded(rules: str) -> str:
    return (
        "Search the web and list upcoming TV airings of what the person is "
        "looking for. Prefer official league, network and broadcaster schedules.\n"
        + rules.replace("SOURCE", '"source": string', 1)
        + "\n- \"source\": the address of the page the time came from."
    )


def iso_with_offset(t: dt.datetime) -> str:
    off = t.utcoffset() or dt.timedelta()
    sign = "-" if off < dt.timedelta() else "+"
    mins = abs(int(off.total_seconds() // 60))
    return t.strftime("%Y-%m-%dT%H:%M") + f"{sign}{mins // 60:02d}:{mins % 60:02d}"


def user_numbered(query: str, results: list[dict], now: dt.datetime) -> str:
    lines = [f"Now: {iso_with_offset(now)}", f"Looking for: {query}", "", "Results:"]
    for i, r in enumerate(results, 1):
        lines.append(f"{i}. {r['title']}")
        lines.append(f"   {r['snippet']}")
        lines.append(f"   {r['url']}" + (f" ({r['age']})" if r.get("age") else ""))
    return "\n".join(lines) + "\n"


def user_grounded(query: str, now: dt.datetime) -> str:
    return f"Now: {iso_with_offset(now)}\nLooking for: {query}"


# --- the checks, ported from whats_on.dart ---------------------------------

ISO = re.compile(
    r"^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?"
    r"(?:Z|([+-])(\d{2}):?(\d{2}))$"
)


def parse_strict(s: str) -> dt.datetime | None:
    m = ISO.match(s.strip())
    if not m:
        return None
    g = lambda i: int(m.group(i))  # noqa: E731
    y, mo, d, h, mi = g(1), g(2), g(3), g(4), g(5)
    sec = g(6) if m.group(6) else 0
    if not (1 <= mo <= 12) or h > 23 or mi > 59 or sec > 59:
        return None
    try:
        t = dt.datetime(y, mo, d, h, mi, sec, tzinfo=dt.timezone.utc)
    except ValueError:
        return None
    off = dt.timedelta()
    if m.group(7):
        oh, om = g(8), g(9)
        if om not in (0, 30, 45):
            return None
        off = dt.timedelta(hours=oh, minutes=om)
        if m.group(7) == "-":
            off = -off
        if off > dt.timedelta(hours=14) or off < dt.timedelta(hours=-12):
            return None
    return t - off


def json_array(answer: str):
    a, b = answer.find("["), answer.rfind("]")
    if a < 0 or b <= a:
        return None
    try:
        v = json.loads(answer[a : b + 1])
    except json.JSONDecodeError:
        return None
    return v if isinstance(v, list) else None


def check(answer: str, now: dt.datetime, source_of) -> dict:
    items = json_array(answer)
    if items is None:
        return {"readable": False, "listed": 0, "dropped": {}, "events": []}
    dropped: dict[str, int] = {}
    events, seen = [], set()
    now_utc = now.astimezone(dt.timezone.utc)
    listed = 0

    def drop(why: str, item: dict):
        dropped[why] = dropped.get(why, 0) + 1
        item["_dropped"] = why

    for item in items:
        if not isinstance(item, dict):
            continue
        listed += 1
        title = str(item.get("event") or "").strip()
        network = str(item.get("network") or "").strip()
        start_raw = str(item.get("start") or "").strip()
        if not title or not network:
            drop("missing", item); continue
        if not ISO.match(start_raw):
            drop("noZone", item); continue
        start = parse_strict(start_raw)
        if start is None:
            drop("badTime", item); continue
        src = source_of(item)
        if src is None:
            drop("noSource", item); continue
        if item.get("finished") is True or start < now_utc - STARTED_WITHIN:
            drop("over", item); continue
        if start > now_utc + HORIZON:
            drop("tooFar", item); continue
        key = f"{title.lower()}|{start.isoformat()}"
        if key in seen:
            continue
        seen.add(key)
        ago = now_utc - start
        events.append({
            "event": title,
            "start_utc": start.isoformat(),
            "start_local": start.astimezone(now.tzinfo).strftime("%a %b %d %H:%M"),
            "network": network,
            "national": item.get("national") is True,
            "may_be_over": ago > MAY_BE_OVER,
            "source": src.get("site") or src["url"],
            "source_url": src["url"],
        })
    events.sort(key=lambda e: e["start_utc"])
    return {"readable": True, "listed": listed, "dropped": dropped,
            "events": events, "items": items}


# --- transports ------------------------------------------------------------

def env_key(name: str | None) -> str | None:
    if name is None:
        return None
    v = os.environ.get(name)
    if not v:
        sys.exit(f"{name} is not set (environment or .env)")
    return v


@functools.lru_cache(maxsize=None)  # one Brave request per query, shared by every model
def brave_search(query: str, count: int = 8) -> list[dict]:
    r = requests.get(
        "https://api.search.brave.com/res/v1/web/search",
        params={"q": query, "count": count},
        headers={"Accept": "application/json",
                 "X-Subscription-Token": env_key("BRAVE_API_KEY")},
        timeout=20,
    )
    r.raise_for_status()
    plain = lambda s: re.sub(r"<[^>]+>", "", s or "").replace("&amp;", "&") \
        .replace("&quot;", '"').replace("&#x27;", "'").replace("&#39;", "'") \
        .replace("&lt;", "<").replace("&gt;", ">").strip()  # noqa: E731
    out = []
    for x in (r.json().get("web") or {}).get("results") or []:
        if isinstance(x.get("title"), str) and re.match(r"^https?://", x.get("url") or ""):
            out.append({"title": plain(x["title"]), "url": x["url"],
                        "snippet": plain(x.get("description")), "age": x.get("age")})
    return out


def chat(prefix: str, model: str, system: str, user: str) -> tuple[str, str | None]:
    base, key_name = ENDPOINTS[prefix]
    headers = {"Content-Type": "application/json"}
    if key_name:
        headers["Authorization"] = f"Bearer {env_key(key_name)}"
    body = {
        "model": model,
        "messages": [{"role": "system", "content": system},
                     {"role": "user", "content": user}],
        "temperature": 0.2,
        "max_tokens": 8192,
    }
    if prefix == "openrouter":
        body["reasoning"] = {"enabled": False}  # as AiProviderConfig.requestExtras
    r = requests.post(f"{base}/chat/completions", json=body, headers=headers, timeout=180)
    if r.status_code == 400 and "reasoning is mandatory" in r.text.lower():
        # The free router sometimes picks a model that refuses
        # reasoning: off, and the app sends exactly that. Retried here so
        # the model gets judged; the app still fails (finding, 2026-11-29).
        body.pop("reasoning", None)
        r = requests.post(f"{base}/chat/completions", json=body, headers=headers, timeout=180)
        if r.status_code < 400:
            CHAT_NOTES.append("retried without reasoning:off")
    if r.status_code >= 400:
        raise RuntimeError(f"HTTP {r.status_code}: {r.text[:300]}")
    j = r.json()
    choice = j["choices"][0]
    msg = choice["message"]
    text = msg.get("content") or ""
    text = re.sub(r"<think>.*?</think>", "", text, flags=re.S)
    if not text.strip():
        rc = msg.get("reasoning_content") or msg.get("reasoning") or ""
        CHAT_NOTES.append(f"empty content, finish={choice.get('finish_reason')}, reasoning chars={len(rc)}")
    return text, j.get("model")


CHAT_NOTES: list[str] = []


def gemini_grounded(model: str, system: str, user: str, search: bool = True) -> dict:
    model = re.sub(r"^models/", "", model)
    r = requests.post(
        f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
        headers={"x-goog-api-key": env_key("GEMINI_API_KEY")},
        json={
            "systemInstruction": {"parts": [{"text": system}]},
            "contents": [{"role": "user", "parts": [{"text": user}]}],
            **({"tools": [{"google_search": {}}]} if search else {}),
            # 4096 ran out on Gemini 3.8's thinking alone (finish MAX_TOKENS,
            # 0 answer tokens) in one run on 2026-11-29.
            "generationConfig": {
                "temperature": 0.2, "maxOutputTokens": 16384,
                # JSON mode only without search: with search it is the
                # prompt shape that stopped Gemini searching.
                **({} if search else {"responseMimeType": "application/json"}),
            },
        },
        timeout=200,
    )
    if r.status_code >= 400:
        raise RuntimeError(f"HTTP {r.status_code}: {r.text[:300]}")
    cand = (r.json().get("candidates") or [{}])[0]
    parts = (cand.get("content") or {}).get("parts") or []
    text = "".join(p.get("text", "") for p in parts if not p.get("thought"))
    meta = cand.get("groundingMetadata") or {}
    chunks = []
    for c in meta.get("groundingChunks") or []:
        w = c.get("web") or {}
        uri = w.get("uri") or ""
        chunks.append({"title": w.get("title") or "",
                       "url": uri if re.match(r"^https?://", uri) else "",
                       "site": w.get("title") or None})
    supports = []
    for s in meta.get("groundingSupports") or []:
        seg = (s.get("segment") or {}).get("text")
        idx = [i for i in s.get("groundingChunkIndices") or []
               if isinstance(i, int) and 0 <= i < len(chunks)]
        if isinstance(seg, str):
            supports.append((seg, idx))
    return {"text": text, "chunks": chunks, "supports": supports,
            "queries": meta.get("webSearchQueries") or [],
            "finish": cand.get("finishReason")}


def grounded_source(item: dict, g: dict):
    """groundedSourceOf, ported."""
    usable = lambda i: g["chunks"][i] if g["chunks"][i]["url"] else None  # noqa: E731
    start = str(item.get("start") or "").strip()
    event = str(item.get("event") or "").strip()
    for seg, idx in g["supports"]:
        if (start and start in seg) or (len(event) >= 4 and event in seg):
            for i in idx:
                if usable(i):
                    return usable(i)
    try:
        from urllib.parse import urlparse
        host = (urlparse(str(item.get("source") or "").strip()).hostname or "").lower()
    except ValueError:
        host = ""
    host = re.sub(r"^www\.", "", host)
    if not host:
        return None
    for i, c in enumerate(g["chunks"]):
        site = re.sub(r"^www\.", "", (c["site"] or "").lower())
        if site and (host == site or host.endswith("." + site)) and usable(i):
            return usable(i)
    return None


# Two steps, because one does not work (2026-11-29): with the JSON rules in
# the prompt, gemini-3.8-flash and gemini-flash-latest ran 0 searches in 12
# of 12 calls and answered from memory, inventing Google redirect links as
# sources. Asked for prose, it searched in 3 of 3. So step 1 searches and
# writes prose; step 2 reads it like the Brave path reads Brave's results.
PROSE_SYSTEM = (
    "Use Google Search to find upcoming TV airings of what the person is "
    "looking for. For each, state the event, date, start time with its time "
    "zone, and the TV network, and say if it has already finished. Prefer "
    "official league, network and broadcaster schedules."
)

# v2 (2026-11-29): "NHL" came back as one item titled "NHL" on "NHL
# Network". A bare league or sport should mean its games today, each named
# by its teams.
PROSE_SYSTEM_V2 = PROSE_SYSTEM + (
    " If the person names only a league, sport or competition, they mean its "
    "games today, or on the next day it has games if none are left today; "
    "list every game, each named by its teams or players, with the TV "
    "network for the person's country."
)
PROSE_VARIANT = "v1"
PROSE = {"v1": PROSE_SYSTEM, "v2": PROSE_SYSTEM_V2}


def grounded_as_results(g: dict) -> list[dict]:
    """The pages Google returned, numbered, each with the stretches of the
    prose answer it supports as its snippet. Only pages that support
    something: a page Google fetched but no sentence rests on is not a
    source for anything."""
    out = []
    for i, c in enumerate(g["chunks"]):
        segs = [seg for seg, idx in g["supports"] if i in idx]
        if c["url"] and segs:
            out.append({"title": c["title"], "url": c["url"], "site": c["site"],
                        "snippet": " ... ".join(segs)})
    return out


# --- guide path: XMLTV as the "search results" -------------------------------
# guide+<endpoint>:<model> swaps Brave for XMLTV guide files the person would
# add themselves (architecture.md section 5 proposal). The URLs come from
# WHATS_ON_GUIDE_URLS (comma separated, .xml or .xml.gz), never from this
# file: the repo names no guide source (CLAUDE.md section 1, architecture.md
# section 8.3). Files are cached in whats_on_eval_out/ (gitignored).
# Matching here is deliberately crude (every query word must appear in the
# channel name, title or description): it tests whether a model can turn
# guide rows into the answer, not how good the app's channel matching is.
RADIO = re.compile(r"\b(sxm|siriusxm|radio)\b", re.I)
STOP = {"next", "game", "games", "on", "the", "this", "tonight", "match",
        "when", "is", "a", "of", "in", "tv", "show", "final"}


def guide_files() -> list[Path]:
    urls = [u.strip() for u in os.environ.get("WHATS_ON_GUIDE_URLS", "").split(",") if u.strip()]
    if not urls:
        sys.exit("WHATS_ON_GUIDE_URLS is not set (environment or .env)")
    OUT.mkdir(exist_ok=True)
    paths = []
    for u in urls:
        f = OUT / ("guide-" + re.sub(r"[^A-Za-z0-9.]+", "_", u.split("/")[-1]))
        if not f.exists() or time.time() - f.stat().st_mtime > 6 * 3600:
            r = requests.get(u, timeout=300, headers={"User-Agent": "Mozilla/5.0"})
            r.raise_for_status()
            f.write_bytes(r.content)
        paths.append(f)
    return paths


def xmltv_time(s: str) -> dt.datetime:
    s = s.strip()
    fmt = "%Y%m%d%H%M%S %z" if " " in s else "%Y%m%d%H%M%S"
    t = dt.datetime.strptime(s, fmt)
    return t if t.tzinfo else t.replace(tzinfo=dt.timezone.utc)


@functools.lru_cache(maxsize=None)
def guide_search(query: str, now: dt.datetime, count: int = 12) -> list[dict]:
    import gzip
    import xml.etree.ElementTree as ET
    words = [w for w in re.findall(r"[a-z0-9]+", query.lower()) if w not in STOP]         or re.findall(r"[a-z0-9]+", query.lower())
    lo, hi = now - STARTED_WITHIN, now + HORIZON
    names: dict[str, str] = {}
    rows = []
    for f in guide_files():
        op = gzip.open if f.suffix == ".gz" else open
        with op(f, "rb") as fh:
            for _, el in ET.iterparse(fh):  # streaming, as section 5 requires
                if el.tag == "channel":
                    names[el.get("id", "")] = el.findtext("display-name") or el.get("id", "")
                    el.clear()
                elif el.tag == "programme":
                    try:
                        start, stop = xmltv_time(el.get("start")), xmltv_time(el.get("stop") or el.get("start"))
                    except (ValueError, TypeError):
                        el.clear()
                        continue
                    if lo <= start <= hi and stop > now:  # drop what has ended
                        ch = names.get(el.get("channel", ""), el.get("channel", ""))
                        title = el.findtext("title") or ""
                        desc = el.findtext("desc") or ""
                        hay = f"{ch} {title} {desc}".lower()
                        # Whole words ("meet" must not match "meeting"), and
                        # no radio channels or "no game" placeholders: both
                        # showed up as top hits in the 2026-11-29 runs.
                        if (all(re.search(rf"\b{re.escape(w)}\b", hay) for w in words)
                                and not RADIO.search(ch)
                                and not re.match(r"(no game|off air|paid program)", title, re.I)):
                            in_title = all(re.search(rf"\b{re.escape(w)}\b", title.lower()) for w in words)
                            rows.append((not in_title, start, stop, ch, title, desc))
                    el.clear()
    rows.sort(key=lambda r: (r[0], r[1]))  # title matches first, then by start
    rows = [r[1:] for r in rows]
    # One show airs on dozens of local stations at once; keep the first
    # channel per (title, start) so next week's airing is not crowded out.
    seen, uniq = set(), []
    for r in rows:
        if (r[3], r[0]) not in seen:
            seen.add((r[3], r[0]))
            uniq.append(r)
    out = []
    for start, stop, ch, title, desc in uniq[:count]:
        out.append({"title": f"{title} on {ch}",
                    "snippet": f"{iso_with_offset(start)} to {iso_with_offset(stop)}. {desc[:160]}",
                    "url": "https://guide.invalid/" + re.sub(r"\W+", "-", ch)})
    return out


def numbered_source(results):
    def src(it):
        try:
            n = int(it.get("source"))
        except (TypeError, ValueError):
            return None
        return results[n - 1] if 1 <= n <= len(results) else None
    return src



# OpenRouter's web search server tool (beta, read 2026-11-29): any model,
# :free ones included, searches through OpenRouter; the search is billed
# from OpenRouter credit (Exa auto $0.007, Parallel turbo/fast $0.001 per
# request) even when the model is free. Citations come back as
# message.annotations of type url_citation (url, title, content). Two steps
# for the same reason as Gemini: step 1 searches and writes prose, step 2
# reads the cited pages numbered, like the Brave path.
def openrouter_search(model: str, system: str, user: str, engine: str) -> dict:
    body = {
        "model": model,
        "messages": [{"role": "system", "content": system},
                     {"role": "user", "content": user}],
        "temperature": 0.2,
        "max_tokens": 8192,
        "tools": [{"type": "openrouter:web_search",
                   "parameters": {"engine": engine, "max_results": 8}}],
        "max_tool_calls": 5,
    }
    headers = {"Authorization": f"Bearer {env_key('OPENROUTER_API_KEY')}"}
    r = requests.post("https://openrouter.ai/api/v1/chat/completions",
                      json=body, headers=headers, timeout=240)
    if r.status_code >= 400:
        raise RuntimeError(f"HTTP {r.status_code}: {r.text[:300]}")
    j = r.json()
    msg = j["choices"][0]["message"]
    text = re.sub(r"<think>.*?</think>", "", msg.get("content") or "", flags=re.S)
    results, seen = [], set()
    for a in msg.get("annotations") or []:
        c = a.get("url_citation") or {}
        url = c.get("url") or ""
        if a.get("type") != "url_citation" or not re.match(r"^https?://", url) or url in seen:
            continue
        seen.add(url)
        results.append({"title": c.get("title") or "", "url": url,
                        "snippet": re.sub(r"\s+", " ", c.get("content") or "")[:1500]})
    usage = j.get("usage") or {}
    return {"text": text, "results": results, "served": j.get("model"),
            "searches": (usage.get("server_tool_use_details") or {}).get("web_search_requests"),
            "cost": usage.get("cost")}


# --- running ---------------------------------------------------------------

def require_free(spec: str) -> None:
    """Refuse specs that can bill. Free here means: NVIDIA's hosted
    endpoint (free-tier credits, no card charge), a local Ollama, or an
    OpenRouter model ending in :free / openrouter/free. Everything else
    (OpenAI, Gemini, paid OpenRouter models) is refused rather than
    quietly spending money (decided 2026-11-29)."""
    m = re.match(r"^(?:guide|brave)\+([a-z]+):(.+)$", spec)
    if not m:
        sys.exit(f"{spec!r}: only guide+<endpoint>:<model> with a free model is allowed")
    ep, model = m.groups()
    ok = (ep in ("nvidia", "ollama")
          or (ep == "openrouter" and (model.endswith(":free") or model == "openrouter/free")))
    if not ok:
        sys.exit(f"{spec!r} is not a free model; allowed: nvidia:*, ollama:*, openrouter:*:free")


def run_one(spec: str, query: str, now: dt.datetime, rules: str) -> dict:
    require_free(spec)
    t0 = time.monotonic()
    CHAT_NOTES.clear()
    rec: dict = {"spec": spec, "query": query, "now": iso_with_offset(now)}
    try:
        if spec.startswith("gemini:"):
            g = gemini_grounded(spec.split(":", 1)[1], system_grounded(rules),
                                user_grounded(query, now))
            rec.update(answer=g["text"], searches=g["queries"],
                       pages=[c["site"] for c in g["chunks"]], finish=g["finish"])
            rec.update(check(g["text"], now, lambda it: grounded_source(it, g)))
        elif spec.startswith("gemini2:"):
            # gemini2:<model> extracts with the same Gemini, no search;
            # gemini2:<model>@<endpoint>:<model> extracts with another.
            rest = spec.split(":", 1)[1]
            gmodel, _, extractor = rest.partition("@")
            g = gemini_grounded(gmodel, PROSE[PROSE_VARIANT], user_grounded(query, now))
            results = grounded_as_results(g)
            sys_p, user_p = system_numbered(rules), user_numbered(query, results, now)
            if extractor:
                prefix, emodel = extractor.split(":", 1)
                text, _ = chat(prefix, emodel, sys_p, user_p)
            else:
                text = gemini_grounded(gmodel, sys_p, user_p, search=False)["text"]
            rec.update(answer=text, prose=g["text"], searches=g["queries"],
                       pages=[r["site"] for r in results])
            rec.update(check(text, now, numbered_source(results)))
        elif spec.startswith("or2:"):
            # or2:<model>[#<engine>]: OpenRouter search, then the same model
            # extracts without search.
            model, _, engine = spec[len("or2:"):].partition("#")
            o = openrouter_search(model, PROSE[PROSE_VARIANT], user_grounded(query, now), engine or "auto")
            results = o["results"]
            # The prose is a source too: Exa's excerpts can be thin, and the
            # extractor is told only to cite numbered pages, so the prose
            # goes in as context, not as a citable result.
            sys_p = system_numbered(rules)
            user_p = (user_numbered(query, results, now)
                      + "\nNotes from the search (cite only the numbered results):\n"
                      + o["text"])
            text, _ = chat("openrouter", model, sys_p, user_p)
            rec.update(answer=text, prose=o["text"], served_model=o["served"],
                       searches=o["searches"], search_cost=o["cost"],
                       pages=[re.sub(r"^https?://", "", r["url"]).split("/")[0] for r in results])
            rec.update(check(text, now, numbered_source(results)))
        elif spec.startswith("brave+"):
            prefix, model = spec[len("brave+"):].split(":", 1)
            results = brave_search(query)
            text, served = chat(prefix, model, system_numbered(rules),
                                user_numbered(query, results, now))
            rec.update(answer=text, served_model=served,
                       pages=[re.sub(r"^https?://", "", r["url"]).split("/")[0]
                              for r in results])

            rec.update(check(text, now, numbered_source(results)))
        elif spec.startswith("guide+"):
            prefix, model = spec[len("guide+"):].split(":", 1)
            results = guide_search(query, now)
            rec["guide_rows"] = len(results)
            if not results:
                rec.update(answer="[]", note="no guide rows matched the query")
                rec.update(check("[]", now, numbered_source(results)))
            else:
                text, served = chat(prefix, model, system_numbered(rules),
                                    user_numbered(query, results, now))
                rec.update(answer=text, served_model=served)
                rec.update(check(text, now, numbered_source(results)))
        else:
            sys.exit(f"unknown --model {spec!r}: use gemini:<model> or brave+/guide+<endpoint>:<model>")
    except Exception as e:  # noqa: BLE001 - a failed call is a result here
        rec.update(error=str(e), readable=False, listed=0, dropped={}, events=[])
    if CHAT_NOTES:
        rec["notes"] = list(CHAT_NOTES)
    rec["seconds"] = round(time.monotonic() - t0, 1)
    return rec


def verdict(rec: dict) -> str:
    if rec.get("error"):
        return "error: " + rec["error"][:80]
    if not rec["readable"]:
        return "unreadable reply"
    if not rec["events"]:
        if rec["listed"] == 0:
            return "model listed nothing"
        return "all dropped " + json.dumps(rec["dropped"])
    return f"{len(rec['events'])} kept" + (
        f", dropped {json.dumps(rec['dropped'])}" if rec["dropped"] else "")


def load_dotenv():
    p = ROOT / ".env"
    if not p.exists():
        return
    for line in p.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\s*([A-Z_][A-Z0-9_]*)\s*=\s*(.*?)\s*$", line)
        if m and m.group(1) not in os.environ:
            os.environ[m.group(1)] = m.group(2).strip("'\"")


def list_models(prefix: str):
    base, key_name = ENDPOINTS[prefix]
    headers = {"Authorization": f"Bearer {env_key(key_name)}"} if key_name else {}
    r = requests.get(f"{base}/models", headers=headers, timeout=30)
    r.raise_for_status()
    for m in sorted(r.json().get("data") or [], key=lambda m: m["id"]):
        price = m.get("pricing") or {}
        free = " (free)" if price and price.get("prompt") == "0" and price.get("completion") == "0" else ""
        print(m["id"] + free)


def main():
    load_dotenv()
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--model", action="append", default=[],
                    help="gemini:<model>, gemini2:<model>[@<endpoint>:<model>] or brave+<openrouter|nvidia|openai|geminicompat|ollama>:<model>; repeat to compare")
    ap.add_argument("--query", action="append", help="repeat; default is a built-in set of 12")
    ap.add_argument("--prose", choices=sorted(PROSE), default="v1", help="step-1 prompt for gemini2")
    ap.add_argument("--now", help="pretend it is this time, ISO 8601 with offset")
    ap.add_argument("--list-models", metavar="ENDPOINT", help="print the /models list of an endpoint and exit")
    a = ap.parse_args()

    global PROSE_VARIANT
    PROSE_VARIANT = a.prose
    if a.list_models:
        list_models(a.list_models)
        return
    if not a.model:
        ap.error("give at least one --model")

    now = dt.datetime.fromisoformat(a.now) if a.now else dt.datetime.now().astimezone()
    rules = load_rules()
    queries = a.query or DEFAULT_QUERIES
    OUT.mkdir(parents=True, exist_ok=True)
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    jsonl = OUT / f"run-{stamp}.jsonl"
    rows = []
    with jsonl.open("w", encoding="utf-8") as f:
        for q in queries:
            for spec in a.model:
                rec = run_one(spec, q, now, rules)
                f.write(json.dumps(rec, ensure_ascii=False) + "\n")
                f.flush()
                v = verdict(rec) + (f" [{'; '.join(rec['notes'])}]" if rec.get("notes") else "")
                print(f"\n[{spec}] {q!r}  ({rec['seconds']}s)  {v}")
                if isinstance(rec.get("searches"), list) and rec["searches"]:
                    print("  searched:", "; ".join(rec["searches"]))
                elif rec.get("searches") is not None:
                    print(f"  searches: {rec['searches']}, cost: {rec.get('search_cost')}, pages: {len(rec.get('pages') or [])}")
                for e in rec["events"]:
                    flag = " (may be over)" if e["may_be_over"] else ""
                    nat = " [national]" if e["national"] else ""
                    print(f"  - {e['start_local']}{flag}  {e['event']}  on {e['network']}{nat}  <- {e['source']}")
                for it in rec.get("items") or []:
                    if isinstance(it, dict) and it.get("_dropped"):
                        print(f"  x {it['_dropped']}: {it.get('event')} | {it.get('start')} | {it.get('network')} | src={it.get('source')}")
                rows.append((q, spec, v, rec))

    md = OUT / f"run-{stamp}.md"
    with md.open("w", encoding="utf-8") as f:
        f.write(f"Now: {iso_with_offset(now)}\n\n| Query | Model | s | Outcome | Kept |\n|---|---|---|---|---|\n")
        for q, spec, v, rec in rows:
            kept = "<br>".join(f"{e['start_local']} {e['event']} ({e['network']})" for e in rec["events"])
            f.write(f"| {q} | `{spec}` | {rec['seconds']} | {v} | {kept} |\n")
    print(f"\nwrote {jsonl.relative_to(ROOT)} and {md.relative_to(ROOT)}")
    print("Correctness is not judged here: check each kept time against the league or network page.")


if __name__ == "__main__":
    main()
