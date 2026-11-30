# What's on (#50): test results, 2026-11-28

> **Superseded 2026-11-29.** The Brave Search path tested here was removed
> from the app: with a free model it listed nothing for 10 of 12 queries
> (`tool/whats_on_eval.py`), and it needed a paid key. What's on now reads an
> XMLTV guide the person adds, and a model only picks channels
> (architecture.md §21.6, top note). The findings below are kept as they
> were; those about Brave (11, 12 and the Brave rows of the checklist) no
> longer apply.

First test of the What's on lookup (architecture.md §21.6, issue #50). Static
checks and the automated suite, edge-case probing of the parsing and channel
matching, then a manual pass on Windows with a real Brave key and a real AI
provider.

**Headline.** The feature runs end to end and its gating, consent and
attribution work. Its answers did not hold up: of 5 lookups, 1 returned an
event and that event was wrong (a game that had already finished, shown as
live, with a source page that says so); 4 returned nothing. Only one model was
tried and it is a weak one, so this is not yet evidence about the design on a
capable model. See "What this does and does not show".

## 1. What was tested

| | |
|---|---|
| Build | `develop` at commit `29d3114` ("Add What's on"), tree clean |
| Platform | Windows desktop, `flutter run -d windows`, debug build |
| AI provider | OpenRouter, model `openrouter/free` (a router that picks a different free model per request) |
| Web search | Brave Search API, the owner's own key |
| Keys | Entered by the owner. The tester did not type any key. |
| Advanced sources | On, with one IPTV account and its kept Live TV categories |
| Not available | A real Android TV or Fire TV, a stronger model, a network capture |

Written without naming any IPTV provider, per CLAUDE.md §1. Source pages named
below are public sports sites the lookup cited, not providers.

## 2. Automated checks

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `test/whats_on_test.dart` | 19 tests pass |
| Full suite (`flutter test`) | 829 pass, 0 fail |

What the 19 tests cover: a valid answer, a time with no offset, a source not
among the results, past and far-future events, no network or event name, code
fences around the JSON, duplicate airings, the national-slot flag,
`hasExplicitOffset`, `relativeStart`, Brave result parsing, a channel-matching
table with near-miss controls, gating on key plus provider, consent with a
local provider, and that only the query reaches the search.

Not covered, though #50 asks for it: **a daylight-saving test**. The UTC
conversion is plain arithmetic and was confirmed by hand (section 3), but
conversion to the device's local time and across a DST change is not tested.

## 3. Probing the parsing and the checks

A temporary test file (deleted afterwards) fed `parseWhatsOn` start times and
`matchChannels` network and channel names. `now` was fixed at
2026-11-28 12:00 UTC.

### 3.1 Start-time parsing

| Input | Outcome | Verdict |
|---|---|---|
| `2026-11-29T19:00:00-05:00` | 2026-11-30 00:00 UTC | Correct |
| `2026-11-29T19:00-05:00` (no seconds) | same | Correct |
| `2026-11-29T19:00:00-0500` | same | Correct |
| `2026-11-29T19:00:00Z`, `.000-05:00` | accepted, correct | Correct |
| `2026-11-29 19:00:00-05:00` (space, not `T`) | dropped | Safe but loses a good answer |
| `2026-02-30T19:00:00-05:00` | dropped | Correct |
| **`2026-11-29T19:00:00+25:00`** | **accepted, shifted to 2026-11-28 18:00 UTC** | **Bug 1** |
| `2026-11-29T19:00:00+14:30` | accepted (no such offset exists) | Bug 1 |
| **`2026-11-29T24:00:00-05:00`** | **accepted, rolled to the next day 05:00 UTC** | **Bug 1** |
| 3 h in the past / 5 h in the past | kept / dropped | As designed |
| 30 days ahead / 32 days ahead | kept / dropped | As designed |

The two daylight-saving rows could not be probed as written (the pre-change
date fell outside the past window), so DST is untested beyond the arithmetic:
`-04:00` and `-05:00` convert to different UTC times as they should.

### 3.2 Channel-name matching

Channel names here are made up. "Network" is what a page names; "channels" is
a list of invented names.

| Network | Channels offered | Notes |
|---|---|---|
| `TSN 1` | `CA: TSN 1 HD` | Misses `TSN1` and `TSN-1` |
| `TSN` | `CA: TSN 1 HD`, `CA: TSN 2` | Misses `TSN-3` (becomes `3`) |
| `ESPN 2` | `ESPN 2 HD`, `US: ESPN 2` | **Misses `ESPN2` and `ESPN-2`** |
| `ESPN2` | `ESPN2 HD` | **Misses `ESPN 2`** |
| `Sportsnet 360` | `SPORTSNET 360 FHD` | **Misses `Sportsnet360`** |
| `beIN Sports` | `BeIN Sports HD`, `beIN SPORTS 1` | **Misses `BEIN-SPORTS-1`** |
| `Télé-Québec` | none | **Misses `Tele-Quebec`, `TELE QUEBEC HD`** |
| `RDS` | `CA: RDS`, `RDS Info` | Misses `RDS-INFO` |
| `ABC` | `ABC`, `ABC (WABC NY)`, `ABC News 24`, `ABC Family` | Offers other networks |
| `CBS` | `CBS HD`, `CBS Sports Network` | Offers another network |
| `NBC` | `NBC`, `NBC Sports Network`, `US: NBC East` | By design and tested |
| `FOX` | `FOX HD`, `Fox News` | Offers another network |
| `Sky Sports Main Event` | two spellings match | Misses `SKY SPORT MAIN EVENT` |
| `The Sports Network` | none | Names a page uses in full never match an abbreviation |

`nameWords` reductions that show the cause: `TSN-3` becomes `[3]`, `ESPN-2`
becomes `[2]`, `BEIN-SPORTS-1` becomes `[sports, 1]`, `A&E` becomes
`[a, and, e]`.

## 4. Manual pass on Windows

### 4.1 Setup and gating

| Case (from #50) | Result | How seen |
|---|---|---|
| With a Brave key and an AI provider, What's on is offered | **Pass** | Both "Ask AI" and "What's on" chips appeared in Search once a query had 3+ characters |
| Settings show the Brave key section under the AI provider | **Pass** | "Web search for What's on", "Brave Search key saved", Remove button |
| No Brave key: What's on not offered | Not run live | Needs removing the key. Unit test covers gating. |
| Key but no AI provider: not offered, Settings says a provider is needed | Not run live | Needs removing the provider. Unit test covers gating; the copy exists in `web_search_section.dart`. |
| Wrong Brave key: rejected in plain words, no lookup | Not run | Needs typing a bad key into a paid service |
| Key survives a restart | Not run | The Brave key was entered after the last restart and the app was not restarted again. The AI provider, stored the same way, had survived earlier restarts (its consent rows date from 2026-10-15), but that is not proof for the Brave key. |
| Key not carried by Move to another device | **Pass by code** | No Brave key reference in any `lib/data/transfer` file |
| Removing the key hides the feature | Not run | Would force the owner to re-enter a billed key |

### 4.2 Consent

| Case | Result | Notes |
|---|---|---|
| First lookup shows a consent naming Brave and the AI provider | **Pass** | "Send data to OpenRouter? What's on will send this to OpenRouter: Your search text, which goes first to Brave Search to find web pages; then your search text with those pages' titles and summaries. Nothing about your channels or sources." |
| Consent says the data sent | **Pass, with a gap** | Names the search text. It does not mention the timezone name that is also sent (section 5). |
| Declining sends nothing | **Pass by UI only** | After "Not now" the normal results returned, no What's on view and no spinner. **No network capture was taken**, so "no traffic to either service" is not confirmed. |
| After revoking in Settings, the next lookup asks again | **Pass** | Switched What's on off in Settings, AI features; the next lookup showed the consent again. |

### 4.3 Lookups

The device clock read 9:39 PM on Saturday 2026-11-28 when these were run.

| # | Query | Result |
|---|---|---|
| 1 | `Canada NHL` | **No result.** "Pages came up for "Canada NHL", but none gave a time and a network for an upcoming airing." |
| 2 | `Maple Leafs next game` | **Wrong.** See 4.4. |
| 3 | `USA Meet the Press` | **No result**, same wording. A safe failure, not an invented airing. |
| 4 | `asdfgh` | **Pass.** Same "nothing" wording, no error screen. |
| 5 | `NFL games this Sunday` | **No result**, same wording. |

Hit rate: 0 correct, 1 wrong, 4 empty (of which 1 was meant to be empty).

### 4.4 The one result, checked against its own source

Shown in the app:

> **Toronto Maple Leafs at Pittsburgh Penguins**
> Sat, Nov 28 - 6:00 PM - started 219 min ago
> Sportsnet
> "This is the national time. Your local station may air it at a different
> time, so check your local listings."
> Found on www.leafslurker.com
> "Found online at 9:39 PM. Times come from the pages linked; check one before
> relying on it." / "Search by Brave"

The source link opened the cited site's schedule page. That page says:

- **Next game:** Philadelphia Flyers at Leafs, **Monday, Nov 30, 7:30 p.m. ET**,
  on **Sportsnet+**.
- **Saturday, Nov 28, at Pittsburgh Penguins:** the row shows a **final score
  (OTL 2-3 OT)**, not a start time. The game was over.

What went wrong:

1. **A finished game was presented as live.** `whatsOnStartedWithin` is 4 hours,
   so a game that started 3 h 39 min earlier passes and is labelled "started
   219 min ago". A hockey game does not last that long, and the label reads as
   "on now", which also makes the "On your channels" tap meaningful for a game
   that is over.
2. **The 6:00 PM time does not appear on the cited page for that game.** The
   page gives a result there. The time came from somewhere the page does not
   show (a stale snippet, or the model), so "the source link opens the page the
   time came from" does not hold for this result.
3. **The correct next game was not returned**, although it was on the same
   page. #50's case "a specific team: one event, correct date and local time"
   fails.

The result passed every code check (offset present, source in the list, within
the window), which is the point: those checks cannot see that a page says the
game is over.

### 4.5 Correctness guards

| Case | Result |
|---|---|
| Every result shows a source link | Pass (one result) |
| Link opens the page the time came from | Opens the page; the page contradicts the result |
| Start time converted to local | Pass in the one result (6:00 PM local matches "219 min ago" at 9:39 PM). Not checked against the device's real zone name. |
| Change the device timezone and repeat | **Not run** (changes a system setting) |
| Network off: clear offline message, nothing cached shown as current | **Not run** (would drop the owner's session). By code, lookups are auto-dispose and never stored. |
| Slow provider: spinner and a way to cancel | **Not run.** The spinner shows; a cancel control was not seen. |
| Snapshot time shown | **Pass** ("Found online at 9:39 PM") |

### 4.6 On your channels (Advanced sources on)

| Case | Result |
|---|---|
| Event on a network you have: row appears, tap plays it | **Not shown.** The only result was on Sportsnet and no row appeared, consistent with that network not being among the kept channels. No positive match was produced. |
| A network you do not have: no row, no suggestion of elsewhere | **Pass** (Sportsnet, no row, nothing suggesting where else to watch) |
| Spelling variants | Not run live. Section 3.2 shows several that fail. |
| A network matching several channels offers all | By test and probe, yes (up to 6) |
| Advanced sources off: no matching | Not run live; by code, no accounts means no matches |
| No channel name, server address or account name in requests | **Not run** (needs a network capture). By code, the search sends `q` and `count`, and the model gets the query and the numbered results. |

### 4.7 TV and remote

Not run. No Android TV or Fire TV available for this pass.

## 5. Findings

Numbered so they can be filed.

1. **Finished events are shown as current** (section 4.4). The 4-hour window is
   too long for a game, and nothing reads a "final" or a score. Options: a
   shorter window for sports, show "may be over" past a typical length, or
   have the prompt skip anything with a result.
2. **The time a page does not state can still be shown.** The code cannot tell
   that the time is absent from the cited page. A cheaper honest signal: a
   result whose source snippet has no time near it is shown as unconfirmed.
3. **Empty results give no reason.** Four lookups said "none gave a time and a
   network" with no way to tell "the model returned nothing" from "the checks
   dropped it" from "the model's reply did not parse". That made the four
   empty results undiagnosable. A one-line debug reason (count dropped per
   check) would settle it.
4. **Impossible UTC offsets and hour 24 are accepted** (3.1). Reject offsets
   beyond +-14:00 and hour 24.
5. **Hyphenated channel names lose their first word** (3.2), because the
   country-prefix stripper treats `TSN-` as a prefix.
6. **No diacritic folding**, so `Télé-Québec` never matches `Tele-Quebec`. This
   matters for Canadian French networks.
7. **No space-insensitive matching**, so `ESPN 2` and `ESPN2` are different.
8. **Starts-with matching offers other networks** (`ABC` offers `ABC News` and
   `ABC Family`). Intended and tested, but taps may start the wrong network.
9. **The timezone name is sent to the AI provider** ("Now: ... (timezone)"), and
   the consent text says only "your search text". Either drop the name (the
   offset is enough) or say it in the consent.
10. **No daylight-saving test**, which #50 lists. Add one around a real change.
11. **The Brave check bills a request** ("Test" uses `weather`). That is stated
    in the settings copy; noted here for the cost record.
12. **Brave results are accepted if the URL starts with `http`**, which also
    admits a scheme such as `httpx://`. Require `http://` or `https://`.

### Status of these findings, 2026-11-28

Fixed the same day (architecture.md §21.6, pinned in `test/whats_on_test.dart`):

| # | Status |
|---|---|
| 1 | Fixed: window 3 h, "may be over" past 90 min, and the model marks finished events, which are dropped |
| 2 | **Open** on the Brave path. The Gemini path (grounding) ties a source to Google's own record instead |
| 3 | Fixed: an empty result says which checks emptied it |
| 4 | Fixed: strict time parsing |
| 5 | Fixed: a bare hyphen is not a country prefix |
| 6 | Fixed: accents folded |
| 7 | Fixed: spacing ignored |
| 8 | Changed: partial matches only when there is no exact one |
| 9 | Fixed: the zone name is no longer sent |
| 10 | Fixed: a daylight-saving test |
| 11 | Unchanged, as designed (stated in Settings) |
| 12 | Fixed: `http://` or `https://` only |

## 6. What this does and does not show

- **One weak model.** `openrouter/free` is a different free model per request
  and is the weakest likely setup. A capable model may do much better, and
  four of five results being empty may be mostly the model. The wrong result
  (section 4.4) is different: it is the checks letting a stale answer through,
  and a better model does not remove that.
- **Five queries is a small sample**, all on one evening, so the hit rate is a
  signal and not a measure. #50 asks to compare three answers against the
  league's schedule page; only one answer existed to compare.
- **No network capture**, so the privacy cases that need one (declining sends
  nothing, nothing about channels leaves the device) rest on reading the code.
- **Not independent of the page's own staleness.** The cited page is itself a
  fan site; whether the model read a cached older version of it was not
  established.

## 7. To finish the pass

1. Rerun the five queries, plus "Champions League final" and a weekly show on
   a Saturday, with a capable model, and compare each with its league or
   network schedule.
2. Capture the traffic of one lookup and one declined consent (a local proxy)
   to close the privacy cases.
3. Change the device timezone and repeat one query; do one run with the network
   off.
4. Produce one positive "On your channels" match, by looking up a network that
   is among the kept channels, and tap it.
5. Wrong Brave key and key removal, on a key the owner is willing to bin.
6. Android TV or Fire TV with a remote.
7. Fix findings 1, 4, 5, 6, 7, 9 and 10, then rerun the probes in section 3.
