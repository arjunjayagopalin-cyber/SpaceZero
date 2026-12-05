# SpaceZero

A native, local-first macOS command center for real space science. SpaceZero pulls keyless public
feeds from NASA, NOAA, JPL, arXiv, ESA, ESO, the LIGO–Virgo–KAGRA collaboration and others into a
single intelligence stream, then ranks and explains every record with deterministic rules — no
accounts, API keys, telemetry or AI models.

![SpaceZero overview](Snapshots/overview.png)

## Requirements

- macOS 14 or newer (developed on macOS 27)
- Swift 6 toolchain / Xcode command-line tools
- Network access for live data; the archive works offline

## Run it

```bash
swift build                 # compile
swift test                  # 39 unit tests
swift run SpaceZero         # run from the terminal
```

For notifications, the menu-bar companion and a real app bundle:

```bash
Scripts/build-app.sh
open dist/SpaceZero.dmg   # drag SpaceZero to Applications
```

`build-app.sh` produces an ad-hoc-signed, sandboxed `SpaceZero.dmg` and `SpaceZero.zip`, each
containing a strict-verified `SpaceZero.app`. The app is not notarised: on first launch use **right-click → Open**, or
**System Settings → Privacy & Security → Open Anyway**. Redistribution to other Macs is blocked by
Gatekeeper until a paid Developer ID is available.

## What is in the MVP

| Surface | What it does |
|---|---|
| **Overview** | Status strip (Kp, closest approach, next launch, black-hole papers, research), featured discovery, live orbital map, recent intelligence, watchlist, source health |
| **Live Feed** | Unified stream with epistemic filters, source/secondary labels, priority ranking and reader inspector |
| **Alerts** | Threshold-breach rules, in-app alert stream, per-domain notification toggles, quiet hours, launch lead time |
| **Black Holes** | Measured black holes, derived shadow diameters, GW superevents, black-hole preprint desk |
| **Space Threats** | Close approaches, Sentry risk, Scout candidates, fireballs, Kp/X-ray/proton charts |
| **Missions** | Launch countdowns, current status labels, mission reference cards |
| **Research** | arXiv stream, topic filters, research pulse, category distribution, confirmed-exoplanet KPI |
| **Watchlist** | Saved objects, launches, papers and free-text watch topics |
| **Sources** | Per-source health, record counts, latency, 7-day uptime, cadence, endpoint and licence |
| **Archive & Settings** | FTS5 archive search, JSON export, retention, login item, adaptive monitoring, reduced motion |

The app is a menu-bar resident. Closing the last window leaves monitoring alive; the menu-bar
popover shows unseen alerts, the next launch, the latest threat and a sync shortcut. A login item can
be enabled from Settings.

## Data sources

All endpoints are free and keyless. Every record stores its source, publication time, fetch time and
payload hash. Aggregators are marked **secondary** in the reader.

| Source | Powers | Cadence |
|---|---|---|
| JPL CAD | Close approaches (AU → lunar distances) | 60 min |
| JPL Sentry | Impact risk / Palermo / Torino | 6 h |
| JPL Scout | Newly discovered objects, MOID | 30 min |
| JPL Fireball | Atmospheric impact reports | 6 h |
| JPL SBDB | Osculating elements for the orbital map | 6 h |
| NOAA SWPC (Kp, solar wind, X-ray, R/S/G scales, alerts, protons) | Space weather and radiation storms | 5–10 min |
| arXiv (`astro-ph.HE/GA/EP/CO`, plus black-hole query) | Research stream and black-hole desk | 60 min |
| NASA newsroom | Agency news and APOD | 30 min |
| ESA newsroom | European mission and science news | 30 min |
| ESO newsroom | Observatory releases | 30 min |
| SNAPI v4 | Multi-outlet coverage (secondary) | 30 min |
| Launch Library 2 (`2.3.0`) | Launches, providers, pads, missions | 30 min |
| GraceDB `Production` superevents | Black-hole mergers; `MDC` simulations excluded | 15 min |
| NASA Exoplanet Archive TAP (`pscomppars`) | Confirmed-planet count | 6 h |
| Crossref | DOI + citation enrichment | On demand |
| NASA Images | Detail-pane imagery | On demand |

Deliberately excluded because they require keys, are metered, or are dead: `api.nasa.gov`, NASA ADS,
Space-Track, OpenAlex, the retired ESA RSS URL, GCN RSS, Chandra RSS, and the ISRO/JAXA/CSA feeds that
return 404. NASA topic feeds are not used because they collapse into one global ten-item feed.

## Architecture

- **SwiftUI with modern concurrency**, an `@MainActor` observable store and actors for services. The
  package stays on Swift tools 5.9; moving to Swift 6 language mode with strict concurrency checking
  is deliberate v2 work, not a shipped claim.
- **`SpaceZeroKit`** holds models, ingest, analysis, persistence and views; the `SpaceZero` executable
  is a thin app shell. A separate `SpaceZeroSnapshot` executable renders the screens to
  `Snapshots/` without opening a visible window.
- **SQLite + FTS5** via the system `libsqlite3` (no extra database dependency). WAL mode,
  parameterised statements, a sanitised BM25 FTS query, a `fetch_log` uptime ledger and a persisted
  90-day hot archive. JSON snapshots stored in the same database make cold starts instant
  and offline reads possible.
- **Ingest** has one fetch path per source, behind a request gate: arXiv 1 request / 3 s, Launch
  Library 15 / h, JPL single-flight, GraceDB 2 s spacing. URLSession's protocol cache provides
  conditional revalidation; failures use exponential backoff with jitter, a circuit breaker after
  five consecutive failures, and a six-hour park for 4xx contract failures. `429 Retry-After` is
  honoured.
- **Scheduling** wakes once a minute and asks each source whether its cadence is due. The per-source
  status (last attempt, next attempt, failures, uptime) survives relaunch. `NWPathMonitor` pauses
  polling when offline and refreshes on reconnect; wake notifications trigger a catch-up.
- **Intelligence** is deterministic: HTML is stripped, text is tokenised, a ~300-phrase gazetteer
  trie extracts entities and evidence, arXiv categories map to domains, each source carries a prior,
  and priority is `significance × trust × recency × novelty` with hard triggers. Near-duplicate
  stories are merged by canonical URL and a 64-bit SimHash (Hamming ≤ 3, 72-hour window), retaining
  every outlet. The reader explains the decision in **Why this ranks here**.
- **Curation overrides** are stored in `item_overrides`; re-tag an item from the inspector and the
  choice survives refreshes and relaunches.
- **Alerts** cover close approach < 0.05 AU with H ≤ 22, Sentry impact probability > 1e-4, Scout
  MOID < 0.01 AU, Kp ≥ 5, M5+/X flares, ≥ 10 pfu protons, Earth-directed CMEs, new production GW
  events, launch lead time and watched-topic matches. Notifications are grouped by
  domain, deduplicated by alert id, gated by quiet hours and per-domain toggles, and route back to
  the related item. Each rule family is capped so one feed cannot crowd the centre; Sentry shows its
  six highest impact probabilities plus a count rollup, and notifications are interleaved across
  domains rather than taking the first six severity-sorted rows.
- **Security** is local-only: no credentials, analytics, third-party SDKs or HTML rendering. Links
  open through `NSWorkspace` after an `http(s)` check. The release bundle is App Sandboxed with the
  network-client entitlement and built with the hardened runtime. Everything is ad-hoc signed.
  On the first launch of the sandboxed build, the app copies a pre-sandbox archive from
  `~/Library/Application Support/SpaceZero` into its container; the temporary entitlement used for
  that one read is scoped to that directory and is read-only.

## Verification

```bash
swift build
swift test
```

The test suite covers the SQLite/FTS archive and command-palette search, curation overrides,
gazetteer classification, scoring decay, dedupe/provenance merging, the H ≤ 22 / M5+ / Sentry
impact-probability alert boundaries, Sentry rollup caps, cross-domain notification selection, stable
alert first-seen times, GraceDB timestamps, quiet hours, source descriptors and the astronomy helpers. A live render pass can be regenerated with:

```bash
swift run SpaceZeroSnapshot
```

That command performs a real refresh of every enabled source, prints each source's status and writes
the full-size screens to `Snapshots/`. For a fast live check without rendering the screens, use
`swift run SpaceZeroSnapshot --smoke`. A full run against all 20 feeds is the manual live-smoke test;
it is not part of `swift test` so the suite stays fast and deterministic.

## Deliberate MVP boundaries

The approved plan describes a 13-table normalized store and GRDB. The existing codebase already had a
raw-SQLite archive, so the MVP keeps that layer and stores typed source payloads as JSON snapshots in
the same database, alongside `items`, cached alert state, `watchlist`, `item_overrides` and the
`fetch_log` uptime ledger. A full normalized schema (entities, NEO approaches, weather events,
launches, GW events) and GRDB migrations are v2 work; no feature in this MVP depends on them. The
Swift tools version remains 5.9 while the app uses modern concurrency throughout; moving the package
to Swift 6 language mode is also deferred to avoid a broad mechanical refactor.

## Known limitations

- **Ad-hoc builds may be refused notification permission** (the `UNErrorDomain 1` issue). The app
  degrades to the in-app alert stream and menu-bar badge; a Developer ID build removes this caveat.
- **No notarisation.** Local use works; distribution requires a paid Apple Developer account.
- **Polling only.** The latency floor is the source cadence; there is no push webhook or socket.
- **Launch status-change alerts are not implemented.** The launch rule is lead-time based; the
  Missions surface shows each provider's current status label, but SpaceZero does not yet diff status
  transitions into an alert.
- **Heuristic classification** can still be wrong. Confidence, the evidence trail and manual
  overrides are the mitigation.
- **Free-tier volatility.** A retired endpoint parks itself for six hours (4xx) and surfaces the HTTP
  status in Sources; it never silently fabricates data. GraceDB `MDC` simulations are excluded at the
  query boundary.
- **arXiv announces in batches**, so “papers · 24 h” can legitimately be zero between announcements.
  “Papers in feed” is the stable count.
- **Exoplanet count** uses `pscomppars` (confirmed planets), not the raw `ps` parameter table.

## Repository map

```
Sources/SpaceZero/              App shell, WindowGroup, MenuBarExtra, notification delegate
Sources/SpaceZeroKit/Models/    Domain models, catalogue, deterministic intelligence, alert rules
Sources/SpaceZeroKit/Services/  Source adapters, parsers, SQLite archive, notifications, login item
Sources/SpaceZeroKit/Store/     Observable app state, refresh pipeline, derivations, persistence
Sources/SpaceZeroKit/Views/     SwiftUI surfaces and design system
Sources/SpaceZeroKit/Design/    Colours, type, glass materials, reusable components
Sources/SpaceZeroSnapshot/      Headless render harness (real refresh → PNGs)
Tests/SpaceZeroKitTests/        Unit and integration tests
Scripts/build-app.sh            Sandboxed, hardened-runtime, ad-hoc DMG/ZIP packaging
```

## Data and attribution

SpaceZero displays metadata and short excerpts only and always links to the original publisher.
NASA and NOAA data are public domain; ESA, ESO, arXiv, SNAPI, Launch Library 2 and GraceDB retain
their own terms and licences, shown next to each source in **Sources**. The built-in black-hole and
mission catalogues cite the issuing observatory or agency.
