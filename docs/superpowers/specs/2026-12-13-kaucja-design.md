# Kaucja — design

Date: 2026-12-13 · Status: ready for approval · Working name: **Kaucja** (final name open, see §10)

## 1. Intent and why

Poland's deposit-return system for bottles and cans started in October 2025. A year in, the
system works but returning packaging is frustrating. In surveys from October 2026:

- 49% of users met a broken or full reverse vending machine
- 41% complained about queues
- 40% struggle to store empties at home
- 35% had correctly labelled items rejected
- 27% changed shop at least once because of returns

Sources: Spider's Web (Oct 2026), money.pl, Interia, GIOŚ complaint figures.

Existing apps answer *where* the machines are. One of them, "Butelkomat: Kaucja i Zwroty", maps
about 20k shops. None answers whether a machine **works right now**.

**Kaucja** answers that with neighbours' live reports, and helps when a shop refuses a return. It
also keeps a playful home counter of the deposit you are owed.

This is a portfolio app by the developer (wenubey). It must be:
- free
- ad-free
- built to a quality a real Polish user would keep on their phone

Accounts and a backend are allowed. The earlier portfolio rules of offline-only, no account and
open data only no longer apply.

## 2. Goals, non-goals, anti-goals

**Goals (v1.0)**

1. **See status before you walk.**
   - A map and a list of nearby return points.
   - Each point shows its current status: works, full or queue, broken, or unknown.
   - Each status shows how old it is and how many people confirmed it.
2. **Report in one tap.** When near a point, the user taps one of four statuses.
3. **Add a missing point.** A point that 2 different users confirm goes public.
4. **Home deposit counter (offline).**
   - Add plastic, can or glass.
   - See the total in zł.
   - Reset the counter with "Oddałem" ("I returned them").
5. **Optional deposit goal.** The user can set a target, e.g. 20 zł. The in-app celebration is
   specified in §6.
6. **Complaint helper.**
   - The user fills a short form about a shop that refused a return.
   - The app produces a Polish complaint text citing the rule that shops above 200 m² must
     accept returns.
   - The user copies it and opens the GIOŚ complaint channel.
   - The app never sends anything on the user's behalf.
7. **Languages and themes.** Polish and English; light and dark theme.

**Non-goals (v1.x, later):**
- barcode scan of rejected items (ML Kit)
- "best time to go" from aggregated reports
- push when a favourite machine works again
- home-screen widget
- email account with counter sync
- Ukrainian language

**Anti-goals** (failure even if it technically works):
- Anything that handles money or deposits. The app never touches payments.
- Ads, paid tiers, tracking SDKs, selling data.
- Storing a location history of users.
- Copy or visuals that look AI-generic ("AI slop"): stock gradients, glassmorphism, emoji as
  icons, generic dashboard look.
- One person able to flip a point's status alone, beyond the accepted reinstall loophole in
  §6.1.
- Pretending to be official, or misquoting the law in the complaint text.

## 3. Users and core flows

The primary user lives in a Polish city and returns packaging weekly with grocery shopping (77% of
users combine the two). The secondary user is anyone a shop has refused.

1. Open the app. Nearby points appear, the closest first, each with its status, age and
   confirmation count. Pick a working one and go.
2. At the machine, tap the point, then tap a status. A playful confirmation follows (§5) and the
   status updates for everyone.
3. At home, add empties to the jar as they pile up. The optional goal celebrates when it is
   reached. After returning, tap "Oddałem" to empty the jar.
4. A shop refuses a return. Open the complaint tab, fill the shop, date and what happened, then
   copy the text and open GIOŚ.

## 4. Constraints

- **Platforms.** Kotlin Multiplatform with Compose Multiplatform: Android first, iOS after.
- **Base project.** Reuse the Oddech project's setup:
  - `build-logic` convention plugins and the version catalog
  - GitHub Actions CI
  - tag-driven Play release
- **Architecture.**
  - MVVM with unidirectional data flow, one immutable `UiState` per screen via `StateFlow`
  - Koin
  - package-by-feature
- **Tests.** Every feature ships with unit tests: ViewModels, use cases and domain logic,
  including status aggregation and decay, the goal rule, and money arithmetic in grosze. UI tests
  cover key screens.
- **Accessibility.**
  - Status is never colour-only; it always has text and a face or shape too.
  - Touch targets are at least 44 dp.
  - Every animation honours the system reduce-motion setting.
- **Privacy.** Location is used only for "near me" queries and the report proximity check. It is
  never stored. Reports are tied to an anonymous user id. The Play Data safety form must match
  this.
- **Cost.** The free tiers (Supabase free plan, OSM tiles within usage policy or a free tile
  provider) must carry v1.0.
- **Workflow.**
  - GSD drives the phases.
  - Superpowers skills are used throughout: brainstorming, plans, TDD, verification and code
    review.
  - The UI/UX Pro Max rules are applied to every screen.
- **Authorship.** The developer is the author; commits carry no AI attribution.
- **Monthly contract PDF.** The deliverable rules from the Habits project apply to this app's
  code too:
  - `Twoj/generator/RULES.md`
  - 4 pages, no imports, no comments
  - only that month's own code

## 5. Visual direction: "Automacik" (chosen)

Mockup: `design-mockups/3-automacik.html` (directions 1, 2, 4 and 5 were rejected).

**Machines as characters.** Each return point is drawn as a small reverse vending machine with an
LED face. The face matches the status:

| Status | Face | Label | LED colour |
|---|---|---|---|
| works | smiling, blinking | DZIAŁA | green |
| full / queue | flat mouth | PEŁNY | amber |
| broken | X eyes, frown | AWARIA | red |
| unknown | sleeping, "z" floats | ŚPI? / brak danych | grey |

**Palette.**

| Role | Colour |
|---|---|
| Background (night navy) | #14213D |
| Surfaces | #1E2F55 |
| Text (chalk) | #F4F1EA |
| Accent (sun yellow) | #FFC93C |
| LED: works | #5BE37D |
| LED: full | #FFB020 |
| LED: broken | #FF5A4E |
| LED: unknown | #8C96AA |
| Machine body: works | #2E9E5B |
| Machine body: full | #D98A00 |
| Machine body: broken | #D23A30 |
| Machine body: unknown | #6A7488 |

A light theme must be designed in the same spirit; it is not in the mockup.

**Type.** Familjen Grotesk for UI text, VT323 for LED and display text. Both are bundled as
resources and not loaded at runtime.

**Signature motion.**

| Moment | Motion |
|---|---|
| Home screen opens | Machine cards slide in, staggered |
| Reporting a status | A bottle drops into the machine; the face changes; the machine bounces (works) or shakes (full, broken) |
| Adding to the counter | Coins spin into the jar and the LED total updates |
| Map | Pins pulse gently |

**Screens and navigation.** Three tabs in a bottom pill bar:

- **Automaty**
  - a horizontal rail of machine cards
  - a map below it
  - point detail as a full-height sheet
- **Słoik**: the jar counter and the goal
- **Skarga**: the complaint helper

The mockup's Polish copy is the starting point for strings.

## 6. Feature detail

### 6.1 Points and status

- **Point fields:**
  - id
  - name
  - chain (Biedronka, Lidl, Żabka, …)
  - address
  - location
  - kind: machine or manual counter
  - source: OSM or user
  - confirmations
- **Report:** point id, anonymous user id, status (`ok | full | broken | none`), created_at.
- **Computing status (decided by the developer: newest wins).** Status is derived from reports,
  never stored as truth.
  - Only reports from the last **2 hours** count. With none, status is *unknown*. This hard
    cutoff is the whole decay rule; older reports are not weighted down.
  - The **newest report's status wins**, even if older reports in the window disagree.
  - It shows with its age and the number of users who reported that same status after the last
    differing report ("Nie działa · 1 osoba · 5 min temu").
  - When earlier reports in the window disagree, a secondary line shows the previous status and
    its count ("wcześniej 2 osoby: działa").
  - Confirmations count distinct users only.
  - "none" (there is no machine here) reports, once 3 users agree, flag the point for review.
    They do not delete it.
- **Shown with every status:** its age ("6 min temu") and its count ("4 osoby").
- **Abuse limits:**
  - A report is accepted only if the device is within ~200 m of the point. The check is done
    server-side from coordinates sent with the report; the coordinates are not stored.
  - At most 1 report per user per point per 10 minutes.
  - Rate limits per anonymous user.
  - **Strength decided by the developer: lightweight for v1.0.** Proximity check plus per-user
    limits only; no Play Integrity or App Attest. Accepted risk: one determined person can
    reinstall to get a new anonymous id and pass the 2-user threshold. A wrong status costs a walk
    and expires within 2 hours. Play Integrity is the v1.1 fallback if abuse shows up. Reports
    from users who trip the limits are ignored in aggregation.
- **Near-me query:** the nearest N points within a radius, ordered by distance (PostGIS).

### 6.2 Add a missing point

The user drops a pin at their location with a chain and a kind. It stays private, shown only to
its proposer, until a second user confirms it on site. After that it is public.

### 6.3 Home counter (offline only)

- Values: plastic 0.50 zł, can 0.50 zł, reusable glass 1.00 zł. These must be confirmed against an
  official source before release (§10).
- Arithmetic is in integer grosze.
- The count, total and goal are kept on the device (SQLDelight) and never synced in v1.0.
- "Oddałem" empties the jar after a confirm step. v1.0 has no history.

### 6.4 Optional deposit goal (approved with the user)

- An "Ustaw cel" (set goal) control on the jar screen. With no goal, the screen behaves as
  without the feature.
- With a goal:
  - a goal line on the jar
  - progress text "12,50 / 20 zł"
  - the fill scales to the goal
- The add that reaches or passes the goal triggers a one-time in-app celebration:
  - Automacik bounces and smiles
  - coin and cap confetti bursts from the jar
  - a "Cel osiągnięty! 20 zł czeka na Ciebie" card shows
- Adding more above the goal does **not** celebrate again.
- "Oddałem" (reset) keeps the goal and re-arms the celebration.
- Editing or removing the goal is allowed. A new goal at or below the current total does not fire
  immediately; it fires on the next add.
- With reduce-motion on, a simple "goal reached" card replaces the confetti.
- No push notification, no backend, no permission. The goal and its "celebrated" flag are stored
  on the device with the counter.

### 6.5 Complaint helper

- **Form:** shop and address (prefilled when opened from a point), date, and what happened. The
  last is one of:
  - machine broken, staff refused manual return
  - return refused
  - voucher instead of cash
- **Output:** a Polish complaint text that the user can edit. It is copied to the clipboard and
  the official GIOŚ complaint page opens.
- **Legal citation.** The article and the GIOŚ channel must be verified (§10). Until then, the
  text states the 200 m² rule without an article number.

### 6.6 Account

- Anonymous sign-in on first launch, invisible to the user.
- No sign-up screen in v1.0.

## 7. Approaches considered

**Backend**

| Option | Assessment |
|---|---|
| **Supabase (chosen)** | Postgres with PostGIS makes "nearest points" a single indexed query. Row-level security lets a user write only their own reports. Anonymous auth is built in. `supabase-kt` supports KMP. The free tier fits v1.0. |
| Firebase | Firestore has no native geo queries (needs geohash workarounds). The KMP SDK is third-party (GitLive). Rejected. |
| Own server (Ktor + Postgres) | Full control, but hosting, auth and ops cost for a portfolio app. Rejected. |

**Map**

| Option | Assessment |
|---|---|
| **MapLibre with OSM-based tiles (chosen)** | No API key and no per-load cost; works on Android and iOS. |
| Google Maps | Needs a key and billing, Android-first. Rejected. |
| Static illustrated map (as in the mockup) | Charming but not usable at city scale. Kept only as style inspiration. |

**Seed data**

- **OSM import (chosen).** Supermarkets and convenience chains plus any tagged bottle-return
  machines are imported once by a script into Supabase, so the map is not empty on day one.
- Starting empty and relying only on users was rejected: there would be nothing to show at launch.

**Goal notification**

| Option | Assessment |
|---|---|
| In-app celebration only (chosen with the user) | The counter changes only when the user taps, so the user is already looking when the goal is crossed. |
| Push or local notification | Rejected by the user: no backend work, and it would duplicate what is already on screen. |

## 8. Decided by the developer in conversation

- Kaucja over the NFZ idea (NFZ dropped: the first-available-date data was removed in July 2026,
  and the government's central e-registration (CeR) already auto-registers patients).
- Free, no ads; accounts and backend allowed; KMP preferred.
- The Automacik visual direction.
- The optional goal with in-app confetti only, no backend.
- Status conflicts: the newest report wins, and the previous status is shown as a secondary line
  (§6.1).
- Abuse protection: lightweight for v1.0, Play Integrity deferred to v1.1 (§6.1).

## 8a. Calls made after the builder check (marked as Claude's call — developer may override)

- **Release scope.** v1.0 is released on **Android only**. Shared code (domain, data, ViewModels,
  UI) stays in KMP common source sets so iOS can follow. The map, location and other
  platform-specific parts sit behind `expect`/`actual` or interfaces. The desktop target from
  Oddech is dropped.
- **App id.** `com.wenubey.kaucja`, following the Oddech pattern (`com.wenubey.oddech`). The app id
  is neutral, so the store name can still change in phase 1 without changing the app id.
- **How fresh status is.** v1.0 does not use Realtime subscriptions. Status refreshes:
  - when the app opens or comes back to the foreground
  - on pull-to-refresh
  - right after the user's own report
  - on a gentle 2-minute timer while the Automaty tab is visible

  This keeps the free-tier connection count low.
- **Flagged and duplicate points.**
  - A point flagged "no machine here" stays visible with a "Może nie ma automatu" badge.
    It drops out of "only working" filters.
  - The developer reviews flags and spam or duplicate user points by hand in the Supabase
    dashboard. v1.0 has no admin screen.
  - A user-added point within 30 m of an existing point of the same chain is rejected as a
    duplicate.
- **Location denied.** The app never blocks.
  - The Automaty tab shows a city or street search, using the same no-Polish-characters-needed
    matching as Oddech, and the map opens on the last viewed area (Warszawa by default).
  - A small card explains that reporting needs location, because of the proximity check.
  - Browsing and the jar work without location.

## 9. Left to the builder

- Module split, following Oddech's `core/`, `feature/`, `shared/` and `build-logic` layout.
- SQL schema details, indexes, RLS policies, edge or RPC functions for status aggregation and the
  proximity check.
- The OSM import script: language, Overpass endpoint or extract source, and which chains to
  include. The public overpass-api.de instance refuses this developer's IP, so use another source,
  such as a Geofabrik extract.
- Tile provider choice within free terms, and attribution placement.
- Exact animation implementation in Compose. Prefer Compose vectors and animation APIs. Lottie, or
  any other new library, needs the developer's approval first.
- Phase breakdown. Suggested order:
  1. schema and seed
  2. read-only map and list
  3. reporting with anonymous auth
  4. counter, goal and complaint
  5. polish, store listing and release

## 10. Open questions to settle in phase 1

1. How many machines and shops OSM has for Poland. If few machines, shops seed the map and users
   confirm machines.
2. The exact statutory article for the 200 m² obligation, and the current GIOŚ complaint channel.
3. Official deposit amounts per packaging type.
4. Final app name: "Butelkomat" is taken and "Kaucja" alone may be weak as a brand.

## 11. Amendments after project research (2026-12-13, decided by the developer)

These override the earlier sections where they conflict.

1. **Positioning (§1).** Butelkomat and Botlo already show crowd status, and Butelkomat needs a
   Google login to report. Kaucja's difference is:
   - an *honest* status: age, count of distinct people, 2-hour expiry, the "wcześniej" line
   - reporting with no account, checked against the user's location
   - the jar
   - the complaint helper
2. **Where the status rule lives (§6.1).** The rule is written once in Kotlin: `StatusRule` in
   `:core:domain`, test-first, owned by the developer.
   - The server returns the raw reports from the last 2 hours, with per-response reporter numbers
     instead of user ids. Users who tripped the abuse limits are already filtered out.
   - The client derives newest-wins, the count, the earlier line and the expiry.
   - There is no SQL copy. The "only working" filter is applied on the client.
3. **"none" reports (§6.1).** "No machine here" is a flag stored in its own table, not a status
   report.
4. **Confirming a point (§6.2).** A private suggestion goes public when a second user adds the same
   chain within 30 m of it.
5. **Complaint helper (§6.5).** It routes to the **WIOŚ of the shop's voivodeship** (16
   inspectorates, each point stores its voivodeship), not to a single GIOŚ page.
   - **Pre-check questions:** is the shop over 200 m² (yes / no / don't know), and which packaging
     was refused?
   - **Small shops:** shops of 200 m² or less must still take back reusable glass
     (art. 44 ust. 1 pkt 2).
   - **Reasons:**
     - machine broken and staff refused manual return
     - return refused
     - voucher instead of cash
     - **receipt demanded** (none is needed: art. 40g ust. 1 pkt 4)
   - **Citation:** art. 44 ust. 2 of the Act of 13 June 2013 (Dz. U. z 2026 r. poz. 619). The
     cash rule is shown as ministry (MKiŚ) guidance, without an article number.
   - **Disclaimer:** "Not a government app."
   - **Sending:** the app copies the text and opens the WIOŚ page or a `mailto:` link. It never
     sends anything itself.
6. **Additions to v1.0:**
   - chain filter
   - "navigate" hand-off through a `geo:` intent
   - a "your rights here" card on broken or full points
   - a quiet last-known hint on unknown points ("ostatnio: działał · 5 godz. temu"); the 2-hour
     rule is unchanged
   - a foreground "Jesteś przy … — jak automat?" prompt when the user is near a point
7. **Deposit amounts verified** (Dz.U. 2024 poz. 1046):
   - plastic up to 3 l: 0,50 zł
   - can up to 1 l: 0,50 zł
   - reusable glass up to 1.5 l: 1,00 zł

   Packaging types are kept as data.
8. **Privacy hardening.**
   - No client read access to raw report rows.
   - A retention job anonymises or deletes old reports.
   - Coordinates are sent only in POST bodies.
   - Precise location is requested at report time.
