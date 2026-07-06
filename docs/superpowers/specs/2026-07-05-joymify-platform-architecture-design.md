# Joymify Platform Architecture — Game-First, Education-as-Content

**Date:** 2026-07-05
**Status:** Approved (brainstorm 2026-07-05)
**Scope:** Cross-repo platform architecture: `atlas-world-svc`, `joymify-app`, new `joymify-unity`

<div class="callout info">
<strong>One-line summary:</strong> One product (the Joymify game app), one engine (Unity 6000 embedded in Flutter), one server stack (Colyseus + Nakama). Education is <mark>content the engine loads</mark>, never a second codebase — that single invariant eliminates the double-maintenance risk.
</div>

## 1. Context & decisions

The original question: build a game **and** an education platform that share assets and an engine — and is Unity-scene-inside-Flutter the right multiplatform (iOS + Android) call?

Decisions made during brainstorming:

| Question | Decision |
|---|---|
| Shape of edu experience | Game-like interactive lessons + mini-games, not video/quiz e-learning |
| Multiplayer for edu | Yes — realtime multiplayer learning uses the same Colyseus sim |
| Which edu product | **New** product; `sapient-lab` repo is curriculum **reference material** only |
| Packaging | **Game first; edu content ships inside the same app later.** One store listing |
| Meta-layer size | **Heavy** — auth, profiles, social, shop/IAP, parent dashboard, lesson browser |
| Unity + Flutter verdict | **Yes** — heavy meta-layer justifies Flutter; embed tax mitigated by workflow (§7) |
| Structure | **Approach A: multi-repo with contract pipeline** (monorepo and pure-Unity rejected — §8) |
| Unity project | Extract `joymify-app/unity/cube-6000` → new `joymify-unity` repo; empty `joy-board` retired |

**Current state (verified 2026-07-05):** the Unity project already lives *inside* `joymify-app` at `unity/cube-6000/`, and already contains an AtlasWorld Colyseus client (`Assets/Scripts/AtlasWorld/Client/` — `AtlasWorldGameManager.cs`, `AtlasWorldModels.cs`, …). So Gate 1 (§9) is partially underway, and `AtlasWorldModels.cs` is exactly the hand-maintained model file the contract pipeline (§4) exists to replace.

## 2. System overview

```mermaid
flowchart LR
    subgraph app["joymify-app (Flutter)"]
        meta["Meta-layer\nauth · profiles · social\nshop · lesson browser\nparent dashboard"]
        subgraph unity["Unity view (flutter_embed_unity)"]
            game["Gameplay +\ninteractive lessons"]
            colyclient["Colyseus C# client"]
            packs["Content packs\n(Addressables + JSON)"]
        end
        meta <-- "thin JSON bridge" --> unity
    end
    colyclient <-- "realtime ws" --> sim["atlas-world-svc\nColyseus sim (authoritative)"]
    meta <-- "auth / social / meta" --> nakama["Nakama (+ Agones)"]
    sim --- nakama
```

Ownership boundaries:

- **Flutter owns the meta-layer.** All scrolling-UI product surface: onboarding, accounts, social, commerce, content browsing, parent dashboard.
- **Unity owns everything rendered.** Gameplay, interactive lessons, mini-games. It is the only place the Colyseus client lives.
- **The server owns all truth.** The existing server-authoritative rule extends unchanged to education: a quiz answer is an input intent like a move vector; scoring/progress mutation is server-side.
- **Flutter never talks to Colyseus.** Flutter ↔ Nakama/user-svc for meta; Flutter ↔ Unity via bridge; Unity ↔ Colyseus for realtime.

## 3. Repos

| Repo | Role | Status |
|---|---|---|
| `atlas-world-svc` | Colyseus sim + Nakama compose + **schema source of truth** | exists |
| `joymify-unity` | Unity 6000 client: gameplay, lesson runtime, content pipeline. Exports `unityLibrary` (`.aar` / `.xcframework`) | **new** — extract from `joymify-app/unity/cube-6000` |
| `joymify-app` | Flutter shell; consumes **pinned** Unity export artifact | exists; sheds its embedded `unity/` dir after extraction |
| `sapient-lab` | Curriculum reference; later compiles to content data | exists, unchanged |
| `joy-board` | Empty (8 KB, `.idea/` only) | retire |

## 4. Contract pipeline (one-way, generated)

```mermaid
flowchart LR
    schemas["atlas-world-svc\nsrc/schemas (@colyseus/schema)"] -->|codegen| gen["generated C#\n(colyseus-server/generated/csharp)"]
    gen -->|"publish as UPM package\ntag: contracts-vX.Y.Z"| upm["git-URL UPM package"]
    upm -->|"pinned dependency"| unity["joymify-unity"]
```

- Unity **never hand-writes** network models. A schema change is: change server → regen → tag → Unity bumps the package version. The existing hand-maintained `AtlasWorldModels.cs` is replaced by this package.
- The existing `colyseus-server/generated/csharp/` output becomes the package source; publishing is a git tag + UPM `package.json`, no registry needed.
- **Bridge messages** (Flutter ↔ Unity JSON) start as a single documented `bridge-messages.md` with typed serializers on both sides; promote to generated contracts only if they grow past ~a dozen message types.

## 5. Education = content, never code

The engine defines **capability types**; lessons are **data**:

- **Capability types (engine code, in `joymify-unity`):** world, mini-game template, quiz interaction, dialogue.
- **Lessons (content):** Addressables bundles (art, prefabs configured per template) + JSON config (curriculum metadata, progression rules).

<div class="callout warn">
<strong>Invariant:</strong> adding a lesson requires <mark>zero engine PRs</mark>. If a lesson needs an engine change, that change is a new/extended capability type shipped separately, then the lesson stays pure content. This is the guard against the two-codebase future.
</div>

First edu milestone (later, not in initial scope): one "lesson world" template + N content packs compiled from `sapient-lab` curriculum data.

## 6. Flutter ↔ Unity bridge invariants

- **Thin JSON messages only.** Commands in: `loadWorld`, `startLesson`, … Events out: `sessionEnded`, `progress`, `requestPurchase`, …
- **No game-state mirroring** into Flutter beyond what UI must display.
- **One Unity view at a time** (`flutter_embed_unity` limitation). App navigation is designed around enter-game / leave-game transitions — never side-by-side or multiple Unity views.

## 7. Workflow

- **Dev loop:** Unity development in `joymify-unity` uses in-editor Play Mode against a local `atlas-world-svc` (existing docker-compose). Flutter development uses the last pinned Unity export — **Flutter work never requires Unity installed**.
- **Export pipeline:** one script in `joymify-unity` (`export.sh android|ios`) produces `.aar` / `.xcframework`, published as a tagged GitHub Release artifact (e.g. `unity-export-v0.4.2`). `joymify-app` pins the tag; upgrading = one-line PR.
- **Branching:** trunk-based, short-lived `feature/`/`fix/`/`docs/` branches, squash-merge only — per existing workspace rules. `atlas-world-svc` stays on ps-release-workflow.
- **CI:**
  - `atlas-world-svc` — existing (typecheck + prettier + jest).
  - `joymify-unity` — export smoke build via GameCI (Unity license in CI secrets).
  - `joymify-app` — `flutter analyze` + tests + Android build against the pinned artifact.
- **Upgrades:** Unity or Flutter version bumps happen on a branch in the affected repo, validated by the export smoke + app build before merge. Never upgrade both in one change.

## 8. Approaches considered

| Approach | Verdict | Why |
|---|---|---|
| **A. Multi-repo + contract pipeline** | **Chosen** | Keeps working repos; boundaries match team reality (solo dev, different toolchains); contract pipeline handles the only real coordination cost |
| B. Monorepo | Rejected for now | Unity size (LFS), entangled CI, migration cost — solves a drift problem we don't have yet. Note the *current* unity-inside-flutter-repo layout is a de-facto monorepo whose pain (exports committed next to app code, mixed diffs) motivates the extraction |
| C. Pure Unity (drop Flutter) | Rejected | Heavy meta-layer (dashboard, shop, browser) is slow and worse in Unity UI, permanently. Embed tax is cheaper than that |

## 9. Risks & gates (ordered)

1. <mark>**Gate 0 — iOS embed end-to-end. ✅ PASSED 2026-07-06.**</mark> Unity 6000.0.46f1 embedded in Flutter, running on a physical iPad (Mont iPad mini, iOS 18.7.8), bridge verified **both directions** (`ChangeColor→green` Flutter→Unity; `color_changed_to_green` + `scene_loaded` Unity→Flutter). Built from a fully **headless** Unity iOS export. **Go/no-go for the entire architecture → GO.**
   - **Correction to earlier §9.1 assumption:** the `flutter_embed_unity_2022_3_ios` package name was never the risk — it is Unity-6000-compatible by design. And on the pinned **1.3.1** stack, **no manual UnityFramework "Embed & Sign" step is needed** (the plugin handles iOS linking; that manual step is a 2.0.0-era requirement). The real gate work turned out to be: (a) finishing the headless iOS exporter (the FlutterEmbed batch tooling only wired Android — added `PreCheckIos`/`ExportIOSDirect`, scenes, iOS IL2CPP), and (b) iOS code-signing setup on the machine.
   - **Post-Gate-0 follow-ups (NOT blockers, tracked separately):** (i) demo renders **magenta** — a custom SRP render-pipeline asset is referenced in `GraphicsSettings` while no URP package is in `Packages/manifest.json`, so shaders don't resolve; (ii) **Unity canvas doesn't receive touch** — `flutter_embed_unity` iOS gesture forwarding; (iii) `NullReferenceException` in `Cube.CubeController.Start()` — demo script bug. All three are demo-content/input polish, independent of the embed architecture.
2. **Gate 1 — Colyseus C# client in Unity** joins `game_room` on local `atlas-world-svc` and moves an entity, using the **contracts UPM package** (not hand-written models). Client code already exists in `unity/cube-6000`; the gate is proving it against the generated contracts.
3. **Embed upgrade tax** — every Unity/Flutter release can break the bridge. Mitigated by pinned artifacts + upgrade-on-a-branch policy (§7).
4. **Kids/COPPA & store policy** — consciously deferred: the game ships first. <strong>When edu content lands in the same app, an Apple Kids Category / Google Families / COPPA review becomes mandatory before release.</strong> It may constrain ads, IAP flows, and data collection app-wide. Flagged here so it is not forgotten.

## 10. Testing

- **Server:** existing jest suite (~55 files) continues to gate combat/sim changes.
- **Unity:** EditMode tests for bridge message serialization + content-pack loading; PlayMode smoke test for room join.
- **Flutter:** widget tests for meta screens; one integration test faking the Unity channel to exercise the bridge contract.

## 11. Out of scope (this spec)

- Edu content production pipeline details (curriculum → content pack compiler) — own spec when the edu milestone starts.
- Nakama ↔ user-svc SSO integration specifics.
- Web platform target.
- Monetization/IAP design.

## 12. Immediate next steps

1. **Gate 0:** finish the iOS embed in `joymify-app` (build + run on device + bridge round-trip).
2. **Gate 1:** publish contracts UPM package from `atlas-world-svc`; extract `unity/cube-6000` → `joymify-unity`; prove room join against generated contracts.
3. Export pipeline script + first pinned artifact consumed by `joymify-app`.
