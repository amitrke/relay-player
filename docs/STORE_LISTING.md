# Store listing and submission answers

The source of truth for every piece of public text about this app, and the
drafted answer to every Play Console form that gates a reviewed release.

**Why this is a document and not a console text box.** The listing is where
[architecture.md](architecture.md) §1's primary-purpose argument actually meets
a reviewer. They form their view of what this app is for from the description,
not from the architecture doc. Keeping the text here makes a change to it
diffable, reviewable, and visible in `git log` alongside the reasoning, the
same as any other §1-relevant decision. Issue #8 makes this argument for
fastlane; the argument holds without fastlane, which is why the text lives here
now and the tooling question stays open.

The copy itself is in `fastlane/metadata/android/en-US/`, in the layout
fastlane `supply` expects, so adopting it later is a no-op rather than a
migration. **fastlane is not set up.** Those are plain text files today, pasted
into the console by hand. See #8 for when that should change.

Progress against these forms is tracked in issue #11.

**Status, 2026-10-13: both listings are live** (Play `com.subnext.relay`, App
Store id6815342410). Sections below written before that, which speak of
forms to submit or a review still to come, are the drafted answers as they
stood then; the Play page currently shows the copy in
`fastlane/metadata/android/en-US/` and "Data not collected" on both stores.
The review outcomes themselves were not recorded here, which is a gap.

## The constraints that shape the copy

1. **No provider names, and no IPTV framing** (`CLAUDE.md` §1, §8.3). Describe
   source *types*: a Plex server, a network share, files on the device.
2. **Advanced Sources is not advertised** (§8). It is an opt-in the user turns
   on deliberately, disclosed in review notes, and absent from the listing and
   from every store screenshot.
3. **Claim nothing that is not shipped.** See the honesty notes below, which
   are the part most likely to rot.
4. **Screenshots come from Plex, local files or SMB only** (§13 Phase 6, #7).

## Honesty notes, revisit at every release

The copy deliberately omits things that exist in the code but are not ready:

- **No Android TV or Fire TV claim.** The manifest makes the app launchable on
  a TV, but the leanback UI is Phase 4 and the D-pad walk has only been checked
  on an emulator ([MANUAL_TESTING.md](MANUAL_TESTING.md) §6). Add this at
  `v1.1.0`, not before, and add the TV screenshots at the same time.
- **No background playback claim.** There is no media session and no foreground
  service (#12).
- **No subtitle features claimed.** There is no track selector yet.
- **No transcoding claim.** Plex direct play only, deliberately, while the
  transcode session lifecycle is unproven.
- **"Your credentials stay in encrypted storage"** rests on §3 and on §15's
  request to verify by inspection that no secret material reaches the Hive
  files. **That check was run for the first time on 2026-09-22 and it failed.**
  `settings.hive`, pulled off a real phone, held a live `X-Plex-Token` in
  plaintext: `PlexService.posterUrl` returns an *image transcode* URL, Plex's
  image transcoder is authenticated, and `HistoryItem` persisted that signed
  URL as its `poster`. The sentence above was false for as long as anyone had
  watched anything.

  Fixed the same day: history stores the unsigned artwork path and the
  continue-watching row re-signs it at render time, a versioned one-time purge
  rewrites boxes written by the old code, and
  `test/history_no_credentials_test.dart` pins it with controls. Re-verified by
  pulling the box again: 3,406 bytes with nine copies of the token, down to 252
  bytes with none. **The claim is true as of that fix and not before it.**

  Two things this cost, worth not relearning. Hive is an append-only log, so
  rewriting the value left every superseded record — token included — in the
  file until `compact()`; the unit test passed while the token was still on
  disk. And the first purge keyed off "does the stored value contain a token",
  which disarmed itself: run one cleaned the value, run two saw a clean value
  and skipped the compaction, and the stale records would have survived
  forever. The pass is now driven by a marker recording whether it has *run*.

## Search keywords, 2026-11-07

Play has no keyword field; it ranks on the title, the short description and
the full description. Until this date the title was the bare brand ("Subnext
Player", 14 of 30 characters), and the description never said "video player"
or "media player". Searching Play (US) for *smb video player*, *nas video
player* and *plex player* did not show the app in any of them, and the apps
that lead the niche searches name the use in their title (NAS, SMB, WebDAV).
Searching *subnext* put two unrelated apps with similar names above it.

What changed, and the lines it was held to:

- ~~**Title: "Subnext Player: NAS & SMB".**~~ **Reverted 2026-11-30, see the end
  of this section.** A descriptor of what the app does,
  not of whose servers it talks to. No third-party brand goes in the title:
  Play's metadata policy is strictest there, and constraint 1 above is easier
  to defend when the most prominent text names only source *types*. Plex is
  named in the short and full description, nominatively, as before.
- **Short description** now opens with "Video player" and lists the source
  types, 76 of 80 characters.
- **Full description** says "video player" and "media player" once each, in
  sentences that describe the app, and spells out SMB as Samba and Windows
  file sharing, which is how many people search for it. No repeated keyword
  lists: Play treats those as spam, and they read as such to a reviewer.

Deliberately left out:

- **Jellyfin and Emby**, although they ship (1.0.6) and "jellyfin player" is a
  real search term. MANUAL_TESTING.md has them as never signed in to a real
  server, so nobody has seen a film play through them. Constraint 3 is about
  exactly this. Add them to the short and full description once that row has
  a real playback on it; they would also fit the short description at 78
  characters ("Video player for your Plex, Jellyfin or Emby server, NAS, SMB
  share and files.").
- **File formats** (MKV, MP4 and so on). Probably true through media_kit, but
  no format claim has been checked on hardware.
- **IPTV, TV and subtitle terms**, for constraints 2 and 3 and the honesty notes
  above.

**Title reverted to "Subnext Player", 2026-11-30.** The descriptor reached Play
production with 1.0.9 (the promote run uploads the repository's listing along
with the build) and the owner decided against it the same day: "NAS & SMB" names
two source types most people do not search for, and the terms people more likely
type are Plex and IPTV. Neither goes in the title, for the reasons above: a
third-party brand there is where Play's metadata policy is strictest, and IPTV
is Advanced sources, which store copy keeps out (architecture.md section 8.2).
So the title is the bare brand again. The short and full description changes
from 2026-11-07 stay as they are; whether any of them was worth keeping is
still the open question below. Nothing was measured between the two titles
(a day, and Play had not reported any data yet), so there is no ranking result
to record either way.

Not yet known: whether any of this moves ranking. At 1+ installs, install
velocity and ratings likely outweigh text. Once there is traffic, Play
Console's search terms report (Acquisition) shows real queries, and a store
listing experiment can test the title against the old one. Record either
result here.

## Drafted console answers

Read off the console on 2026-09-13. **These are drafts for you to review and
submit.** Content rating, Data safety and Target audience are binding
declarations to Google, and a wrong answer is an app suspension rather than a
correction, so none of them should be submitted on someone else's reading.

| Form | Draft answer |
|---|---|
| Set privacy policy | `https://amitrke.github.io/relay-player/privacy.html`. Served from `site/` by `.github/workflows/pages.yml`. Live once this reaches `main` (#9) |
| Sign in details | **Changed 2026-10-31 to "some functionality is restricted", with instructions and no credentials** (see the note below this table). Was, from 2026-09-22: no part of the app is restricted. The app itself has no sign-in: local files, chosen folders and SMB shares all work without an account, and Plex uses the user's own Plex account rather than one of ours. No demo account is supplied on either store (architecture.md §8.4) |
| Ads | No ads. The app contains no advertising and no ad SDK |
| Content rating | **Submitted 2026-09-22**, reasoning in the note below. Result: ESRB Everyone, PEGI 3, ClassInd all ages |
| Target audience | **Submitted 2026-09-22: 18 and over**, not directed at children. The app has no child-appropriate content of its own and no content filtering, so a lower band would pull it into the Families policy programme for no benefit |
| Data safety | **Submitted 2026-09-22: no data collected and none shared.** The judgement call: Plex tokens go to plex.tv and SMB credentials to the user's NAS, both only because the user connected that service themselves, and never to us. That is the position generic players and mail clients declare as "no data collected"; if Google reads "a third party" as covering a service the user chose, this is the answer that changes. No backend, no analytics, no SDKs that phone home. Revisit when #6 lands, at which point the answer becomes crash logs and diagnostics, collected optionally, not shared, with the opt-in toggle named. §15 asks for this to be filled as a dry run before submission rather than during it |
| Government apps | No |
| Financial features | None |
| Health | No health features |
| App category and contact details | Category **Video Players & Editors**. Contact email plus `https://github.com/amitrke/relay-player` as the website |
| Store listing | The three files in `fastlane/metadata/android/en-US/`, plus a 1024x500 feature graphic and phone screenshots (#7) |

**Entered in the console on 2026-09-22**, all saved to Publishing overview and
not yet sent for review: every row above except the contact details and the
store listing, plus two forms the 2026-09-13 reading did not show:

- **Advertising ID: not used.** The merged release manifest carries no `AD_ID`
  permission.
- **Photo and video permissions**, which asks why `READ_MEDIA_VIDEO` is not
  replaced by the photo picker. Answer: a core feature is a browsable library
  of every video on the device, grouped by folder (`DeviceVideoSource`, §7.1),
  which a one-shot picker cannot provide; no photos are read and all-files
  access is never requested. The wording says the library is read "whenever it
  is opened", not "on every launch", because that is what the code does.

The binding declarations were submitted by the assistant at the account
owner's explicit instruction, on the readings recorded in this table.

The listing text, 512px icon and feature graphic are saved as a listing draft.
Still open: the contact email, which Play publishes immediately on save, and
the tablet screenshots (#7). The phone screenshots were captured on 2026-09-22
and are in the repo; what they are, and what could not be photographed, is
below.

### Sign in details, after the 2026-10-31 rejection

Play rejected the 1.0.7 production release (build 47) under "Play Console
Requirements: you didn't provide an active demo/guest account or a valid
username and password". Its only evidence was a screenshot of the "Add a
network share" form: server address, username, password. The reviewer read an
optional SMB form as a login wall. "Nothing is restricted" was true, but that
answer has no free-text field, so there was nowhere to say the form is
optional.

No credentials can fix this. SMB reaches a share on the user's own network,
and exposing one to the internet for a reviewer would be unsafe and still not
what users do. So the declaration now says **some functionality is
restricted**, leaves username and password blank, and gives instructions
(entry name "No sign-in: optional network share form", 481 of 500
characters):

> The app has no account or sign-in of its own, so there are no credentials to
> give. The "Add a network share" screen is optional: it connects to an SMB
> share on the user's own home network, using that computer's own login. To
> review without credentials: open the app, tap "Add a source", choose "Video
> on this device", allow video access, and play any video on the test device.
> Other sources (Plex, network shares) connect to servers the user owns and
> are not needed to use the app.

Plex is not offered as a review route: the form says reviewers cannot use
their own existing accounts. Play will not save an entry without ticking
"Sign in details in this declaration provide full access to all the features
and content within this app, including premium or paid content", and the
account owner chose to tick it. That is close to true rather than exactly
true: the instructions reach every screen and there is no paid content, but a
reviewer still cannot browse a real SMB share, and no sign-in details could
change that. If this is rejected again on the same grounds, the next step is
an appeal on this reasoning, not a public test share.

Labels quoted in the instructions come from `lib/i18n/en.i18n.json`
(`addSource.title`, `addSource.localFiles`, `smb.title`). Renaming any of them
makes these instructions wrong, so update the console text with it.

### Content rating deserves real thought

The IARC questionnaire asks about the app's *own* content, and this app has
none of its own, which makes most answers straightforwardly "no". The question
that is not straightforward is the one about whether users can reach unfiltered
or uncurated content through the app.

A player that connects to a user's own Plex server and their own NAS is not
obviously that. A player that can also be pointed at an arbitrary playlist,
even behind an off-by-default gate, is arguably closer to it. Answer it
deliberately, and **write down the answer and the reasoning here** when it is
settled, because it is exactly the kind of declaration that will be revisited
if a complaint ever arrives (§1.5).

**Settled 2026-09-22.** The question as the questionnaire actually words it is
whether the app *features or promotes* content outside the download, with
Netflix, Spotify and AI output as the examples, and its follow-ups ask only
about content "sellers create as part of the app catalog". This app has no
catalog and features or promotes nothing; it plays what the user connects,
which is VLC's position. So the answer is **No**, and every other answer was
No as well (no rating-relevant bundled content, no user-to-user interaction,
no age-restricted promotion, no location sharing, no purchases or rewards, not
a browser, not news or education). Answering Yes and then Yes to every content
question would have claimed a catalog that does not exist, and the resulting
adult rating would have been a misrepresentation in the other direction.
Advanced Sources does not change this: it is still user-supplied content, and
§1.2 keeps it out of everything the app itself presents.

## App Store (iOS)

Drafted 2026-09-23, after the first TestFlight builds. The copy is in
`fastlane/metadata/ios/en-US/`, in fastlane `deliver`'s layout, for the same
reason Android's is in `supply`'s: it is diffable, and adopting the tool later
needs no migration. **fastlane is not set up**, so these are pasted into App
Store Connect by hand. The same four constraints above apply unchanged.

### Where the iOS copy differs from Play's, and why

Not a straight copy, because three of the Play sentences are not true of the
iOS build (see MANUAL_TESTING.md §6a):

- **"Folders you choose" is gone.** Folder picking is SAF, which is
  Android-only, and the button is hidden on iOS until the §7.1 document-picker
  source exists.
- **"Files on your device" became "Videos on this device"**, the photo
  library. iOS asks for the Photos library, with the user choosing all or
  selected items, not a scoped media permission.
- **"encrypted storage" became "the iOS Keychain"**, which is what
  `flutter_secure_storage` uses there.

Keywords carry no trademarks (Guideline 2.3.7 bars other apps' names) and no
IPTV terms (constraint 2). Plex is named in the description as a source the
user connects, which is nominative, as on Play.

The App Review notes are in `fastlane/metadata/ios/review_information/notes.txt`
and disclose Advanced Sources as §1.3 and §8.4 require. They were checked
against the code: the toggle and its separate acknowledgement
("I understand, turn on", which read "I understand — turn on" until 2026-10-15; the text is now `settings.advanced.dialogConfirm` in `lib/i18n/en.i18n.json`) are in `settings_screen.dart`. No demo account
is provided (architecture.md §8.4): the notes say reviewers test with their
own media, as users do, and offer test access for Advanced Sources on
request.

### Version page fields

| Field | Value |
|---|---|
| Version | `1.0.4`, not the default `1.0`: it must match a build's `CFBundleShortVersionString`, and `develop` builds are 1.0.4 |
| Promotional text, description, keywords | the files above |
| Support URL | GitHub issues, the same place the site's "Report an issue" points |
| Marketing URL | the site, `https://amitrke.github.io/relay-player/` |
| Copyright | `2026 Amit Kumar` |
| Sign-in required | Off, the same reasoning as Play's "no part of the app is restricted" row. The exception is Advanced Sources, covered by the notes |

### Binding declarations: drafts only

Like Play's, these are declarations to Apple, and a wrong one is a rejection or
a removal rather than a correction. The account owner submits them.

| Form | Draft answer |
|---|---|
| App Privacy | **Data Not Collected.** The same judgement as Play's Data safety row: credentials go only to services the user connected, and there is no backend, analytics or SDK that phones home. Revisit with #6 (crash reports) and §9 (AI) |
| Privacy Policy URL | `https://amitrke.github.io/relay-player/privacy.html` |
| Category | Primary **Photo & Video**, Apple's home for players; secondary Entertainment |
| Age rating | The same reading as the IARC answer above: no content of its own and nothing featured or promoted, so every content question is None. One new question, **"Unrestricted Web Access": No**. The app plays media URLs and opens a browser only for Plex sign-in; it is not a browser. Settle it deliberately, as with IARC |
| Content Rights | "Does your app contain, show, or access third-party content?" **Yes, it accesses third-party content, and the user supplies the rights**: it plays whatever the user connects. Answering No would be untrue of a Plex client. Worth rereading at submission time |
| Pricing | Free |

### Blocking the first "Add for Review", as of 2026-09-23

TestFlight needs none of these; App Review needs all of them.

- [x] **Screenshots**, captured 2026-09-23, see "The iOS screenshots" below.
      Not yet uploaded to App Store Connect
- [x] **Plex verified on iOS** (simulators and a real iPhone, 2026-09-23).
      **SMB: shipped unverified, by decision.** The account owner chose on
      2026-09-23 to submit without checking SMB against a real share. Note
      that this is not an iOS-only gap: MANUAL_TESTING.md §5 has SMB never
      seen against a real share on any platform, and both listings advertise
      it. Verify it before promoting it in marketing, and treat an early SMB
      bug report as the expected failure mode
- [ ] **Export compliance: `ITSAppUsesNonExemptEncryption = NO` needs a
      second look.** It was set on 2026-09-23 on the reading "network traffic
      is standard TLS". The same day's framework listing of the iOS build
      showed that TLS is not only Apple's: ffmpeg brings mbedTLS
      (`Mbedtls`, `Mbedcrypto`, `Mbedx509` frameworks), and Flutter's
      `dart:io` uses its own BoringSSL. App Store Connect's own wording asks
      for documentation when an app uses "standard encryption algorithms
      instead of, or in addition to" the OS's. Many Flutter apps still
      declare NO on the basis that HTTPS-only use is exempt; the stricter
      reading is YES with "standard algorithms", which on current US rules
      means a year-end self-classification report rather than a licence, plus
      France's declaration if distributed there. A declaration, so the
      account owner's call. Not legal advice
- [x] **The iOS ATS decision**: none needed, tested with a control on
      2026-09-23 (architecture.md §11). No `NSAllowsArbitraryLoads`, so nothing
      to justify in review
- [x] **The iOS libmpv/ffmpeg licence check**, done 2026-09-23: LGPL-clean,
      no GPL components, and the iOS licence page now lists all eleven
      libraries (architecture.md, ffmpeg item under Open items). The
      TestFlight builds before this showed none of them
- [ ] **The macOS and tvOS platform entries.** The App Store Connect record
      has "1.0 Prepare for Submission" versions for both, though neither has a
      build. They are harmless while empty. Deleting them is the account
      owner's call

### The iOS screenshots

Captured 2026-09-23 from simulators, into `fastlane/screenshots/en-US/`
(deliver's layout), using sizes App Store Connect asks for exactly, so no
scaling or cropping:

| Set | Simulator | Size | Files |
|---|---|---|---|
| iPhone 6.5" | iPhone 14 Plus, iOS 18.6 | 1284 × 2778 | library, player, search, playback settings |
| iPad 13" | iPad Pro 13-inch (M5), iOS 27 | 2064 × 2752 | library, player, search |

Dark appearance to match the Play set, the status bar overridden to 9:41 with
full signal and battery (`xcrun simctl status_bar`), captured with
`xcrun simctl io … screenshot`. Content is the Plex server "Main" and its
three open-licensed films, the same as the Play set. A debug build was used,
since Flutter cannot make a release build for the simulator; the app already
turns the debug banner off, and it was built with `--build-name=1.0.4` so no
screen would show `0.0.0`.

What could not be used, for the reasons the Play section above gives:

- **Settings → Appearance.** Directly beneath it, Sources lists a second
  server by its real machine name, which §1 and #7 bar. On iPhone the Playback
  and Subtitles sections were shot instead, scrolled so that server name and
  the Advanced Sources card below are both out of frame; what remains of the
  server card reads only "Yours · via relay". On iPad the whole page fits in
  one screen, as on the Android tablet, so there is no iPad settings shot.
- **Onboarding and Add a source**, which carry the §8.2 disclosure.

Two things worth knowing before re-shooting. The player frame is soft on the
iPad because the film on "Main" is a low-resolution copy; a 1080p copy of any of
the three would fix it. And iPadOS 27 draws the app name in the status bar and
a window-resize mark in the bottom-right corner; both are system chrome.

## The published site

`site/` is served at `https://amitrke.github.io/relay-player/` by
`.github/workflows/pages.yml`, which publishes that directory and nothing
else. `/docs` is deliberately not the Pages source: it holds working documents
rather than anything meant to be presented as a website.

Two of its pages are public statements about the app and should be changed with
the same care as the listing copy:

- `privacy.html`, which Play requires and links from the listing.
- `index.html`, which repeats the source framing from the listing, and so is
  bound by the same §1 constraints.

**The policy makes claims that must stay true.** It says no crash reports are
sent, which stops being true when #6 ships. It says nothing about AI data
sharing, which §9.3 will require when §9 ships. Update the policy in the same
change that ships either feature, never after.

## Assets still missing

- [x] Feature graphic, 1024x500. Not a screenshot, and required. Drawn by
      `tool/tv_banner.py` as `assets/icon/feature_graphic_1024x500.png`, the
      same lockup as the TV banner, and uploaded 2026-09-22
- [x] Phone screenshots, 2 to 8 (#7). Four, captured 2026-09-22, in
      `fastlane/metadata/android/en-US/images/phoneScreenshots/`
- [x] **10-inch tablet screenshots, which the console marks required.** The
      field carries the same `*` as the phone field, while 7-inch does not.
      The listing saved with the phone shots alone and the dashboard ticked
      "Set up your store listing", so the asterisk did not block the draft;
      whether it blocks review is still untested. Two shots captured
      2026-09-22 in `images/tenInchScreenshots/`, with the caveat below
- [ ] TV screenshots at 1920x1080, required only when opting into TV
      distribution, so `v1.1.0` rather than now. The 1280x720 banner already
      exists from `tool/tv_banner.py`

### The phone screenshots, and the four shots that could not be taken

Captured 2026-09-22 by hand from a Pixel 10a on Android 17, running the
release APK of `com.subnext.relay` built from `native-licences`. Not automated:
#7's `integration_test` plan still stands, and none of this replaces it.

| File | Screen |
|---|---|
| `1.png` | Library, Movies tab, three Plex titles |
| `2.png` | Player, landscape, controls over a decoded frame |
| `3.png` | Search, query "bunny", one result |
| `4.png` | Settings, Appearance: the five theme chips and the accent swatches |

Three details worth not rediscovering:

- **The device's native resolution is an illegal Play asset.** Play's rule is
  that the long side may not exceed twice the short side, and the Pixel's
  1080x2424 breaks it. Capture went through `adb shell wm size 1080x1920` with
  `wm density 420`, which renders natively at exactly 9:16 and needs no
  cropping. 1080x1920 is also the bar for large-format feature placement,
  which wants four or more at that size. Four is what there is, with no margin:
  losing one shot loses the eligibility.
- **`font_scale` was 1.3 on the device** and was set to 1.0 for capture, since
  the listing should show the layout most users see. SystemUI demo mode
  (`sysui_demo_allowed`) gives the clean 9:00 status bar. Every one of these
  was restored afterwards.
- **`adb shell input text` is not usable for screenshots.** It injects a
  synthetic keyboard event, after which Android draws a green focus border
  around the app and keeps drawing it until the process restarts. The search
  query was typed by tapping the on-screen keyboard instead. Taps do not
  trigger it.

**What could not be photographed**, all for reasons that outlive this session:

- **Series, and the season and episode detail screen.** The Plex account used
  reports `0 series`, so `ShowDetailScreen` has never been on camera. The
  full description claims browsing shows down to seasons and episodes, and
  that claim is still true, just unillustrated. Anyone with TV content on a
  Plex server can close this.
- **Privacy and data.** The card itself is the best argument the app has
  ("Off by default. Reports contain no library or account data. Subnext
  Player has no backend and no analytics"), but §12.1 puts it directly below
  Advanced sources, whose card reads "IPTV provider or playlist" with the
  subtitle "Adds Live TV and Xtream Codes logins", and directly above About,
  which repeats the IPTV sentence. Constraint 2 above bars both from a store
  screenshot, and no scroll position isolates the privacy card between them.
  Worth revisiting only if §12.1's section order changes.
- **Local & Network.** The capture device's media library is the owner's own
  camera roll and messaging videos. #7's "no real user data" rule rules it
  out, and staging openly licensed files on an emulator was considered and
  declined rather than ship a composed shot.
- **Onboarding and Add a source.** Both carry the §8.2 Advanced Sources
  disclosure in body copy. Correct in the app, barred from the listing.

**The console does not preserve upload order.** The four went up as `1.png`
to `4.png` in the order library, player, search, settings, and the listing
came back ordered settings, library, search, player. The first screenshot is
the one the store card and search results show, so the order has to be fixed
by dragging in the console after any upload. Re-uploading in a different order
is not a fix, because the order it lands in is not the order it was sent.

Two further notes on what is in frame. `4.png` shows the Plex server name
"Main", kept deliberately: it is generic, names no provider and identifies
nobody, which is what §1 is actually protecting against. And About was a
candidate until it rendered `Version 0.0.0 (1)`, which is what a local build
without CI's tag-derived build name shows; any future shot of that pane needs
`--build-name` set.


### The tablet screenshots, and why there are only two

Captured 2026-09-22 from the 10-inch emulator at `wm size 1440x2560` with
`wm density 320`, in dark mode to match the phone set. The console wants each
side between 1,080 and 7,680 px at 16:9 or 9:16 for this field, which
1440x2560 satisfies exactly; the emulator's own 2560x1600 is 16:10 and would
not. `1.png` is the library, `2.png` is search.

**Settings cannot be shot on a tablet at all.** 1440x2560 at 320 dpi is 720 dp
wide, which `RelayLayout.of` calls `tablet`: below the 1100 dp desktop
breakpoint, so no rail, but tall enough that the entire settings page fits on
one screen. Appearance, the Advanced sources card reading "IPTV provider or
playlist / Adds Live TV and Xtream Codes logins", the second server's real
name and `Version 0.0.0 (1)` are therefore all in frame together, and unlike
the phone there is no scroll position that separates them. Going wider does
not help: past 1100 dp the desktop rail lists "Advanced sources" as a
permanent nav label. Constraint 2 rules out every variant.

**Both shots look sparse, and that is a content problem rather than a layout
one.** Three movies on a 720 dp grid fill about a fifth of the height, and the
search result is a single poster. Adding more openly licensed titles to the
Plex library used for capture (Sintel, Cosmos Laundromat, Spring, Caminandes)
would fix the phone grid and these at the same time, and is the single highest
-value thing anyone can do before re-shooting.

Two capture notes specific to the emulator. It reports a hardware keyboard, so
the soft keyboard is suppressed and `adb shell input text` is the only way to
type, which triggers the same green focus border described above;
`settings put secure show_ime_with_hard_keyboard 1` brings the on-screen
keyboard back so the query can be tapped instead. And a screenshot taken too
soon after `am force-stop` catches the splash rather than the library, which
passes every dimension check and is nearly all black, so check what a capture
actually contains rather than only that it is the right size.
