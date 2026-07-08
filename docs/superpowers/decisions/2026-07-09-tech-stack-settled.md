# ADR: Joymify Tech Stack — Settled

**Date:** 2026-07-09
**Status:** Accepted (discussion 2026-07-08/09)
**Context:** Platform architecture spec approved 2026-07-05; Gate 0 passed 2026-07-06; `contracts-v0.1.0` shipped 2026-07-08. This ADR freezes the stack choices and records the workflow/asset/state decisions discussed after the spec, so they aren't lost in chat history.

<div class="callout info">
<strong>One-line:</strong> Flutter shell + embedded Unity 6000 client · Colyseus (realtime) + Nakama (durable) + Agones (allocation) server · generated-contracts boundary · hybrid assets (core embedded, growth via remote Addressables) · compose-first local dev.
</div>

## 1. The stack (settled)

| Layer | Choice | Status |
|---|---|---|
| Meta UI | **Flutter** (`joymify-app`) — auth, social, shop, lesson browser, parent dashboard | ✅ decided (spec §1) |
| Game render | **Unity 6000** embedded via `flutter_embed_unity` **1.3.1 pinned** (`joymify-unity`, extraction pending) | ✅ proven (Gate 0, physical iPad) |
| Realtime sim | **Colyseus** in `atlas-world-svc` — authoritative, in-memory, 1 match = 1 room = 1 pod | ✅ running |
| Durable meta | **Nakama** — auth, storage collections, wallet, social, IAP validation, TS runtime modules, admin console (:7351) | ✅ decided; ⚠️ **not yet in docker-compose** (only `migrate.sh` groundwork exists) |
| Allocation | **Agones** — Nakama requests a Colyseus pod per match | ✅ decided (prod concern) |
| Data | Postgres/CockroachDB behind Nakama · **MinIO local → S3+CDN prod** for content | ✅ decided |
| Contract | `@colyseus/schema` → generated C# → **UPM git-tag package** (`contracts-vX.Y.Z`), CI drift gate | ✅ **shipped v0.1.0** |
| Bridge | Thin JSON, documented in `bridge-messages.md`; one Unity view at a time | ✅ decided (spec §6) |

Naming stays as-is (`joymify-unity`, `joymify-app`) — rename considered and declined 2026-07-08.

## 2. State ownership (settled)

```mermaid
flowchart LR
    APP["📱 joymify-app<br/>meta UI"] -- "read/write via RPCs" --> NAK["🗄️ Nakama<br/>inventory · level · skills<br/>wallet · progression"]
    UNI["🎮 joymify-unity<br/>Colyseus client"] -- "realtime ws" --> COL["⚡ Colyseus room<br/>position · HP · cooldowns<br/>(in-memory, dies with pod)"]
    COL -- "match results<br/>SERVER-to-server only" --> NAK
    NAK --> PG[("Postgres")]
```

- **Session state** (position, HP, cooldowns, in-match location): Colyseus `GameState`, ephemeral.
- **Durable state** (inventory, level, skills, currency, unlocks, "last world visited"): Nakama storage/wallet.
- <mark>Only the Colyseus server writes durable state</mark> (match-end RPC). Clients have no write path to inventory/currency — this is the anti-cheat line.
- No new services: the imagined `game-app-manager-svc` **is Nakama**; asset upload is a CI step, not a runtime service.

## 3. Assets (settled direction)

<div class="callout warn">
<strong>Hybrid rule:</strong> needed in the first play session / core loop → <mark>embed in the binary</mark> (offline-safe, instant first launch). Everything post-launch — lesson packs, new worlds, seasonal — → <mark>remote Addressables catalog</mark> (MinIO/S3 + CDN), downloaded-ahead and cached. Content updates skip store review; rollback = repoint catalog.
</div>

- Packs versioned immutable (`content-pack-vX.Y.Z`); CI gates: JSON-schema validation, size/texture budget lint, headless smoke-load; Addressables keys treated as a contract (manifest diffed in CI).
- Tooling: Kenney/Synty + Mixamo + Blender (Unity) · **Rive** + `flutter_svg` + `flutter_gen` (Flutter).
- Git LFS from `joymify-unity`'s **first commit**; raw sources (.psd/.blend) out of repo; `ASSETS-LICENSES.md` ledger per pack.
- At launch, S3 plays no role — v1 embeds everything; remote catalog earns existence at first content update.

## 4. Local dev & e2e (settled)

- **Inner loop = docker-compose + native watch.** Server: `npm run dev:watch`/jest. Unity: editor Play Mode vs `ws://localhost:2567`. Flutter: simulator vs pinned export. Full e2e is local; Agones allocation is the only non-local path (identical join/sim code minus allocation).
- **Local k8s (kind/minikube + Agones): infra work only** — manifests, probes, fleet debugging (1–3 min loops vs 10–30 min against a real cluster). Never the daily rig.
- Device testing: injectable server URL (never hardcoded localhost) · Android emulator `10.0.2.2` · physical device via LAN IP, or **Tailscale MagicDNS / mDNS** for a stable hostname.

## 5. Workflow automation (proposed, sequenced)

1. **Gate 1 first** — wire `cube-6000` to `contracts-v0.1.0` **in place** (UPM git-URL needs no extraction); delete its hand-copied models; prove `game_room` join. Extraction to `joymify-unity` becomes mechanical afterwards.
2. **Auto-bump chain** — auto-tag contracts on green schema merge + `repository_dispatch` → auto-PR pin bumps in consumers. (Deferred until #1 creates a consumer.)
3. **Ship = push a tag** — GameCI builds `.aar`/`.xcframework` in CI, attaches to GitHub Release.
4. **Runtime contract handshake** — client sends contracts version at join; server flags mismatch (catches stale *deployed* clients; CI can't).
5. `make dev` day-start per repo · nightly N-bot soak asserting tick p95.

## 6. Known pending work

<div class="callout action">
<strong>Concrete next steps, in order:</strong>
<ol>
<li><strong>Gate 1</strong> — cube-6000 → contracts-v0.1.0 → room-join proof (§5.1).</li>
<li><strong>Nakama into docker-compose</strong> — nakama + database + console (:7351); <code>migrate.sh</code> already prepared. Needed when the first durable-state feature (inventory/progression) lands.</li>
<li><strong>Colyseus → Nakama persist seam</strong> — the match-end "grant rewards" server-to-server integration; own small spec when inventory becomes real.</li>
<li>Extraction of <code>joymify-unity</code> + export pipeline (after Gate 1).</li>
</ol>
</div>

Deferred unchanged from spec §11: edu content compiler, Nakama↔user-svc SSO reconciliation, web target, monetization, COPPA/Kids review (mandatory when edu content ships in-app).
