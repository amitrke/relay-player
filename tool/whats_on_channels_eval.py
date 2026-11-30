#!/usr/bin/env python3
"""Guide first, then AI channel matching (#50, architecture.md section 5/21.6).

The pipeline this tests, per query:
  1. Search an XMLTV guide (a US file) for upcoming airings. No AI. If
     nothing matches, stop: no AI call is made.
  2. For each distinct guide channel in those airings, build a shortlist of
     candidate channels from a *channel list* by cheap name normalisation.
  3. Ask a free model which shortlisted channels are the same channel as the
     guide's. Answers are numbers into the shortlist, so it cannot invent a
     channel; out-of-range numbers are counted as errors.
  4. Compare with a deterministic baseline (best normalised-name score above
     a threshold), so we can see whether the model adds anything.

The channel list stands in for a provider's live channels, which this public
repo must not contain (CLAUDE.md section 1). It is a second XMLTV file whose
channel names follow different conventions from the guide's, which is the
same kind of mismatch a real IPTV list has. It is a stand-in, not a measure
of a real catalogue: call signs and "City, ST" suffixes make it easier in
some ways and harder in others.

No source is named here. Everything comes from environment variables (or a
gitignored .env):
  WHATS_ON_GUIDE_URLS        the guide with schedules (.xml / .xml.gz)
  WHATS_ON_CHANNEL_LIST_URL  the channel-list stand-in (.xml / .xml.gz)
  NVIDIA_API_KEY / OPENROUTER_API_KEY   for the model

Free models only (whats_on_eval.require_free). Output: tool/whats_on_eval_out/
(gitignored), one JSONL of raw answers and a markdown table.

Example:
  python tool/whats_on_channels_eval.py \
      --model guide+nvidia:nvidia/nemotron-3-ultra-550b-a55b \
      --query "Meet the Press" --query "NFL games this Sunday"
"""

from __future__ import annotations

import argparse
import datetime as dt
import difflib
import functools
import gzip
import json
import os
import re
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import whats_on_eval as w  # noqa: E402  (shared parsing, chat() and the free-only guard)

OUT = w.OUT
SHORTLIST = 15
MAX_AIRINGS = 5
BASELINE_MIN = 0.6

DEFAULT_QUERIES = [
    "Meet the Press",
    "NFL games this Sunday",
    "NBA games tonight",
    "Jeopardy",
    "Saturday Night Live",
    "NHL games tonight",
    "Formula 1 next race",
    "Wheel of Fortune",
]

NOISE = {
    "us", "usa", "hd", "fhd", "uhd", "4k", "sd", "hevc", "tv", "dt", "cd", "ld",
    "d", "the", "channel", "network", "east", "west", "50fps", "60fps", "live", "raw",
}


# --- channel lists ----------------------------------------------------------

def _cached(url: str, tag: str) -> Path:
    OUT.mkdir(exist_ok=True)
    f = OUT / f"{tag}-{re.sub(r'[^A-Za-z0-9.]+', '_', url.split('/')[-1])}"
    if not f.exists() or time.time() - f.stat().st_mtime > 6 * 3600:
        r = w.requests.get(url, timeout=300, headers={"User-Agent": "Mozilla/5.0"})
        r.raise_for_status()
        f.write_bytes(r.content)
    return f


def norm(name: str) -> str:
    s = name.lower()
    s = re.sub(r"\([^)]*\)", " ", s)          # bracketed call signs / tags
    s = re.sub(r"[^a-z0-9 ]+", " ", s)
    return " ".join(t for t in s.split() if t not in NOISE)


LOCAL_SIGN = re.compile(r"^[KW][A-Z]{2,4}(-[A-Z0-9]+)?$")


@functools.lru_cache(maxsize=1)
def guide_channel_names() -> list[str]:
    """Channel names in the guide file. XMLTV lists channels before
    programmes, so stop at the first programme instead of reading 1M rows."""
    f = w.guide_files()[0]
    op = gzip.open if f.suffix == ".gz" else open
    names = []
    with op(f, "rb") as fh:
        for _, el in ET.iterparse(fh):
            if el.tag == "channel":
                n = el.findtext("display-name")
                if n:
                    names.append(n.strip())
                el.clear()
            elif el.tag == "programme":
                break
    return names


MANGLE = [
    "US| {n} HD", "{n} FHD", "US: {n} [HEVC]", "{n} 4K", "(US) {n} RAW 60fps",
    "{n} HD East", "US - {n} SD", "|US| {n}",
]


def synthetic_channels() -> list[dict]:
    """IPTV-style entries for the guide's national (non-local-station)
    channels, deterministic. Each one knows which guide channel it is a
    twin of, which gives the eval a ground truth: the answer for that guide
    channel is exactly this entry. Local stations are not synthesised; the
    real channel-list file already carries them as call signs."""
    out = []
    for name in guide_channel_names():
        if not name.startswith("US - "):
            continue
        base = name[len("US - "):]
        if any(LOCAL_SIGN.match(t) for t in re.split(r"[\s,]+", base)):
            continue
        pat = MANGLE[sum(map(ord, base)) % len(MANGLE)]
        label = pat.format(n=base.upper() if len(base) % 2 else base)
        out.append({"names": [label], "label": label, "norm": [norm(label)],
                    "twin_of": name})
    return out


@functools.lru_cache(maxsize=1)
def channel_list() -> list[dict]:
    url = os.environ.get("WHATS_ON_CHANNEL_LIST_URL")
    if not url:
        sys.exit("WHATS_ON_CHANNEL_LIST_URL is not set (environment or .env)")
    f = _cached(url, "chanlist")
    op = gzip.open if f.suffix == ".gz" else open
    out = []
    with op(f, "rb") as fh:
        for _, el in ET.iterparse(fh):
            if el.tag == "channel":
                names = [d.text.strip() for d in el.findall("display-name") if d.text]
                if names:
                    out.append({"names": names,
                                "label": " / ".join(dict.fromkeys(names)),
                                "norm": [norm(n) for n in names]})
                el.clear()
    return out + synthetic_channels()


def score(a: str, b_norms: list[str]) -> float:
    ta = set(a.split())
    best = 0.0
    for b in b_norms:
        if not a or not b:
            continue
        tb = set(b.split())
        jac = len(ta & tb) / len(ta | tb)
        seq = difflib.SequenceMatcher(None, a, b).ratio()
        best = max(best, 0.6 * jac + 0.4 * seq)
    return best


def shortlist(guide_name: str, chans: list[dict]) -> list[tuple[float, dict]]:
    g = norm(guide_name)
    toks = set(g.split())
    # Token prefilter: any shared token, then a real score. Keeps 4k+ rows cheap.
    scored = []
    for c in chans:
        if any(toks & set(n.split()) for n in c["norm"]):
            scored.append((score(g, c["norm"]), c))
    scored.sort(key=lambda x: -x[0])
    return scored[:SHORTLIST]


# --- guide airings ----------------------------------------------------------

def airings(query: str, now: dt.datetime) -> list[dict]:
    rows = w.guide_search(query, now, count=MAX_AIRINGS * 3)
    # guide_search formats rows for the prose prompt; we need the channel
    # name separately, so split "<title> on <channel>".
    out, seen = [], set()
    for r in rows:
        title, _, chan = r["title"].rpartition(" on ")
        if chan in seen:
            continue
        seen.add(chan)
        out.append({"title": title, "channel": chan, "when": r["snippet"].split(". ")[0]})
        if len(out) == MAX_AIRINGS:
            break
    return out


# --- model ------------------------------------------------------------------

SYSTEM = (
    "You match TV channels by name. For each numbered guide channel you get "
    "a numbered list of candidate channels from another list. Say which "
    "candidates are the SAME channel as the guide channel (same network and, "
    "for local stations, same city or call sign). A candidate that is only "
    "the same network in a different city is NOT a match. Most guide "
    "channels have zero or one match.\n"
    "Reply with only a JSON object mapping each guide channel number (as a "
    "string) to an array of candidate numbers, e.g. {\"1\": [3], \"2\": []}."
)


def user_prompt(items: list[dict]) -> str:
    lines = []
    for i, it in enumerate(items, 1):
        lines.append(f"Guide channel {i}: {it['channel']}")
        for j, (_, c) in enumerate(it["cands"], 1):
            lines.append(f"  {j}. {c['label']}")
        lines.append("")
    return "\n".join(lines)


def parse_answer(text: str) -> dict | None:
    m = re.search(r"\{.*\}", text or "", re.S)
    if not m:
        return None
    try:
        v = json.loads(m.group(0))
    except json.JSONDecodeError:
        return None
    return v if isinstance(v, dict) else None


def run_one(spec: str, query: str, now: dt.datetime) -> dict:
    w.require_free(spec)
    prefix, model = spec[len("guide+"):].split(":", 1)
    t0 = time.monotonic()
    rec: dict = {"spec": spec, "query": query, "now": w.iso_with_offset(now)}
    try:
        air = airings(query, now)
        rec["airings"] = len(air)
        if not air:
            rec["note"] = "no guide match, no AI call"
            return rec
        chans = channel_list()
        for it in air:
            it["cands"] = shortlist(it["channel"], chans)
        rec["items"] = []
        askable = [it for it in air if it["cands"]]
        answer = {}
        if askable:
            text, served = w.chat(prefix, model, SYSTEM, user_prompt(askable))
            rec.update(answer=text, served_model=served)
            answer = parse_answer(text)
            if answer is None:
                rec["error"] = "answer was not a JSON object"
                answer = {}
        for n, it in enumerate(askable, 1):
            it["ai_raw"] = answer.get(str(n), [])
        for it in air:
            cands = it["cands"]
            raw = it.get("ai_raw", [])
            ai, bad = [], 0
            for x in raw if isinstance(raw, list) else []:
                if isinstance(x, int) and 1 <= x <= len(cands):
                    ai.append(cands[x - 1][1]["label"])
                else:
                    bad += 1
            base = [cands[0][1]["label"]] if cands and cands[0][0] >= BASELINE_MIN else []
            twin = next((c["label"] for c in chans if c.get("twin_of") == it["channel"]), None)
            rec["items"].append({
                "expected": twin, "in_shortlist": twin in [c["label"] for _, c in cands] if twin else None,
                "ai_hit": (twin in ai) if twin else None,
                "baseline_hit": (twin in base) if twin else None,
                "title": it["title"], "guide_channel": it["channel"], "when": it["when"],
                "candidates": [c["label"] for _, c in cands],
                "ai": ai, "baseline": base, "bad_indices": bad,
                "agree": bool(ai) == bool(base) and (not ai or ai[0] == base[0]),
            })
    except Exception as e:  # noqa: BLE001 - a failed call is a result here
        rec["error"] = str(e)
    rec["seconds"] = round(time.monotonic() - t0, 1)
    return rec


def show(rec: dict) -> None:
    print(f"\n[{rec['spec']}] {rec['query']!r}  ({rec.get('seconds', 0)}s)")
    if rec.get("error"):
        print(f"  ERROR: {rec['error']}")
    if rec.get("note"):
        print(f"  {rec['note']}")
    for it in rec.get("items", []):
        print(f"  {it['title']}  @ {it['when']}")
        print(f"    guide channel: {it['guide_channel']}")
        if it["expected"]:
            print(f"    expected: {it['expected']}  (in shortlist: {it['in_shortlist']})")
        print(f"    AI      : {it['ai'] or '-'}")
        print(f"    baseline: {it['baseline'] or '-'}"
              + ("" if it["agree"] else "   <- differs"))
        if it["bad_indices"]:
            print(f"    {it['bad_indices']} out-of-range index(es) from the model")


def main():
    w.load_dotenv()
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--model", action="append", default=[],
                    help="guide+<nvidia|ollama|openrouter>:<free model>; repeat to compare")
    ap.add_argument("--query", action="append")
    ap.add_argument("--now", help="pretend it is this time, ISO 8601 with offset")
    a = ap.parse_args()
    if not a.model:
        sys.exit("give at least one --model guide+<endpoint>:<free model>")
    now = dt.datetime.fromisoformat(a.now) if a.now else dt.datetime.now().astimezone()
    queries = a.query or DEFAULT_QUERIES
    OUT.mkdir(exist_ok=True)
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    recs = []
    with open(OUT / f"chan-run-{stamp}.jsonl", "w", encoding="utf-8") as fh:
        for spec in a.model:
            for q in queries:
                rec = run_one(spec, q, now)
                recs.append(rec)
                fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
                show(rec)
    items = [i for r in recs for i in r.get("items", [])]
    print(f"\n{len(recs)} runs, {len(items)} guide channels; "
          f"AI found a match for {sum(1 for i in items if i['ai'])}, "
          f"baseline for {sum(1 for i in items if i['baseline'])}, "
          f"they agree on {sum(1 for i in items if i['agree'])}; "
          f"{sum(i['bad_indices'] for i in items)} out-of-range indices.")
    gt = [i for i in items if i["expected"]]
    if gt:
        wrong = lambda k: sum(1 for i in gt for x in i[k] if x != i["expected"])  # noqa: E731
        print(f"Ground truth ({len(gt)} national channels with a synthetic twin): "
              f"twin in shortlist {sum(bool(i['in_shortlist']) for i in gt)}, "
              f"AI found it {sum(bool(i['ai_hit']) for i in gt)} (wrong extras {wrong('ai')}), "
              f"baseline found it {sum(bool(i['baseline_hit']) for i in gt)} (wrong extras {wrong('baseline')}).")
    print("Local-station rows have no ground truth: eyeball those and the 'differs' rows.")


if __name__ == "__main__":
    main()
