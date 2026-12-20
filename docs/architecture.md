# Subnext Player — Architecture & Delivery Plan

*Name: **Subnext Player**, decided 2026-09-21 (Open items). Until then the working title was **Relay Player**, chosen to say what the app is: a general-purpose player that relays a stream from whatever source you point it at, rather than an IPTV app specifically. That idea survives in the code, where `Relay` still prefixes internal identifiers such as `RelayTheme`; it is not a name users see.*

Scope for this plan: Plex (personal library) + local device storage + SMB/CIFS network shares as the flagship, always-visible sources, with Xtream Codes API + M3U/XMLTV support built in but gated behind an opt-in "Advanced sources" toggle (§8), plus optional AI features powered by a user's own AI provider key (§9). Targeting Android phone/tablet, iOS, and Android TV/Fire TV, intended for public app store release.

---

## 1. Read this first: store policy risk

This is the part most likely to sink the project if skipped, so it comes before architecture.

**The technical category is legal.** A "bring your own playlist/credentials" IPTV client is the same category as VLC, Kodi, Perfect Player, or TiviMate — a generic media player. Neither Apple nor Google prohibits media players, and neither requires you to vet what URL a user types into a login field.

**The practical risk is real, independent of how clean your code is.** IPTV-category apps — even ones that are pure, content-neutral tools that merely play whatever URL a user supplies — have historically faced elevated review scrutiny and occasional removal from both stores following rights-holder complaints, sports-event-driven enforcement sweeps, and platform policy judgment calls about an app's primary purpose. Apple's App Store Review Guidelines don't have an "IPTV" clause specifically, but several existing rules bite: **2.3.1** (an app can be removed for promoting content/services it doesn't actually offer, if review deems the primary use case is unauthorized streaming), **5.0 "Legal"** (apps must comply with law everywhere they're distributed and won't be approved if they facilitate clearly illegal activity), and generic **4.2 minimum-functionality** scrutiny that Apple applies more aggressively to "just a player" apps than Google does.

**Decisions made to manage this risk (detailed in their own sections below):**

1. **Lead with Plex, local storage, and SMB — not IPTV.** Onboarding, the home screen, and store screenshots/description default to the general media-player experience. This gives the app a genuine, defensible "primary purpose" that isn't IPTV, the same way VLC is judged as a neutral tool rather than a piracy vector even though it can play anything.
2. **IPTV (Xtream/M3U) ships in the binary but is opt-in and hidden by default** (§8) — absent from onboarding, navigation, and marketing until a user explicitly enables "Advanced sources" in Settings. This is real, bounded risk reduction: it improves the primary-purpose framing, reduces the odds of being swept up in keyword-based automated triage or "best IPTV apps" discovery, and — most practically — keeps the feature architecturally decoupled enough that it could be disabled via an update without touching the core app if it ever draws a complaint.
3. **This does not exempt the app from disclosure to Apple's human reviewers.** The IPTV feature must be described in the App Review submission notes regardless of how deep it's buried in Settings. Concealing it from the reviewer would be a worse violation than disclosing it. No demo account is supplied: the app has no sign-in of its own, so reviewers test it as users do, with their own media, and the notes offer test access for Advanced Sources on request (§8.4).
4. **A "Provider Profile" import feature (§8.3) is data-only, never code** — a URL points to a JSON manifest the built-in Xtream/M3U client reads to pre-fill a connection form. It is explicitly not a downloadable plugin: apps that fetch and execute remote code are barred on iOS (Guideline 2.5.2, "may not download, install, or execute code which introduces or changes features or functionality") and flagged under Google Play's Device and Network Abuse policy ("downloading executable code from unauthorized sources") — and structurally resemble malware loader patterns that both platforms' automated scanning is built to catch. Treat this as a hard boundary, not a gray area.
5. Expect Play Store review and occasional post-publish DMCA-style takedown requests as an ongoing operational reality even with the above mitigations, not a one-time review gate. Budget for a fast counter-notice / reinstatement process.
6. Don't use real broadcaster/channel names, logos, or sports branding anywhere in your own marketing, screenshots, or app icon — that remains the single biggest trigger for both platforms' review, independent of the gating decision.
7. **Don't request Android's "All files access."** Google Play explicitly lists generic media playback under *invalid* uses of `MANAGE_EXTERNAL_STORAGE` ([Play Console Help](https://support.google.com/googleplay/android-developer/answer/10467955?hl=en)) — §7.1 covers the compliant alternative (`MediaStore` + Storage Access Framework).
8. **AI features (§9) carry their own, separate disclosure obligations if a cloud AI provider is used** — Apple's Guideline 5.1.2(i) requires naming the provider and getting explicit pre-transmission consent. This is unrelated to the IPTV risk above; treat it as its own compliance checklist item, not something the Advanced Sources gating covers.

None of this blocks building the app — it just means "publish to app stores" needs its own checklist alongside the engineering one. Section 13 (roadmap) and Section 15 (testing) turn this into concrete backlog items.

---

## 2. High-level architecture

**Foundational decision: this app has no backend.** Every source is user-supplied, every credential is device-local, every AI call goes directly from the device to the user's own provider. There is no server of ours in any data path. This is a deliberate architectural commitment, not a gap to be filled in later, and it pays for itself several times over: no server costs, no data-controller obligations under GDPR, nothing to subpoena or seize when a rights-holder complaint arrives (§1.5), and a genuine privacy story that reinforces the neutral-tool framing the whole store-policy strategy rests on. §16 covers the one narrow, deliberately-bounded exception (crash reporting) and lists what must never be added.

Layered, feature-first structure — standard for a Flutter app this size:

```
lib/
  core/            # theming, routing, error handling, env config
  data/
    xtream/         # Xtream Codes API client + DTOs (compiled in, gated by feature flag)
    m3u/             # M3U/M3U8 + XMLTV parser (gated by feature flag)
    provider_profiles/ # Provider Profile fetch + schema validation (data-only importer, §8.3)
    plex/            # Plex auth (PIN flow), server/library discovery, playback sessions
    filesystem/      # MediaStore/SAF local access, SMB client, local HTTP proxy bridge
    ai/              # AiProvider clients: text generation + transcription, per provider (§9)
    local/           # Hive/Isar boxes: accounts, favorites, history, EPG cache, feature-flag/consent state
  domain/
    models/          # Account, Channel, Movie, Series, Episode, EpgProgram, FsEntry, AiProvider
    repositories/     # ContentRepository (Xtream, M3U, Plex) + FileSystemRepository (local, SMB)
  features/
    accounts/         # add/switch/remove sources across all protocols
    advanced_sources/  # the opt-in gate: toggle + Xtream/M3U account UI + Provider Profile import (§8)
    live_tv/            # only reachable when Advanced Sources is enabled
    movies/
    series/
    local_network/       # folder-tree browsing UI for local storage + SMB shares
    epg/                  # only reachable when Advanced Sources is enabled
    ai_assistant/          # AI provider settings, consent dialogs, search/recommendations UI (§9)
    player/                 # playback screen + controls, subtitle generation/translation entry points
    favorites_history/
    search/                  # extended with AI-assisted natural-language mode when a provider is configured
    settings/
  platform/
    mobile/                  # phone/tablet layouts
    tv/                       # Android TV / Fire TV leanback layouts, D-pad focus handling
```

**State management:** Riverpod (or Bloc if your team already standardizes on it) — either works fine here; Riverpod tends to reduce boilerplate for a content-repository-driven app like this. A simple `advancedSourcesEnabledProvider` boolean (persisted in local storage) gates route visibility and Home tab composition — straightforward to implement, no build-time flavoring needed since it's a runtime toggle, not a compile-time one.

**Two repository shapes, not one.** Xtream, M3U, and Plex all fit a `ContentRepository` interface — `getLiveChannels()`, `getMovies()`, `getSeries()` — because they're all fundamentally category/item catalogs. Local storage and SMB shares are a *tree*, not a catalog: folders containing files and other folders, with no inherent "movie" vs "series" categorization. That gets its own `FileSystemRepository` interface (`listDirectory(path) -> List<FsEntry>`) and its own UI surface (§12) rather than being merged into the Movies/Series tabs the way Plex is.

---

## 3. Data model (core entities)

| Entity | Key fields | Notes |
|---|---|---|
| `Account` | id, name, protocol (`xtream` \| `m3u` \| `plex`), host, username, password, m3uUrl, epgUrl, plexToken, plexServerId | Catalog-shaped sources; stored encrypted at rest (see §14). Xtream/M3U accounts only creatable when Advanced Sources is enabled (§8) |
| `NetworkShare` | id, name, protocol (`smb`), host, shareName, username, password, domain | SMB connection profile — separate from `Account` since it's tree-shaped, not catalog-shaped |
| `Category` | id, name, type (live/vod/series) | From Xtream categories, inferred M3U group-title, or Plex library section |
| `Channel` (live) | streamId, name, logoUrl, categoryId, epgChannelId | Xtream/M3U only — stream URL built as `{host}/live/{user}/{pass}/{streamId}.{ext}` |
| `Movie` (VOD) | streamId, name, posterUrl, plot, year, rating, containerExt | Xtream: `get_vod_streams`/`get_vod_info`. Plex: library item of type `movie` |
| `Series` | seriesId, name, posterUrl, plot, cast, genre | Xtream: `get_series_info` seasons/episodes. Plex: library item of type `show` |
| `Episode` | id, seriesId, season, episode, streamId | |
| `EpgProgram` | channelId, title, start, end, description | Xtream `get_short_epg` or parsed XMLTV — not applicable to Plex or filesystem sources |
| `FsEntry` | path, name, isDirectory, sizeBytes, mimeType, sourceId | A file or folder under a `NetworkShare` or local device root |
| `ProviderProfile` | name, protocol, hostTemplate, portTemplate, iconUrl, notes | Ephemeral import shape (§8.3) — parsed from a fetched JSON manifest and used to pre-fill an `Account` form; not persisted itself |
| `AiProvider` | id, name, kind (`anthropic` \| `openai` \| `gemini` \| `openai_compatible` \| `local`), apiKey, baseUrl, model, capabilities (textGeneration/transcription) | Stored encrypted at rest like other credentials; `apiKey` nullable for `local` (§9) |
| `AiConsentRecord` | providerId, dataCategory, grantedAt | One row per (provider, data-category) the user has explicitly consented to, per Apple 5.1.2(i) (§9.3) |
| `FavoriteItem` | itemType, itemId, accountId (or sourceId) | |
| `HistoryItem` | itemType, itemId, positionSeconds, lastWatchedAt | Plex can additionally sync this server-side (§6); filesystem items keyed by path |

Local persistence: **Isar** or **Hive** for these (fast, no native SQL needed); avoid `sqflite` unless you specifically want relational queries — this data is document-shaped.

**Credential storage rule — be precise about this, it's an easy and serious mistake.** The secret-bearing fields above (`password`, `plexToken`, SMB `password`, `apiKey`) are shown in the entity tables to describe the *logical* model. They must never be written into the Isar/Hive record. **Neither Isar nor Hive is encrypted at rest by default** — a Hive box is a plain file on disk, and enabling Hive's AES option still leaves you holding the key. The rule:

- Secrets live **only** in `flutter_secure_storage` (Keychain on iOS, EncryptedSharedPreferences/Keystore on Android), keyed by the owning entity's `id`.
- The Isar/Hive record persists everything else (id, name, protocol, host, username, server id) and holds *no* secret material — the repository layer joins the two on read.
- This also makes credential deletion atomic and auditable, which matters for the consent-revocation flow in §9.3.

---

## 4. Xtream Codes API integration

Core endpoints you'll call against `{host}/player_api.php`:

- `?username=&password=` — auth + account/server info (expiry, status, `is_trial`, `allowed_output_formats`)

**🔴 `max_connections` is a player-lifecycle constraint, not a Settings detail.**
Phase 0 measured a real line with `max_connections: 1`, which is the common
case. One concurrent stream, total. The player must therefore guarantee it
never holds two open at once:

- **Channel zapping must stop the current stream before opening the next**, not
  open-then-stop. The natural implementation — start the new one, then tear the
  old one down — is the wrong one here, and fails in a way that looks like a
  flaky provider rather than a client bug.
- No preview-while-playing, no second window on desktop, no picture-in-picture
  of a *different* channel.
- A dead channel that never yields a frame must **release the connection on
  timeout** (§10), or it burns the user's only slot.
- A crash or force-quit can leave the connection held server-side until it
  times out, so the next launch fails with no visible cause. Surface
  `active_cons` and `max_connections` in Settings so the user can see this
  rather than guess.
- `&action=get_live_categories` / `get_live_streams&category_id=`
- `&action=get_vod_categories` / `get_vod_streams&category_id=` / `get_vod_info&vod_id=`
- `&action=get_series_categories` / `get_series&category_id=` / `get_series_info&series_id=`
- `&action=get_short_epg&stream_id=&limit=` (rolling EPG) — full-guide EPG is usually a separate XMLTV export endpoint (`{host}/xmltv.php?username=&password=`)

Stream URLs are constructed client-side, not returned by the API:
- Live: `{host}/live/{username}/{password}/{stream_id}.{ext}` (ext typically `ts` or `m3u8`)
- VOD: `{host}/movie/{username}/{password}/{stream_id}.{ext}`
- Series episode: `{host}/series/{username}/{password}/{episode_id}.{ext}`

> **These URLs never reach a screen or a log, 2026-10-31.** A channel that
> would not open showed libmpv's error as is, and libmpv names the address it
> failed on: the whole URL above, line password included, on a TV's error
> screen, found while testing the live reconnect on the emulator. dio's errors
> carry the API's `username` and `password` query parameters the same way, and
> library and source error screens printed them raw. `redactAddresses`
> (`lib/core/redact.dart`) now replaces any `scheme://` address with "(address
> hidden)" wherever such text is shown (the player's error, the shared empty
> state, the network tab) and in the player's log lines. Whole addresses, not
> only the credentials: the host names the provider (§1). Pinned by
> `test/redact_test.dart` and a player test that fails without it. Any new
> place that shows a source's raw error must go through it too.

Wrap all of this in `XtreamClient` with typed response models (`json_serializable` or manual `fromJson`), timeouts, and retry-once-on-5xx logic — IPTV panels are frequently flaky. This entire client is only reachable through the Advanced Sources gate (§8).

### 4.1 Catalogue scale and category filtering

Phase 0 measured a real panel and the numbers are far past what a naive
implementation survives (see PHASE0_FINDINGS.md Q6):

| Call | Items | Payload |
|---|---|---|
| `get_live_streams` | 15,951 | 5.3 MB |
| `get_vod_streams` | 69,397 | **26.2 MB** |
| `get_series` | 7,375 | — |
| categories (live / vod / series) | 466 / 156 / 83 | small |

Fetching, decoding and holding ~100,000 catalogue items is not viable on a
phone and is hostile on a Fire TV stick (§11). **The user does not want most of
it either** — 706 distinct groups, of which any given person cares about a
handful.

**The design: filter at the category level, and never fetch the rest.**

The ordering matters, because it is what turns this from a storage optimisation
into a bandwidth one:

1. Fetch **categories only** — `get_live_categories` / `get_vod_categories` /
   `get_series_categories`. Small, fast, and enough to show the user what
   exists.
2. Let the user choose which categories to keep.
3. Fetch streams **per selected category** — `get_vod_streams&category_id=N`,
   which §4 already lists — and never call the unfiltered endpoint at all.

> **One exception, 2026-11-28 (#48): searching channel names.** The Live TV
> category picker's search can now look through channel names across every
> category the hidden words leave in. That cannot be answered from category
> names, and one call per category would be hundreds of requests to a line
> that may allow one connection (§4), so it makes the unfiltered
> `get_live_streams` call (5.3 MB on the Phase 0 panel) once. Only when the
> person switches the search to *Channels*: never in setup, never for Live
> TV, never in the background, and the list is dropped when the picker
> closes (`xtreamAllLiveChannelsProvider`, auto-disposed). The screen says
> it is fetching every channel, and roughly how much, while it loads. VOD
> keeps the rule without exception: its unfiltered list is five times the
> size. `XtreamClient.allLiveStreams` carries the same note. **Not measured
> on a device**: how long a 5 MB parse takes on a Fire TV stick is unknown.

This is strictly better than fetching everything and filtering afterwards: the
26 MB is never transferred, so the saving is in network, memory *and* storage
rather than storage alone.

**Selection UI — checkboxes first, patterns as a power tool.** A list of
categories with checkboxes is usable by everyone; a regex box is not, and this
app's primary-purpose framing (§1) is a general media player, not a developer
tool. So:

> **Changed 2026-11-28 (#48): the choice saves itself.** Until then nothing
> was kept until Save, so leaving the category or channel picker any other
> way (Back, a remote's Back, Home) threw the choice away, which people did
> without noticing. The category picker now writes when it is left, however
> it is left, and when the app is hidden while it is open; the button says
> *Done*. The channel picker hands its choice back on Back as well as Done
> whenever something changed. *Committing* below now means leaving the
> screen. **Why not on every tap:** a save makes a new account object, and
> Live TV, still alive under Settings, refetches every chosen category's
> channels for a new account; per-tap saves would do that on every tick.
> One write per visit costs what Save did. **What was given up:** backing
> out of a change without keeping it; undoing it by hand is now the only
> way. Pinned by `live_tv_settings_test.dart`, including the control that
> leaving unchanged writes nothing.
>
> **Check channels (#48).** The channel picker can play each channel of a
> category in turn, muted, with the one being tried shown small above the
> list, and mark which gave a picture: a tick and how long it took to tune,
> or a cross and *No picture*, *Failed* or *Stopped*. Once a run ends the
> list is sorted working, untried, failed, and *Keep the N that work* ticks
> exactly those. Once anything is checked, *All / Working / Not working*
> narrows the list, and Check runs over what is shown, so a second pass over
> only the failures is one tap. Each row has a play button that opens the
> channel in the player, so a verdict can be confirmed by eye; it is off
> while a check runs, since the check holds the one connection. §4 shapes it: one channel at a time, stop before every
> open with 1.5 s between, a 12 s limit that releases the slot, a stop when
> the app is hidden, and it runs only from Settings, where the player is
> not, so the preview is the one stream rather than a second beside one.
> "Works" is §10's rule, the position running for 2 s, so a single frame
> followed by a stall is not a working channel. Results live in memory for
> the process, never on disk: a channel dead tonight may work tomorrow.
> Colour is the accent against dimmed ink, with an icon and a word, because
> the eight tokens (§12.2) have no green or red and colour alone would not
> do. Pinned by `channel_checker_test.dart` against a fake engine (never two
> streams open, stop before each open, cancel releases). **Open:** whether a
> run of quick opens trips a provider's abuse detection, and whether 12 s
> and 1.5 s are right on a real line; nothing here has been run against a
> panel (MANUAL_TESTING.md §6c). The emulator's clock-without-picture
> (CLAUDE.md) would make every channel "work" there.

- The primary control is a searchable, checkable category list.
- A **pattern field is offered alongside it as a bulk selector** — type
  `^(NL|DE):` or `4K` to toggle many at once. It acts on the selection, it does
  not replace it, and the user always sees the resulting checkbox state before
  committing. Support plain substring matching as well as regex, and never let
  an invalid pattern fail anything — just match nothing and say so.
- Selection is **opt-in, not opt-out**. Default to nothing selected with a
  prompt to choose, rather than everything selected with a prompt to prune.
  With 706 groups, opt-out means a first run that downloads everything, which
  is the case being avoided. It also avoids a first-launch screen full of
  brand-named categories (PHASE0_FINDINGS.md Q4 — a real store-screenshot
  hazard under §1.6).
- Re-openable from Settings → Sources; changing it re-syncs only the delta.

**Even filtered, parse off the main isolate** — but see §5's revised guidance,
which Phase 0 also corrected: the rule is *don't move bulk data across an
isolate boundary*, not *always use `compute()`*.

This applies to Live and Series as much as VOD, and it lives behind the
Advanced Sources gate (§8) like the rest of the Xtream client.

**Live TV groups by the chosen categories (2026-09-28).** The tab used to
flatten the selection back into one list, which on a remote meant scrolling
past every channel of every chosen category. It now shows them grouped:
Favourites first, then each chosen category, with All as the old flat view. A
row of chips on phone and tablet; on a TV, categories in a column on the left
and channels on the right. A search always covers every group. The rules are in
`lib/features/live_tv/channel_groups.dart`.

This needed the category *names*, which were never stored: the picker saved
ids only. It now saves the names for live categories alongside the ids, and
saves the ids in the panel's order rather than the order they were ticked, so
the groups read in the order the viewer saw in the picker. A line saved before
this has no names; the tab fetches the category list once to label it rather
than showing "Category 3", and the picker stores them at its next save. The
names are the panel's own labels, often streaming-service brands (PHASE0_FINDINGS
Q4). Showing them in the app is fine; the §13 Phase 6 rule that store assets
never show Advanced Sources screens covers this one too.

**Refreshing the channel list (2026-11-01).** The chosen categories' channels
were fetched once per process and kept in memory. Nothing fetched them again
except a restart, a change to the categories, channel picks or hidden words,
or *Try again* on an error page. On Android TV the process can live for days,
so a channel the panel added or renamed did not appear. Now:

- **A Refresh action.** Beside the search box on phone, tablet and desktop;
  on a TV, the last row of the category column. A button beside the search
  box was tried on the TV first and could not be reached: `RelayFieldTraversal`
  leaves Left and Right in a text field to the caret, deliberately, so Right
  never left the field. The list stays on screen while it reloads, and a
  refresh that fails keeps it and says so.
- **A quiet refetch of a stale list,** when the app comes back to the front
  or the tab opens with a list over six hours old. Six hours is a guess:
  line-ups change rarely, and the case is a TV left on its home screen
  overnight. A failure here says nothing; nobody asked.
- **All categories failing is now an error.** Each category's failure is
  still swallowed so one bad category costs only its own channels, but when
  every one failed the list came back empty and read as "Those categories
  returned no channels", with no way to retry. It now throws, which the first
  load shows with *Try again* and a refresh reports while keeping the old list.
- **No automatic retry on this provider.** Riverpod 3 retries a failed
  provider up to ten times with a growing delay. With the panel down, a
  refresh spun for about half a minute before saying anything, asking every
  category again each round, against a line §4 says may allow one
  connection. Refresh and *Try again* are the retries, as for AI search.

Pinned by `test/live_tv_refresh_test.dart`, including a TV test that walks to
the row with the D-pad and fails without it. Seen on the Google TV emulator
against a real panel: the row reached from the last category, a spinner while
fetching, the list kept on screen. The stale refetch on resume is unit tested
only.

**"What do you watch?" opens the picker (2026-11-03).** Setting up a
subscription used to end on the group list above: hundreds of categories
under names such as "DE", "GER" and "Germany" as three groups, with Pattern
and Hide words beside them. The selection rules in this section are
unchanged; what changed is the first thing the picker shows.

- **Chips, as a bulk selector.** Countries and languages and, for Live TV,
  kinds of channel (news, sport, kids, films, documentary, music,
  entertainment). Tapping one sets the ticks to the categories that are in a
  chosen place and, when a kind is chosen, of a chosen kind. As with the
  pattern box, the chips act on the selection, the result is visible before
  Save, and nothing is chosen until one is tapped. Opt-in holds.
- **The group list is Fine-tune**, one press away, with a way back to the
  chips and the same Continue. A change made by hand there and then a chip
  tapped asks before replacing it, because the chips cannot know about a
  category ticked one at a time.
- **When it opens:** in setup, and whenever nothing is chosen yet. Someone
  coming back from Settings to a choice they already made lands on the list,
  as before.
  **Reachable from the list too, and it shows what is chosen (2026-11-29).**
  Until then the way back to the chips existed only when the screen had opened
  on them, so someone returning to a choice had to untick by hand to change
  countries. The footer under Fine-tune now always offers the chips, and on
  opening them a country's chip is on when *all* its categories are chosen. If
  the selection is exactly what those chips reach, the next chip adds or removes
  a country without asking; if a category was ticked on its own or a country is
  only part chosen, the next chip asks before replacing, as above. So "USA,
  Canada and India and nothing else" is three taps, and adding a fourth is one.
  Checked against the category names of one real line (466): 11 USA, 8 Canada
  and 49 India categories placed, 259 unplaced (not all of them countries).
  14 "Bollywood" categories were unplaced and now count as India; that reverses
  the earlier choice to treat the word as not a place.
- **Check a whole choice in one run (2026-11-29).** Checking which channels
  play (#48) existed only inside one category, so "just Canada" meant eight
  categories and eight presses of Check. The picker footer now has *Check these
  channels*, which opens one screen that reads the channel list of each ticked
  category in turn (never the whole line, so §4.1 holds), runs the same
  one-connection checker over all of them, and ends in *Keep only the working
  channels*. Results are the same store as the per-category screen, so neither
  repeats the other's work, and Start only plays channels with no verdict yet,
  which makes Stop then Resume cheap. Keeping acts only on categories checked
  all the way through: all working keeps the category whole, some working
  narrows it to those (a fixed list, as the channel picker already says), none
  working takes the category out of the selection. A half-checked category is
  left alone, because an unknown channel is not a failed one. It asks before
  it removes anything, and what it does is written when the picker is left,
  like every other change there.
  **Time is the cost and is not measured.** One channel at a time is §4's
  rule, so at roughly 4 to 14 s a channel (the checker's 2 s play, 1.5 s gap and
  12 s timeout) a hundred and fifty channels is on the order of ten to thirty
  minutes. The screen says so up front, from eight seconds a channel, which is
  a guess. Not yet timed on a phone or a TV.
- **What is on now, under a channel in Live TV (2026-11-29).** Where a guide has
  been added, a Live TV row shows the programme on now and when it ends, in a
  second line under the name. **Only what is certain is shown.** A channel is
  tied to a guide channel by the line's own `epg_channel_id` equalling a guide
  channel id, or by an identical name once the region prefix, quality tags and
  brackets are off; a name that fits two guide channels shows nothing. Measured
  on one real line against two public guides: Canada 208 channels, 64 with an
  `epg_channel_id`, 33 matched by id and 71 more by exact name (50% placed);
  USA 1,032 channels, 1 with an id, 202 placed by exact name (20%). The line's
  own ids are not the way in (Phase 0 already found most channels have none).
  No looser rule was tried, so the rest show nothing; a looser tier would need
  its wrong-match rate checked by eye first.
  **Lazy, so Live TV is never slower for it.** Nothing starts until a row is
  built, then it waits three seconds with rows still on screen, and leaving the
  tab first cancels it. It reads **only a guide already on the device** and never
  downloads one, so opening a channel list does not cost tens of megabytes on
  mobile data: the guide arrives when a What's on search fetches it. The scan
  is one pass in its own isolate that keeps only the programme on now and the
  next for each guide channel (a few thousand short entries); rows then look
  their channel up, and only rows that are built ever do. The result is held
  30 minutes. Any failure is silent: the row is what it always was. The cost
  not measured is that pass on a phone or a TV (about 16 s for the US file on
  desktop, for a search).
- **The region and kind are guesses from names** (`category_facets.dart`),
  like the language guess under §12 Search. A short code counts only as a
  whole leading word or a part of its own, in capitals, so "IT" in an English
  title is not Italy. Languages are filed under a country where that is how
  people would look for them (Tamil under India). A category the guess cannot
  place is never lost: the screen counts those and points at Fine-tune.
  Tested only against made-up names in the shapes one real panel used; **how
  well it places a different provider's names is not known yet.** The tables
  are English plus the words seen most in the draft languages.
- **Languages are said once, for all of IPTV (2026-12-18).** A country chip
  is not a language: India reached every Indian language a panel files, 29
  movie categories for someone who watches Hindi and English, and there was no
  way to say so short of unticking the rest in Fine-tune. The *Your languages*
  chips at the top of the screen set one list (`viewingLanguagesProvider`,
  stored on the device) that Live TV, Movies and Series all read. It narrows
  what a chip reaches, never what Fine-tune lists, and only by a category
  whose name *states* another language (`leftOutByLanguage`, which reuses
  `languageOfCategory`). **A name that states none ("DESI MOVIES", "|IN|
  KIDS") is kept**, a rule the user chose over hiding on a weaker guess; a
  wrongly shown category costs a glance and a wrongly hidden one is never
  found. Counts on the chips are of what a tap reaches, and the screen says how
  many categories the languages left out. Measured 2026-12-18 on the author's
  line with English and Hindi: India 29 to 12 (movies), 15 to 5 (series), 20 to
  9 (live). Known misses: a category filed under the wrong country code on the
  panel ("|DE| BOLLYWOOD") reads as German and is left out; a trailing
  "[EN]" is read as English only after a spelled-out language fails; and
  series names carry their country as a trailing "[IN]", which `regionOf` does
  not read, so those reach the India chip by their spelled-out names alone.
  The setting has no screen in Settings yet, only the chips here. Not tried in
  the running app on a device (MANUAL_TESTING.md).
- **Live TV has a region row over its category chips (2026-12-18).** A line
  with hundreds of chosen categories gave a chip row that could not be
  scrolled through. The row above it (All, then CA, USA, and so on, largest
  channel count first, **Other** last) narrows the category chips and the list
  to one place, from the same `regionOf` guess as the picker, applied to the
  category's name. It appears only with two or more places; a search ignores
  it, like the category chips; Favourites belongs to no region. Phone, tablet
  and desktop only: the TV column is unchanged, because TV focus here cannot be
  tested without a device. A weakness inherited from the guess: a panel that
  files "ENGLISH US | ..." puts it all under English, not under the US.
  Not tried against a real line on a device.
- **Live TV opens on the last channel list, and on the last chips (2026-12-18).** Opening the tab asks the panel once per kept category (`xtreamChannelsProvider`), which on a line with a couple of hundred categories took tens of seconds before anything showed. Measured the same day against the one panel tried: 799 categories and about 47,400 channels in all; a category call took 0.4 to 1 s, nearly all of it waiting rather than transfer; the one unfiltered `get_live_streams` took 2.5 s but is 16 MB, which stays ruled out for Live TV (above). Not measured: the app's own time to first list, or whether the panel served the calls in parallel, so the tens of seconds is an estimate from the per-call time and the 6,586 channels in the list. The default chips are not the cause: they only filter a list that is already loaded. So the last list is kept in the library cache box (`live_channel_cache.dart`, keyed to the kept categories and picks) and shown at once; if it is over six hours old a fetch runs behind it and replaces it. Settings, Privacy clears it with the rest. The first load after setup is as slow as before. The region and category last chosen are also remembered per line (`liveTv.chips.<account>`), and a choice that has gone reads as All. Possible next step if the first load matters: fetch only the last region's categories first. Not yet tried on a device.
- **Counts are categories, never channels.** A channel count would mean
  fetching the streams of every category, which this section exists to avoid.

Pinned by `test/category_facets_test.dart` and
`test/category_picker_chips_test.dart`; the chips, the Connected screen and
the review are in the D-pad audit (`test/dpad/dpad_screens_test.dart`), which
found on its first run that `RelaySurface(onTap:)` rows show no ring it counts
and add a second, ringless stop through their InkWell; the new rows use
`RelayTappable`. Older `RelaySurface` rows elsewhere were not rechecked.

## 5. M3U / XMLTV fallback

- Parse M3U with `#EXTINF` tag attributes (`tvg-id`, `tvg-logo`, `group-title`) to reconstruct categories and EPG linkage; a small hand-rolled parser is plenty (playlists are simple line-based text) — no need for a heavy package.
- Parse XMLTV (`.xml`/`.xml.gz`) for EPG; `xml` package + manual gzip decode covers it. Use the event/streaming parser, never a full DOM.

**Parsing rule — corrected by Phase 0 measurement. Read this before reaching for `compute()`.**

An earlier version of this plan said "always parse in a background isolate via
`compute()`". Measured against a real 40 MB playlist (167,862 entries), that
advice produces the *slower* implementation:

| | Main isolate | `compute()` |
|---|---|---|
| M3U, 40 MB | **422 ms** | **1,033 ms** ← 2.4× slower |
| XMLTV, 0.24 MB | 57 ms | 37 ms |

`compute()` spawns an isolate and **copies data across the boundary** — the
whole payload in, the whole result list back. On a large payload that copy
dominates and the parse itself is comparatively cheap. The crossover is payload
size, which is why the small XMLTV file shows the opposite result.

Both figures above are unacceptable for different reasons: 422 ms on the main
isolate is ~25 dropped frames, a visible freeze, so staying on the main isolate
is not the answer either.

**The actual rule is: don't move bulk data across an isolate boundary.**

- Stream the download *into* a long-lived isolate rather than materialising a
  40 MB string and handing it over.
- Parse there, and return only what the UI needs — compact records, or better,
  write straight into the on-disk cache from inside the isolate and return a
  count.
- Reserve `compute()` for CPU-heavy work on *small* inputs, which is the
  opposite of this shape.
- Combine with §4.1 category filtering so the bulk payload is never fetched at
  all — the cheapest parse is the one you skip.

This lands hardest on Fire TV (§11), the weakest hardware in the matrix, so
treat it as a correctness requirement rather than an optimisation to revisit.
- Because M3U carries no VOD/series structure, treat M3U-sourced content as "Live only" in the UI unless `group-title` conventions clearly separate Movies/Series (common but not guaranteed) — set expectations in onboarding copy rather than guessing wrong.

**🔴 EPG data quality: plan for an empty guide, because it is the likely case.**

Phase 0 measured one real provider and the guide could not function at all:

| Measure | Result |
|---|---|
| Live channels with no `tvg-id` (M3U) | **166,402 / 167,862 — 99.1%** |
| Live channels with no `epg_channel_id` (API) | 14,491 / 15,951 — 91% |
| XMLTV export | 1,544 `<channel>`, **0 `<programme>`** |
| Channel id quality | `AMC.us` reused for every "ESPN+ EVENT" entry |

Two independent failures — almost nothing is linkable, and there is no schedule
data to link it to. This is a provider-data problem rather than an app bug, but
the app owns the consequence:

- The EPG guide (§12 screen 7) **must have an explicit, explained empty state**.
  An empty grid with no explanation reads as broken software, and this will be
  many users' first impression of the feature.
- Say which of the two failed — "this provider supplies no guide data" is
  different from "none of your channels carry a guide id", and only the first
  is worth contacting the provider about.
- Do not gate access to channels on guide data. Category navigation is
  independent and *does* work: `group-title` was present on all but 9 of
  167,862 entries.
- Treat a populated guide as the exception when estimating the value of EPG
  work in §13.
- Also gated behind Advanced Sources (§8).

> **Re-checked 2026-11-01, and the per-channel endpoints too** (PHASE0_FINDINGS.md,
> Q6): `get_simple_data_table` and `get_short_epg` are empty for every sampled
> channel, with or without an id, and the XMLTV export still has no programmes.
> So on a panel like this, guide data can only come from outside it. Proposed
> design. **Built 2026-11-29 for What's on only** (§21.6): guide URLs the person
> adds, searched on the device. Not built: the EPG grid screen, automatic
> matching as suggestions, `Account.epgUrl` as a list. Original proposal:
>
> - **Guide URLs the person adds**, several per account in priority order
>   (`Account.epgUrl` becomes a list). Plain XMLTV, parsed like the panel's own.
>   The app ships no URL, no list of suggested guides and no named project,
>   for the same reason it ships no provider directory (§8.3).
> - **Automatic matching, as suggestions.** In order: an exact id match, but
>   ignoring any id the panel gives to more than one or two streams (the
>   `AMC.us` case); then a normalised name match against every
>   `<display-name>`, with country prefixes (`UK:`, `US |`), quality tags
>   (`FHD`, `4K`, `HEVC`, `50fps`) and brackets stripped, but **time-shift tags
>   such as `+1` kept**, since a `+1` channel's schedule is an hour later;
>   then a fuzzy score with the category or prefix as a country hint and an
>   identical logo URL as a bonus. High scores apply automatically, a middle
>   band is offered to confirm, and when the top two candidates are close
>   nothing is chosen automatically. Numbered event channels (`EVENT 00`) are
>   skipped: no guide describes them.
> - **Manual mapping wins.** "Guide channel…" on a channel searches the
>   guide's channel list; "accept suggestions" works per category. The
>   person's choices are kept apart from the automatic ones so a re-match
>   never overwrites them, keyed by account and stream id with the normalised
>   name as a fallback for panels that renumber.
> - **Cost.** 16k channels against a guide of 10k or more is too many pairs to
>   score naively: block candidates on shared tokens first, run it in the
>   long-lived isolate writing straight to the cache (the Q4 lesson), and only
>   for the categories the person selected (§4.1).

> **A panel with its own guide (2026-12-08).** A second panel does carry one,
> through both `get_short_epg` and `xmltv.php` (PHASE0_FINDINGS.md, Q8): 31%
> of its 21,904 streams have programmes behind them. So "no guide" stays the
> case to plan for, but it is one of two. The panel's per-channel guide is
> keyed by stream id, so unlike a guide the person adds there is no matching
> to get wrong. The plan, cheapest and most certain first:
>
> 1. **Now and next in the live player. Built 2026-12-08.** One
>    `get_short_epg` call when the channel opens, beside the stream and never
>    before it, then one when the programme on now ends; none while the
>    stream is released. An empty answer ends the asking for that channel. Any
>    failure is silent. Shown under the title in the player's title bar, in
>    the same words as a Live TV row. Times come from the listing's Unix
>    timestamps, never its `start` text, which is in the server's zone with
>    no offset. Placeholders ("No EVENT Today") are never shown.
>    **Why so few calls:** whether a guide call counts against a one-stream
>    line (§4) is not known. On the panel measured it did not disturb the
>    stream, but the control (a second stream) also played, so that proves
>    nothing.
> 2. **Detection, per account. Built 2026-12-08** (`panel_guide.dart`). Up to
>    five tagged channels, spread over the chosen ones, are asked once; one
>    answer with listings is enough. Held for the session and asked again
>    after 12 hours. Every other use below waits on it, so a panel with no
>    guide costs those five calls and nothing more.
> 3. **Live TV rows. Built 2026-12-08.** A tagged row on screen for 0.8 s
>    asks `get_short_epg`; at most two calls in flight for the whole app; the
>    answer is held until the programme on now ends, 30 minutes at most. An
>    untagged channel is never asked (it answered empty on the panel
>    measured). The panel's line wins; a guide the person added still fills
>    the channels the panel does not cover.
> 4. **What's on. Built 2026-12-08** (Settings, AI features, TV guide). Where
>    detection found a guide, a card offers that account's `xmltv.php`, with
>    the size said plainly; it is added only on a tap, and checked like any
>    address. Search needs the whole file, and this panel's is 257 MB
>    unpacked. **Known cost not handled:** the file is stored unpacked, and
>    Live TV's row scan (§4, "What is on now") reads it every 30 minutes,
>    though for that account's channels the API line already wins.
> 5. **Channel guide (§12 screen 5's strip). Built 2026-12-08.** A guide
>    button beside each row, like the star, opens that channel's whole guide
>    (`get_simple_data_table`: past days, future days, catch-up marks), at
>    what is on now. Every row is a focus stop, since on a TV focus is what
>    scrolls; OK plays the one on now live, a kept past airing from its
>    start, and shows the full description otherwise.
> 6. **Guide grid (§12 screen 7). Built 2026-12-08, deliberately small.** Six
>    hours from half an hour ago, the group Live TV had open, rows lazy as in
>    3 with up to 12 programmes each. One focus stop per channel; Left and
>    Right move the time by half an hour, a drag or the arrows do with a
>    pointer, OK opens the channel guide. Per-programme cells were left out
>    because Down would then land wherever the next row's cells line up.
> 7. **Catch-up. Built 2026-12-08.** `/timeshift/{user}/{pass}/{minutes}/
>    {YYYY-MM-DD:HH-MM}/{id}.{ext}`, in the line's live format, opened as a
>    seekable non-live item with no history (an airing is kept 2 or 3 days).
>    The start is written in the panel's own clock: the offset is read from
>    `server_info` (`time_now` against `timestamp_now`). **The one panel
>    measured runs on UTC, so a non-zero offset has never been seen working.**

## 6. Plex integration (personal library)

Scope decision: **personal library only** (Movies/TV Shows/Music from a user's own Plex server or servers shared with them) — not Plex's Live TV/DVR feature, which is Plex Pass– and tuner-gated and would add scope for a small slice of users. It can be revisited as a later phase if there's demand.

**Status of the API:** Plex exposes a developer portal (`developer.plex.tv`) but is explicit that it is "not officially reviewing, approving, or endorsing community developer-built tools at this time" — so there's no certification gate blocking basic access with a user's own token (same trust model as Xtream credentials), but also no official support guarantee or SLA. Treat it like a well-documented community API, not a formal partner integration.

**✅ Phase 0 verdict: adopt `dart_plex`, with two mandatory workarounds and standing caution.**

Validated against a real server: PIN flow, server discovery, library browse and
direct play all work, and quickly (PIN 347 ms, resources 444 ms, sections
956 ms, direct play to first frame 244 ms). Two defects were found within an
hour of first use, **both of which silently produce a broken flow rather than
an error**:

1. **`createPin()` must be called with `strong: false`.** The default
   (`strong: true`) yields a 25-character code, but `plex.tv/link` accepts only
   the 4-character form — so the default hands the user a code they cannot
   enter anywhere. The package's own docstring promises a 4-character code,
   contradicting its own default.

   *The link on the code screen, 2026-11-12.* From user feedback: on a phone
   at first run, "plex.tv/link" was hard to read, a few dim characters inside
   a sentence. It is now bold, in full ink, underlined in the accent colour,
   and on a phone or tablet it opens plex.tv/link in the browser, saying so
   if nothing can (`plex_link_screen.dart`). On a TV it is bold text and not
   a control, since many TVs have no browser. **The code cannot be passed in
   that link.** No documented parameter fills in plex.tv/link's field, so
   the person still types the 4 characters ("Copy code" helps on the same
   phone). Plex's `app.plex.tv/auth#?clientID=…&code=…` page does take the
   code, but only a *strong* PIN, which plex.tv/link refuses (item 1). A
   phone could use that flow with no code to type at all. Not tried: opening
   plex.tv/link with a made-up code, which could link a stranger's device if
   the page auto-submitted.

   *Built the same day: sign in in the browser.* On a phone or tablet the
   first button is now "Sign in with Plex". It makes a **strong** PIN
   (`PlexService.startBrowserLink`, the deliberate exception to defect 1,
   guarded the other way round) and opens the auth page with it. The same
   2 s poll finds the token, and the screen also checks the moment the app
   returns to the front, since the person comes back by switching apps and
   iOS may pause the timer meanwhile. The poll and that check cannot both
   act on one approval (`_claim`). There is no `forwardUrl`: custom schemes
   are reported not to redirect, and an https one would leave the person on a
   web page. "Use a code instead" stays, under the button and on the waiting
   panel. If nothing can open the page, the app falls back to a code and
   says why. TVs keep the code only. Checked against real Plex: a strong PIN
   and its auth page, opened in a signed-in browser, showed "Subnext Player
   would like to sign in to your Plex account". Approval was deliberately
   not given, so the step from approval to token is covered only by the
   shared poll, which the code flow already exercises.
2. **`universalVideoUrl()` omits `hasMDE=1`, so transcode cannot work at all.**
   PMS 1.43 rejects the universal endpoint with a bare `HTTP 400` without it.
   Append `&hasMDE=1` to the returned URL and add `'hasMDE': '1'` to the
   decision params. The string `hasMDE` appears nowhere in the package.

**Also: "direct play" is not the universal endpoint.** `universalVideoUrl(directPlay: true)` still routes through `/video/:/transcode/universal/`; the server reports *"App cannot direct play this item. Direct play is disabled."* Real direct play is the media **Part key** (`/library/parts/{id}/{ts}/file.mp4`) — a plain byte-range file, which is what this section describes and what media_kit handles like any progressive source. Walk `metadata → media → parts` to get it.

**Standing caution:** two defects in the two most important flows, found
immediately, says how little of this package has been exercised against a real
server. Verify every `dart_plex` call path against a real server before relying
on it, do not treat the docstrings as load-bearing, and keep the ~1 week
hand-rolled fallback costed and ready.

**Watch state and On Deck (2026-09-22), read from the code, not yet run against
a server.** Continue watching now merges Plex's On Deck, and posters and
episode rows show `viewCount` / `viewOffset`. Two things in the package shaped
that, and both are this caution applied:

- **`hubs.continueWatching()` is avoided.** It parses `/hubs/continueWatching`
  as a flat `MediaContainer.Metadata` list, but hub endpoints nest their items
  under `MediaContainer.Hub[].Metadata`, so it most likely returns nothing.
  The per-library `/library/sections/{id}/onDeck` (`hubs.sectionOnDeck`) is
  flat, and querying only the libraries mapped to Movies and Series also keeps
  hidden libraries hidden. If a real server shows the hub call working after
  all, this note is wrong and should say so.
- **Shows get no watched state.** A show's is `leafCount` against
  `viewedLeafCount`, which `PlexMetadata` does not parse. Films and episodes
  only, until the raw fields are read. Nor is there a call to remove an item
  from On Deck, so dismissing a Plex tile is remembered on the device only.

**Original assessment, retained for context:** [`dart_plex`](https://pub.dev/packages/dart_plex) is a pure-Dart client (no native plugins, so it works across all target platforms) whose documented surface covers PIN-flow auth, server discovery, library browsing/search/filtering, streaming URLs, transcode session management, playback reporting, and playlists. On paper it's exactly the right shape and would avoid re-implementing the protocol from scratch.

**But apply the same skepticism here that §7.2 applies to `smb_connect` — more, in fact, because this is the flagship integration.** As of this writing `dart_plex` is at **v0.1.2, first published only days ago, with 4 likes and ~118 downloads**. It is pre-1.0, essentially unproven in the field, and has no track record of responding to breaking changes in Plex's API. A well-documented README is not evidence that the transcode-session lifecycle works against a real server under real conditions. Concretely:

- Treat it as a **Phase 0 spike item on equal footing with media_kit and SMB** (§13), tested against a real server for both direct play and forced transcode — not as a settled dependency.
- **Have the fallback costed before you start.** Plex's HTTP API is well enough documented publicly that hand-rolling the subset this app actually needs (PIN auth, `/resources`, library sections, item metadata, transcode start/ping/stop, scrobble) is a bounded piece of work — roughly a week — not a research project. The `dart_plex` decision is therefore reversible; just decide it deliberately in Phase 0 rather than discovering it in Phase 1.
- Whichever way it goes, keep all Plex protocol detail behind the `ContentRepository` implementation so swapping the client later touches one directory.

**Auth flow (materially different from Xtream/M3U — needs its own "Add account" UI variant):**
1. App requests a PIN from plex.tv, gets a code + a link.
2. User opens the link (in-app webview or system browser) and approves the app via their existing Plex account login.
3. App polls plex.tv until the PIN resolves to an `X-Plex-Token`.
4. Standard headers (`X-Plex-Client-Identifier`, `X-Plex-Product`, `X-Plex-Version`, `X-Plex-Device`, `X-Plex-Device-Name`) are sent on every request — worth centralizing in one interceptor.
5. App calls plex.tv's resources endpoint to list the user's accessible server(s) — their own plus anything shared with them — and lets them pick one (or auto-pick if there's only one).

**Content mapping into the domain model:** Plex library *sections* (Movies, TV Shows, Music, etc., user-defined per server) map to `Category`; items within map to `Movie`/`Series`/`Episode` per §3. Metadata (poster art, plot, cast, year, rating) comes directly off each item's payload — richer than what Xtream typically provides.

**Playback — the one place Plex is more complex than Xtream:**
- *Direct play*: Plex serves the original file via HTTP range requests when the format/codec is compatible with the requesting device — simple, media_kit handles this like any progressive/byte-range source.
- *Transcode*: when direct play isn't viable, the server starts a transcode session and serves HLS output. Your player layer needs to: start the session, send periodic keep-alive pings while playing (Plex sessions time out without them), and explicitly stop the session on pause/exit — this is real lifecycle logic that Xtream/M3U don't need at all. Build this as a `PlaybackSessionController` used only by the Plex repository implementation, so it doesn't leak complexity into the Xtream/M3U paths.
- Progress reporting: Plex supports scrobble/progress-update calls so "continue watching" state can live server-side (synced across the user's other Plex apps too) in addition to your local `HistoryItem` cache — a nice differentiator worth doing since it's cheap once the session controller exists.

**UX implication:** a Plex account effectively contributes its own Movies/Series categories to the always-visible Movies/Series tabs — this is flagship functionality, not gated behind Advanced Sources.

### 6.2 Jellyfin and Emby, and one interface for all three (added 2026-10-16)

Jellyfin and Emby are personal media servers in exactly Plex's sense: the
user's own library, on the user's own server, signed in with the user's own
account. That keeps them inside §1's primary-purpose framing, flagship sources
beside Plex rather than anything behind Advanced Sources.

**One interface.** `MediaServer` (`lib/domain/models/media_server.dart`) is
everything the app asks of a server: libraries, every title in one, search
within the libraries the user kept, an item, its children, a show's
episodes, On Deck, watched, progress, direct play, a download, and artwork.
Answers come back as neutral `MediaSection` and `MediaItem` values. Plex
(`PlexService`) and Jellyfin/Emby (`MediaBrowserService`) implement it, and
nothing above `lib/data/` knows which one it holds: the library tabs, search,
show pages, Continue watching, the player, downloads (§18), offline sync
(§18.6), episode rules (§18.7) and the watch trackers (§19) all work for all
three. `connectedServersProvider` lists every kind; each kind's own session
controller signs in and out.

`CatalogSource.plex` and `PlaybackKind.plex` became `.server`, because they
mean any of the three. Both still write `plex` on disk: the string is inside
every stored favourite, dismissal, history entry and cached library, so the
rename changed no stored data. Download records keep their `plex:` keys for
the same reason.

**Jellyfin and Emby share one client.** Jellyfin began as a fork of Emby and
the two still share the API used here (`/Users/{id}/Items`, `/Shows`,
`/Sessions/Playing`, `/Videos/{id}/stream`). Where they differ is how a
request authenticates, and only that branches on the kind: Jellyfin takes
`Authorization: MediaBrowser ..., Token=...` and an `ApiKey` parameter on
media URLs; Emby takes `X-Emby-Authorization` with `X-Emby-Token`, and
`api_key`. Which one a server is comes from `/System/Info/Public`, which
needs no sign-in (`ProductName` "Jellyfin Server" or "Emby Server").

- **Signing in.** Address first, so the server can say what it is. When a
  Jellyfin server has **Quick Connect** on, that is the default: a six-digit
  code here, approved from a phone or computer already signed in, so a TV
  never types a password. Otherwise, or by choice, username and password.
  The access token is kept in secure storage with the server's id, name and
  address (§3); the password is never stored. A stable per-install device
  id is sent, because both servers list devices by it.
- **Playback is direct play only**, as for Plex (§10): `/Videos/{id}/stream`
  with `static=true` serves the original file with byte ranges, and no
  transcode is ever asked for. A download is `/Items/{id}/Download`, which
  the server serves only to a user the owner allows downloads, the same rule
  §18.5 records for a shared Plex server.
- **Progress** uses the session API: started once, then progress, then
  stopped. A stopped report for a session that was never started (an offline
  watch replayed, §18.6) starts one first, so the server has one to close.
- **Artwork carries no credential.** Both servers serve
  `/Items/{id}/Images/Primary` without auth, so unlike Plex's (§3) a stored
  poster path and the URL made from it hold no token.
- **External IDs** (IMDb, TMDB, TVDB) come from `ProviderIds` on every item,
  and from Plex's `Guid` tags; they are what a watch tracker (§19) matches on.

**Not done, and why.**

- **Move to another device** (§17) does not carry a Jellyfin or Emby
  sign-in, for the reason it does not carry Plex: the token belongs to this
  device's id on that server. Quick Connect on the TV is the answer instead.
- **Transcoding** is not offered, as on Plex. *2026-11-01: proposed for Plex
  first in §22; Jellyfin and Emby follow once sign-in is verified (§22.8).*
- **Signing out** removes the server here only. The token stays valid on the
  server until its owner removes the device there; there is no single call
  that ends just this device's session on both products.

**Verified against a fake server only** (`test/media_browser_test.dart`: both
auth styles, the `/emby` fallback, paging a 450-title library, item mapping,
play and download URLs, the session sequence, Quick Connect). On 2026-10-16 a
real Jellyfin's public endpoint (no sign-in) answered as "Jellyfin Server",
version 12.2, with Quick Connect enabled, which matched what the client
expects; nothing signed in was run. Jellyfin 12 is newer than the API
documentation this was written from, so the `ApiKey` parameter and the
session calls are the first things to check (MANUAL_TESTING.md).

## 7. Local device storage and SMB/CIFS network shares

This is the VLC-style feature: playing whatever's already on the device or on a home NAS/Windows share, no account/login model at all beyond (for SMB) server credentials. Also flagship, always-visible functionality — not gated. Scoped to **local storage + SMB** for this phase; FTP, WebDAV, and UPnP/DLNA discovery follow the same patterns below and can be added later as separate `FileSystemRepository` implementations if there's demand.

**Choosing categories, as built (2026-10-09).** A flat list of 466 categories was
unusable on a TV (about three visible rows and a keyboard to get anywhere), so the
picker now opens on **groups** found from the names (`groupCategories`). Nothing
is configured and no scheme is assumed, because the real panel used all of these
at once: a bare country, "Country ➾ Genre", "PREFIX | NAME", year buckets
("BOLLYWOOD (2016-2018)", "(2024) HOLLYWOOD"), a "24/7" prefix, and one-offs. The
leading part of each name, with years and quality tags removed, is its key;
categories sharing a key form a group; a longer name joins the group it extends;
singletons that open with the same word cluster; the rest go to "Everything
else", so every category is somewhere and none is dropped. On that panel Movies
went from 156 categories to about 15 groups (Hollywood 61, Bollywood 17, ...).
Separators are matched by arrow *ranges*, not one glyph: the panel used U+27BE and
a list of the arrows seen would miss the next panel's. A *Chosen* switch shows
only what is selected, and search and the regex pattern still work across
everything. **Channels inside a category:** for Live TV only, each category has a
*Channels* button to keep a few of its channels ("USA ➾ News" holds 555 and
nobody wants them all). Picks are stored per category on the account
(`liveChannelPicks`), apply wherever channels are fetched (`pickChannels`), drop
with their category, and "keep the whole category" is the default and the empty
state, so picking every channel is stored as whole and a channel the panel adds
later is not silently left out. **Series do not group:** they are named by streaming
service or network, one category each, so 68 of 83 on the real panel land in
"Everything else". A group over 20 categories is therefore browsed by letter
(`alphabetiseAbove`): sorted A to Z by what is shown, with a chip per letter that
jumps to it (rows have a fixed height so a jump is arithmetic, since a lazy list has
not built the rows below the screen). **Hidden words (2026-10-09).** A list of words and phrases the user never wants to
see ("Pakistan", "Germany", "south indian"), edited from a *Hide words* chip in
the picker. One list for every panel, kept in the settings box, because it records
a taste and not a property of a line. Matching is by **whole word**, case ignored
(`HiddenWords`): "UK" hides "UK ➾ News" and leaves "Ukraine" and "Luke Cage" alone,
and a phrase must match as a phrase, in order. It applies to category names in the
picker (groups, search, *Select all* and the pattern tool never see a hidden
category) and to channel names in Live TV and the channel picker (`withoutHidden`).
It does **not** apply to movie or series titles: hiding by title is a much bigger
decision. Nothing disappears silently: the picker says how many are hidden and has
a *Show them* switch, and adding a word un-ticks anything already chosen that it
matches and says so, saving nothing until Save like every other change here.
Movies and series get no item-level picking yet:
a movie category can hold thousands of titles and needs a different screen.
### 7.1 Local device storage — compliant approach

Per §1.7, this must avoid `MANAGE_EXTERNAL_STORAGE`. Two complementary pieces, both standard for compliant media players:

- **Library scan**: query Android's `MediaStore` API (`MediaStore.Video`, `MediaStore.Audio`) for a "everything on this device" view — this is the privacy-friendly, Play-policy-approved way to enumerate media files without broad storage access. Needs a small platform channel or a maintained plugin wrapping `MediaStore` queries.
- **Folder browsing**: Storage Access Framework via `file_picker`'s directory picker (`getDirectoryPath`), which returns a persistable URI you keep permission to across app restarts (`takePersistableUriPermission` under the hood) — lets a user point at "my Videos folder" once and have it stick, without ever granting the app broad filesystem access.
- **iOS equivalent**: `UIDocumentPickerViewController` in folder mode, with a security-scoped bookmark persisted for repeat access. Worth validating during the spike whether a folder the user added as a network location inside iOS's Files app (iOS supports adding SMB/WebDAV shares since iOS 13) is reachable this way — if so, iOS may not need your own SMB client at all, only Android and desktop would.
- **iOS also needs a second, separate path for video already in Photos.** The document picker does not see the Photos library, which on iOS is where a large share of a user's own video actually lives — so "play what's on my device" is half-broken without it. Use `PHPickerViewController` (the modern, permission-free picker: the user selects, and you receive only what they picked, with no library-wide authorization prompt). This is the closest iOS analogue to Android's `MediaStore` scan and should be treated as a required piece of §7.1 rather than an extra.

### 7.2 SMB/CIFS — the harder case

**✅ Phase 0 verdict: the design below is correct. Build it as written.**

- **Native `smb://` does not work** — but not for the reason predicted. libmpv
  does not report a missing `libsmbclient`; it refuses the URL as a safety
  policy: *"Refusing to load potentially unsafe URL from a playlist."*
  `--load-unsafe-playlists` would bypass that and **must not be used** (§10).
- **`smb_connect` 0.0.9 works**, first try, on every operation: `connectAuth`
  177 ms, 17 shares in 124 ms, `listFiles` 134 ms, and — the make-or-break case
  — a random-access read returning the full 64 KB from offset 121,929,919 in
  142 ms. Without working seeks the bridge could only stream start-to-finish.
- **The loopback bridge works and libmpv seeks through it.** Three distinct
  range requests were observed, and the middle one is the proof: libmpv jumped
  to the final 16 KB to read the container index, then returned to byte 5,963
  to begin playback. A bridge that ignored `Range` would have looked correct on
  the first request and failed precisely there. **Implementing `Range` is not
  optional.**

**Still untested — failure behaviour, not the happy path.** The remaining risk
is what `smb_connect` does when the network misbehaves, which is Phase 2 scope:
NAS disappearing mid-playback, Wi-Fi drop and reconnect, whether a dropped
connection surfaces an error or hangs, and whether a connection survives a full
episode. Budget error-handling time for these rather than assuming the clean
results above generalise.

- media_kit/libmpv documents local file and HTTP/HTTPS support; it does **not** document SMB support, and prebuilt libmpv binaries typically aren't compiled with `libsmbclient`. Treat "does `smb://` just work" as unvalidated, not assumed — test it directly in the Phase 0 spike before building anything else around it, since the answer changes the design.
- If direct support isn't there (likely outcome): implement the SMB client in Dart with [`smb_connect`](https://pub.dev/packages/smb_connect) (cross-platform, SMB 1.0/CIFS/2.0/2.1 — but lightly maintained: 15 likes, ~750 downloads, last published ~19 months ago as of this writing, so budget spike time to confirm it actually works reliably rather than trusting the package description outright), and bridge playback through a **local loopback HTTP server**: spin up a tiny server on `127.0.0.1` (the `shelf` package is enough) that reads bytes from the SMB client and re-serves them as a normal HTTP byte-range stream; media_kit then just opens `http://127.0.0.1:PORT/...` like any other HTTP source. This is the same pattern VLC itself uses internally, and it means every non-catalog protocol you add later (FTP, WebDAV if it also turns out to need it) reuses the same bridge instead of teaching the player engine new protocols one at a time.
- SMB connection lifecycle (connect, handle drops/reconnects, close) is real state to manage — model it the same way as the Plex `PlaybackSessionController` from §6 rather than inventing a second pattern.
- Credentials (host, share name, username, password, domain) go in `NetworkShare` (§3), stored via `flutter_secure_storage` like every other credential in the app.

### 7.3 UX implication

Local/SMB content doesn't get merged into Movies/Series the way Plex does — it's shown as its own "Local & Network" section with breadcrumb folder-tree navigation (§12), since an arbitrary folder has no inherent movie/series categorization. Favorites and continue-watching still work at the individual file level.

## 8. Advanced Sources: gating IPTV and importing Provider Profiles

This section is the answer to "IPTV shouldn't be a feature that ships front-and-center by default." It's built, tested, and shipped with the rest of the app — just not exposed until a user opts in.

### 8.1 Why an opt-in toggle over the alternatives

Two other approaches were considered and set aside for this version:

- A true on-demand *download* of the IPTV feature (Android's Play Feature Delivery via Flutter's [deferred components](https://docs.flutter.dev/perf/deferred-components)) is real and store-sanctioned, but Android-only — Flutter deferred components have no iOS equivalent — so it can't be the whole-app answer, only a possible future Android-specific enhancement.
- A fully separate companion app (IPTV as its own listing, talking to the core app via inter-app communication) gives genuine risk isolation but roughly doubles store-ops overhead (two listings, two review pipelines) and has a much weaker inter-app mechanism on iOS. Worth revisiting later if the single-toggle approach proves insufficient, but not the starting point.

The opt-in toggle is the cheapest option that still captures the main benefit: it controls what onboarding, the home screen, and store marketing look like, which is what the "primary purpose" judgment calls in §1 actually hinge on. It doesn't hide the feature from Apple's reviewers (§8.4) or from static analysis of the binary — see §1's honest accounting of what this does and doesn't buy you.

### 8.2 Behavior

- Settings gains an "Advanced sources" section containing a single toggle, off by default on first install.
- While off: no Live TV tab, no Xtream/M3U entries in "Add source," no EPG guide screen — they simply don't exist in the navigable app.
- Turning it on surfaces a short, specific disclaimer ("you're about to connect a third-party IPTV provider or playlist using credentials you supply; the app does not provide, host, or endorse any content or provider") that must be acknowledged before the Xtream/M3U account forms become reachable — separate from, and in addition to, the general onboarding disclaimer in §1.3, since this is a materially different consent moment.
- The toggle is freely reversible; turning it back off hides the tab/entries again but doesn't delete configured Xtream/M3U accounts, so re-enabling restores them.

> **The acknowledgement can be opened from Add source, 2026-11-03.** Add source
> said "turn on Advanced sources in Settings" and linked there, on the reading
> that the acknowledgement had to happen in Settings. The bullets above ask
> only that it comes before the account forms are reachable. Sending someone
> who had just said "I have an IPTV subscription" to Settings, and leaving them
> there once the switch was on, was the first place the setup read as a tool
> for experts. Now the off-state line in Add source has a *Set up Live TV*
> button that opens **the same dialog** (`advanced_sources_consent.dart`) and,
> on yes, goes straight to the form. What did not change: while off, Add source
> still shows no Xtream entry, no tile and nothing greyed out, only that one
> muted line and its button; the dialog's no-content and rights sentences are
> word for word what they were. It gained short headings and a third point
> (the login stays on this device), which are new consent text for the draft
> languages' review (lib/i18n/README.md). The line used to be a text link a
> remote could not reach and was missing from the TV and desktop rail; it is a
> focusable button on both. Decided by the account owner, 2026-11-03, over
> showing a full Live TV card in Add source while off, which would have needed
> this section rewritten. Pinned by `test/live_tv_consent_test.dart`.

### 8.3 Provider Profile import (data-only)

A convenience for adding a provider without hand-typing host/username/password: paste a URL to a small JSON manifest, the app fetches and parses it, and pre-fills the Xtream or M3U account form. This is explicitly **not** a plugin-loading mechanism — see §1.4 for why that distinction is a hard line, not a style choice.

- Fetch over HTTPS only; parse against a strict schema (`ProviderProfile` in §3: name, protocol, host/port template, icon URL, free-text notes) and reject anything with unexpected fields or malformed values.
- Never interpret any field as code or a template that executes — every field is a plain string or number consumed as form-fill data, nothing more.
- Cap what a profile can influence: it can only pre-fill *your* existing Xtream/M3U account form fields, never reach outside that (no local file paths, no arbitrary network destinations beyond the one host field, no app-behavior changes).
- **We do not host, curate, or link a directory of provider profiles — explicitly and permanently out of scope.** Maintaining a public repo of profile JSON files (or an index listing several) was considered and rejected: publishing a list of IPTV providers moves the project from "neutral tool the user points wherever they like" to "curator of provider sources," which is exactly the primary-purpose framing §1 spends its entire risk analysis defending. It would be the single most legally exposed asset in the project, it would be the first thing cited in a rights-holder complaint, and it buys only a small typing convenience. The importer accepts any HTTPS URL the user already has; where that URL came from is not our concern and must not become our concern.
- Lives in `data/provider_profiles/` (§2) and is only reachable once Advanced Sources is enabled, alongside the manual Xtream/M3U forms it feeds into.

### 8.4 Store submission checklist item

Regardless of the toggle, Apple's App Review Information must disclose the IPTV feature in full: what it is, that it is off by default, the acknowledgement it sits behind, and that the app supplies no provider (§1.3). The notes live in `fastlane/metadata/ios/review_information/notes.txt`.

No demo account is supplied. The app has no sign-in of its own, and reviewers test it the way users do, with their own media; the notes offer test access for Advanced Sources on request. If a reviewer asks, credentials go into App Store Connect only, typed by the account owner, never into this repo. (Until 2026-09-23 this section required a standing demo Xtream account under Guideline 2.1; the account owner decided against it that day.) On Play, "no sign-in" is declared as "some functionality is restricted" with instructions and no credentials, since 2026-10-31, when a reviewer read the optional SMB form as a login wall; the reasoning is in `docs/STORE_LISTING.md`.

## 9. AI Features (bring-your-own AI provider key)

Same ethos as the rest of the app: no built-in paid AI service, users connect their own provider. Scope for this version: natural-language library search, recommendations drawn from the user's own library and history, auto-generated subtitles for files that lack them, and subtitle translation.

### 9.1 Two different technical shapes, one settings surface

- **Text generation** (search, recommendations, translation): a prompt/context in, text out. Anthropic (Messages API), OpenAI (Chat Completions), Google Gemini (`generateContent`), a generic OpenAI-compatible endpoint (covers most self-hosted or third-party OpenAI-API-shaped services in one config), and a local/self-hosted option (e.g. Ollama on the user's own LAN) all fit one `TextGenerationClient` interface, implemented per provider — the generic-compatible and local options can share one implementation class parameterized by base URL and optional key, since they speak the same wire format.
- **Transcription** (auto-generated subtitles): audio in, timestamped text out. Not every provider above offers this — initially only OpenAI's Whisper-style endpoint is planned; Anthropic and Gemini don't currently expose a comparable endpoint, so the UI for this specific feature should only list transcription-capable providers, not every configured provider. Reconfirm provider capabilities at build time since this changes.

`AiProvider` (§3) stores provider kind, key (nullable for local), base URL, model, and which capabilities it supports; credentials go through `flutter_secure_storage` like every other credential in the app. No provider configured means no AI UI surfaces anywhere — each AI-touched feature independently checks for a capable provider before showing itself.

### 9.2 Feature designs

- **Natural-language search**: the user's query plus a compact index of library metadata (titles, years, genres, short plot text — not full file paths or anything beyond what's already shown in the UI) goes to the configured text-generation provider, which returns ranked matches the app resolves back to real library items.

  > **Chunked, streaming, checked search, 2026-10-09.** The first version sent the library cut at its first few hundred titles, so on a 3,000-title library most of it was never searched, silently ("James bond Movies" found nothing because the films were past the cut). It is now sent in parts of 600 titles (at most 8, so 4,800 titles; past that the screen says "Searched the first N of M titles"), two requests at a time, and the grid fills in as each part answers; picks keep arrival order so nothing on screen moves. Findings that shaped it:
  >
  > - *Bare index numbers are unverifiable.* A model that answers `[631, 632, ...]` is indistinguishable from one that is right, and weak free models do exactly that. The prompt now asks for `number. title` and a pick is kept only if the number and the title agree (`parseCheckedPicks`); anything else is dropped. This does not make the model smart: a weak model still picks wrong-but-real titles (seen on the emulator: Dr. Strangelove and Diary of the Dead beside the Bond films). It only stops invented ones.
  > - *Riverpod retries a failing provider up to 10 times with backoff.* Left on, one failing search became a burst of requests against a rate-limited free tier (a test control showed 3 become 6). Retry is disabled on `aiSearchProvider`; the one retry that exists is per part (`aiSearchRetries = 1`), with a "Search again" button when parts still fail. The recommendations provider has not been audited for the same hazard.
  > - One part failing does not fail the search; only all parts failing does. A short answer says how many parts were not searched.
- **Recommendations**: same client, prompted with a summarized view of library contents plus recent `HistoryItem` entries, explicitly scoped to "recommend from what's already in your connected sources" rather than suggesting content to acquire — keeps this clearly a library-navigation aid, not something that reads as sourcing content.
- **Auto-generated subtitles**: extract the audio track from a local/SMB/VOD file, send to a transcription-capable provider, cache the result as a standard `.srt`/`.vtt` alongside the played item (or in local storage keyed by file, since write access back to the source isn't guaranteed). This is a long-running job with progress UI, not an instant round trip — plan the player screen's "generate subtitles" entry point accordingly. **Two hard constraints shape this feature and neither is optional:**

  - **The 25 MB request cap.** OpenAI's transcription endpoint rejects uploads over 25 MB, and the newer `gpt-4o-transcribe` models keep that cap (and add their own audio-duration limits). A feature-length film's audio track exceeds this even as compressed mono — so the pipeline is necessarily *extract → downmix to mono, low-bitrate → **split into chunks** → transcribe each → re-stitch with corrected timestamps*. Chunk on silence boundaries where possible and overlap adjacent chunks by a few seconds so words aren't cut mid-utterance, then de-duplicate across the overlap. Budget for this explicitly: chunking and timestamp re-stitching is the majority of the work in this feature, not a detail, and the §13 Phase 3.5 estimate should reflect that.
  - **iOS will kill this job in the background.** iOS does not grant arbitrary long-running background execution for an upload-and-poll loop; a 90-minute movie's transcription will be suspended if the user leaves the app. Either scope it as foreground-only with explicit "keep this screen open" UX and a resumable job (checkpoint completed chunks so an interrupted run resumes rather than restarts), or drive the uploads through a background `URLSession` transfer, which the system *will* continue — but which constrains you to plain file uploads and callback handling. Decide which before building; retrofitting resumability is painful. Android is far more permissive here (a foreground service covers it), so this is an iOS-specific design constraint, not a shared one.
- **Subtitle translation**: send existing subtitle text (already segmented, small payload) to the text-generation provider with a target-language instruction; cache the translated track the same way as generated subtitles.

### 9.3 Apple Guideline 5.1.2(i) — data-sharing disclosure (cloud providers only)

Apple's guideline (effective November 2025) requires naming the specific third-party AI provider and getting explicit, pre-transmission, per-category consent before any user data is sent to it — this is now a concrete, current requirement, not a general best practice:

- Settings → "AI Features" lists each configured provider by its real name (OpenAI, Anthropic, Google), never generic "AI service" language.
- The first time a specific feature is about to send data to a specific cloud provider, show a consent dialog naming both the provider and the data category (e.g., "Your search text and library titles will be sent to OpenAI" / "Audio from this file will be sent to OpenAI for transcription") — a separate consent moment per feature × provider pairing, not one blanket AI opt-in. Record each grant in `AiConsentRecord` (§3).
- Settings retains a per-integration on/off control so users can review and revoke consent later without deleting the stored key.
- **The local/Ollama and generic-compatible-pointed-at-localhost paths don't trigger this flow at all**, since no data leaves the device/local network to a third party — worth defaulting new users toward this option in the UI copy, since it also sidesteps this entire consent-flow requirement for that path.

### 9.4 Google Play considerations

Play's AI-Generated Content policy is comparatively light for this use case: it centers on not producing offensive/prohibited output, and appears to give lighter treatment to apps using AI to enhance an existing feature (search, recommendations, subtitles) rather than standalone generative-AI apps. Still worth building in basic guardrails — a system prompt scoping responses to library-search/recommendation/subtitle tasks, and a simple way for a user to flag unexpected AI output. This is an actively evolving policy area (Google has signaled further AI-app policy tightening through 2026) — re-verify current requirements shortly before submission rather than relying on this snapshot.

### 9.5 UX note

AI features are independent of Advanced Sources (§8) — they apply across Plex/local/SMB just as much as Xtream/M3U, so they're not part of that gate and remain available (once a provider is configured) regardless of whether IPTV is enabled.

## 10. Video playback engine

**Recommendation: [`media_kit`](https://github.com/media-kit/media-kit)** (libmpv-backed) over `video_player`/`better_player` (ExoPlayer/AVPlayer-backed) as the primary engine, specifically *because* this is a multi-source app:

- IPTV streams are frequently raw MPEG-TS over HTTP with inconsistent muxing, non-standard HLS variants, and mid-stream codec/bitrate hiccups from cheap panels. `libmpv` (via media_kit) is *reported* to tolerate this better than ExoPlayer/AVFoundation. **⚠️ Phase 0 did not evidence this claim** — the panel tested emitted clean, well-formed TS (100/100 packets carried the `0x47` sync byte), so it exercised nothing ExoPlayer would have failed. Either test a worse panel before relying on this argument, or drop it and stand on the evidenced reasons below, which are sufficient on their own.
- It also handles Plex's two playback modes (direct-play byte-range files in almost any container, and HLS transcode output), arbitrary local files, and the local-proxy HTTP streams from §7 without needing a second engine — one player pipeline for every source type in this plan.
- media_kit supports desktop too, which costs nothing now and is useful if you ever want a companion desktop build.
- Trade-off: slightly bigger binary size (bundles libmpv) and you lose iOS/tvOS's native hardware-decode-everywhere guarantees that AVPlayer gives you — worth a short spike (3–5 days, covering Plex and SMB as well as Xtream) against 2–3 real provider streams, a real Plex server, and a real SMB share before committing, since this is the one architectural decision worth validating empirically before building the rest.
- Fallback plan if media_kit underperforms on a specific source: `better_player` (ExoPlayer-based) as a per-stream fallback engine, selected automatically on playback error. **Not built, 2026-10-15:** a second engine was weighed and deferred (§10.2); what exists instead is the seam it would plug into.
- **The ffmpeg licensing decision belongs here, in Phase 0 — not in Phase 3.5.** §14 flags the LGPL-vs-GPL choice against the transcription pipeline, but that framing is wrong on sequencing: **media_kit bundles libmpv, which bundles ffmpeg**, so you take on the dependency and its license the moment you pick the player engine — before any AI feature exists. Resolve it once, at engine selection, and let the transcription pipeline inherit that decision rather than re-litigating it later. The practical rule: use an **LGPL** build and link it **dynamically**, keeping any GPL-only components (notably `libx264`/`libx265` encoders, which this app has no reason to need — it decodes, it doesn't encode) out of the build entirely. A statically-linked GPL build would impose GPL terms on the whole app, which is incompatible both with a permissively-licensed public repo and with App Store distribution.

**DRM is explicitly out of scope.** No Widevine, no FairPlay, no PlayReady. This bounds what "plays anything" means and should be stated plainly in onboarding copy and the store description: the app plays unencrypted media from sources the user connects. It cannot play protected commercial catalogs (Netflix, Disney+, and similar), and no amount of configuration will change that. Worth saying out loud because it is a recurring support question, and because it is quietly helpful to the §1 primary-purpose argument — an app with no DRM stack is transparently not attempting to be a commercial-catalog substitute.

**Phase 0 outcome: media_kit confirmed, on evidenced grounds.** It played, in
one pipeline: Xtream live MPEG-TS (first frame ~1.8 s, consistent across runs),
Plex direct play by Part key over HTTPS, and an SMB file through the §7.2
loopback bridge with correct byte-range seeking. That breadth — one engine for
every source in this plan — is the argument that survived contact with reality.

Two caveats recorded from the same work:

- **The bundled `libmpv-2.dll` is dated 2023-09-24** — over two years stale as
  of this writing. It bounds codec support and carries whatever CVEs that
  vintage has. Check for a newer media_kit before Phase 1 and re-check before
  release.
- **`smb://` is refused by libmpv** ("Refusing to load potentially unsafe URL
  from a playlist"), which is a safety policy rather than a missing protocol.
  `--load-unsafe-playlists` would bypass it and **must not be used** — it
  relaxes the check globally, for every source including untrusted IPTV
  playlists. Use the bridge (§7.2).

**🔴 Detecting playback: only the position counts.** Phase 0 produced two
confidently wrong conclusions from bad signals, and both are easy to repeat:

- `await player.open(url)` returning means the command was *queued*, not that
  anything opened. Errors arrive later on a separate stream.
- `videoParams` arriving means libmpv parsed the header and knows the
  dimensions. It fires even when decoding then stalls and the surface stays
  black.

The only trustworthy evidence that playback is happening is
**`player.state.position` advancing**. Any "is it playing", buffering
indicator, dead-channel timeout (§4) or error state in the app must be built on
that, not on the two signals above.

**Live reconnect after a freeze (decided 2026-10-06).** Until now the stall
guard covered startup only, so a channel that froze mid-watch sat on a still
frame: mpv is still "playing", no error arrives, and nothing noticed. Built on
the same position-clock rule as above:

- While a live stream is started and not paused, if the position has not moved
  for 10s, the player stops, waits, and reopens the same channel. The same
  path handles a fatal mpv error after start.
- Up to 3 consecutive attempts, waiting 2s, 4s and 6s. Playing 30s after a
  reconnect resets the budget, so an occasional drop never uses it up. When it
  is spent, the existing error screen appears.
- **Stop before reopen, never open beside.** Same reason as §4: on a
  `max_connections: 1` line the old connection must be released first, and the
  wait gives the panel time to notice it is gone.
- ~~A first open that yields nothing still fails after 15s with no retries.~~
  **Changed 2026-12-13:** a live channel's first open gets one retry, 2s later,
  whether it errored, ended or said nothing. A panel can send each request to a
  different stream server, some of them dead (PHASE0_FINDINGS.md, Q9). Only
  one, because a dead listing should still say so promptly: a silent one now
  takes about 32s rather than 15s. Only a stream that has already played, or a
  reconnect that is itself retrying, gets the three tries.
- **Not verified on a device.** The 10s threshold and the backoff are
  untested guesses, and nobody has yet reproduced a mid-stream freeze to watch
  it recover. Add it to `MANUAL_TESTING.md` once exercised.
- **Incomplete, found 2026-10-31:** "started and not paused" let the commonest
  drop through. When the connection ends, mpv pauses itself, so this watch
  read it as the viewer's pause and never fired. See the next entry.

**Live end of file (found and fixed 2026-10-31).** Reported on every device
tried: a live channel froze after a few minutes, the picture stopped and the
play button showed, as if paused, and it never came back. The same channel
plays for long stretches in an ExoPlayer-based IPTV app on the same devices.

- **Cause, reproduced against real libmpv.** media_kit 1.2.6 starts mpv with
  `keep-open=yes` and `network-timeout=5` (`real.dart`). With `keep-open`, a
  stream that runs out does not go idle: mpv reaches end of file and *pauses
  on the last frame*. So the engine reports `completed` and not playing, the
  clock stops, and the error stream says nothing. The player screen ignored a
  live completion (that path was only the Up next card's) and the freeze
  watch skips a paused engine, so nothing reconnected. That is exactly the
  reported picture: still frame, play button, for good.
- **How it was measured.** Windows, the bundled `libmpv-2.dll`, a scratch
  `flutter test` driving media_kit's `Player` (`vo=null`, muted) against a
  local Python server pacing a generated MPEG-TS at wall-clock rate, as a
  panel does. Not committed: the server and probe are throwaway, and the
  numbers are the part worth keeping.
  - *Server closes the connection* after 12s: ffmpeg logs "http: Stream ends
    prematurely" (an `ffmpeg`-prefixed line, which media_kit does not forward
    to its error stream), mpv plays out the ~2s it had buffered, then
    `playing=false, completed=true`, position frozen. Still frozen 11s later
    when the probe ended.
  - *Server stalls* for 9s without closing, after 8s: mpv shows buffering at
    the buffer's end, and about 5s after the last byte (`network-timeout`)
    gives up with the same `playing=false, completed=true`. No error line at
    all. So a panel that only hiccups for more than ~5s ends the stream too.
    The old socket was still open server-side 17s later, until the player
    was disposed: a frozen-at-end player may still hold the connection.
  - Which of the two the user's panel does after "a few minutes" is not
    known; both arrive as the same event, so the fix does not depend on it.
- **Fix:** a live completion is a drop, and takes the same path as a freeze
  or a fatal error (stop, wait 2/4/6s, reopen, budget 3, reset after 30s of
  play). Measured with real libmpv the same way: stop then open after a
  `keep-open` end plays again, clock moving ~0.5s after the reopen, and the
  server saw one connection at a time. `player_screen_engine_test.dart` pins
  the screen's side against a fake engine that does what mpv was measured
  doing; both end-of-file tests fail without the fix, and a viewer's pause
  (left alone either way) is the control.
- **Rejected: ffmpeg's own `reconnect` (`stream-lavf-o=reconnect=1,
  reconnect_streamed=1`).** Measured: on a server close it reconnects inside
  ffmpeg with no visible interruption, which is what makes it tempting. But
  on a *stall* it opened the new connection while the old one was still open
  on the server, and the two overlapped for ~4s. On a `max_connections: 1`
  line that is the §4 failure exactly: the reconnect is refused, or the panel
  counts the user over their limit. The app-level path stops before it opens
  by construction. Revisit only with a way to restrict ffmpeg's reconnect to
  server-closed connections, tested on a one-connection line.
- **Not changed, considered:** the cache. media_kit already sets `cache=yes`
  and a 32 MB demuxer cache; a live stream arrives at real-time pace, so a
  bigger cache does not fill and would not have stopped either case. Raising
  `network-timeout` would ride out a stall longer, but the 10s freeze watch
  would reconnect at 10s anyway, so it only moves the drop around.
- **What the user sees now** is a spinner for a few seconds on each drop, not
  a seamless recovery: ExoPlayer retries a failed load underneath its buffer,
  which this does not. If drops turn out to be frequent on real panels, that
  gap is the next thing to close, not the cache.
- **Not seen on a device or a real panel.** Recorded in `MANUAL_TESTING.md`
  with what to look for. **Seen on a real panel 2026-10-31**, on the TV
  emulator: see "Live over HLS" next, which it led to.

**Live over HLS (decided 2026-10-31, not yet seen on a device).** The
end-of-file fix above, run against a real panel on the Android TV emulator
on a news channel the user had reported freezing:

- **Measured.** Over `.ts` the channel reached end of file after ~80s,
  ~75s and ~87s of play, three times in five minutes. Each time, all three
  reconnects (2, 4 and 6s after the stop) stalled with no first frame. The
  first time, the channel was opened again by hand from the list about a
  minute after the last attempt, and it played at once. So the drop
  is recovered from, just not within 12s. The likeliest reading is §4's
  one-connection rule: the panel still counts the dropped connection for
  longer than our waits, and refuses its replacement until it lets go. That
  is inferred from the timing, not measured on the panel; a hold test from a
  PC with the same line, to tell a panel cut from the emulator's network,
  was not run because the spike config takes the line's details at build
  time and they were not taken off the device for it.
- **Why another app does not freeze on the same channels.** Unknown from
  outside it. The plausible reason is the format: Phase 0 found this panel
  allows `m3u8` beside `ts` (`PHASE0_FINDINGS.md`, `allowed_output_formats`),
  and an HLS player fetches the channel as a playlist of short segments,
  each its own request, so a cut connection costs one segment request and
  never ends the stream.
- **Decision:** a live channel opens as `.m3u8` when the line's
  `allowed_output_formats` lists it, `.ts` otherwise
  (`XtreamAccountInfo.liveFormat`). The formats are asked once per session
  (`xtreamLiveFormatProvider`), not stored with the account, since a
  provider can change them; a panel that cannot be asked gets `.ts`. libmpv
  plays HLS, and Plex transcodes already arrive as HLS through it (§10).
  The reconnect path is unchanged and still catches an HLS stream that does
  end.
- **Open, to be checked on devices:** whether the drop goes away, whether
  HLS starts slower (a playlist and a first segment before the first frame),
  how far behind live it plays (a few segments, typically 10 to 30s), and
  whether segment requests count against `max_connections` on this panel.
  **Emulator, same channel, same line, over HLS:** 10 minutes with no end
  of file and no reconnect (the `.ts` run had three drops in five), with the
  app's audio track started and ~9 Mbit/s still arriving at the end, so it
  was playing rather than quietly stuck. One run on one channel, through the
  emulator's network, on a picture that stays black there. **First device,
  2026-10-31:** an iPad on 1.0.7 (45) played the channel without a freeze,
  as reported by the user; Android devices are still to check
  (MANUAL_TESTING.md). If HLS does not close it,
  the next candidates are a longer first reconnect wait (the hand reopen
  that worked came about a minute later) and the ExoPlayer-style retry
  under a buffer noted above.

**Audio focus and going to the background (#17, decided 2026-09-22).** Before
this there was no audio focus handling and no lifecycle observer: another app's
music played underneath ours and a call did not pause playback. Decided before
the code, per #17:

| Event | VOD, Plex, local, SMB | Live |
|---|---|---|
| Another app takes focus for good (it starts playing) | Pause. No automatic resume | Stop and release |
| A call or other transient loss | Pause; resume when focus returns, but only if it was playing when focus was lost | Stop and release; no automatic rejoin |
| A notification or navigation prompt (duck) | Lower to 30% volume, restore after | Same |
| Headphones unplugged ("becoming noisy") | Pause | Stop and release |
| The app is hidden (home, recents, screen off) | Pause. It stays paused on return | Stop and release |

- **Live stops rather than pauses.** A paused live stream cannot resume from
  where it was, and holding it paused keeps the connection open, which on a
  `max_connections: 1` line blocks the user's only slot (§4). So live releases
  the connection, and on return the player says it stopped and offers
  *Rejoin*. It does not rejoin by itself after a call: reconnecting without
  being asked is exactly what surprises someone who has moved on.
- **Hidden, not inactive.** `inactive` also fires when the notification shade
  is pulled down, which must not stop a film. `hidden` is the first state that
  means nobody can see the picture.
- **Ducking is mostly the system's job.** On Android 8+ the system ducks for
  us unless the app asks to pause instead, and a film is not speech, so we do
  not ask. The 30% handler covers older Android and iOS.
- **Background audio is not this.** Carrying on playing in the background
  needs a foreground service and a media session, and stays in #12. Pausing is
  the minimum defined behaviour, and it is enough for the MVP.
- Android and iOS only. Desktop has no audio focus to speak of; minimising the
  window on Windows does count as hidden and pauses, which is harmless.

Player screen needs: play/pause/seek (VOD/series/Plex/local/SMB — Xtream/M3U live has no seek), audio/subtitle track selection (including AI-generated/translated tracks from §9), aspect ratio toggle, PiP (both platforms support it), background audio continuation, resume-from-history prompt, and the transcode/SMB session keep-alive/stop lifecycle from §6/§7.

### 10.1 Pinning the libmpv we ship (added 2026-10-15)

The ffmpeg item under Open items established what is inside the shipped libmpv
by reading the binary, and warned that a media_kit upgrade "can change every
line of this". Until now nothing enforced that warning: the upgrade would have
gone through, the licence page would have kept describing the old binary, and
nobody would have noticed.

`native-libs.lock.json` at the repo root now records, per platform, the
media_kit library package and version, the upstream build it comes from (the
same URL the licence page gives as corresponding source), the artifact URLs
the package fetches with the checksum the package itself verifies, and, for
Android, the **SHA-256 of `libmpv.so` per ABI as it appears in the release
build**. Two checks hold it to the truth:

- `test/native_lock_test.dart`, in every `flutter test`: pubspec.lock resolves
  the locked versions, each package's own build file (`build.gradle`, the iOS
  `Makefile`, the Windows `CMakeLists.txt`, read from the pub cache) still
  fetches exactly the locked URLs and checksums, and the licence page names the
  locked build source. A media_kit upgrade therefore fails the tests until the
  lock and `native_licenses.dart` change in the same commit.
- `tool/native_lock.py`, after the APK build in `build.yml` and the AAB build in
  `release.yml`: hashes every `libmpv.so` in the archive against the lock, and
  fails on a mismatch, on an ABI the lock does not know, or on an archive with
  no `libmpv.so` (which would mean the check proved nothing).

Why hash the shipped file and not trust the package's checksum: the Android
package verifies with **md5**, and the check it does proves the download
matched what the package expected, not that the binary is the one whose
contents we wrote down. The shipped hashes were taken from release APKs built
2026-09-11 and 2026-09-22, which agree with each other and with Gradle's
merged native libraries. Controls run: a lock with one hash altered fails the
script, and a lock with a changed version and URL fails the test.

**What this does not do.** It does not build libmpv ourselves, which is the
stronger form of pinning (a build lock naming the source commit of every
dependency) and would let us move off the 2023-vintage binaries. That is a
build pipeline to own and keep secure, and it is not justified while the
prebuilt LGPL binaries are adequate. The Windows binary is development-only
and gets the version and URL check but no shipped-binary check; iOS gets the
package's own SHA-256 (its Makefile already uses one) but no check of the
built `.app`, since there is no macOS runner in `build.yml`.

**Upgrading media_kit**, in order: bump the package, read the new binaries'
build strings as the ffmpeg item describes, update `native_licenses.dart`,
then print the new hashes with `python3 tool/native_lock.py --print <apk>` and
update the lock.

### 10.2 The engine seam, and why there is still one engine (added 2026-10-15)

**Question asked:** should Android get a second engine, ExoPlayer (media3), as
its main player, for better HDR, Dolby Vision, audio passthrough and hardware
decode on TV boxes? It was raised after looking at how other open-source
Flutter media clients are built.

**What was found.** A mature open-source Flutter client for personal media
servers, which runs on Android TV, does ship an ExoPlayer backend, but *not*
as the default. mpv is its Android default; ExoPlayer is an opt-in setting
described in its code as "the escape hatch for devices MPV mishandles", backed
by roughly 12,500 lines of Kotlin (Dolby Vision conversion, IEC passthrough
packers, PGS and ASS subtitle handling, stall and decoder-recovery policies),
and a comment in its audio settings says that backend "is being removed". The
reading of that project's README that prompted the question had it the wrong
way round. So the evidence from a project further along this road is that a
second engine is a large, permanent cost and still did not displace mpv.

**Decision: no second engine now; build the seam instead.** Everything the
player screen used to do with media_kit directly now goes through
`lib/features/player/engine/playback_engine.dart`:

- `PlaybackEngine`: open/stop/dispose, the picture (`buildView`), errors
  with the engine's own fatal-or-not judgement, duration, and
  `checkOutputAfterStart` for the direct-output trap below. It extends
  `PlayerTransport`, which the controls and the focus policy use.
- Engine-neutral tracks: `MediaTrack`, `TrackList` (real tracks only) and
  `TrackSelection` (null subtitle means off). media_kit's "auto" and "no"
  pseudo-tracks stop at the engine; `chooseTracks` and the picker no longer
  know they exist.
- `MediaKitEngine` holds everything media_kit-shaped: the `Player`, the
  `VideoController`, mpv log lines classified through `player_errors.dart`,
  and the Android direct/compatible output choice and its `hwdec-current`
  check (`video_output.dart`). The screen still owns the policy (reopen the
  route on the compatible path, once), because that is about routes and
  history rather than decoding.
- `playbackEngineFactoryProvider` is the one place an engine is chosen. It
  is also how `test/player_screen_engine_test.dart` drives the screen with a
  fake: stop before open, "playing" only on a moving position, the stall
  failure, and fatal versus non-fatal errors. The screen had no tests before,
  because it built a `Player` itself.

**The position rule is part of the engine contract** (§10, "only the position
counts"). Any future engine must report position only while frames are
presented, or every guard on the screen is fooled.

**Reopen this if** a specific, reproduced failure on real hardware is one
mpv cannot fix and ExoPlayer would (a Dolby Vision profile a TV needs,
passthrough a receiver needs), and then add ExoPlayer as an opt-in second
engine behind the factory, for that device class only, not as a default.
Before then, the cheaper levers are the ones already in §10: direct output
(`mediacodec_embed`), and a newer libmpv (§10.1).

**Seen on Windows, 2026-10-15:** a debug build played a live panel channel
through `MediaKitEngine` (first frame, controls hid, picture and sound), with
the Live TV list drawn from the new string files. **Not yet seen:** Plex
direct play, a saved copy, or anything on Android, where the direct-output
check lives; play a Plex title on the Chromecast before trusting it
(MANUAL_TESTING.md).

### 10.3 Playback info: "nerd stats" (added 2026-11-28, #47)

What Plex's players show under *Show playback info*: a panel in the top left
of the picture with what the file is and whether the pipe is keeping up.
Turned on and off from a button beside the track picker in the player, and
**remembered** (`playback.showStats`, which also moves with §17's settings
transfer), as Plex does: someone reading the numbers wants them on the next
title too.

- **Through the seam (§10.2).** `PlaybackEngine.stats()` returns an
  engine-neutral `PlaybackStats` with every field nullable; the overlay
  (`playback_stats.dart`) shows only rows it has something for. It is
  polled once a second, one read at a time, and only while the overlay is
  on, so it costs nothing when off.
- **What media_kit reports.** mpv properties read with `getProperty`:
  `file-format`, `video-format`, `estimated-vf-fps` (falling back to
  `container-fps`), `video-params/pixelformat`, `video-bitrate`,
  `audio-codec-name`, `audio-params/channel-count`,
  `audio-params/samplerate`, `audio-bitrate`, `hwdec-current`,
  `demuxer-cache-duration`, `cache-speed`, `frame-drop-count` and
  `decoder-frame-drop-count`, plus the engine's own output path
  (`media_kit/direct` or `/compatible`). The rates are mpv's measured ones,
  which is the point: an IPTV stream declares whatever its encoder said.
  A property that does not apply comes back as an empty string from
  media_kit and is shown as nothing.
- **Why it is worth having for IPTV in particular.** "Is it my device or the
  provider?" is the most common question about a live stream. A buffer
  falling towards zero with the network rate under the bitrate is the
  provider; a full buffer with frames dropping is the device.
- **No transcode row.** Plex's panel leads with direct play versus
  transcode; this app only direct plays (§22 is a proposal), so there is
  nothing to say yet. When §22 lands, the session's decision belongs here.
- **Not verified on a device.** Pinned by `playback_stats_test.dart` for the
  formatting only. Whether every property reads on Android's mpv build, and
  whether `video-bitrate` settles quickly on a live stream, has not been
  seen (MANUAL_TESTING.md §6c).

## 11. Platform-specific notes

**Android phone/tablet** — baseline target: Movies/Series (Plex-merged)/Local & Network as the default flagship experience, with Live TV and EPG appearing only once Advanced Sources is enabled.

> **Measured on real hardware and a Google TV emulator, 2026-09-11 — four
> defects that made the current build unusable with a remote.** Recorded here
> because each is a wrong assumption in shipped code, not missing Phase 4 work.
> **All four are fixed as of 2026-09-11**, verified by driving the Google TV
> emulator with `adb shell input keyevent`; the resolutions are noted per item
> and the causes are kept because none of them is obvious from reading the code.
> A fifth was found and fixed 2026-09-12 — see below.
>
> 1. **`RelayFormFactor.tv` is unreachable.** `RelayLayout.of` selects it at
>    `width >= 1800` logical px or `navigationMode == directional`. A 1080p TV
>    reports **960 × 540 dp** (1920 px at 320 dpi), and 4K panels raise density
>    to land in the same place, so the width test never passes. Flutter's
>    `MediaQuery.navigationMode` defaults to `traditional` and only changes if
>    the app sets it — Flutter does not detect TV — so that test never passes
>    either. Every `tv` case in `RelayLayout` (96 dp overscan padding, 52 px
>    titles, the 88 px link code) is dead code on an actual TV. The reliable
>    signal is the `android.software.leanback` system feature, which the device
>    does advertise. **Fixed:** `DeviceKind` asks the platform over a method
>    channel (leanback, then the television feature, then the TV ui-mode) before
>    the first frame, and `RelayLayout.of` reads that rather than the window.
> 2. **Most tap targets cannot take focus.** Seven files use bare
>    `GestureDetector`, including `poster_tile.dart` — every poster in the
>    library grid. `GestureDetector` has no focus node, so a D-pad cannot reach
>    any of them: no movie, show, episode or channel is selectable by remote.
>    **Fixed:** `RelayTappable` replaces them — a focus node, a visible ring, and
>    activation from `select`/`enter`/`gameButtonA`.
> 3. **Focus is invisible.** Where widgets *are* focusable (`RelayButton`,
>    `RelaySurface`, `NavigationBar`) nothing draws a focus treatment and the
>    theme sets no `focusColor`. Observed behaviour on the emulator: a D-pad
>    press scrolls the page rather than moving between elements.
>    **Fixed for our own widgets** via `RelayFocusRing`, but ~~setting a
>    theme-level `focusColor` fixes the Material-drawn surfaces~~ — **that part
>    was wrong, 2026-09-11.** A `focusColor` was set and `NavigationRail` still
>    showed nothing when focus arrived by remote: its indicator marks the
>    *selected* destination, which is a different question from where focus is,
>    and the Material focus overlay is a faint tint besides. The rail is now
>    built from `RelayTappable` (`_Rail` in `home_shell.dart`). Assume the same
>    of every other Material-drawn surface until it is checked on a TV.
>    ~~The Settings sub-list is confirmed still invisible.~~ **Fixed
>    2026-09-12:** `_RailRow` in `settings_screen.dart` was still a bare
>    `Material`/`InkWell`; it now goes through `RelayTappable` like everything
>    else. Still assume the same of any other Material-drawn surface not yet
>    checked on a TV.
> 4. **The navigation rail cannot be reached from the page at all** — the
>    defect that reads as "the remote does nothing". Focus traversal stops at
>    the edge of the enclosing `FocusScope`
>    (`FocusScopeNode.directionalTraversalEdgeBehavior` defaults to
>    `TraversalEdgeBehavior.stop`). `StatefulShellRoute.indexedStack` gives each
>    branch its own `Navigator` and every route installs its own scope, while
>    the rail is built by the shell *outside* those Navigators — so no number of
>    Left presses could ever reach Settings. The failure is silent: the
>    unhandled key falls through to the scrollable, which scrolls. Note it is
>    asymmetric — the rail can reach the page, because the shell's scope
>    encloses the branches; only getting out is impossible. **Fixed:**
>    `RelayFocusBoundary` sits above both sides, defers to the ordinary in-scope
>    move, and hands focus across only once that reports it had nowhere to go.
>    Pinned by `test/tv_navigation_test.dart`, which reproduces the nesting with
>    a real nested `Navigator` — a flat test tree does not exhibit the bug.
>
> **A fifth defect, measured and fixed 2026-09-12: going to Settings → Sources
> and back to Library left the remote reading as stuck.** Reported from a real
> device, reproduced and fixed on the Google TV emulator with
> `adb shell input keyevent`. Two causes stacked:
>
> 1. `_contentScope` in `home_shell.dart` is one `FocusScopeNode` shared by
>    every branch of the shell's `IndexedStack` (Library, Search, Settings),
>    because `RelayFocusBoundary` needs a single stable node to hand focus to.
>    `StatefulShellRoute.indexedStack`'s default container only wraps an
>    inactive branch in `Offstage` + `TickerMode`, neither of which touches the
>    focus tree — so a node focused in Settings can still be `_contentScope`'s
>    "last focused child" after the viewer switches to Library. **Fixed:**
>    `app_router.dart` now supplies its own `navigatorContainerBuilder`
>    (`_tvSafeIndexedStack`) that also wraps every inactive branch in
>    `ExcludeFocus`. (Flutter's own `IndexedStack` gained the equivalent
>    internally in framework commit 3955e2b1535, April 2026 — recent enough,
>    and this package only pins `sdk: ^3.13.0`, that the fix does not rely on
>    it.)
> 2. Even with that in place, `RelayFocusBoundary._enter` (`relay_widgets.dart`)
>    called `remembered.requestFocus()` on whatever `_contentScope` last
>    recorded without checking whether that node could still take focus.
>    `FocusNode.requestFocus()` on a node with `canRequestFocus == false` is a
>    silent no-op (`_doRequestFocus` returns early) — so the hand-off from the
>    rail did nothing at all, and focus stayed wherever it already was. This is
>    the part that actually produced the stuck remote: fixing only #1 and
>    leaving this unguarded still reproduced it. **Fixed:** `_enter` now checks
>    `remembered.canRequestFocus` and falls through to picking the first
>    focusable descendant when it is false.
>
> Pinned by the `branch focus leak` group in `test/tv_navigation_test.dart`.
> The first two cases there use a plain `Stack`, not `IndexedStack`, so the
> "without `ExcludeFocus`" control actually demonstrates the pre-fix behaviour
> rather than passing for free on a Flutter version that already patches
> `IndexedStack` — a `Stack`-based, `IndexedStack`-based, and `ExcludeFocus`-free
> combination was tried before landing on this one, and each failure narrowed
> down which of the two causes above was load-bearing.

> **Found on the Chromecast with Google TV, 2026-09-28: the on-screen keyboard
> cannot be reached with the D-pad.** Focus a text field (seen first on the
> Xtream form behind Advanced Sources), the keyboard appears, and the D-pad keeps
> moving focus in the app behind it instead of across the keys. Nothing can be
> typed, so no field in the app is usable on this device.
>
> This is an engine bug, flutter/flutter#177360, not ours. `FlutterView` never
> overrides `View.onCheckIsTextEditor()`, so it always answers false, and
> `InputMethodManager` turns that into a missing `IS_TEXT_EDITOR` start-input
> flag. Low-RAM TV builds set `config_preventImeStartupUnlessTextEditor=true` and
> answer any start without the flag with `NO_EDITOR`, unbinding the IME. The
> keyboard is drawn but has no input session, so the IME stage has nothing to
> give the arrow keys to and they fall through to the app. The engine fix
> (flutter/flutter#193074) was unmerged on this date and is not in Flutter 3.47,
> which this build uses (checked in the SDK's own `FlutterView.java`).
>
> **Workaround, 2026-09-28:** `TvImeProxyView` on the Android side, installed by
> `MainActivity` on TVs only. It is a 1x1 view that takes Android focus, answers
> true to `onCheckIsTextEditor`, and delegates the input connection, the
> IME-proxy check and every key event back to `FlutterView`. `FlutterView` is
> made unfocusable so `TextInputPlugin`'s `requestFocus()` before each
> `showSoftInput` cannot take focus back, and `SOFT_INPUT_STATE_HIDDEN` stops the
> system auto-showing a keyboard at launch now that the focused view claims to be
> a text editor. The class comment has the full reasoning. Remove both once the
> engine fix is in a stable release.
>
> **What is and is not verified.** The Google TV emulator does not reproduce the
> bug: `cmd overlay lookup` shows it sets the config to `false`, and the image is
> a `user` build, so it cannot be turned on there with a fabricated overlay. It
> served only as a regression control. An identical D-pad sequence gave
> pixel-identical screens with and without the workaround, and with it the
> keyboard appeared, was the proxy's (`mServedView=TvImeProxyView`), typed via
> D-pad and OK, and Back closed it and then left the screen. ~~**Whether it fixes
> the Chromecast is unverified** until run there (MANUAL_TESTING §6).~~
> **Confirmed on the Chromecast 2026-09-28**, build 1.0.4 (10), by the account
> owner: every field of the Xtream form could be typed into with the remote.
>
> **That test found the next layer, 2026-09-28: focus could not reach *Verify
> and add*.** Reproduced on the Google TV emulator with made-up text, all from
> the form, not the keyboard, and each fixed:
>
> 1. *Done* on the last field unfocused it, leaving no focus anywhere, so the
>    D-pad did nothing. It now moves focus to the button and scrolls it into
>    view.
> 2. With the keyboard closed, Up and Down inside a field never left it
>    (flutter/flutter#49335): the app-level text shortcuts turn them into caret
>    moves, and `EditableText`'s own `DirectionalFocusAction.forTextField()`
>    ignores any `DirectionalFocusIntent` with `ignoreTextFields: true`, the
>    default. `RelayFieldTraversal` maps them to intents with it false, and
>    now wraps every single-line field in the app.
> 3. `RelayButton` drew no focus ring (the theme sets no `focusColor`), so a
>    focused *Verify and add* looked exactly like an unfocused one. It now
>    draws `RelayFocusRing` in the ink colour; the accent would merge into the
>    button's own fill.
> 4. After a failed check, focus was lost again: the button was swapped for a
>    spinner while busy, and the error box inserted above it made the list
>    rebuild it as a new element. It now stays in the tree reading
>    "Checking…", and is keyed.
>
> Also found: Back with the keyboard closed left the screen and discarded a
> half-typed form. It now asks, with *Keep editing* focused.
>
> Evidence: widget tests pin 1, 2 and the Back prompt, and each fails with its
> fix removed. Item 4 is backed by the emulator alone: two runs differing only
> by the key, no ring without it and a ring with it. A widget test was tried
> and dropped because it passed without either fix: flutter_test answers HTTP
> instantly, so busy and error land in one frame and the busy state is never
> drawn, and a variant holding a real local socket hung under the harness.
> **Partly superseded the same day:** the form now builds its client through
> `xtreamClientFactoryProvider`, and a test hands it a check it fails on cue.
> That test fails with the spinner swap restored, so the busy half of item 4
> is now pinned. It still passes without the key, so the key rests on the
> emulator runs alone.
>
> **A search box the remote passes over opened the keyboard, 2026-11-01.**
> Reported on Live TV, whose search box sits between the tabs and the
> channels: walking down to the channels landed on it, and the keyboard came
> up over the screen. The category and channel pickers have the same shape. A
> Flutter text field opens its input connection, and with it the keyboard, the
> moment it is focused, and with a remote focus arrives by passing, not by
> choosing. `RelayTypeOnSelect` keeps such a field read-only on a TV, which
> opens no connection, until OK or a tap; when focus leaves it is read-only
> again, and OK on it with the keyboard put away brings the keyboard back.
> Off a TV it changes nothing. It is on the search fields a remote walks past:
> Live TV, Search, and the category and channel pickers (the picker's pattern
> field too). Not on forms opened to be typed into, such as the Xtream form or
> a sign-in, where the keyboard on arrival is the point. **One cost:** on
> Search, which focuses its field on arrival, typing now takes one OK first.
> `test/type_on_select_test.dart` pins it, and fails with the gate open; on
> the Google TV emulator, Down from the tabs crossed Live TV's search box with
> `mInputShown=false`, OK opened the keyboard, typing filtered, Back closed it
> and Down went on to the list. The pickers and Search were not looked at.
>
> **The D-pad audit, `test/dpad/`, 2026-09-28.** Every defect above was a rule
> a test could have stated once for every screen, so `DpadAudit` states them
> and drives each screen at TV size with arrow keys: something is focused
> after the first press; every focusable control is reachable by arrows;
> whatever is focused shows it (a lit `RelayFocusRing`, or a text field's own
> border; Material overlays do not count, per above); Up or Down leaves every
> text field. `dpad_audit_test.dart` is its control: each rule is run against
> a screen built to break it, one per defect this app has shipped, and against
> one that should pass. Its first run on four screens found, and this change
> fixed:
>
> - **Add source:** every row focused invisibly (bare `InkWell`s). Now
>   `RelayTappable`. The rail became a scrolling list at the same time: the
>   ring's 6 px a row overflowed 540 px with Advanced sources on.
> - **Live TV:** the favourite star sat inside its channel row, a stop inside
>   a stop, which directional traversal cannot enter; no channel could be
>   starred with a remote. It now sits beside the row, with its own ring.
> - **Everywhere `RelayTappable` is used:** its `InkWell` was a second focus
>   stop in the same rectangle, so a press could move focus between the two
>   with nothing visible changing. The `InkWell` is no longer focusable.
> - **Settings, Advanced sources:** the switch, *Remove*, the three category
>   buttons and *Add a playlist or panel* focused invisibly. Wrapped in the
>   new `RelayFocusHalo`, a ring for Material controls kept as they are;
>   checked on the emulator for the switch and the add button.
>
> Two artifacts found on the way, both in the test and not the app, are worth
> knowing before extending it. The directional policy remembers recent moves
> (Down after Up returns whence Up came), so a walk that jumps focus with
> `requestFocus` must clear it first, or it reports reachable controls as
> unreachable. And `Focus.of(someText)` returns the nearest focus node, which
> after the `InkWell` change is a non-focusable one; find the
> `RelayFocusRing`'s ancestor instead.
>
> What the audit cannot see is why MANUAL_TESTING.md stays: the on-screen
> keyboard (absent in widget tests), device quirks such as the Chromecast's
> IME flag, real timing, and whether a ring is legible from the sofa rather
> than merely present. Screens not yet covered: Library, Search, Player, the
> Plex link flow, SMB, the category picker.
>
> The Xtream form also sets the keyboard's action key to *Next* on each field
> and *Done* on the last, because while the keyboard is up the D-pad moves across
> its keys, not between fields.

**Android TV / Fire TV** — not a resize of the phone UI. Needs: D-pad focus traversal (`FocusNode`/`FocusTraversalGroup` wiring throughout), 10-foot-UI sized text/tap targets, a leanback-style row-based home screen, and a separate `AndroidManifest` `<intent-filter>` + banner asset for the TV launcher. Plan this as its own feature-flagged layout tree under `platform/tv/`, sharing the domain/data layers (Xtream, M3U, Plex, filesystem, AI) but not the widgets. A folder-tree browser (§7.3) is more awkward with a D-pad than a grid — budget extra design time for it specifically on TV.

**Fire TV specifically — treat it as its own target, not a synonym for Android TV.** Three differences matter architecturally:

- **No Google Play Services.** Fire OS ships without GMS, so any dependency that requires it silently does nothing on your Fire TV users' devices. This directly constrains §16: Crashlytics works without Play Services and is therefore safe, while Firebase Cloud Messaging requires it and Firebase Analytics degrades without it. Verify this on real hardware rather than assuming — a crash reporter that reports nothing is worse than no crash reporter, because it makes you believe the build is stable.
- **It is the weakest hardware in the matrix.** A Fire TV stick has substantially less CPU and RAM than the phones you'll develop on. This is the device that makes the XMLTV isolate requirement (§5) non-negotiable, that will expose any main-isolate JSON parsing of large Xtream category responses, and where libmpv's software-decode fallback paths will hurt most. Profile here, not on a flagship phone.
- **Separate store, separate submission.** The Amazon Appstore is its own listing, its own review process, and its own policy surface — distinct from the Play Console work in §13 Phase 6. It is also, usefully, a third distribution channel that is not affected by a Play or App Store takedown, which is worth something given §1.5.

**iOS** — background audio entitlement + PiP entitlement need explicit setup; App Store review risk is the main iOS-specific item (§1, §8.4, §15).

**✅ Resolved 2026-09-23: App Transport Security does not reach this app's connections, and no ATS exception is needed.** The premise below, that ATS blocks cleartext providers, was a hypothesis about iOS in general and turned out wrong for this stack. ATS lives in Apple's URL-loading system (`URLSession`/CFNetwork), and nothing on the app's data path goes through it: Plex uses `dart:io`'s `HttpClient`, the Xtream client is dio on the same `dart:io` sockets, and playback is ffmpeg inside libmpv with its own sockets and its own TLS (mbedTLS).

Tested with a control on the iOS 18.6 simulator, with the shipped `Info.plist` (no ATS keys at all). A plain-HTTP server was reached through a real hostname, `127.0.0.1.nip.io`, because ATS exempts bare IP addresses and `.local` names, so testing against `127.0.0.1` would have passed whatever the answer. The **control**, Apple's `URLSession`, failed with `-1022 "The App Transport Security policy requires the use of a secure connection"` and never reached the server. `dart:io` got a 200, and media_kit opened and read a 20 s clip, both confirmed in the server's access log. So `NSAllowsArbitraryLoads` is not needed, and the review-attention problem below does not arise.

Two caveats. The test ran on a simulator; ATS is the same CFNetwork code on a device, but a device run through TestFlight against a real HTTP-only panel would close it fully. And this holds only while nothing adopts `URLSession` for data: a plugin that fetches through Apple's stack (for example a future native HTTP adapter for dio) would bring ATS back into play, and an HTTP-only provider would then fail on iOS alone.

The analysis as originally written, kept because its premise was the thing that was wrong:

~~App Transport Security will block cleartext providers — decide the position before submission, not during.~~

Phase 0 measured a real Xtream panel that is **HTTP-only** (`server_protocol:
http`, no `https_port`), and whose stream URLs **302-redirect to a second
cleartext host**. iOS ATS blocks cleartext HTTP by default, so a provider like
this simply will not load on iOS.

The available responses are all uncomfortable:

- **`NSAllowsArbitraryLoads`** — works, but Apple scrutinises it at review and
  expects written justification, and it weakens transport security for *every*
  connection the app makes, not just IPTV.
- **Per-domain exceptions** — impossible here, because the user supplies the
  domain at runtime and the stream redirects to a host neither they nor we knew
  in advance.
- **Refuse cleartext on iOS** — clean, defensible, and means some providers
  simply do not work on iOS while working on Android.

The awkward part is the justification itself: "users connect arbitrary
self-hosted servers, many of which are HTTP-only" is true, and it draws a
reviewer's attention to exactly the feature §8 is structured not to lead with.
Note that **Plex (`*.plex.direct`) and most NAS devices are HTTPS**, so the
flagship sources need no exception at all — this is almost entirely an
Advanced-sources problem, which is itself an argument for the third option.

Whichever is chosen, write the reasoning down before the iOS submission (§8.4,
§15) rather than improvising it in a review reply. Also the one platform where the Files-app SMB integration from §7.1 might let you skip a custom SMB client entirely — validate this early since it changes iOS scope meaningfully. tvOS is a natural follow-on later but is *not* the same codebase as Android TV's Flutter view — treat it as a future phase, not part of this build.

## 12. Screens (phone reference)

1. Onboarding / disclaimer — general framing only ("this app streams from sources you connect yourself — a Plex server, a home NAS or local files, or optionally an IPTV provider/playlist; we host no content"); no IPTV-specific language up front
2. Add source — Plex (PIN-link flow, §6) and Local & Network (device scan, folder picker, or SMB share, §7) always available; Xtream/M3U/Provider-Profile-import only appear once Advanced Sources is enabled (§8)
   > **Setting up a subscription is three steps, 2026-11-03.** (1) *How did your
   > provider send your login?*: one long link (the default off a TV), a
   > username and password (the default on a TV, where pasting is not a thing
   > a remote does), or copy from another device (§17). A pasted link is taken
   > apart on screen by `ProviderLink` (`provider_link.dart`: `get.php`,
   > `player_api.php`, `xmltv.php`, `panel_api.php` with `username` and
   > `password`, or a stream URL) and checked exactly as typed fields are;
   > only the pasted text is read, nothing is fetched to parse it, so §8.3 is
   > untouched. (2) *You're connected*: status, trial, end date (`exp_date`,
   > parsed since Phase 0 and never shown before), screens at once with a
   > sentence on the one-screen limit (§4), and the number of channel
   > categories. (3) *What do you watch?* (§4.1), then a review page with
   > Live TV, Movies, Series and Never show together; Settings opens the same
   > page as *What you see*, so the Movies and Series choices are no longer
   > only small text buttons. **The *What you see* link was removed
   > 2026-11-28 (#48):** its label did not say what it opened, and the page
   > repeats the Live TV, Movies and Series links beside it plus Hide words,
   > which every picker already has. The review page is still the end of
   > setup. Words: "panel" and "line" became "provider" and
   > "subscription" in the strings, and "Xtream Codes login" became "IPTV
   > subscription", with Xtream Codes kept as a sub-line because it is what
   > people search for. A subscription with no name given is called "TV
   > subscription" rather than its server address, which named the provider
   > wherever the account was shown (§1). The channel picker now opens on its
   > two choices, whole category or only the ticked channels, with what each
   > means for channels added later. **Replaced 2026-11-28 (#48)** by one line
   > above the list that says the same thing and follows the ticks: beside
   > Select all and Clear the two choices were redundant, since every channel
   > ticked has always been saved as the whole category. Pinned by `provider_link_test.dart`,
   > `add_xtream_link_test.dart` and `add_xtream_form_test.dart` (now run as a
   > TV, which is what it is about). **Not seen on a device or against a real
   > panel**; see MANUAL_TESTING.md §6b.
3. Home — Movies / Series tabs, plus Local & Network once it is used (see the note below) (Movies/Series merge across Plex accounts); Live TV tab appears only when Advanced Sources is on; continue-watching row (films above Movies, episodes above Series; see the note below), favorites row; search bar offers an AI natural-language mode once a text-generation provider is configured (§9.2)
   > **Continue watching is split by kind, 2026-09-28.** It was one mixed row
   > above the Movies grid, from the artboard. On the Chromecast a show in
   > progress then appeared under Movies and read as a bug, so films now resume
   > above Movies and episodes above Series. Panel items already knew which they
   > were from their kind; Plex history did not, so `HistoryItem` gained an
   > `episode` flag, written by the player from Plex's metadata type. Records
   > from before it are treated as films until played again, unless Plex's On
   > Deck lists the same item, in which case they take its type. Pinned by the
   > `episode or film` group in `test/watch_state_test.dart`.
   >
   > **Local & Network is opt-in, 2026-10-16.** It used to be on Home for everyone, which suited playing device files and cost anyone who only uses servers the widest tab on the strip (the label already clips on phones, MANUAL_TESTING.md). It now appears when Video on this device or a network share is picked in Add source, or a share is saved, and Settings, Sources has a switch for it both ways (`localNetworkTabProvider`). Media access is not used as a signal: it is not remembered between launches, and asking at startup to find out would show a prompt nobody asked for. So the first read decides once and writes it down: an install already past first run keeps the tab, and a new install starts without it. The cost is that someone with no server who only wants device video has to pick it in Add source, which first run already offers.
4. Category → grid/list of movies/series, **or** breadcrumb folder browser for Local & Network
   > **Movies and Series are rows, 2026-10-10.** One poster grid for the whole
   > merged library meant scrolling past hundreds of Plex posters to reach a
   > panel. Each tab is now a stack of horizontal rows, Netflix style: one per
   > Plex library (named with the server too when more than one is connected,
   > since two servers can each have a "Movies"), then one per panel category
   > the user chose (§4.1), each ending in a *See all* tile that opens that row
   > as the old grid (`/shelf`, `ShelfScreen`). A row shows its first 30 titles;
   > a panel category can hold thousands. The section or category is stamped on
   > each `CatalogItem.shelf` by the source that fetched it, because it is not
   > recoverable once the sources are merged; it is kept in the library cache,
   > and an item kept before the field existed falls under "Plex" or "IPTV"
   > until the next refresh. **Sort and Unwatched only apply inside rows**, and
   > a row that ends up empty is dropped. **The default sort is now Recently
   > added** (was Title) so each row opens on what is new; someone who had
   > picked a sort keeps it. **Tradeoffs:** rows are ordered by name (Plex first,
   > then panels), not the order categories were chosen in, which is gone after
   > the merge; dedupe (`dedupeLibrary`) still keeps one copy of a title across
   > sources, so a film held by Plex and a panel appears only in its Plex row;
   > a panel with no `added` field has its titles sorted last in a Recently
   > added row. No toggle back to the single grid was built (decided not
   > wanted, 2026-10-10). Pinned by `test/library_shelves_test.dart`.
5. Detail (movie/series: poster, plot, seasons/episodes — richer metadata when sourced from Plex; live: EPG strip, Advanced Sources only; local/SMB file: filename, size, format, no metadata lookup by default; "Generate subtitles" / "Translate subtitles" actions appear when a capable AI provider is configured)
   > **Films get a page, 2026-10-30.** Until then a film poster went straight
   > to the player while a show opened `ShowDetailScreen`, so one stray OK
   > started a two-hour film and nothing said where it would start. A server
   > film now opens `FilmDetailScreen` (`/film/:server/:id`): its art behind
   > the page (a band across the top on a phone or tablet), title, facts, plot,
   > and buttons for *Resume from 6:16* or *Play* (focused), *Play from start*
   > (`/play/...?start=0`, which skips the saved position), watched, download
   > and favourite, which were only in the long-press sheet before. Posters in
   > rows and grids, search and the AI picks all open it, through
   > `CatalogItem.route`. **Continue watching still plays at once**, since
   > picking up where you were is that row's whole job; its long-press sheet
   > gains *Details*, first. Downloads and episodes play directly as before.
   > Panel films keep their own route. Pinned by
   > `test/film_detail_screen_test.dart`, including a phone-size render that
   > caught action labels overflowing; seen on the Google TV and Pixel Tablet
   > emulators against a real Plex server.
   > **Superseded for Plex episodes, 2026-12-18.** A Continue watching tile for a Plex
   > episode now opens the show's page (`/show/<server>/<show>?resume=<episode>`),
   > which carries Resume (or Play) and Play from start for that episode, and the
   > tile shows the show's poster, as Plex's own row does, instead of a still from
   > the episode (`MediaItem.showPosterPath`, from `grandparentThumb`). Films and panel
   > titles still play at once, and so does a history record written before the show
   > was stored (`HistoryItem.showId`); their old posters are replaced the next time
   > they are played or On Deck lists them. Panel episodes are not covered: a panel
   > history record does not keep its series id. Not yet tried on a device.
   >
   > **Which server, and the other copies, 2026-11-12.** Reported: with
   > several Plex servers, nothing on a poster or a title page said which
   > server a title was on. The poster badge appeared only when a grid mixed
   > *kinds* of source (Plex and a panel), and said only "Plex". And when two
   > servers had the same film, `dedupeLibrary` kept one copy and dropped the
   > other without a trace. Now:
   > - **Title pages say "On DS220plus"** under the facts line, film and show
   >   alike (`source_line.dart`). A panel copy is only ever "IPTV", as on the
   >   badge, so a provider's label never reaches a screenshot (§1).
   > - **Dedupe keeps the copies it folds** on the kept item
   >   (`CatalogItem.alsoOn`), and a tile opens its page with them as repeated
   >   `?also=` parameters. `CatalogItem.route` stays the bare path, since it
   >   is also an identity elsewhere. The page lists each as "Also on …".
   >   Tapping one replaces the page, so Back still goes to where the person
   >   came from, and the replaced page lists the first copy in turn. The copy
   >   chosen first is unchanged: LAN server, then any server, then a panel.
   > - **The badge counts sources, not kinds of source**, so results from two
   >   Plex servers are labelled. It names the server, cut to fit, with "+1"
   >   for a merged title.
   > **Tradeoffs:** the copies travel only in the link a tile opens. A page
   > reached any other way (Continue watching's Details, a favourite, a deep
   > link) names its server but lists no other copies. Panel title pages
   > (`/vod`, xtream series) do not have the line yet. Pinned by
   > `library_dedupe_test.dart` (copies kept, carried through the metadata
   > rebuilds, round-tripped through the link, including ids containing the
   > separator) and `film_detail_screen_test.dart` (the line, and opening the
   > other copy). Not seen on a device: driving the iOS Simulator failed that
   > day (taps and typing lost), and that Simulator had one server connected,
   > so the badge and "Also on" were not visible there anyway.
   >
   > **Ratings by source and a Trailer button, 2026-11-01.** Both title
   > pages (film and show) gained a line of scores, each named by its source
   > ("IMDb 6.8 · Rotten Tomatoes 60% · RT audience 86% · TMDB 7.5"), and a
   > *Trailer* button beside Play, drawn only once a trailer is known to
   > exist. Decisions, and why (`title_extras.dart`):
   > - **Scores are the server's own, never fetched.** There is no IMDb API;
   >   IMDb's datasets and OMDb's data are both licensed for non-commercial
   >   use only, and OMDb would be another key and another place titles go.
   >   Plex says whose each score is (a `Rating` tag per source, and
   >   `ratingImage`/`audienceRatingImage` on listings), so IMDb shows exactly
   >   when the library's agent fetched it. Jellyfin's `CommunityRating` does
   >   not say (TMDB's or IMDb's, depending on fetcher order), so it is a
   >   plain "★ 8.7"; its `CriticRating` is Rotten Tomatoes'. A bare number
   >   with no source was rejected: a film is a 6.8 on IMDb and a 7.5 on TMDB.
   > - **Trailers come from the server first and play in our player.** Plex
   >   lists them as extras (`extraType` 1). On a real Plex Pass server none
   >   were files: all three for a new film were trailers Plex supplies,
   >   relayed by the server from `/services/iva/assets/...video.mp4?fmt=4&...`.
   >   They play like any file, with the server's token, which had to be
   >   joined with `&` because that part key already has a query. Jellyfin's
   >   local trailers play the same way.
   > - **Otherwise a YouTube link, opened outside the app.** Jellyfin's
   >   `RemoteTrailers`, or, with the person's TMDB key saved and nothing from
   >   the server, TMDB's official YouTube trailer (only the TMDB id is sent,
   >   on page open). The link is handed to the YouTube app or a browser
   >   (`url_launcher`). Pulling the stream out of YouTube to play in-app was
   >   ruled out: against YouTube's terms and Play's policy.
   > - **A trailer leaves no trace.** `/play/...?trailer=1` starts at 0 and
   >   writes no history, reports nothing to the server or the trackers, and
   >   offers no up next; otherwise a trailer would sit in Continue watching.
   >
   > Seen on the Google TV emulator against a real Plex server: the four
   > scores above, two (IMDb, TMDB) on a smaller film, none on a home video;
   > a Plex-relayed trailer playing (clock moving; the emulator shows no
   > picture, as CLAUDE.md's Commands section warns), and absent from Continue watching afterwards.
   > **Not seen:** the YouTube hand-off. The emulator has no YouTube app or
   > browser, and Android TV's stub claims every web link with its own
   > notice, so `launchUrl` reports success and our "nothing can open" note
   > never shows there. Jellyfin's ratings and trailers are unit tested only
   > (`/Items/{id}` with `userId`, a newer route than the rest of that
   > client uses). The show page's line and button were not looked at.
6. Player (full-screen, gesture + remote-friendly controls, subtitle track selector including AI-generated tracks)
7. EPG guide (grid: channels × time, "now/next") — Advanced Sources only
8. Search (cross Movies/Series/Local & Network always; Live TV included once enabled; AI natural-language mode per §9.2)
   > **Search as built, 2026-10-08.** It queries every connected Plex server and
   > every panel catalogue the user has chosen categories for (§4.1: a panel is
   > matched locally on title, never fetched whole to be searched). Each result
   > says "Movie" or "Series" beside its year, and Type, Source, Year (by decade)
   > and Language chips narrow the grid. A chip is offered only when it could
   > change the result, so Source appears once more than one source answers.
   > **Language is a guess.** Neither `dart_plex` 0.1.2 nor a panel gives a
   > language, so it is read from the panel *category name* ("EN | Movies",
   > "Hindi Dubbed"; `category_language.dart`). Plex titles and unmarked
   > categories have none and fall out of a language filter rather than being
   > counted as any language. If `dart_plex` ever parses a Plex audio language,
   > that is the better source and this should defer to it. Open question: whether
   > panel category naming is consistent enough across providers for the guess to
   > be worth keeping; only tested here against made-up names.
   >
   > **Hidden libraries and search, 2026-10-08.** Search used Plex's `/search`,
   > which covers every library and says nothing about which one a hit came from,
   > so a library set to *Hidden* in Settings → Sources still leaked into results
   > (the Movies and Series tabs had always respected it). The obvious fix,
   > `/hubs/search?sectionId=`, **does not work on the server tested**: different
   > `sectionId`s returned identical, unscoped hubs. A library's own listing
   > (`/library/sections/{id}/all`) with a `title` filter does scope, so search now
   > asks each non-hidden library in turn (`PlexService.searchIn`). The cost is
   > looser matching, since Plex reads that filter as "contains" ("man" finds
   > "Mansion"), so results are ranked exact title, whole word, word start, then
   > the rest (`rankByTitleMatch`). Plex's own per-library `hidden` flag was
   > checked and is 0 for every library on the test server, so it is not what
   > "hidden" means here.
   >
   > **TMDB enrichment, 2026-10-08.** Settings → Metadata takes the user's own TMDB
   > key (secure storage only, §3; verified against TMDB before it is saved). With
   > one, the first 120 search results are looked up on TMDB (title cleaned and
   > matched by year, `title_match.dart`), adding Genre, Rating and *Original*
   > language chips. The cache is its own Hive box and remembers misses for 14
   > days. Matching prefers returning nothing to a wrong match: with a year, a hit
   > must be within a year of it; without one, the title must match exactly.
   > Original language is deliberately a separate chip from the guessed Language,
   > because a dubbed copy has one and not the other. Lookups are for what is on
   > screen, never a whole catalogue (a panel can hold ~70k titles, two requests
   > each). The titles looked up leave the device for TMDB, which the pane says
   > in plain words, and TMDB's attribution line is shown there as its terms ask.
   > **Release dates in the background, 2026-10-09.** *Revises the "never a whole
   > catalogue" rule above for one opt-in case.* With a TMDB key saved, Settings →
   > Metadata offers **Release dates for your library**: a background job that
   > looks up the release date of every title the person has *chosen to keep* (a
   > chosen category on a panel, not the panel's 70k), and a **Release date** sort
   > that uses it. What it does and does not do:
   > - **Consent, not a preference.** Off until the person turns it on from a
   >   dialog saying that it sends the title (and year) of *every* film and series
   >   in the library to TMDB, not only the ones searched for, and that it also
   >   fills in genre and rating. The moment is stored beside the switch
   >   (`metadata.releaseDatesAt`). Removing the key withdraws it, so a new key
   >   asks again. It is never copied to another device (§17.3).
   > - **Bounded and polite.** Starts 4 s after the library loads, 3 workers
   >   pausing 200 ms between requests (about 15 a second at most), at most 600
   >   titles a run so a big library fills over several launches, and a streak of 6
   >   failures (a rate limit, no network) ends the run and tells the person. Titles
   >   with no year go first, since a date helps them most. One lookup per distinct
   >   title, so the same film on Plex and on a panel is asked once.
   > - **Kept, not re-asked.** The date lives in the TMDB cache with the rest of the
   >   lookup (90 days). A record saved before dates existed has no date because
   >   none was saved, which `TmdbInfo.releaseChecked` tells apart from "TMDB has
   >   none"; it costs one request (details by the id already known), not two.
   >   "TMDB has nothing for this title" is remembered 14 days, as for search.
   > - **The sort.** Release date uses the exact date where there is one, else the
   >   start of the title's year, so with nothing looked up it equals Year, and a
   >   title with neither goes last. The sort sheet offers it only when a key is
   >   saved. Dates reach the sort in batches of 40 so the list does not reorder
   >   under someone browsing after every lookup; it can still move while a run is
   >   in progress, which is the cost of not waiting for the whole library.
   > - **Found on the Google TV emulator:** a fourth sort option made the sheet
   >   overflow a 540 dp TV by 83 px, which in a release build silently clips the
   >   *Unwatched only* row. The sheet is now scroll-controlled and scrolls.
   > **"Because you watched", 2026-10-09.** The empty Search screen shows up to
   > four rows, one per recently watched film, of titles TMDB recommends *that the
   > user already has* (`matchRecommendations`): TMDB proposes and anything not in
   > a connected source is dropped, so this stays a library-navigation aid and not
   > a way to find things to acquire (§9.2). Seeds come from Plex's own watch
   > state (any Plex app, present from first launch) and this device's history
   > together. Episodes are not seeds, because history stores an episode's own
   > title and not its show's; a series-aware seed needs the show title recorded.
   > Already-watched titles are excluded, the same film on two sources shows once
   > (Plex first), and with no TMDB key, no seeds or no match the plain search
   > prompt shows instead.
   >
   > **AI provider layer and natural-language search, 2026-10-09.** One
   > OpenAI-compatible client (`OpenAiCompatibleClient`) serves OpenRouter, OpenAI,
   > Ollama and any other service speaking the Chat Completions format, per §9.1.
   > Anthropic and Gemini need their own clients and are not built. One provider
   > at a time. Settings → AI features tries the provider with a one-word request
   > before saving it, keeps the key in secure storage only (§3), and records
   > consent per feature and provider (`aiConsentProvider`, §9.3): the dialog names
   > the provider and the data, and is skipped for a local address (private range,
   > loopback or `.local`, decided from the address and not the preset). With a
   > provider set, Search offers *Ask AI*: the query plus a numbered list of library
   > titles and years (no ids, paths or source names) goes to the model, which
   > answers with a JSON array of list numbers. The reply is read back only as
   > numbers that exist on the list, so a title or a reply carrying instructions
   > can at worst reorder picks. The list is capped at 700 titles (about 24 KB
   > measured on an 800-title library), so a larger library is truncated, not
   > ranked; that is the main limit to revisit. Genres are not in the list yet
   > even when TMDB has them.
   >
   > **AI recommendations, 2026-10-09.** The empty Search screen, when a provider
   > is set up, leads with *What should I watch?*. The model is shown the user's
   > few most recently watched films and a numbered list of what they have **not**
   > watched, and can only answer with numbers from that list, so it has nothing
   > outside the library to recommend (§9.2). Watched titles are taken out of the
   > list before it is sent, by Plex's play count and this device's history. It is
   > a separate consent from natural-language search (§9.3). Watch signals are
   > shared with the TMDB rows (`watch_signals.dart`) so both agree on what counts
   > as watched; episodes still do not count.
   >
   > **Kept ready in the background, 2026-10-09.** It first ran when a button was
   > pressed and took as long as the model did, which read as slow. Once allowed,
   > picks are now prepared in advance: the last picks are stored (only item keys
   > and a signature, under `ai.recs`) and shown the instant Search opens, and a
   > newer set is fetched shortly after launch. That is background sending, so the
   > consent dialog says so in its own words. What bounds it: nothing happens
   > until recommendations are allowed for that provider; a refresh happens only
   > when the recent films or the model changed, or the picks are over 24 hours
   > old (`recommendationsStale`), so relaunching with nothing new sends nothing;
   > and a failed attempt is not retried until the next launch, so a rejected key
   > or a rate limit cannot become a loop. *Again* leaves the current picks out of
   > the list so the answer actually differs. The cache is cleared with the
   > provider. Pinned by `ai_recommendations_controller_test.dart`.
   >
   > **Two findings from running it against a real provider, 2026-10-09.**
   > (1) *Reasoning models can return no answer.* An OpenRouter free model came
   > back with `finish_reason: length`, `content: null` and a `reasoning` field: it
   > spent its whole reply budget thinking. This was the earlier unexplained
   > "nothing picked". The client now says so in words, the reply cap is 1500
   > tokens (providers bill for tokens generated, not for the limit), and
   > OpenRouter alone is sent `reasoning: {enabled: false}` (OpenAI's API rejects
   > unknown fields). It is a request: a model that cannot run without reasoning
   > ignores it, and the `openrouter/free` router picks a different model each
   > time, so a fixed non-reasoning model is more dependable. (2) *The library
   > loads differently from one launch to the next.* Each source has a 10 s
   > timeout and a slow one is simply missing, so the same install produced
   > libraries of 982 and 1124 items, the first with no watched films in it. A
   > partial list is kept for the session with no retry, which starves anything
   > built on it (here: the picks and the "because you watched" rows). The library
   > was not cached across launches. **Resolved 2026-10-09:** see the library cache
   > note below. Not done:
   > subtitles and translation, Anthropic and Gemini, several providers at once.
   >
   > **Library cache, 2026-10-09.** Each tab's library is kept between launches,
   > per source (`plex|<server>|<tab>`, `xtream|<account>|<catalogue>`) in its own
   > Hive box (`library_cache`). Opening the app shows the kept library at once and
   > the sources refresh it in the background (stale while revalidate,
   > `loadLibrary`). A source that fails or times out keeps its kept answer in the
   > merge instead of dropping out for the session, which was the 982-or-1124
   > problem; a source's fetch therefore throws on failure and no longer returns an
   > empty list, so "did not answer" and "has nothing" can be told apart. An
   > answer made for other choices (a panel's categories) is not used as a stand-in.
   > The timeout is 25 s when something is kept to show meanwhile and 10 s when
   > nothing is. **§3:** a Plex poster is stored only as its unsigned server path
   > (`CatalogItem.posterPath`) and signed again on read, because the signed image
   > URL carries `X-Plex-Token`; `catalogItemToJson` drops any URL containing one,
   > and the file on a device was checked and held no token and no transcode URL.
   > **Kept bounded, 2026-10-09.** None of this may grow without limit, so: an
   > entry older than 30 days is neither shown nor used as a stand-in, and is
   > deleted when the box opens (`libraryCacheMaxAge`); TMDB records are pruned at
   > 90 days (`tmdbCacheMaxAge`); each box is compacted once a launch, because Hive
   > appends and a rewritten entry would otherwise linger, and so is the settings
   > box, which the AI picks are rewritten into; removing a server or a panel (or
   > signing out of Plex) deletes its entry at once (`forgetSourceCache`), and
   > anything that slips past ages out; and Settings → Privacy and data has *Clear
   > cached data*, which empties the library, TMDB and AI-pick caches and leaves
   > sources, keys, settings and watch history alone. Limits: watch state is as old
   > as the last refresh (so recently watched can lag until the background refresh
   > lands); TMDB metadata is not part of the library cache (it has its own cache).
   > `LibraryController` is an `AsyncNotifier`, not a `StreamProvider`: consumers
   > read `.future` without listening, which never completes for a stream provider
   > in this Riverpod version, and the fresh answer arrives after `build` has
   > returned, so it can only `read`, never `watch`. Android's
   > cleartext rules do not apply to this app's Dart sockets, so an `http://`
   > LAN address for Ollama needs no manifest change.
9. Settings — see §12.1 for the section breakdown

### 12.1 Settings sections

Reconciled against the Settings design canvas (artboards "09 · Settings ·
Phone" and "09 · Settings · Windows desktop"), which is the source of truth for
layout and copy; this list is the source of truth for *what exists*.

| Section | Contents | Ref |
|---|---|---|
| **Sources** | Connected Plex servers, network shares, and local folders, each with a one-line status (e.g. "Plex · 412 movies, 38 series", "SMB · connected", "Two folders · 94 files"). Add/remove/reconnect. Xtream/M3U accounts appear here **only** when Advanced sources is on | §6, §7 |
| **Appearance** | Theme (System / Midnight / Slate / Daylight / Amber) and accent colour | §12.2 |
| **Playback** | Engine preference, buffer sizes, resume behaviour, hardware-decode toggle | §10 |
| **Subtitles** | Default track language, styling, and where generated/translated tracks are cached | §9.2 |
| **AI features** | Configured providers (name, model, key status), and the per-feature × per-provider consent list | §9.3 |
| **Advanced sources** | The opt-in toggle plus its acknowledgement dialog; reversible, and turning it off preserves configured accounts | §8.2 |
| **Privacy and data** | Crash-reporting opt-in (§16), clear cache, clear history, and a plain statement that the app has no backend and no analytics | §16 |
| **About** | Version, licences, the general disclaimer, and links to the privacy policy | §1 |

Two structural points the design gets right and that are easy to lose later:

- **Advanced sources and AI features are independent switches.** Enabling one
  does nothing to the other. §9.5 says this in prose; the Settings layout has
  to keep them visually separate so it isn't read as one "power user" bundle.
- **Consent is listed per feature × provider, never as a single AI opt-in** —
  a row per pairing, each independently revocable while the key stays saved,
  exactly matching `AiConsentRecord` (§3). The design shows one feature
  deliberately *not* granted, which is the state that proves the granularity
  is real rather than decorative.

**A section ships only once it is built (2026-09-21).** The table above is
what exists *eventually*; the app shows only the sections with real controls
behind them, and the rest stay reachable from the dev-only design gallery.
Today that is Sources, Appearance, Advanced sources, Privacy and data, and
About; Playback, Subtitles and AI features are absent, the same way Advanced
sources is absent rather than greyed out while off. This was found, not
designed: until then the TV/desktop rail listed all eight and *opened on AI
features*, which rendered the canvas's demo data: an OpenAI key "saved", a
LAN Ollama "reachable", consent rows "granted" on dates nobody chose. On a TV
that was the first view of Settings, and it claimed a cloud data flow the app
has never had, which is exactly what §9.3 and a store's data-safety review
check against the privacy policy. Playback and Subtitles showed "Not
implemented yet" with a pointer into this repo. The flag is
`SettingsSection.built`; `test/settings_sections_test.dart` pins it, with the
gallery as its control.

About is the first section built for the store rather than for users: version
read at runtime (so CI's tag-derived `--build-name` shows through, and an
untagged build reads `0.0.0`), the onboarding disclaimer reused verbatim, the
privacy policy URL as selectable text rather than a link (many Google TV
devices have no browser), and Flutter's licence page. That page covers Dart
packages automatically; the native libmpv/FFmpeg libraries media_kit bundles
were added to it on Android on 2026-09-21, once the ffmpeg item under Open
items confirmed what they are.

### 12.2 Theming

Not previously in this plan; added from the design canvas, which argues the
point correctly: **theme is a runtime setting, not a build-time palette.**

- Five options (System / Midnight / Slate / Daylight / Amber) plus an accent
  colour, applied via CSS-custom-property-style design tokens rather than
  hardcoded colours, so the TV layout tree (§11) inherits the same tokens
  without duplicating a palette.
- "System" must genuinely follow the OS light/dark setting, including changes
  made while the app is running.
- Appearance sits near the top of Settings because it is the section users
  actually visit; the compliance-shaped sections sit lower.

**Still to design (§13 gates on these, and they are the harder half):**

- **A TV artboard for Settings.** §11 is explicit that TV "is not a resize of
  the phone UI." The consent list is the specific problem: a multi-column
  table of feature × provider × data × date, navigated with a D-pad, is
  exactly the kind of surface §11 says to budget extra design time for. It
  likely becomes a vertical list of focusable cards rather than a table.
- Screens 1–8 above, none of which have artboards yet.
- Desktop is **not** a shipping target (§10 treats it as a possible future
  companion build, and Phase 0 found it carries a real toolchain cost) — treat
  the existing desktop artboard as a layout study, not a commitment.

### 12.3 Languages (added 2026-10-15)

Every string the app shows now lives in `lib/i18n/en.i18n.json` (611 of them
at the time of writing), compiled to typed Dart by
[slang](https://pub.dev/packages/slang): `tr.downloads.title`,
`tr.library.tab.countMovies(n: 3)`. Plurals and placeholders are part of the
string files, so a translation can order its words as its grammar needs
rather than as an English sentence was concatenated. Regenerate with
`dart run slang` after editing a string file; the generated code is committed.

- **The variable is `tr`, not slang's default `t`.** Build methods here
  already use `t` for the theme (`final t = RelayTheme.of(context)`), and a
  translation call shadowed by the theme, or the reverse, is a bug that
  compiles.
- **The app follows the device's language.** There is no in-app language
  setting yet. Material's own strings (dialog buttons, text selection) follow
  through `flutter_localizations`.
- **English is the only reviewed language.** `es`, `fr` and `de` are
  **drafts**: machine-made on 2026-10-15 to exercise the pipeline end to end,
  and not read by anyone who speaks them. `reviewedLocales` in
  `lib/core/i18n/app_locale.dart` decides what a release build may show; a
  draft appears in debug builds, so it can be reviewed in place, and a release
  build on a German phone stays in English. Adding a locale to that set is the
  record that a speaker has read it, and belongs in the same change as a note
  here saying who and when. Play internal-testing builds are release builds,
  so testers see English until then.
- **Consent wording must survive translation intact.** §9.3's AI data
  categories (`ai.feature.*Sends`, `*Timing`), the TMDB lookup consent
  (`settings.metadata.consent`) and the Advanced sources acknowledgement
  (`settings.advanced.*`) are what the person agrees to. A reviewer checks
  them for meaning, not only fluency.
- **Not translated, on purpose:** product and service names (Plex, TMDB,
  OpenRouter, Ollama, Subnext Player); the TMDB attribution line, whose
  wording TMDB's terms require; the prompts sent to an AI model, which are
  instructions to the model and not UI; developer errors and log lines; and
  the names a source gives its own content.
- **Known gaps.** The language names the IPTV search filter guesses from
  category names (`category_language.dart`) are still English; TMDB's
  original-language names now come from the string files where the base
  names the language. Byte units (KB, MB) are left as they are.

`test/i18n_test.dart` holds this to what can be checked without a speaker:
every draft has exactly the base keys and the same placeholders, the
generated code matches the string files, drafts never reach a release build,
and no widget is handed a literal English string (a scan of `lib/`, with an
allowlist for the app's name, the logo's letter and the TMDB line). Each
check was shown to fail on an injected fault before being trusted.

**Copy changed in passing.** A handful of English strings lost an em dash
while moving (the onboarding blurb, the Add a source privacy line, the SAF
error, the Advanced sources confirm button now "I understand, turn on"). The
meaning is unchanged. Store copy that quotes the old wording should be checked.

### 12.4 Beside Plex's own TV app (added 2026-10-30)

Both apps on the Google TV emulator, signed in to the same Plex server, the
same screens compared one by one. Listings and layout only: playback on the
emulator is not comparable (CLAUDE.md, §10), and remote-focus findings still
want a real TV.

**Fixed the same day:**

- **New episodes were impossible to spot.** Series "Recently added" sorted a
  show by when the *show* was first added, so one with an episode out last
  night stayed wherever it had landed years ago, and posters said nothing
  about unwatched episodes. Plex orders its "Recently Added in TV Shows" row
  by each show's newest episode and puts a count on the poster. Now a show's
  `CatalogItem.addedAt` is its newest episode's arrival (Plex: one extra
  request per show library for its newest 500 episodes; Jellyfin/Emby:
  `DateLastMediaAdded`), and `UnwatchedBadge` shows `leafCount −
  viewedLeafCount` (Jellyfin/Emby: `UnplayedItemCount`). After the change the
  order on the emulator matched Plex's row exactly.
  *Difference kept, knowingly:* Plex's home row showed a count on one show
  only, while ours counts every show with unwatched episodes. Plex's rule was
  not worked out; it may count only shows not yet started. If the badges turn
  out noisy on a large library, that is the first thing to try. *They did,
  on the tablet the same day:* with a second, larger server connected, most
  shows on it carried "99+" or similar for series never started, which says
  nothing useful. **Changed the same day:** only a show with at least one
  episode watched gets a count (Plex `viewedLeafCount > 0`, Jellyfin/Emby
  `PlayedPercentage > 0` or played), in the badge and the hero alike. A show
  not yet started looks like any other poster. *Where it now differs from
  Plex, seen on the TV right after:* Plex put a count on a show nobody had
  started, which ours no longer does, and ours gives none to a show whose
  only progress is one episode part-watched, because Plex counts only
  finished episodes in `viewedLeafCount`. Plex's home-row number may instead
  be how many episodes arrived recently, which would explain both; not worked
  out. Counting a show with any progress (the show's own `lastViewedAt`) is the
  likely next step if part-watched shows should count. **Done 2026-10-31:** a
  show counts as started if any episode is finished *or* the show has a
  `lastViewedAt` (Jellyfin/Emby: `LastPlayedDate`). On the TV that gave the
  part-watched show its count (3) and a second show its 17, while shows
  nobody had begun stayed bare, which also confirmed that Plex sets the
  show's `lastViewedAt` for half an episode.

**Seen and still open:**

- ~~**The tab strip runs into the sort control** on a 1080p TV: "Live TV"
  clips to "Live T'" and touches "Recently added".~~ **Fixed 2026-10-30** by
  the TV layout below (pill tabs).
- ~~**Continue watching stays pinned while the library rows scroll under
  it**, so the focused row's title and the top of its posters are hidden, and
  moving focus back up does not bring them back.~~ **Fixed 2026-10-30.** It
  was not pinned: Continue watching plus the tabs took about 230 dp of the
  540, a shelf row was about 320 dp, and the shelves had less than that, so
  the focused row was always cropped. Continue watching now scrolls with the
  rows, and rows are shorter (below).
- ~~**The search field cannot be reached with the remote** from "What should
  I watch?": Up goes nowhere and typed text is lost.~~ **Fixed 2026-10-31.**
  Directional traversal did not find the field from inside the scrolling
  content below it. Up there now tries the ordinary move first and, only
  when it goes nowhere, focuses the field (`_upToField` in
  `search_screen.dart`, the same shape as `RelayFocusBoundary`). Seen on the
  emulator: Up lands in the field and typing searches.
- **Continue watching is split by tab and uses episode stills.** Plex has
  one row of films and episodes, most recent first, with show posters, which
  read from across a room where a cropped still does not. Two films with
  progress in Plex were missing from ours. Plex's menu lists a second server
  on the same account that this install is not connected to. *Confirmed the
  same day:* a fresh install on a tablet connected both servers and showed
  both films. Not a bug, only a setup difference between the two installs.
- ~~**The same next episode twice in Continue watching** when two connected
  servers both have the show.~~ **Fixed 2026-10-31.** Each server entry
  carries `sameAs` (show, season and episode, or a film's title and year)
  and `onePerTitle` keeps the most recent, preferring one already started
  over an unstarted *Up next*. Seen on the tablet: the show appears once.
- **Plex's home carries more:** the server's own collections as rows, and a
  backdrop with year, runtime, rating, synopsis and cast for whatever has
  focus. The backdrop and details are done (below); collections and cast
  are not.
- **"Recently added" for films already matched** Plex title for title.
- **No next episode when one ends.** The player stops at the end of an
  episode; nothing offers or counts down to the next, which Plex does. Found
  watching, not on the emulator. *Built the same day, see §12.5; not yet
  seen on a TV.*

**Use of space, measured on the 1080p screenshots.** Plex does not fit more
posters on a screen than we do (both show about seven across); it spends
less on chrome and puts what it saves into information:

| | Plex | Subnext Player |
|---|---|---|
| Side navigation, at rest | icons only, about 100px, small glyphs | 128px rail, 40px icons, a tall labelled pill on the current one |
| Side navigation, open | a 385px drawer *over* the content, which stays put | always reserved; Settings adds a 650px section list (a third of the width) |
| Top band | 24px pill tabs plus a clock, about 90px | 36px tabs, sort control and count, about 135px, and it overflows (above) |
| Under each poster | nothing; the focused title's details go in the backdrop area | title (26px) and a second line, about 85px per row |
| Row pitch | about 470px | about 570px |
| Row title | about 30px, server name small beside it | about 40px |

So the direction is not "smaller posters" but: hide navigation until it is
asked for, drop per-poster captions in favour of one detail area for the
focused item, and shrink the type that is chrome (tabs, row titles, menu
items) while keeping titles and synopsis large.

**Done for the TV library, 2026-10-30** (Movies and Series; phone, tablet
and desktop unchanged, since with a finger or a mouse there is no single
focused title to describe):

- **A hero and a backdrop** (`library_hero.dart`). Whatever has focus is
  described once at the top: title, then year, runtime, unwatched count,
  rating and genres, then three lines of plot, in a fixed 150 dp block so
  moving along a row never moves the rows. Behind it, the title's landscape
  art fades into the page on the left and at the top and bottom, so the text,
  the sort control and the rows stay readable on any art and in every palette.
  The art is Plex `art` (an episode or season falls back to its show's) through
  the same photo transcoder as posters, at 1280×720, or a Jellyfin/Emby
  backdrop. `CatalogItem` gained `artPath` and `summary`, kept in the
  library cache; the art path is unsigned like the poster path (§3). A title
  with no art gets its poster, blurred. A Continue watching entry is looked up
  in the library for its plot and art; an episode is not a library title and
  gets its name and "S2 E10 · Up next" over the blurred poster.
  *The "art renders empty" finding in MANUAL_TESTING.md §4* did not reproduce:
  through the transcoder, `art` drew on every title tried.
- **Posters without captions**, 120×180 dp (was 132 wide with two lines of
  title and a year under it). One row is now about 215 dp, not 320.
- **Continue watching scrolls with the rows**, with the same captionless
  tiles, instead of sitting above them.
- **The focused row snaps to the top of the rows area**, with the next one
  peeking below, as on Plex. Flutter's traversal only scrolls as far as it
  must, which left the focused row at the bottom with the one above cut in
  half. *Pitfall, recorded so it is not repeated:* the `context` a
  `ListView.builder` item callback receives is the list's, not the row's, so
  `Scrollable.ensureVisible` on it scrolled the whole list to the top; each row
  is its own widget for that reason (`_SnapToTop`).
- **Pill tabs**, 15 sp, the selected one filled, in a 44 dp band (was 19 sp
  with an underline in 62 dp). Row titles 16 sp (was 20).

- **The rail opens like Plex's drawer** (`home_shell.dart`, `_TvRail`). At
  rest a bare strip of icons with no panel or divider, so the backdrop is the
  only thing on that side of the screen; when the remote reaches it, a 232 dp
  panel of icon-and-label rows over content dimmed behind it. It used to
  grow from 64 to 104 dp with labels stacked under the icons. The desktop rail
  is unchanged.

Phones and tablets keep their own layouts (a bottom bar on a phone, the
desktop rail on a wide tablet, captions under posters); only the newest-episode
order and the badges reach them. Seen on a Pixel Tablet emulator the same day.

**Added 2026-10-31:**

- **The server's own collections as rows.** `MediaServer.featuredRows`; Plex
  answers from `/hubs/sections/{id}`, keeping only hubs whose identifier
  starts `custom.collection.` (what an owner pins, such as "Deleting
  Soon"), since its other hubs repeat rows this app already draws. They come
  after Continue watching, in the server's order, with no *See all*, on every
  form factor. Rows of episodes are left out of Series, since an episode
  tile would open as a film. Jellyfin and Emby have none yet.
- **Cast.** Plex's `Role` tags (Jellyfin's `People`, fetched only for a
  title's own page) give up to six names, shown under the plot on the film
  and show pages, and in the hero when the listing carried them.
- **Settings' section list: tried and reverted.** Narrowing it from 260 to
  220 dp on a TV wrapped the longest label onto two lines at a larger text
  size (the settings test's wide font showed it) and pushed the last section
  out of reach. 40 dp was not worth that; it stays at 260.

Not done: any of the TV-only layout off TV. Pinned by
`test/library_hero_test.dart`; seen on the Google TV emulator against a real
Plex server, not on real TV hardware.

### 12.5 Up next: offering the next episode (added 2026-10-30)

When a server episode plays to its end, the player reports it finished and
then shows a card over the last frame: the next episode's show, number and
title, "Playing in 10 s", *Play now* and *Cancel*. If nothing is pressed it
opens the next episode. Code in `lib/features/player/up_next.dart` (the
lookup and the card) and `player_screen.dart` (`_onCompleted`, `_playNext`).

- **The end is the engine's end of file, not the credits.**
  `PlaybackEngine.completedStream` is new on the seam (§10.2); media_kit's
  `completed` flag going true is the only source. Plex has `credits` markers
  and Jellyfin 10.10+ has Outro media segments (Emby is understood to mark
  credits as a chapter; not checked), but no client here fetches any of them: `dart_plex` 0.1.2 does not
  parse `Marker` at all, so it would mean a raw request with
  `includeMarkers=1`, and a second Jellyfin request per episode. Showing the
  card at the credits is the obvious next step, and it is what Plex does;
  ending at end of file first was the part that could be verified without a
  real server's markers.
- **"Next" is worked out from `episodesOf`, not On Deck or Next Up.** Those
  answer "what has this person not watched", which after a rewatch is
  somewhere else entirely, and they only move once the server has taken in
  the report for the episode just finished, which is a race with the lookup.
  "The one after this" is a fact about the show, asked for when the episode
  starts so the card is ready at the end. The list is sorted by season and
  episode here (Plex's `allLeaves` puts specials first; Jellyfin's order
  follows its display settings), so a season finale leads to the next
  season's first episode. One interface, so Plex, Jellyfin and Emby behave
  alike (§6.2).
- **Specials are left out both ways.** A special is never offered, and
  finishing one shows no card: where it sits among the episodes is
  `airsBeforeSeason` territory that none of our lists carry.
- **No card** for films, panel (IPTV) items, local, SAF and SMB files, the
  last episode, or when the lookup fails (a saved copy played offline,
  §18.4). The film rule is enforced twice, in the screen (`playable.episode`)
  and in `findNextEpisode` (the item's type); the test catches only the
  removal of both, which is recorded here so nobody reads the test as
  pinning either one alone.
- **Report first, then offer.** The finished episode gets its `stopped`
  report (and history, and the tracker's finish, §19) the moment the file
  ends, exactly as leaving the player would send it; the card only appears
  after. `dispose` then skips its own final report, because a second
  `stopped` on Jellyfin and Emby would open a playback session just to close
  it. Seeking back and playing after cancelling makes it an ordinary play
  again.
- **Cancel has focus, Back cancels** (§20's rule: one press on a remote must
  not commit to anything). The countdown already plays on by itself, so the
  only press worth making easy is the one that stops it. Back as a key
  (Escape, the remote's Back) is handled by the card; the system's Back goes
  through a `PopScope` that stays shut while the card is up. After *Cancel*
  the player stays on the last frame with its controls.
- **The next episode is a fresh player**, `pushReplacement` to its
  `/play/...` route, after stopping this one, the same way the compatible
  output fallback reopens (§10.2). Back from it goes where Back from the
  finished one would have. A test found that go_router 18 gives a
  replacement a fresh page (and so a fresh `State` and engine) only when the
  page being replaced was itself pushed; replacing a root page reuses the
  state. The player is always pushed in the app, so this holds there, but a
  deep link that opens a player as the first page would not get a fresh one.

**Verified against a fake engine and a fake server only**
(`player_screen_engine_test.dart`: end, report, card, countdown, next opened
after a stop; Cancel focused and pressed; Back; last episode; film;
`up_next_test.dart` for the ordering). Each was run with the feature taken
out (end ignored, Play now focused, Back allowed to leave, the film guards
removed) and failed. Not yet seen on a TV or with real playback, which the
emulator cannot do (CLAUDE.md); see MANUAL_TESTING.md.

**Open:**

- **Start at the credits** where the server has a marker (above).
- **A setting to turn autoplay off.** Plex has one ("Auto play next"); ours
  always counts down. Cheap to add to Playback once someone asks.
- **Plex's "Still watching?"** prompt after several episodes in a row is not
  copied; whether a TV left on all night should stop is worth deciding.
- **The countdown length** (10 s) is a guess at Plex's, not measured.

## 13. Phased roadmap

**Timeline caveat — read before planning against these numbers.** The per-phase estimates below describe focused engineering time for someone already fluent in Flutter, and they sum to roughly 11–14 weeks. They do **not** include: the rework implied if a Phase 0 spike comes back negative (a hand-rolled Plex client, or the SMB proxy bridge, each add ~1 week); the rejection-and-resubmit cycle Phase 5 itself predicts; Amazon Appstore submission (§11); or the ordinary drag of TV focus-traversal debugging on real hardware. **If this is solo or part-time work, plan for roughly double the stated figures** and treat the phase boundaries — not the day counts — as the useful structure.

**How these phases map to shipped builds** is in
[RELEASING.md](RELEASING.md), under *Versioning*. Two things decided there act
back on this section and are easy to miss if you only read the phase list: the
version number describes contents while the **Play track** carries readiness,
so the public launch is a track promotion rather than a version bump; and the
ladder deliberately puts **Phase 3.5 (AI) last**, after Phase 4 and the Phase 6
prerequisites, because nothing about a store submission depends on it whereas
§12.1's About section does (§16's kill switch, since dropped, was on that list until
2026-09-21, when RELEASING.md withdrew it as a gate). The phase numbers below are
still the map; the tag ladder is the schedule.

**Phase 0 — Validation — ✅ CLOSED 2026-09-11.** Full results in
[PHASE0_FINDINGS.md](PHASE0_FINDINGS.md); the consequences are folded into the
sections above. Outcome in one line: **every major technology choice held**, and
the phase paid for itself in the corrections it forced — the isolate rule (§5)
was backwards, `max_connections` (§4) is a lifecycle constraint rather than a
Settings detail, `dart_plex` needs two workarounds without which PIN and
transcode silently break (§6), iOS ATS was expected to block cleartext providers
with no clean answer (§11; tested 2026-09-23 and wrong, since nothing in the app
goes through `URLSession`), and the EPG is likely to be empty for real users (§5).

Deferred to Phase 1, deliberately: **Q5, the Android-device questions** — SAF
persisted permissions surviving a reboot, `MediaStore` scanning, hardware
decode, and release APK/AAB size. These change implementation detail rather than
architecture, and need hardware that was not to hand.

Also still open: the transcode lifecycle end-to-end (`decision → ping → stop`,
with the `hasMDE=1` fix in place) — the specific risk being a leaked transcode
session on every user's server — and a second, worse Xtream panel to settle
§10's tolerance claim.

*Original Phase 0 plan (7–10 days):*
- media_kit playback spike against real Xtream test accounts, at least one M3U/XMLTV source, a real Plex server (direct play + forced-transcode), and a real SMB share (confirm whether `smb://` works natively before committing to the proxy-bridge design)
- **Validate `dart_plex` against a real server (§6)** — PIN auth, library browse, and specifically the transcode start/keep-alive/stop lifecycle. It is a days-old pre-1.0 package; decide deliberately here whether to adopt it or hand-roll the needed subset, because discovering this in Phase 1 is expensive
- **Settle the ffmpeg licensing and build choice now (§10, §14)** — media_kit brings ffmpeg in with the player engine, so this decision is made in Phase 0 whether or not it's made consciously. Confirm an LGPL, dynamically-linked, no-GPL-encoder configuration
- **Pick the ffmpeg binding for audio extraction (§14)** — `ffmpeg_kit_flutter` is discontinued and its upstream repo archived; evaluate the community successor and have a fallback position before Phase 3.5 depends on it
- Confirm Play/App Store developer accounts are set up; draft the disclaimer copy (both the general one and the Advanced Sources-specific one, §8.2) and App Review notes now, not at submission time

**Phase 1 — Core Android app: flagship sources (2–3 weeks)**
- Plex integration, local device storage, favorites/history, search, player — phone/tablet only. Home/onboarding built from day one around the Plex/local/network framing, with the Advanced Sources gate present but off (§8.2), not retrofitted later

**Phase 2 — SMB/CIFS network shares (1–1.5 weeks)**
- SMB client + local proxy bridge if the Phase 0 spike shows it's needed; folder-tree browsing UI

**Phase 3 — Advanced Sources: Xtream, M3U/XMLTV, Provider Profiles (2–2.5 weeks)**
- Xtream client, M3U/XMLTV parser + EPG guide, the toggle/disclaimer flow (§8.2), Provider Profile import (§8.3) — all gated behind Advanced Sources

**Phase 3.5 — AI Features (3–3.5 weeks)**
- `AiProvider` settings UI + per-provider clients including the shared generic/local implementation (~1 week); natural-language search + recommendations (~0.5 week); Apple 5.1.2(i) consent-dialog flow and `AiConsentRecord` tracking (§9.3)
- Transcription pipeline (~1.5–2 weeks, revised upward from the original 1-week figure): audio extraction, **chunking under the 25 MB request cap with overlap and timestamp re-stitching**, resumable checkpointed jobs, **the iOS foreground-only-or-background-URLSession decision from §9.2**, caching, plus subtitle translation. The chunk-and-restitch work is the bulk of this and was previously unaccounted for

**Phase 4 — Android TV layout (1–2 weeks)**
- Separate leanback UI tree, D-pad focus (including the folder-tree browser), TV manifest/banner, test on real Fire TV/Android TV hardware (emulators miss remote-input quirks)
- **The TV manifest and banner are already done**, ahead of this phase: `LEANBACK_LAUNCHER`, `android:banner`, and `leanback`/`touchscreen` as `required="false"`, with banners from `tool/tv_banner.py`. They were briefly held back on the theory that a TV-launchable app without D-pad focus traversal invited a Play review problem; that was wrong, because TV distribution is a separate per-form-factor opt-in in Play Console, whereas omitting leanback makes the app impossible to launch on a TV *at all* — there is no way to sideload and test on real hardware without it, which this phase depends on. What remains here is the UI: the leanback tree and D-pad focus.

**Phase 5 — iOS port (1 week dev + review buffer)**
- **Status, 2026-10-13:** the App Store listing is live (id6815342410, iPhone and iPad, iOS 15+), so the port and the first submission are done. How many review cycles it took was not recorded.
- Background audio/PiP entitlements, App Store submission with careful review notes including the Advanced Sources disclosure (§8.4); budget for at least one rejection-and-resubmit cycle

**Phase 6 — Store compliance hardening**
- Encrypted local credential/token storage (`flutter_secure_storage`), no analytics/tracking that could be read as fingerprinting without disclosure, privacy policy page (now needs to cover AI data sharing per §9.3 as well as account credentials), in-app disclaimer screens, takedown/appeal process documented for yourself
- **🔴 Store screenshots must never come from an IPTV source.** Phase 0 found
  the largest categories on a real playlist are `NETFLIX` (19,611), `NETFLIX
  (MULTI LANGUAGE)` (8,720) and `AMAZON PRIME` (2,491). Rendering
  user-supplied labels in the app is fine — that is what every player does —
  but §1.6 forbids real brand names in *our own* store assets, and a single
  screenshot of a category list reading "NETFLIX" is exactly the trigger §1
  spends its entire risk budget avoiding. **Every store screenshot comes from
  Plex, local files or SMB, and the Advanced Sources UI must not appear in
  store assets at all.** This is a mistake no amount of careful architecture
  prevents, so it belongs on the checklist.
- ~~**iOS ATS decision must be made and written down** before submission (§11)~~
  **Done 2026-09-23:** no ATS exception needed, tested with a control (§11).

## 14. Suggested tech stack summary

| Concern | Choice |
|---|---|
| State management | Riverpod |
| Video playback | media_kit, behind the `PlaybackEngine` seam; no second engine (§10.2, 2026-10-15) |
| Local storage | Isar or Hive (content cache, favorites, history, feature-flag/consent state) — **not encrypted by default, never put secrets here**; flutter_secure_storage for all credentials/tokens/API keys, keyed by entity id (§3) |
| Networking | dio (interceptors for retry/timeout) |
| JSON models | freezed + json_serializable |
| Routing | go_router (needed for TV back-stack + deep-linkish nav between leanback rows, and to keep gated routes out of the tree entirely when Advanced Sources is off) |
| M3U/XMLTV parsing | hand-rolled (no solid maintained package covers both well) |
| Plex client | dart_plex **(candidate only — v0.1.2, days old, ~118 downloads; validate in Phase 0 or hand-roll the needed subset, §6)** |
| Local media scan | `MediaStore` platform channel/plugin (Android), `UIDocumentPickerViewController` + `PHPickerViewController` for Photos-library video (iOS, §7.1) |
| Folder access | file_picker (SAF directory picker with persisted permission) |
| SMB client | smb_connect (validate reliability in Phase 0 spike) |
| Local proxy bridge | shelf (loopback HTTP server for SMB → media_kit) |
| AI text generation | Custom dio-based clients per provider (Anthropic Messages API, OpenAI Chat Completions, Gemini `generateContent`); one shared client for generic-OpenAI-compatible + local endpoints |
| AI transcription | OpenAI Whisper-style endpoint initially, **chunked under its 25 MB request cap** (§9.2). Audio extraction needs an ffmpeg binding — **`ffmpeg_kit_flutter` is discontinued and upstream `arthenica/ffmpeg-kit` is archived**; the community successor is `ffmpeg_kit_flutter_new`, but the post-retirement fork landscape is fragmented with no consensus winner, so pin a specific fork, vendor it if necessary, and have a platform-channel fallback in mind (§13 Phase 0) |
| ffmpeg licensing | **Decided in Phase 0, not Phase 3.5** — media_kit bundles libmpv/ffmpeg, so the choice is made at engine selection (§10). Target an LGPL build, dynamically linked, with GPL-only encoders (x264/x265) excluded — this app decodes, it never encodes |
| Crash reporting | Firebase Crashlytics only — it works without Google Play Services, which Fire TV lacks (§11, §16). No Remote Config, no Analytics, no FCM, no Auth, no Firestore |
| CI/build | GitHub Actions. Android goes to Play internal testing through `release.yml` with the `r0adkll/upload-google-play` action pinned to a commit, not fastlane, which it did not need for a single track ([RELEASING.md](RELEASING.md), 2026-09-13). iOS joined the same workflow on 2026-09-23 as a second job to TestFlight: `xcodebuild` with an App Store Connect API key and cloud-managed signing, not Xcode Cloud, so one tag and one run number drive both stores and the macOS minutes are free for a public repo (RELEASING.md, iOS: TestFlight). Verified by run 7 on 2026-09-23, which reached both stores. The Amazon Appstore (§11) is still undecided, and fastlane may yet earn its place there |

## 15. Testing plan

**What is actually outstanding lives in
[MANUAL_TESTING.md](MANUAL_TESTING.md).** This section is the plan; that file is
the gap between the plan and reality, and it is the one to read before assuming
a feature works. The short version: the Android emulator cannot render video at
all, so everything downstream of a frame reaching the screen is unverified
regardless of how finished it looks.

- Unit tests: Xtream client response parsing, M3U parser edge cases (missing attributes, malformed lines), Plex PIN-flow state machine and transcode-session lifecycle, SMB connection/reconnect handling, Provider Profile schema validation (including malformed/hostile input), Advanced Sources toggle state (routes/tabs correctly appear and disappear), AI provider client parsing/error handling per provider, consent-flow state (correct dialog shown exactly once per provider × feature, revocation works), repository layer against all source types
- Widget tests: category grid, folder-tree browser, player controls, TV focus traversal
- Manual device matrix: 1 real Android TV box, 1 Fire TV stick, 2 Android phones (different Android versions), 1–2 iOS devices, against at least 2 different real Xtream panels, one M3U source, one real Plex server (direct-play and forced-transcode content), one real SMB share (NAS or Windows PC), and each of the AI provider configurations (Anthropic, OpenAI, Gemini, a generic-compatible endpoint pointed at a real self-hosted server, and local Ollama) — behavior varies enough across all of these that "works on the emulator" tells you very little
- Specifically verify SAF persisted folder permissions survive an app restart and a device reboot, not just the current session
- Store-submission dry run: full App Store review-notes writeup (including the Advanced Sources disclosure, §8.4, and AI data-sharing disclosure per §9.3) and Play Console data-safety form filled out before the real submission, not during
- **Transcription chunking (§9.2)**: verify chunk-boundary word handling and timestamp re-stitching against a file long enough to require many chunks, and that an interrupted job resumes from its checkpoint rather than restarting
- **Credential storage (§3)**: assert by inspection that no secret material appears in the Hive/Isar files on disk

---

## 16. Backend posture: what we run, and what we deliberately don't

§2 states the foundational decision: **this app has no backend.** That is a feature. It should be defended actively, because "just add a small server for X" is the kind of suggestion that arrives reasonably and compounds badly.

### 16.1 The only exception, and why it earns it

One managed service is worth adopting. It is free at this app's scale, it is Firebase, and — critically — it [works without Google Play Services](https://firebase.google.com/docs/android/android-play-services), which Fire TV lacks (§11).

**Remote Config kill switch: dropped, 2026-10-06.** This section used to adopt a
Firebase Remote Config flag that could switch Advanced Sources off in minutes,
ANDed with the user's local toggle (§8.2). It is no longer planned (#16 closed).
§1.2's "disabled via an update" is the mechanism, and RELEASING.md records
why a store update is fast enough on Play. Reopen it only if a complaint
arrives that an update cannot answer in time, and argue it against §16.3.

**Crashlytics — field crash reporting.** The app ships libmpv across phone, tablet, Android TV, Fire TV, and iOS, pointed at deliberately malformed streams from cheap panels. Field crashes here will not reproduce locally. Make it **opt-in** at first run to stay consistent with the privacy posture below, and declare it in Play Data Safety and Apple's privacy labels either way. The toggle lives in Settings → **Privacy and data** (§12.1), alongside the statement that the app has no backend — one screen where a user can see everything that does and does not leave the device.

### 16.2 Why not AWS

Nothing here argues for it. There is no free Crashlytics equivalent, materially more setup and ops overhead for a small team, and the only plausible use — hosting static JSON — is a need that §8.3 has now removed entirely. If a genuine backend requirement appears later, revisit then; today it would be infrastructure in search of a purpose.

### 16.3 What must never be added

Each of these looks locally reasonable and each would spend something the no-backend decision is currently buying:

- **An AI proxy.** Routing AI calls through our servers breaks the bring-your-own-key ethos, makes us a data processor for user content, and converts Apple's 5.1.2(i) obligation (§9.3) from "we name the provider the user chose" into "we are an intermediary handling your data." The consent story is dramatically cleaner when the device talks to the user's provider directly.
- **Accounts and cross-device sync of favorites/history.** Adding auth triggers Apple's Sign in with Apple requirement, the in-app account-deletion requirement on both stores, and real GDPR data-controller scope — for a feature Plex already provides server-side for the one source that has a server (§6). The cost/benefit is bad and it is not close.
- **Analytics.** §13 Phase 6 commits to "no analytics/tracking that could be read as fingerprinting without disclosure." Adding it contradicts a stated goal and expands both stores' privacy declarations. Crashlytics is the bounded exception; general product analytics is not.
- **Hosting content, catalogs, or provider directories of any kind.** See §8.3 — this is the line that protects the primary-purpose argument the entire §1 strategy depends on.

The test for any future proposal: *does this put our server in the path of user content or credentials?* Crash reports and a config flag do not. Almost everything else does. **Moving settings between the user's own devices (§17) passes that test: it goes device to device on the local network, and we run nothing.** It is not the cross-device sync this section rules out, because it is a one-off copy the user starts on both screens, with nothing kept anywhere afterwards.


**Tested a second time and withdrawn, 2026-11-12: a problem-report relay.** The Admiral AVI (MANUAL_TESTING.md §4) took a real iPad, a Pixel, Xcode signing and an Android SDK to diagnose, because the user's report was a screenshot and a sentence. A one-tap report needed somewhere to land without an account, which a public issue tracker cannot be, so a small Cloudflare Worker was proposed, argued against this section, built (diagnostics-only schema, redaction, rate and hourly ceilings, repeats folded into one issue, a deploy script), deployed and run against the real services: it filed a diagnostics-only issue and folded a repeat into it. **The owner then withdrew it the same day**, before any release carried it, because the cost is not the code: it ends "no backend" in the privacy policy and "no data collected" on both store listings (Play Data Safety would have declared Diagnostics, probably as *shared*, since GitHub publishes the issue, and Apple's labels likewise), for a convenience feature. The privacy posture is worth more than the faster diagnosis, and the bug that prompted it was found without it. Nothing was published: the store forms were never changed, the Worker and its label were deleted, and the repository secret was removed. **The working relay is in git history** (`ac0074a`, reverted by `761ad46`) if this is ever reconsidered; it would have to be argued against this note, not asked for again as a small convenience. What is still true if it comes back: a key shipped in the app protects nothing (the repository and binaries are public), a Python client is blocked by Cloudflare's bot filter (`error code: 1010`) unless it sets its own User-Agent, and a report the person can see and send themselves, such as Copy, collects nothing and is a different, much smaller proposal.

---

## 17. Moving settings to another device

Added 2026-10-09. Setting up a TV by typing on it is the worst part of using this app there: a panel host, a username, a password and two API keys, entered with a D-pad (§11 records how hard even one text field was on the Chromecast). The way round it is to do the setup once, on a phone, and copy it.

### 17.1 Shape

Settings → **Move to another device** has two ends. The same pair is offered on Add a source ("Copy from another device"), because that is where a fresh TV lands.

- **Receive** (usually the TV). Starts a short-lived HTTP listener on the LAN and shows a QR code, plus the address and a 16-character code for a device that cannot scan. Nothing is written until the person here has seen *what* arrived (by kind and count, never a host, username or key) and ticked what to keep.
- **Send** (usually the phone). Lists what this device has, lets the person untick kinds, then scans the QR (or takes the address and code typed) and posts the bundle. The sender's call does not return until the receiver has **saved** it, so "Sent" on the phone means it is on the TV, and a failed save reaches the phone as a refusal.
- **Either end can show the code instead** (§17.7), so a device with no camera is never made to scan or, by default, to type: a TV can send to a phone by showing the code and being scanned. Whoever shows the code, the data flows the same way and the receiver reviews it the same way.

`lib/data/transfer/` is the protocol and format (no widgets; it still cannot run as plain Dart, because the bundle carries the stores' record types and those pull in the secure-storage package); `lib/features/transfer/` is the screens and `TransferService`, which reads and writes through the same stores and controllers the rest of the app uses, so a transferred account is stored exactly as a typed one is (§3).

### 17.2 Security model

The pairing secret is **never sent over the network**. It is shown on one screen and read by a camera or a person, and everything the sender transmits is AES-256-GCM sealed under a key derived from it (HKDF-SHA256). GCM is both confidentiality and authentication, so anyone else on the Wi-Fi who finds the port can neither read a message nor push one of their own: a message that does not open is refused with no hint why.

- 80 bits of secret. Long enough that capturing one sealed message and guessing offline is not a plan, short enough to type.
- The listener takes **one** bundle, lives at most 5 minutes (3 more for the person to answer), closes after 5 wrong tries, and exists only while the Receive screen does. Bodies over 2 MB are refused as they stream in.
- The QR and the typed form accept a dotted-quad IPv4 address only. A name would let a crafted code point the sender, and the credentials with it, at any host.
- **No key exchange on top.** A Diffie-Hellman round would protect nothing the secret does not already, since an attacker who can read the screen has the secret anyway.

Not defended against: someone who can see the receiving screen (the code is on it) and is on the same network before the person scans. That is the same trust a Plex PIN asks for, and the five-try limit and single use bound it.

### 17.3 What moves, and what deliberately does not

| Moves | Left behind, and why |
|---|---|
| Playback and subtitle preferences, hidden words, the Plex library placement map | **The Advanced sources switch** and **onboarding state**. §8.2's acknowledgement is the person's, at the device that will use it; copying a "yes" would skip it. Accounts therefore arrive saved but hidden, and the receiver says so |
| Xtream accounts with passwords, and the categories and channel picks chosen | **AI consent** (§9.3). It is per feature, per provider, per device. The provider and key arrive; the first feature to use them asks |
| SMB shares with passwords | **Plex.** A Plex token is bound to the client identifier that requested it (`PlexSessionStore`), so a copied token cannot be assumed to work, and sharing one identifier across devices would make them one device to Plex. Linking Plex on a TV is already a code on the screen and nothing to type. **Not tested against a real server**, so this is a decision from the stored design rather than a measured failure |
| The user's TMDB key | **Theme** (not persisted yet, so there is nothing to copy), **caches**, **watch history and favourites** (§16.3) |
| Tracker sign-ins (Trakt, Simkl, AniList, MyAnimeList; §19.4), only those the receiving build has credentials for | |
| The AI providers and keys, the whole list in the order they are tried (§21.6), except any that point at `localhost`. They arrive as the list: the main provider is replaced as before and the ones after it with it | An AI provider at `localhost` or `127.x`: on a TV that would be the TV. Left out, the others still go, and the sender says so |
| The TV guide addresses added for What's on (§21.6), as their own item the receiver can decline. They join the receiver's own, none removed, up to the cap of four | **Downloaded guide files**: a cache of tens of megabytes the receiver fetches again |

Same-id items are **replaced**, everything else on the receiver is **kept** (the Plex placement map is merged entry by entry, so a server only the receiver is linked to keeps its choices; a first version replaced the whole map, found and fixed the same day): copying a phone to a TV that already has one line does not delete the line. There is no "make the receiver identical" mode, because it would delete what the person cannot see being deleted.

A preference crosses only if it is on `TransferPreferences`'s allowlist and has the right type, checked when the bundle is read and again when it is written. `test/transfer_service_test.dart` writes through the real controllers on a sending device and reads back on a receiving one, so a renamed storage key fails there rather than silently dropping out of transfers.

### 17.4 Alternatives rejected

- **mDNS discovery, no code.** Convenient, but it would let anything on the network offer to receive a TV's credentials, or push to it. It could still be added to *find* the receiver, with the code required either way.
- **Export to a file, or to cloud storage.** A file is awkward to put on a TV, and anything cloud-hosted puts credentials on a server (§16.3).
- **Typing a short code only.** Fine as the fallback, and it is: address plus 16 characters. A 4-6 character code would have to be rate-limited at the receiver and could not also be the encryption key.
- **A PAKE** (so a short code could be strong). Right in principle, a dependency and a protocol to get wrong in practice, for a one-off copy between two devices in one room.
- ~~**TV as the sender.** A TV has no camera, and the one thing it cannot do is type; the phone is the device with both.~~ **Superseded 2026-10-09 (§17.7).** The reasoning was sound for the first design, where the sender had to scan, and wrong as a ceiling: the fix was not to forbid a TV sending but to let the sender *show* the code and be scanned. A TV can now send with nothing typed, at the cost of an approval step on the sender.

### 17.5 Platform notes

- **Android camera.** The scanner (`mobile_scanner`, ML Kit bundled so it does not need Google Play Services, which Fire TV lacks) needs the `CAMERA` permission. `android.hardware.camera` and `.autofocus` are declared `required="false"` in the manifest: without that, the permission alone makes Play treat a camera as required and filter the app off every TV. Frames are read for a QR code and dropped; the Data safety form is unaffected because nothing is collected.
- **iOS.** `NSCameraUsageDescription` added; `NSLocalNetworkUsageDescription` widened to cover this. The scanner and the listener are both prompt-gated on a real device.
- **Windows and desktop** have no camera path in the sender; they type the code. Receiving works anywhere the app does.
- **Which address the receiver shows (2026-11-28).** Found by a PC that had moved from a dock to Wi-Fi: Receive displayed `<lan-ip>` from the unplugged Ethernet adapter, on the old subnet, so the phone on the Wi-Fi could not reach it. Windows keeps an unplugged adapter's last DHCP lease (marked deprecated); `ipconfig` hides it, but `NetworkInterface.list` returns it, ahead of Wi-Fi, with nothing to say the link is down. `pickLanAddress` ranked "Ethernet" and "Wi-Fi" the same and kept the first seen, so the dead address won. The earlier failed iPad attempts that day were against the Android emulator, which sits behind its own NAT and cannot be reached from the LAN at all (the reverse direction, emulator to iPad, also failed and was not diagnosed); they are a separate matter from this one.
  - **What was tried and does not work in pure Dart.** Binding a socket to each address, sending a datagram from it, and joining a multicast group on each interface all succeed for the stale adapter exactly as they do for the live one. There is no link-state call in `dart:io`.
  - **What does.** On Windows the receive screen asks the routing table which interface would carry traffic off the network (`GetBestInterface`, called through FFI in `routed_interface.dart`; a local lookup, nothing is sent), and ranks that interface's address first. Verified on the PC that showed it: name-only pick `<lan-ip>` (stale), routed pick the Wi-Fi address.
  - **It is only a tie-breaker, deliberately.** The routed interface is also what a full-tunnel VPN becomes, and adapters called "Tailscale" or "WireGuard" are not on the virtual-name lists. Promoting whatever is routed would show the tunnel's address: a QR that scans and never connects. So the route reorders only among interfaces already named like Wi-Fi or Ethernet; a routed interface named anything else changes nothing, and the previous ranking applies. The cost is that a routed adapter with an unfamiliar name (some "Local Area Connection" setups) does not get promoted over a stale "Ethernet"; that is the old behaviour, not a new failure.
  - **Other platforms are unchanged.** Android and iOS do not list an unplugged adapter's address, so there is no evidence of the problem there and no call was added. If it turns up on macOS or Linux (a docked laptop is the likely place), the same seam takes another lookup.
  - **Not closed.** Unit tests cover the ranking (a stale wired lease listed first, adapters in either order, a routed tunnel, a routed public address); the OS call is checked against one PC. It has not been seen on the Receive screen or with a real send from another device (MANUAL_TESTING §6).

### 17.6 Open

- **Never run between two real devices.** Everything above is exercised on loopback in tests (`transfer_protocol_test.dart` over a real socket, `transfer_screens_test.dart` driving both screens) and nothing else. See MANUAL_TESTING.md §6.
- **Android's local-network permission.** Android is moving LAN access behind a runtime permission for apps that target a new enough SDK. This was not checked against this app's `targetSdk` or against the Pixel (Android 17) and Chromecast, and neither the listener nor the sender asks for such a permission. If it applies, the symptom is "could not reach" with both screens showing the right address. SMB (§7.2) reaches the LAN the same way and has the same exposure.
- **Fire TV and Google TV listening.** Whether a TV accepts an inbound connection from a phone on the same Wi-Fi depends on the router (client isolation) as much as the app; the error text names the address so that can be told apart.
- **The privacy policy** says the app has no backend and sends nothing to us. That stays true, but it does not yet mention device-to-device copying; add a sentence before the next policy revision.
- **Plex on the receiving device** could be offered as part of a transfer if copying the account token plus client identifier proves safe. Measure first (link a token from one client identifier, use it from another).

### 17.7 Either end can show the code

Added 2026-10-09, after the first version, which had the **receiver always show the code and the sender always scan it**. That works for a TV receiving from a phone, and for nothing else a camera-less device might do: a TV *sending* to a phone could only type. Which device shows the code and which way the data flows are separate questions, so both are now a choice, and a device with no camera never has to scan.

| Data flows | Code is shown by | Camera needed on |
|---|---|---|
| phone to TV | the TV (receiver), as before | the phone |
| TV to phone | the TV (sender), new | the phone |
| phone to phone | either | the one that scans |
| either, no camera anywhere | either, typed | none |

Each screen offers the other two ways: **Scan its code instead**, **Show a code instead** (or *Show my code*), and **Type the code instead**. The default is to scan on a device with a camera and to **show a code on a device without one**, so typing is the last resort and not the fallback it was.

**How it works when the sender shows the code.** Nothing new is sent in the clear and the bundle still travels by the same sealed push. The sender runs a small listener (`TransferOfferServer`) that answers one question, `POST /callback`: "I scanned your code and am listening on port N, may I have your settings?". The receiver listens under the **scanned secret** (`TransferServer.start(secret:)`), so the one code seals the request and the bundle both, tells the sender its port, and the sender, if its person agrees, pushes to the address the request **came from** (never one the request named). The receiver then reviews exactly as it always did.

**What this adds to the threat model, and the control for it.** When the receiver shows the code, a stranger who photographs it can only *push* at a screen that reviews and can decline: they learn nothing. When the **sender** shows it, the same stranger could be *given* the credentials, because scanning is asking. So:

- **Every request waits for a person at the sender**, who sees the requester's address and the kinds of data (counts, never contents), and must press Send. "Not now" holds focus, so a stray select on a remote refuses. A refusal makes a fresh code, since the old one has answered once.
- The receiver still reviews and can decline: two separate yeses.
- The push goes to the connecting address, so a code cannot be used to make the sender push credentials to a third host.
- The offer listener takes one request, lives at most 5 minutes (3 more to decide), and closes after 5 wrong tries, as the receiving one does.

This is a real weakening against the original design: a person in the room who can see the screen and is quick enough to scan and be on the same Wi-Fi can *ask*, and it is the person at the sender who must notice that the address is not theirs. The dialog says "Only agree if you just asked for this on that device." It is the reason the approval exists and the reason it cannot be skipped.

**Not seen on two real devices.** The protocol (`transfer_protocol_test.dart`, "the sender shows the code", including an end-to-end run through request, approval, push, review and save) and both screens (`transfer_screens_test.dart`, with a fake listener for the dialog and a real socket for the receiver joining) are tested on loopback. The camera is not.

---

## 18. Downloads: watching Plex titles with no network

Added 2026-10-09. A film or episode from the user's own Plex server can be saved on the device and played with no network: a flight, a holiday, a TV in a house with bad Wi-Fi.

### 18.1 Scope, and what is deliberately out

**Plex only.** The reasoning, so nobody has to re-derive it:

- **IPTV panels (Xtream) are excluded.** §1 and §8.3 rest on the app being a player that does not curate, host or copy a provider's catalogue. A "download from my provider" action is the thing a reviewer reads as piracy tooling, however it is meant. A panel's `max_connections` (§4) would also make a second fetch fail in a way that looks like a flaky provider. A *record what you are watching* feature for live channels was discussed (mpv can write the stream it is already playing, using no second connection) and set aside; if it comes back, it needs its own section, the §8.2 acknowledgement widened to cover recording, and a test that `stream-record` produces a playable file from the extensions a real panel serves.
- **SMB and device files are excluded** for now: the file is already on a NAS or the phone, and copying a NAS file to a phone for a trip is a smaller, separate feature.
- **A show is never downloaded as a whole.** Downloading every episode is a decision about gigabytes that one press should not make. Episodes are downloaded one at a time from the season list. The bounded form, *keep the next N*, is §18.7 (2026-10-15).

### 18.2 How

The original file, not a transcode. `PlexService.downloadSource` resolves the same Part key direct play streams (`/library/parts/{id}/{ts}/file.mkv`), so the server does no work beyond serving a file with byte ranges, and nothing in the existing direct-play findings (§6, §10) changes. A press-and-hold on a film or episode, in the library, a season list or the **Continue watching** row (added 2026-10-09: a title part-way through is the likeliest one to want a copy of, and those tiles took a tap and nothing else), offers **Download to this device**, or **Delete download** / **Cancel download** if one exists. The **Downloads** tab lists everything, with progress, size and runtime, and plays a finished one.

Files live in the app's private support directory (not documents, which iOS exposes to the Files app and backs up). They are not exported or shareable out of the app.

**Credentials (§3).** The URL that fetches a file carries the server's token, so it is built fresh from the live connection each time a download starts or resumes and is never stored. A `DownloadRecord` holds ids, the title, the unsigned artwork path (as history does), sizes and a state, and `downloads_test.dart` asserts the stored JSON contains no token and no URL.

**Resuming.** The fetch continues a partial `.part` file with `Range: bytes=N-`. Three server behaviours are handled and tested against a real socket: a server that ignores `Range` and sends the whole file (start over, never append: appending would make a file twice as long), `416` at exactly the file's length (already complete), and `416` past it (the file changed: remove the partial and say so). A body that ends before the promised length is a dropped connection, not a finished file. On completion the size is compared with what Plex reported, and a mismatch deletes the file and fails, rather than keeping something that will stop part-way through.

### 18.3 Foreground only, one at a time

There is **no background service**. Downloads run while the app is open; closing it stops them, and what was running comes back **paused** with the partial file kept. The Downloads screen says so while anything is unfinished. One download runs at a time: several at once would split the server's upstream and the Wi-Fi between files none of which is watchable yet.

This is the smaller first version on purpose. Real background transfer is a project of its own, and the platform halves are not alike:

- **Android** needs a foreground service (a manifest permission, a notification, and a Play declaration of the service type).
- **iOS** needs background `URLSession` transfers, which is the same decision §9.2 already lists as open for transcription. If that gets decided for transcription, downloads should reuse it.

### 18.4 Playing a saved copy

The player prefers a finished copy over the server's, online or not: no bandwidth, an instant start, and the only thing that works with no network. Everything about the title except the file comes from the record, because the server may not be reachable to ask. The resume point is taken from Plex if it answers within 3 seconds (another device may have watched on), otherwise from this device's own history. Progress is reported to Plex best-effort, as it already is, so watching offline simply does not reach the server.

A saved copy outlives the connection to its server: removing the Plex server does not delete its downloads, and playing one with no connected server works, with no progress reported.

### 18.5 Open

- **Not run against a real Plex server or on a device.** Everything is tested against a local file server that behaves like Plex's part endpoint; whether a *shared* server (one the owner has not allowed downloads on) refuses `/library/parts` for download but serves it for streaming is not known. The engine reports a 401 or 403 as "the server would not let this device download that".
- ~~**Watched state while offline** is not queued: watching a saved title with no network does not mark it watched on Plex when the network returns, beyond what the next progress report does.~~ **Built 2026-10-15, §18.6.**
- **iOS backup.** The downloads directory is in Application Support, which iCloud backup includes unless excluded. Excluding it needs a native `isExcludedFromBackup` call that is not written.
- **Storage limits.** There is no cap yet; the Downloads screen shows what is used. A full disk fails the download with "the device may be out of space". "Remove after watching" exists only for episodes an episode rule fetched (§18.7).
- ~~**Artwork** is not saved, so the Downloads list shows no posters offline.~~ **Built 2026-10-15, §18.8**, for the Downloads list only; the library's own posters still need the server.
- **Library when offline.** Cached lists still show (§12, the library cache); tapping a title that is not downloaded fails with the player's usual error. A badge on downloaded titles, and an offline-only filter, are not built.

### 18.6 Watching offline, told to Plex later (added 2026-10-15)

Before this, a saved film watched on a flight stayed unwatched on the server:
§18.4's progress reports simply failed, and nothing remembered them.

- **What is queued.** When the player is on a saved copy (§18.4) and a progress
  report cannot reach Plex, or there is no connected server to send it to,
  the report becomes a `PendingWatch` in the settings box
  (`downloads.pendingWatch`): ids, a position, a duration, the device time,
  and whether it is a finish. Past 90% of the runtime counts as a finish,
  which is Plex's default threshold. Streams are not queued: a stream with no
  server is not playing. **No token and no URL**, as with download records
  (§3); `offline_sync_test.dart` checks the stored form.
- **One entry per title, latest wins**, except that a finish is never
  downgraded by a later position for the same title (the credits after 90%
  would otherwise undo it). A report that does reach Plex removes the title's
  entry, so a flaky session does not leave a stale one behind.
- **"Mark as watched" offline**, on a title with a finished download, queues a
  finish and shows the tick at once, with a message saying Plex will be told.
  **Unwatched is not queued**: replaying it is an unscrobble, and a stale
  device removing a play count is the direction where being wrong loses
  something. Offline, unwatched still fails with the old message.
- **Replay.** `offlineSyncJobProvider`, watched from the app root, runs
  whenever the set of connected servers changes, which includes launch once
  Plex has reconnected. For each entry whose server is connected it asks the
  server for the title. Gone: dropped. The server's `lastViewedAt` is later
  than the entry: dropped, because another client watched on and **newer
  wins**. Otherwise a finish is sent as a scrobble and a position as a
  `stopped` timeline report. Anything that fails is kept for the next
  connect. Clock skew between device and server can tilt "newer" by however
  far apart they are; accepted, since the cost of a wrong call is one stale
  position.
- The Downloads tab says how many watches are waiting.

**Not verified against a real server.** Two assumptions to check: that a late
`stopped` timeline report sets the resume point the way a live one does, and
that `lastViewedAt` moves on another client's progress and not only on a
finish. If the second is wrong, a position from this device could overwrite a
later partial watch elsewhere. The in-memory watched tick (`WatchOverrides`)
does not survive a restart, so a title marked watched offline shows unwatched
again after relaunch until the queue has been delivered.

### 18.7 Keep the next episodes downloaded (added 2026-10-15)

§18.1 refuses to download a whole show on one press. A rule is the bounded
form of the same wish: on a show's page, *Keep episodes downloaded* offers
Off, or the next 1, 3, 5 or 10 episodes. The cap at 10 is deliberate; a rule
must not quietly become "the whole show".

- **The next N are the first N unwatched episodes in season and episode
  order**, specials (season 0) left out. An episode skipped and never
  watched is still "next", which matches Plex's On Deck.
- An episode **already on the device counts towards N**, whoever downloaded
  it, so nothing is fetched twice. A failed one is retried.
- **A rule removes only its own downloads**, and only once finished and
  watched. `DownloadRecord.rule` records which rule fetched a file. A
  download made by hand is never touched by a rule. An episode in progress is
  not watched, so it stays.
- Watched state comes from the server (`allLeaves`, one request per show),
  plus anything finished offline and still in §18.6's queue, so a finished
  episode is not fetched again before Plex has heard.
- **Turning a rule off leaves its downloads.** Deleting files as a side effect
  of changing a setting would surprise someone about to watch one.
- It runs when a rule is set, and on the same reconnect trigger as §18.6,
  after the queue has been delivered. Foreground only, like every download
  (§18.3): there is no background service, so a rule tops up while the app
  is open.
- The Downloads tab lists the rules; selecting one changes or stops it.

**Not seen against a real server.** `offline_sync_test.dart` covers the plan
and the controller against a fake. Unknowns: how `allLeaves` orders and
numbers a show with absolute numbering, and whether a long show's `allLeaves`
is slow enough to need paging.

### 18.8 Posters for saved titles (added 2026-10-15)

When a download completes, its poster is fetched once (a 320x480 transcode,
signed fresh from the live connection and never stored, §3) and kept beside
the file as `<file>.poster`; the record holds only that file name. Deleting
the download deletes it. Downloads saved before this, or whose poster fetch
failed, are filled in on the next reconnect. Anything over 4 MB is refused,
since that is not the image that was asked for. The Downloads list shows the
poster, falling back to the state icon.

### Ideas recorded for later (2026-10-15)

From the same look at other open-source Flutter media clients that led to
§10.1, §10.2 and §18.6-18.8. Each is plausible and none is planned; each
would need its own section and a reason before work starts.

- **End-to-end tests against a containerised media server.** Drive the
  Android app with a UI test runner (Maestro or similar) on an emulator,
  against a Plex or Jellyfin container started in CI with open-licensed
  fixture media. It would catch protocol regressions unit tests cannot,
  without touching a real provider (§1). It cannot test video, which the
  emulator does not render (CLAUDE.md §6).
- **Force the TV layout on desktop.** A debug switch that renders the
  leanback tree (Phase 4) in the Windows build and drives it from the
  keyboard, so D-pad focus work gets the fastest loop instead of waiting for
  a TV each time. Real remotes still need hardware (§11).
- ~~**Jellyfin and Emby as sources.**~~ **Built 2026-10-16, §6.2.**
- ~~**Watch-history trackers**~~ **Built 2026-10-16, §19**, finished watches
  only; ratings and "watching now" were left out.
- **Watching together** in sync on several devices. Needs a relay server to
  coordinate, which §16 rules out today; the case would have to be argued
  against §16.3 first.
- **Background downloads** (Android foreground service, iOS background
  transfer). Still §18.3's open item; weighed and not chosen this round.

---

## 19. Watch trackers (added 2026-10-16)

Trakt, Simkl, AniList and MyAnimeList keep a record of what someone has
watched, shared across every app they connect. When a person signs in to
one here, what they finish watching from their own servers is added to their
history there. Code in `lib/data/trackers/` (one client per service) and
`lib/features/trackers/` (sign-in, the queue, Settings).

### 19.1 What is sent, to whom, and what is never sent

- **Only from the person's own servers.** A film or episode from Plex,
  Jellyfin or Emby. Nothing from an IPTV panel, ever: a panel is not the
  person's own library, and sending its titles to a third party is exactly
  the cataloguing §1 and §8.3 keep this app away from.
- **Only when finished.** 90% played (the threshold §18.6 uses for a finished
  offline watch), or marked watched by hand. Not "now watching", not
  progress, not ratings.
- **Only what identifies the title.** Its title, year, IMDb, TMDB or TVDB id,
  for an episode its show's ids with season and number, and when it was
  watched. Nothing about the server, the file or the device.
- **Straight from the device to the service**, as with AI (§9.3). We run
  nothing in between, so §16.3's test passes: no server of ours is in the
  path of user content or credentials. It is still a third party receiving
  viewing history, which is why each one has its own consent.
- **Consent, per tracker, before signing in.** A dialog naming the service
  and listing the above, with "Not now" focused. Signing in is the yes, and
  is recorded with its time; signing out removes it. The privacy policy and
  Play's data-safety form must say this before a build with credentials
  ships (Open items).

### 19.2 Credentials, sign-in, and the general-purpose trackers

Each service identifies the app with a client id that the owner registers on
the service's developer site (RELEASING.md, "Tracker credentials"). The ids,
and Trakt's client secret, are compiled in from CI secrets with
`--dart-define-from-file` (`tool/tracker_defines.py`); none is in this
public repository. **A tracker whose credentials a build lacks is not offered
in that build at all**, and with none the Settings section is absent. Local
and fork builds therefore have no trackers, and nothing breaks.

Shipping Trakt's secret inside the app means anyone can extract it. That is
the norm for installed apps and accepted by Trakt; what it guards is the
app's rate limit and its name on the approval page, not any user's data.

- **Trakt.** Device flow: a code typed at trakt.tv/activate on any device,
  so a TV types nothing. Finished watches go to `/sync/history` with their
  time, which is right both live and for an offline watch delivered later.
  Tokens are refreshed when they lapse.
- **Simkl.** PIN flow, the same experience, client id only. `/sync/history`
  in the same shape. Tokens do not expire.

### 19.3 The anime lists

AniList and MyAnimeList list anime, and key everything on their own ids,
which no media server knows. So:

- **Only titles the server tags as anime** (a genre containing "Anime", on
  the item or its show) are sent to them.
- **Found by name**: the show's title, with " Season N" after the first
  season, since both list most anime one entry per season; progress is the
  episode's number in its season. An exact title match (any of the names the
  list gives) wins over the service's top result.
- **Progress never goes down.** A rewatch of an early episode does not undo
  a list someone keeps by hand. Reaching the last episode marks it completed.
- **Known gaps:** shows a server numbers absolutely across seasons, and
  seasons a list splits into several entries, land on the wrong entry or
  episode. Recorded rather than guessed at; a manual "this is that entry"
  mapping is the fix if it matters.
- **Sign-in needs a browser.** AniList shows a token on its own page for the
  person to copy (implicit grant, redirect registered as
  `https://anilist.co/api/v2/oauth/pin`). MyAnimeList has no device flow:
  OAuth 2 with PKCE, redirect registered as `http://localhost:41235/mal`; on
  a device with a browser the app listens on that loopback port for the
  moment of the sign-in and catches the code itself, and otherwise the
  person pastes the address the browser was sent to. **A TV can do
  neither**, and gets these sign-ins from a phone with Move to another
  device (§17), which now carries tracker sign-ins.

### 19.4 Delivery

A finished watch goes into a queue (`trackers.queue` in the settings box)
holding only the server id, the item id and the time; no token, no title.
Sending reads the item, and an episode's show, from the server, so a saved
copy watched offline (§18.6) is matched exactly as a stream is, once the
server is back. The queue is flushed when a watch is added, at launch, and
on every server reconnect. Per tracker: down means keep and retry; title not
found means drop; a lapsed sign-in is refreshed once, and otherwise signed
out here with the watch kept for when the person signs back in. A watch
older than 30 days, or tried 20 times, is dropped. The same title reported
twice within 3 hours (the player at 90%, then a manual mark) is one watch.

Tracker sign-ins move with Move to another device (§17), unlike Plex's,
because a tracker token belongs to the account rather than the device.
Accepting "Watch tracking" on the receiving screen is that device's consent,
and the item's description there says so.

**Verified against fakes only** (`test/trackers_test.dart`: request bodies,
anime matching, the MyAnimeList code check, Trakt's device flow and history
call over a local server, and the queue's retry, drop, refresh and sign-out
rules). No tracker has been signed in to for real: that needs the
credentials registered first (MANUAL_TESTING.md).

## 20. Requests through the person's own Seerr (added 2026-10-16)

Overseerr, Jellyseerr and Seerr (one project under three names) sit beside a
person's own Plex, Jellyfin or Emby server and take requests for titles the
library does not have. Connecting one in Settings, Requests adds a row under
search: what the request server found that the library is missing, with a
Request button. Code in `lib/data/seerr/` (the client) and
`lib/features/seerr/` (the connection, the Settings pane, the search row).

- **The person's own server, at an address they type.** Like Plex and
  Jellyfin (§1), there is no default, no directory and no suggestion. The
  app only ever talks to the address it was given.
- **The owner decides.** A request is a request, made exactly as from
  Seerr's own web page: the server's permissions and approval rules apply,
  and nothing is downloaded by this app. Asking always goes through a
  confirmation dialog with Cancel focused, so one press on a remote cannot
  make a request.
- **A show is requested in full**, every season but specials. Picking
  seasons is what Seerr's own page is for; a partly available show can be
  requested again for the rest.
- **Sign-in.** On a Plex-backed server, "Sign in with my Plex account" sends
  the Plex account token this device already holds to that server's
  `/auth/plex`, which is what Seerr's own Plex sign-in does; it is offered
  only when Plex is linked here. Otherwise a username and password: a local
  account at `/auth/local` on a Plex-backed server, or a Jellyfin or Emby
  user at `/auth/jellyfin`. What is kept is the `connect.sid` session
  cookie, never the password. An API key also works but acts as the
  server's administrator, so requests made with it are not the person's on
  the server; the form says so and puts it last. The cookie or key is in
  secure storage (§3) and does not move with Move to another device (§17):
  it is cheap to sign in again, and an admin key should not travel.
- **Posters come from TMDB.** Seerr returns TMDB image paths, so the row's
  posters load from TMDB's public image host. That request carries no
  credential and no account, only the image path, and only once a request
  server is connected.
- **What the row leaves out.** Titles the request server reports as
  available are dropped: they are already in the library results below,
  playable. Pending and partial titles stay, labelled.
- Search waits 400 ms after typing stops before asking the server, and a
  stale session reports "connect it again" rather than an empty row.

**Verified against a fake only** (`test/seerr_test.dart`: the probe, each
sign-in path and its body, the cookie kept without attributes, `%20` in the
search query, which films and shows are kept, the request bodies, the 409
message, my-requests filtering, and a stale session). No real Overseerr,
Jellyseerr or Seerr has been connected (MANUAL_TESTING.md). The `%20`
detail is from Overseerr's request validator, which refuses `+` for a space;
whether Jellyseerr and Seerr behave the same is part of that check.

**First real server, 2026-11-12.** A Plex-backed Seerr on the LAN, from the
iOS Simulator (debug build): connected by address, and search returned the
row for titles the library lacked (TMDB posters, years, `unknown` status, and
`person` results dropped as intended). The search query had no spaces, so
`%20` is still unchecked, and no request was sent. The report that led here
was "search shows nothing missing" on a physical iPad. Tried again on that
iPad the same day, without a new build, the row appeared. The cause is not
confirmed. The likeliest one is that the iPad had no Seerr connection until
then: it is per device and Move to another device does not copy it (above). Unconfirmed causes are harder to find
because the row used to hide any failure that was not a `SeerrException`.
It now shows every error and logs the ones it did not expect
(`seerr_search_row.dart`).

**Behind a reverse proxy or tunnel (2026-11-12).** An address typed with no
scheme used to get `http://` whatever the host. A proxy or tunnel that
redirects HTTP to HTTPS then passed the probe, because Dio follows a GET's
redirect, and failed at sign-in, because it does not follow a POST's. Now a
LAN-looking host (an IP, `localhost`, a single label, `.local`, `.lan`,
`.home`, `.internal`, `.home.arpa`) still gets `http://`, and any other
domain gets `https://`. The probe also keeps the base its redirects ended
at, so an explicit `http://` that redirects is saved as the HTTPS address.
Both are pinned in `seerr_test.dart`; the redirect test uses a local fake,
not a real proxy.

**Cloudflare Access does not work, and now says so.** Checked
from a Mac against a real Seerr behind a Cloudflare Tunnel with an Access
application in front. The API answers `302` to Access's login page, with
`www-authenticate: Cloudflare-Access`. Dio follows it and gets HTML, so
the probe used to report "No Overseerr, Jellyseerr or Seerr server answered …
usually 5055", which sent the person looking at the wrong thing. Since the
same day it detects Access (that header, or a redirect to or landing on
`*.cloudflareaccess.com`) and says the address is behind Access, naming the
`/api/*` bypass. Checked against the same real server; the unit test covers
the header with redirects not followed, since a local fake cannot stand in
for the login host. The new message's de, es and fr text is a draft, like
the rest of those locales (§12.3). A plain tunnel
without Access has not been tried. The workaround is on the owner's side:
an Access *bypass* policy for `/api/*` (Seerr's API has its own sign-in),
or no Access on that hostname. Sending Access service-token headers would
mean storing a second secret per server; not built, and not decided. With that bypass in place
on the same server (a second self-hosted Access application for the
hostname's `api/*` path, policy Bypass for Everyone), the probe succeeded
through the tunnel, typed with no scheme and saved as `https://`. The web UI
stayed behind Access, and an unauthenticated `/api/v1/search` still got
Seerr's own 401. Sign-in and search through the tunnel have not been tried.

## 21. Follow and remind: shows and teams (proposed 2026-11-01, not built)

The person picks shows ("This Week" on a Sunday morning, a series) and teams
(MLB, NBA, NHL) and is told when the next one airs and on which network, with
a reminder before it starts. **Proposed, nothing built, and the sources below
are unchecked against their terms**; the Open items entry lists what has to be
settled first.

Why this and not more guide work: §5 shows an IPTV guide is likely to be
empty, and even a full one only covers the channels someone has. Shows and
sports have their own structured schedule data, independent of any source in
this app. So the feature is **not part of Advanced Sources (§8)**. It is a TV
listings feature, of the kind plenty of approved store apps already have, and
it reads that way in review. What it must never become is a "where to watch
this" pointer at anything but the person's own sources (below).

### 21.1 Where schedules come from

- **Shows: TVmaze.** Free, no key, CC BY-SA, so attribution is owed on the
  screen that shows its data. A show search returns the network and the
  weekly slot, and episodes carry exact air times. The follow list lives on
  the device. To verify: whether weekly news and talk shows have episode
  entries or only a slot; a reminder can work from the slot alone.
- **Shows, for someone signed in to Trakt (§19).** `/calendars/my/shows`
  returns upcoming episodes of what they follow there, with network and time.
  The sign-in exists, but §19.1 describes only *sending* finished watches;
  reading the calendar is a new use, so the consent text has to cover it
  before this ships.
- **Sports: one `SportsScheduleSource` interface, source to be chosen.** The
  leagues publish schedules with national broadcasters (NHL
  `api-web.nhle.com`, MLB `statsapi.mlb.com`, NBA `cdn.nba.com`), and ESPN's
  site API covers all three, but all of these are public and undocumented,
  and MLB's terms restrict non-personal use. TheSportsDB is the clearer
  licence (a community project with an app key) with patchier network data.
  **Read each one's terms before building against it**; nothing here has been.
  Teams are followed by id. National networks are reliable; regional sports
  networks and blackouts vary by market, so say less about them, not more.

### 21.2 Local air time is the trap

TVmaze gives a network's national slot. Affiliates air some programmes at
different local times (Sunday morning news shows are the standing example),
and a reminder an hour wrong is worse than none. In order of preference:

1. The person's own local channel listing, where one exists: the Plex Live TV
   guide (Gracenote, licensed, from their own server), or a guide URL they
   added and matched (§5).
2. Otherwise the national time, with a per-show adjustment the person sets
   once ("airs 1 hour later here").

Sports times are absolute, but games move: postponements and flexed starts.
Re-fetch shortly before a reminder fires, not only when it is scheduled.

### 21.3 AI: for finding, never for timing

With an AI provider configured (§9), it can turn "I follow the Celtics and
that Sunday politics show" into a TVmaze show id and a team id, or answer a
one-off "when is X on?" with a web search. It is **not a source of reminder
times**. §9.2 already found that model output cannot be told apart from a
correct answer, and an invented start time becomes a wrong notification. So:

- A reminder fires only from structured data (21.1 or 21.2).
- A time the AI found online is shown as found online, with its source, and
  becomes a reminder only if the person confirms it.
- Web search needs a provider that has it built in (Anthropic, OpenAI,
  Gemini), not the local Ollama path, and each search costs the person
  money. §9.3 applies: a consent naming the provider and the data ("your
  followed shows and teams").

### 21.4 Reminders on each platform

- **Android.** Since Android 14 exact alarms are off by default for apps that
  are not alarm clocks or calendars. Use inexact alarms with a short window;
  a reminder a few minutes early is fine. Background refresh through
  WorkManager.
- **iOS.** At most 64 pending local notifications per app, so schedule only
  the next few and top up when the app opens. Background app refresh is
  best-effort and cannot be relied on.
- **Android TV and Fire TV.** Notifications are poor there. A "Coming up" row
  on the home screen does the job instead.
- **Tapping a reminder** offers Watch only when one of the person's own
  sources carries the channel: Plex Live TV, or a channel they matched
  (§5, Advanced Sources only). Otherwise it is information, and nothing in the
  feature suggests where else to watch.

### 21.5 Suggested order

1. Follow shows through TVmaze, local reminders, the per-show adjustment.
2. The Trakt calendar for people already signed in, once its consent text is
   updated.
3. Sports, once one source's terms check out.
4. AI as a way to find shows and teams.

### 21.6 What's on: the first slice, built 2026-11-28 (#50)

> **Reworked 2026-11-29: the guide replaces Brave.** The Brave Search path
> described in the rest of this section is **removed** from the app (client,
> key, Settings section, strings, tests). Reasons: on a free model it listed
> nothing for 10 of 12 queries (`tool/whats_on_eval.py`, 2026-11-29, against
> the first pass's 4 of 5 empty), and it needed a paid key and a card. What
> stands in its place, measured with `tool/whats_on_channels_eval.py`:
>
> - **Source of times: an XMLTV guide the person adds** (Settings, AI
>   features, TV guide; several allowed, in order). The search runs on the
>   device, streaming and in an isolate (§5): whole words only, radio
>   channels and "no game" placeholders left out, airings that have ended
>   dropped, one show at one time listed once. **No model reads a time**: an
>   XMLTV start carries its own offset, so §21.3's "finding, never timing"
>   holds. Measured on a desktop: a 58 MB gzip national guide (12,594
>   channels, 1.1 M programmes) scans in about 16 s per query. **Not
>   measured on a phone or a Fire TV stick**, where it will be slower; that
>   is the number to take there. The app ships no guide address and
>   suggests none (§8.3); the file is cached for 6 h in the app's support
>   folder, and the address, which may hold credentials, is in secure
>   storage and not in §17's bundle.
> - **A model is used only to pick channels.** For each guide channel, the
>   on-device matcher builds a shortlist of up to 15 of the person's Live TV
>   channels and a model chooses among them by number
>   (`whatsOnChannelSystemPrompt`). In the eval a free model found every
>   known national match (11 of 11) and the local stations the name rules
>   missed entirely; the name rules found 9 of 11 national channels and none
>   of the local ones. **The one miss was over-matching** (a guide's "NFL
>   Network" got all fifteen "NFL nn" candidates), hence the single-best and
>   sibling rules in the prompt and a cap of 3 picks per channel. The eval's
>   channel list is a stand-in (a second guide's channel names plus
>   synthetic national entries), so these are not numbers for a real
>   provider list. If every provider fails or none is allowed, the on-device
>   result stands; a model that answers "none" does not erase a name match.
> - **§21.6's first rule is reversed, on purpose.** The channel list used to
>   never leave the device. Now, with a provider set up and What's on allowed
>   for it, the guide's channel names and up to 15 of the person's channel
>   names per guide channel are sent (`AiFeature.whatsOnSends` says so). The
>   whole list is never sent. With no provider, or consent refused, matching
>   is names only and nothing is sent anywhere.
> - **Consent no longer asks for a local provider**: nothing reaches a third
>   party, so §9.3's exemption applies. With Gemini and no guide, the old
>   grounded path still runs and still asks (the search text goes to Google).
> - **More than one AI provider (§9, 2026-11-29).** Settings, AI features is one
>   list of providers, as many as the person adds, in the order added. The
>   first is asked, and if it fails with an `AiException` (rate limit, timeout,
>   empty reply, no credit) the next is, one at a time, never together.
>   Removing the first promotes the next and forgets the removed one's
>   consent. One consent dialog and one switch per feature cover every
>   provider in the list, and the dialog names them all. All three AI features
>   use the list. **Transfer (2026-11-29):** the whole list travels in §17's
>   bundle, in order, and so do the guide addresses, as their own item. Both
>   were first left out (only the first provider; guide addresses because they
>   "can hold a login"). Reversed the same day: the bundle already carries IPTV
>   logins and API keys, so neither is more exposed there, and a device that
>   received the settings had no fallback and no guide until both were typed in
>   again, on a TV. The format version stays 1: the new fields are additive and
>   an older app ignores them.
> - **Models are picked, not typed.** The add form has a drop-down you can also
>   type into. NVIDIA and OpenRouter come with a default that was actually
>   run (`nvidia/nemotron-3-ultra-550b-a55b` in the 2026-11-29 eval;
>   `openrouter/free` in the earlier passes, a router whose answers vary), and
>   "Load this provider's models" fetches the provider's own `/models` list,
>   free ones first for OpenRouter. Gemini and "Other" have no default
>   because nothing was run against them. A default can still go stale; the
>   list is the way out.
> - **How far the channel search reaches (2026-11-29).** Only the categories
>   chosen in Live TV was too narrow: a real line filed "US: Comedy Central"
>   under "USA ➾ Movie" (and holds 555 channels under "USA ➾ News"), so a
>   guide's Comedy Central found nothing of the person's. Every category is
>   wider than §4.1 allows (the 5 MB call). So What's on also reads the rest of
>   the **top-level group** of each category they chose (`categoriesInChosenGroups`,
>   by the same grouping the category picker uses): picking "USA ➾ News" reaches
>   the other 10 "USA" categories on that line, and nothing outside USA. Nothing
>   chosen means nothing fetched; the "Everything else" group is never followed;
>   at most 30 extra categories, three requests at a time, one failing is
>   skipped; hidden words still apply; held in memory for ten minutes. Live TV
>   still lists exactly what was chosen. This is a small widening of §4.1 for
>   one feature, and the one place the app now fetches categories the person did
>   not tick.
> - **Not done / unverified:** the guide path has not been run in the app on a
>   real device, and the Settings UI for the guide and the provider list has only been
>   checked by compiling and the existing settings tests. A guide's own terms
>   of use for automated fetching were not read.
>
> Everything below is the **first slice as built on 2026-11-28**, kept for the
> record; where it names Brave it no longer describes the app.

Built out of the order above, at the person's request: the one-off "when is X
on?" lookup from §21.3, before any following or reminders. Search has a
*What's on* chip beside *Ask AI* once **both** a Brave Search key (Settings,
AI features, Web search) and an AI provider are set up. *(Superseded
2026-11-29, see the note at the top of this section.)*

- **Flow.** The query alone goes to Brave (`brave_search.dart`). Its results,
  numbered, go with the query and the time now to the AI provider, which must
  answer with a JSON array of event, start with offset, network, result
  number, and whether the time is a national slot (`whats_on.dart`).
- **Checked in code, not trusted.** A start with no offset, a result number
  that is not one of the results, an event more than 4 h past or more than
  31 days out, and an entry with no network are dropped. Every result shows
  "Found on <site>" linking its page, and a national slot says to check
  local listings (§21.2). Nothing becomes a reminder: there are none yet.
- **Matching is on the device** (`channel_match.dart`): the network is
  matched to the person's kept Live TV channels by words, after stripping
  country prefixes, quality tags and brackets, exact matches first. The
  channel list is never sent to Brave or the AI provider. With Advanced
  sources off there are no accounts, so there is no matching at all, and
  nothing ever suggests where else to watch (§21's rule).
- **Consent (§9.3).** A new `AiFeature.whatsOn` whose wording names Brave as
  well as the AI provider. Unlike the other features it asks **even when the
  AI provider is local**, because the search always reaches Brave.
- **Brave's terms, from third-party summaries (2026-11-28; read Brave's own
  before a release):** no free plan, about $5 per 1,000 searches with $5 of
  monthly credit, a card on file, no storing results beyond transient use,
  and attribution to keep the credit. So lookups are auto-disposed and
  never written to disk, the screen says "Search by Brave", and Settings
  says what a search costs. Checking the key is itself one search.
- **The key** is in secure storage and is **not** in §17's transfer
  allowlist.
- **Pinned by** `whats_on_test.dart`: the answer checks (each with a passing
  control), offset detection, relative times, Brave's result parsing, the
  channel matching table with controls for near-miss networks, the gating,
  local-provider consent, and that only the query reaches the search.
- **Not run against Brave or a real model yet.** How often a model gets the
  offset right for "7 PM ET", and how well network names match real channel
  names, are the open questions; #50 has the manual test list
  (MANUAL_TESTING.md §6d).

> **First test pass, 2026-11-28** (`docs/WHATS_ON_TEST_RESULTS.md`): on
> Windows with Brave and OpenRouter's `openrouter/free`, 4 of 5 lookups were
> empty and the fifth was wrong: a game that had ended, shown as "started
> 219 min ago" from a page that gave its final score. Every code check
> passed it, which is the lesson: the checks cannot see that a page says a
> game is over.
>
> **Fixed the same day:** the "still on" window is 3 h, not 4, and past
> 90 min a result says "may be over"; the model is asked to mark (and
> prefer to leave out) anything its page shows as finished, and a marked
> one is dropped. Times are parsed strictly (no hour 24, no offset past
> +14:00 or -12:00, minutes of an offset 00, 30 or 45), since Dart's
> parser rolls those over. The time sent to the model is a bare offset with
> no zone name, which the consent text did not cover. An empty result now
> says which checks emptied it, or that the reply could not be read, or that
> the model listed nothing. Channel matching folds accents, ignores spacing
> ("ESPN 2" = "ESPN2"), keeps hyphenated names whole ("TSN-3" is not a
> country prefix), and offers partial matches only when nothing matches
> exactly, so "ABC" no longer offers "ABC News". Brave links must be
> `http://` or `https://`. Pinned in `whats_on_test.dart`, including a
> daylight-saving case. **Not fixed:** a time a cited page does not
> actually state (finding 2) can still pass on the Brave path; the Gemini
> path below is the better answer to it.
>
> **Gemini with Google Search grounding, 2026-11-28.** With Google Gemini as
> the AI provider (a new preset, reached through Google's OpenAI-compatible
> endpoint for everything else), What's on calls Gemini's own
> `generateContent` with the `google_search` tool and needs no Brave key.
> The answer comes back with `groundingMetadata`: the pages Google's search
> returned and which stretch of the answer each supports. An item's source
> is the page a supported stretch holding its start time or event name
> cites; failing that, the site the model named, only if Google's search
> returned it. The same checks follow. Google's links go through a Google
> redirect, so the site shown is Google's own name for it. The searches
> Gemini ran are listed as links to Google under the results, with
> "Searched with Google" in place of "Search by Brave". **Unchecked:**
> pricing (third-party summaries: a monthly free allowance, then billed per
> search, and a 1,500-a-day cap on the Developer API) and whether Google's
> terms require its own rendered "Search Suggestions" with grounded
> answers, which this does not show; read Google's terms before a release.
> Whether `groundingSupports` cover JSON output well enough for the first
> rule to fire, or whether the site fallback carries it, is also unseen.
> Pinned by `whats_on_gemini_test.dart`; not run against Gemini.

## 22. Transcoding: a quality choice for server playback (proposed 2026-11-01, not built)

Today every play from a personal server is **direct play of the original
file**: the Plex Part key (`/library/parts/{id}/{ts}/file.mkv`) and
Jellyfin's or Emby's `/Videos/{id}/stream?static=true`. Nothing ever asks a
server to transcode, even one that could. That was not a decision against
transcoding. §6 designed it (a `PlaybackSessionController` that starts the
session, pings it and stops it), Phase 0 found the package could not drive
it as shipped, and the re-run with the fix never happened (PHASE0_FINDINGS
Q2; the Open items entry "Finish the Plex transcode lifecycle test").
**Proposed, nothing built**; §22.1 is the gate for everything after it.

Why it is worth doing now:

- **Relayed Plex connections are capped.** Plex Relay carries a few Mbps at
  best (around 1-2 Mbps without Plex Pass), and a full-quality original over
  it buffers without end. The app already knows a connection is a relay: it
  tries relay last (`plex_service.dart`, connection order) and the link
  screen says "relay only" (`plex_link_screen.dart`). A server-side transcode
  is the only thing that makes such a server watchable.
- **Home upload is the limit when away.** A 4K HEVC file at 40-60 Mbps
  cannot stream over a typical home uplink, relay or not.
- **Weak TV hardware.** media_kit (libmpv) decodes almost anything in
  software, so "this device cannot play this file", the usual reason Plex's
  own apps transcode, rarely applies here. But a cheap streaming stick may
  not keep up with 4K HEVC 10-bit or AV1 in software, and a lower-bitrate
  H.264 stream is the fix.

What it must never do is change the default: **at home the original file
stays the default**, because it is what gives the best picture and costs the
server's owner nothing (§22.6).

### 22.1 The gate: finish the lifecycle test first

The risk named since Phase 0 is a **leaked transcode session on every
user's server**: a client that starts transcodes and forgets them leaves the
owner's CPU busy encoding for nobody. Nothing below ships until the spike
harness (`lib/features/_spike/`) has run, against a real server:

1. `decision` with `hasMDE=1` and the **same parameters as the start URL**
   (Phase 0's rule: a partial set makes the server decide about a different
   request), then `start.m3u8`, then pings, then `stop`.
2. Confirm the session **leaves `/transcode/sessions`** after `stop`, not
   just that `stop` returned 200.
3. **Measure the server's idle timeout** for a session with no pings and no
   segment requests, and pick a ping interval well inside it. Unknown today;
   §6's "Plex sessions time out without them" is not a number.
4. **Kill the app mid-play** and see how long the session lives on. This is
   the case no `stop` can cover, and it sets how much the crash clean-up in
   §22.4 matters.
5. **Seek inside a transcoded HLS stream.** Either mpv seeks within the
   playlist and the server follows, or a seek past what has been encoded
   needs a new session started with `offset`. Plex's own clients do the
   latter; which one works with libmpv decides how §22.3 handles seeking.

Record the results in PHASE0_FINDINGS Q2 beside the 2026-09 rows, failures
included.

### 22.2 What dart_plex offers, and what it lacks

`dart_plex` 0.1.2 (`plex_streaming_api.dart`):

- `universalVideoUrl(ratingKey, protocol: 'hls', container: 'mpegts',
  videoResolution, videoBitrate, offsetSeconds, session, directPlay,
  directStream)`. `videoBitrate` becomes `maxVideoBitrate`, in kbps.
- `decisionUniversal(params)` returns a `PlexTranscodeDecision`: a 1xxx
  `generalDecisionCode` is playable, and `isDirect` / `isTranscode` read the
  sibling `directPlayDecisionCode` / `transcodeDecisionCode`. 2xxx is a
  general refusal (bandwidth, permissions), 4xxx a transcode error.
- `pingUniversal(session)` and `stopUniversal(session)`.
- **`hasMDE=1` is missing from both the URL and the decision** and must be
  added by us (Phase 0's blocking finding). Nothing else in this list has
  been verified against a real server; treat each call as unproven until
  §22.1 has exercised it, as Q2's standing caution says.

### 22.3 The model

- `MediaServer.transcode(id, TranscodeRequest)`, beside `directPlay`, which
  is unchanged. `TranscodeRequest` carries the maximum bitrate in kbps, an
  optional resolution, the start offset, and the audio choice.
- It returns the playable **and a session handle** with `ping()` and
  `stop()`. Only the handle can end a session, so nothing else needs to know
  which server it is or how its sessions are named.
- A server without transcoding (Jellyfin and Emby until §22.8) says so
  through the default implementation, and the quality choice is not offered
  for its titles rather than offered and failing.
- The player keeps one code path: it opens a URL either way. What changes is
  who owns the session, and that it must be stopped (§22.4).

### 22.4 Lifecycle rules

- **One unique session id per play**, never reused, so a stop for an old
  play cannot end a new one.
- **Ping on the interval §22.1 measured** for as long as the player holds
  the session, paused included.
- **Stop on every way out:** leaving the player, an error, a quality switch
  (stop the old session before starting the new one, the same ordering §4
  and §10 insist on for live streams), reopening the same title, and after
  a long pause or a long time in the background. The last fits §10's
  audio-focus table: a pause that outlives the server's patience should not
  hold the owner's transcoder.
- **Crash clean-up:** remember the active session id (and its server) in
  settings while it runs, clear it on stop, and stop any left behind on the
  next launch. It holds no credential, so the unencrypted settings box is
  fine for it (§3).

### 22.5 Pitfalls to design for

- **The offset trap.** A transcode started with `offset` plays from 0:00 as
  far as the player knows, so its position must have the offset added before
  it reaches Plex, history or the trackers. Without that, leaving after a
  minute reports "1:00" and wipes the saved place, the same failure as the
  2026-10-30 resume bug (§4, MANUAL_TESTING.md). Pin it with a test before
  anything else in the player changes.
- **One audio track.** A transcoded stream carries the audio the server
  chose, not all of them, so the audio picker cannot switch tracks locally.
  The choice goes to the server (Plex's part stream selection) and changing
  it restarts the session at the current position.
- **Subtitles need a decision**: text subtitles as a sidecar the player
  loads, image subtitles (PGS, VobSub) burned in by the server, which costs
  more CPU. Deferred at first: a transcode plays with subtitles off, and the
  picker says why.

### 22.6 The settings and the player

- **Playback → Quality**, with **separate values at home and away**, as
  Plex has: *Original* (the default at home) and a few steps, for example
  20, 12, 8 and 4 Mbps, and 2 Mbps at 720p. Away over a relay defaults to a
  low step; away over a direct remote connection defaults to Original until
  someone has measured otherwise.
- **A quality chooser in the player** restarts at the current position.
- **Later: offer it when direct play stalls.** The player already gives up
  with a stated reason after its stall timeout (§10); that error state can
  offer "Try a lower quality" for a server title.

**The owner's side.** A transcode spends the server owner's CPU, and an
owner can forbid transcoding for shared users or cap their remote bitrate.
The decision reports that (2xxx/4xxx), and the app says so plainly ("This
server does not allow lower quality for your account") rather than falling
back silently or retrying.

### 22.7 Tests

- A fake Plex server that records requests and asserts **decision, start,
  pings, stop**, in that order, and that `stop` is sent on leaving the
  player, on an error and on a quality switch, with the old session's id.
- A player test that a transcode started at an offset **reports the offset
  plus the playlist position**, and that the control (no offset) still
  reports the plain position.
- The crash clean-up: a stored session id is stopped on the next launch and
  then cleared.

### 22.8 Out of scope, for now

- **Downloads stay original files** (§18). A download is for watching
  offline at full quality, and a transcoded copy would need the server to
  finish the whole encode first.
- **Jellyfin and Emby**, later, through `/Videos/{id}/master.m3u8` with
  `MaxStreamingBitrate` and a `PlaySessionId`, reported through
  `/Sessions/Playing` with that id and ended with
  `/Sessions/Playing/Stopped` plus `DELETE /Videos/ActiveEncodings`. Not
  before signing in to a real Jellyfin has been verified (§6.2): building a
  session lifecycle on an unverified sign-in would stack one unknown on
  another.

### 22.9 Suggested order

0. The lifecycle test (§22.1). If sessions cannot be reliably stopped, stop
   here and record why.
1. The Plex quality setting and the session controller (§22.3, §22.4), with
   the offset test first.
2. The in-player quality chooser.
3. Relay and away defaults, and the "Try a lower quality" offer on a stall.
4. Jellyfin and Emby (§22.8).

---

## Open items

### ✅ Closed by Phase 0 (2026-09-11)

- ~~Whether the spike should precede scaffolding~~ — it ran, and it was worth
  it. See §13 for the summary of what it changed.
- ~~media_kit vs. better_player~~ — **media_kit confirmed** (§10), on evidenced
  breadth rather than the unproven malformed-TS argument.
- ~~Does SMB need the loopback bridge~~ — **yes**, and it works (§7.2).
- ~~Validate or replace `dart_plex`~~ — **adopted with two mandatory
  workarounds** and standing caution (§6).

### Open — decide before or during Phase 1

- **Confirm your own legal comfort with the operational risk in §1** — a
  business decision, not a technical one, and worth deciding explicitly rather
  than discovering after building Phases 1–5.
- **Riverpod vs. Bloc** — this plan assumes Riverpod.
- ~~**ffmpeg licensing (§10, §14)**~~ **Closed for Android, 2026-09-21: LGPL,
  confirmed from the shipped binary.** media_kit pulls ffmpeg in at engine
  selection, so the choice was made implicitly; this checked what it was. The
  build strings inside `libmpv.so` (read from the release arm64 and
  armeabi-v7a outputs, which match the debug copies byte for byte) show:
  mpv v0.36.0-549-g78d43740f5 configured with `-Dgpl=false`, its LGPL-2.1+
  mode; FFmpeg n6.0 configured with `--disable-gpl --disable-nonfree
  --enable-version3`, every library reporting "LGPL version 3 or later"; and
  the only encoders enabled are image ones (mjpeg, png and similar). The
  binary comes from `media-kit/libmpv-android-video-build` v1.1.7, the
  "default" variant, which that build's `depinfo.sh` assembles without its
  GPL encoder set; its pinned versions match the strings in the binary. It is
  a separate `.so`, so dynamic linking holds. What that obliges, now done:
  licence texts for mpv, FFmpeg and the seven libraries bundled with them are
  on the About licence page (`lib/core/native_licenses.dart`,
  `assets/licenses/`), each naming its licence and pointing at the build repo
  for source. **Tradeoffs worth knowing:** pointing at that repo rather than
  hosting source tarballs is the usual practice for unmodified LGPL
  libraries, but it depends on the repo staying up; and **upgrading media_kit
  can change every line of this**, so the next upgrade has to re-read the
  binary and update the list in the same change. Windows dev builds load a
  different libmpv and are not distributed.
  **iOS checked 2026-09-23, before the first App Store submission.** Until
  then the iOS app showed *no* native notices at all, because
  `registerNativeLicenses` was Android-only, while TestFlight builds were
  already going out. The iOS frameworks come from a different build,
  `libmpv-darwin-build` v0.6.0 ("video-default"), and were read from the
  shipped binaries the same way: mpv 0.36.0 `-Dgpl=false`; FFmpeg 6.0
  "LGPL version 3 or later", `--disable-autodetect --disable-all
  --enable-version3` with only mbedTLS, libxml2 and dav1d external and no
  `--enable-gpl`. That repository's lock file also pins libx264 (GPL),
  libvpx and libvorbis for other variants; none of them is in the shipped
  frameworks. iOS adds libpng 1.6.40 and uchardet 0.0.8 to the Android set,
  and versions differ (HarfBuzz 8.1.1, FreeType 2.13.2, Mbed TLS 3.4.1, …).
  `native_licenses.dart` now has an iOS list and `native_licenses_test.dart`
  pins it, including that no iOS entry points at the Android build; the page
  was checked on the simulator.
  **A caveat to keep in view, not resolved here:** the frameworks are
  dynamically linked and listed with their source, which covers the usual
  LGPL obligations. LGPL-3.0 (FFmpeg) also asks that users can run a
  modified version, and on the App Store code signing makes swapping a
  framework impractical for most users. VLC and many other FFmpeg-based apps
  ship on the store on this same basis, but it is a known point of debate,
  and the mitigation if it is ever raised is to publish the build and
  signing steps that let someone rebuild the app with their own libraries.
  Not legal advice; this records what the binary contains.
- **Check for a newer media_kit** (§10) — the bundled `libmpv-2.dll` is dated
  2023-09-24, over two years stale. Since 2026-10-15 an upgrade fails the tests
  until `native-libs.lock.json` and the licence list are updated with it
  (§10.1), so it cannot happen by accident, only on purpose.
- **Q5, the Android-device questions** (PHASE0_FINDINGS.md) — SAF persisted
  permissions across a reboot, `MediaStore` scanning, hardware decode, release
  binary size. Deferred from Phase 0 for lack of hardware; do them as Phase 1
  starts, since §15 singles out the SAF-after-reboot case as the one that fails.
- **Finish the Plex transcode lifecycle test** — `decision → ping → stop` with
  the `hasMDE=1` fix in place. The specific risk is a leaked transcode session
  on every user's server. *2026-11-01: now the gate for §22, a quality
  choice for server playback; §22.1 lists what the test must settle.*
- ~~**Finalise the app name**~~ **Decided 2026-09-21: Subnext Player.**
  "Relay Player" was the working title. A web search found no app, company or
  trademark called Subnext, whereas "Relay" is crowded: a Plex music player
  already calls itself Relay ("The Beautiful Plex Player"), and a paid video
  streaming app on Play uses it too. A coined word is also easier to protect
  than a dictionary one. It matches the Play package ID, `com.subnext.relay`,
  which cannot change after the first upload, and the owner holds
  subnext.com, which a later release will use for the privacy policy and a
  support address (#9). **Still owed: a USPTO class 9 search** before the
  public listing; the web search is not a trademark search. Internal
  identifiers (`RelayTheme`, `relay_player`, the repo name) keep the old
  name, since renaming them changes nothing a user sees.

### Open — decide before the relevant phase

- **Watch trackers in the privacy policy and store forms (§19.1)** before
  the first build with tracker credentials reaches testers: the policy must
  say that, with consent, finished watches go to the tracker the person
  chose, and Play's data-safety form must declare "app activity, other user
  content" shared with a third party at the user's request. Added 2026-10-16.

- **Follow and remind (§21), before any of it is built.** Added 2026-11-01.
  (1) Read the terms of each sports schedule source and pick one; the league
  and ESPN endpoints are undocumented and MLB's restrict non-personal use.
  (2) Check whether TVmaze has episode entries for weekly news shows or only
  a slot. (3) Reword the Trakt consent (§19.1) if its calendar is read.
  (4) Decide whether the feature ships without AI first; §21.3's consent and
  web-search providers are a separate piece of work.

- **§16 backend exceptions** — whether Crashlytics ships opt-in. **Deferred
  out of the MVP, 2026-09-21:** it does not ship in the first Play release, so
  the MVP contains no Firebase at all. **The Remote Config kill switch was
  dropped, 2026-10-06** (§16.1, #16 closed). Everything else backend-shaped
  stays out; §16.3 is the standing answer. **Tested twice already,
  2026-09-13 and 2026-11-12 (§16.3, the report relay):** issue #6 asked for Firebase Analytics alongside Crashlytics,
  and Analytics was dropped rather than §16.3 revised. #6 is now Crashlytics
  only. A future case for analytics has to be argued against §16.3 here first,
  not in an issue.
- ~~**iOS ATS position (§11)**~~ **Resolved 2026-09-23:** none of the three
  options is needed. ATS does not govern `dart:io` or libmpv's sockets, shown
  with a `URLSession` control that ATS did block (§11). Reopen only if
  something adopts `URLSession` for data.
- **Pick an ffmpeg binding (§14)** — `ffmpeg_kit_flutter` is discontinued and
  upstream archived. Evaluate `ffmpeg_kit_flutter_new`, pin a fork, know the
  fallback. Needed before Phase 3.5.
- **iOS transcription background strategy (§9.2)** — foreground-only with
  resumable checkpoints, or background `URLSession` transfers. Retrofitting
  resumability is painful, so decide before Phase 3.5.
- **Amazon Appstore for Fire TV (§11)** — a third store pipeline not costed in
  §13. In scope for the initial release, or a follow-on?
- **Microsoft Store (Windows), added 2026-10-16.** Flutter's Windows target
  already carries the `flutter run -d windows` loop and media_kit playback, so
  this is a packaging and policy task rather than new playback work: MSIX via
  the `msix` package (the Store signs it), a Partner Center account, a privacy
  policy URL and an age-rating questionnaire. Not yet started, and the
  details above come from general knowledge, not checked against current
  Partner Center docs. Three things to settle first. (1) **Licences:** the
  ffmpeg item above notes that Windows dev builds load a different libmpv and
  are not distributed. A Store build distributes it, so the shipped
  `libmpv-2.dll` has to be read the way the Android and iOS binaries were
  (LGPL vs GPL build flags) and `native_licenses.dart` extended before
  submission. (2) **Policy position:** §1 and §8.3 apply unchanged, with no
  provider directory or branding in the listing, and screenshots from Plex,
  local files or SMB only (§13 Phase 6). (3) **Layout:** the mobile tree is
  not yet desktop-shaped, so keyboard, mouse and window resizing need a pass.
  Cheaper than the TV targets because it needs no new playback path.
  **Setup, checked 2026-10-16 against Microsoft's current docs:** there is no
  registration fee for Individual or Company accounts when signing up through
  storedeveloper.microsoft.com (the earlier note of a roughly $19 fee was
  wrong). Individual needs a personal Microsoft account plus government ID and
  selfie verification; Company needs a DUNS number or business documents and a
  work-domain email, with manual review of 2 to 5 business days, and cannot be
  converted from an Individual account later. The `msix` dev dependency is
  added and a commented `msix_config` block sits at the end of `pubspec.yaml`,
  waiting on the identity name, publisher ID and publisher display name from
  Partner Center after the app name is reserved.
  **Progress, 2026-10-16:** the Individual account exists, the name "Subnext
  Player" is reserved (publisher display name "Subnext", because the person's
  own name was already taken by another publisher), and the identity values
  are in `pubspec.yaml`. `dart run msix:create --store` builds
  `relay_player.msix`. **libmpv checked, Windows release build:** the bundled
  `libmpv-2.dll` is mpv v0.36.0-403 configured `-Dgpl=false`, with FFmpeg
  `--disable-gpl --disable-nonfree --enable-version3` and every libav library
  reporting "LGPL version 3 or later" (built by `libmpv-win32-video-build`).
  So the GPL concern is cleared. **Licence list done, 2026-10-16:** `native_licenses.dart` now has a Windows
  set of 26 entries, with the texts under `assets/licenses/` and the loading
  covered by `test/native_licenses_test.dart`; `native-libs.lock.json` records
  the SHA-256 of the `libmpv-2.dll` it was read from. The set is larger than
  Android's because this build statically links FFmpeg with mbedTLS, dav1d,
  libjxl, libvpl, libbs2b, libwebp, zimg, libxml2, libsoxr (LGPL), speex,
  libmysofa, shaderc, fribidi and freetype, and mpv with libass, harfbuzz,
  lcms2, uchardet, libpng, libjpeg-turbo, zlib, libarchive, SPIRV-Cross and
  ANGLE. **What could not be verified, stated plainly:** the build repo
  (`libmpv-win32-video-build`, release 2023-09-24) does not pin its
  dependencies. Its package files clone upstream's default branch, so there is
  no lock to copy; only mbedTLS 3.4.1 and Speex 1.2.1 are pinned by URL. Read
  out of the DLL itself: mpv v0.36.0-403-g652a1dd907, FFmpeg n6.0, dav1d
  1.2.1-48-g769bd14, libass 0.17.0-55-g5c15c883a4, libsoxr 0.1.3, FriBidi
  1.0.13, libpng 1.6.41, libjpeg-turbo 3.0.1, zlib 1.2.13, libarchive 3.7.3dev.
  The binary prints no version for libjxl, libvpl, libbs2b, libwebp, zimg,
  libxml2, libmysofa, shaderc, FreeType, HarfBuzz, Little CMS, uchardet,
  SPIRV-Cross or ANGLE, so those entries say "snapshot of upstream main,
  2023-09-24" instead of a number. Their licence texts are upstream's current
  ones (zlib's is from its 1.2.13 tag), not confirmed byte-identical to the
  2023 files. Shaderc's bundled glslang and SPIRV-Tools and ANGLE's own
  third-party parts are not itemised. All of these are static inside one DLL,
  so the LGPL relink path is "replace `libmpv-2.dll`", which the entry text
  says; nothing yet checks a built MSIX's DLL against the locked hash (the
  Android check in `tool/native_lock.py` has no Windows equivalent). The
  libxml2/FreeType/HarfBuzz/etc. versions can be pinned for good only by
  moving to a build with a lock file or by building libmpv ourselves.
  The Store listing, privacy policy, age rating and the policy
  update effective 2026-10-22 have not been done.
- **LG webOS TV, backlog, added 2026-10-16.** Not planned for any phase.
  Flutter has no official webOS target. A community/LG embedder exists for
  webOS OSE, but whether it runs on retail LG sets is unverified. The
  alternative is a Flutter web build in webOS's Chromium web-app runtime, and
  there media_kit (native libmpv) is unavailable, so playback would need an
  HTML5 `<video>` backend and the HLS and MPEG-TS findings in
  `PHASE0_FINDINGS.md` would have to be re-measured. Browser CORS limits would
  also hit the source clients. A separate thin web client may be cheaper than
  a Flutter port. LG's simulator and emulator cover UI and D-pad focus only;
  decoding needs a real TV in Developer Mode, as with Android TV. Revisit
  after Phase 4 (Android TV and Fire TV). All of this is from general
  knowledge and unverified against LG's current developer docs.
- **A second, worse Xtream panel** — to settle §10's malformed-TS claim, or
  else formally drop that argument.
- **IPTV ease of use, round 2 (designed 2026-11-03, not built).** Round 1 (the
  setup flow, §8.2 and §12 screen 2) is built. Still on the design canvas, with
  the decisions already taken:
  - *Watched recently* in Live TV: a short list of channel ids per
    subscription, on the device only, counted after about 10 s of real
    playback so zapping does not fill it, looked up in the current channel
    list when shown (a channel gone from it drops out), cleared with watch
    history and not copied by §17. Live playback deliberately writes no
    history today (`player_screen.dart`), so this is new storage.
  - *Hide this channel* from a long-press in Live TV. **Decided 2026-11-03: a
    separate hidden list**, not "switch the category to ticked channels",
    so a whole category stays whole and keeps picking up new channels.
  - Channel logos only from the provider's own `stream_icon`, cached, with
    initials while loading or when there is none. Looking logos up by name in
    an outside collection was rejected: names match badly, every lookup would
    send what the person watches to a third party, and bundling broadcasters'
    marks would put them in our own artefacts (§1).
  - A subscription card in Settings with status, end date and screens in use,
    and a plain one-screen message in the player in place of the raw error.
  - On a TV, setting up from the phone's browser: the TV shows a QR code for a
    small page it serves itself, where the link is pasted. Unsolved: a page
    served from `http://<lan-ip>` has no WebCrypto (not a secure context), so
    it would need its own AES code to seal what it sends under a secret
    carried after `#` in the QR link, and anyone on the Wi-Fi could tamper with
    the page itself, which §17's app-to-app path does not allow. No relay
    server (§16.3).
  - AI *Also try*: suggestions of **categories**, never single channels from
    categories not chosen (those lists are never fetched, §4.1), behind their
    own consent (§9.3), each with its reason. A rules-only version (other
    groups of the same country, an HD copy of an SD channel) first; AI only if
    that proves too generic. Needs *Watched recently* as its signal.
  - No programme guide exists yet (§5, §12 screen 7), so none of the above
    may assume now-and-next data.

### Scoped out, revisitable

- Plex Live TV/DVR, and FTP/WebDAV/UPnP-DLNA for Local & Network (§6, §7) —
  these reuse existing plumbing rather than needing new architecture. The §7.2
  bridge in particular is built to be reused by FTP/WebDAV.
- AI transcription beyond OpenAI (§9.1) — reconfirm provider capabilities at
  build time; this space moves quickly.
