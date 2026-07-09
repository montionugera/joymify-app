# Contracts UPM Package — Generated C# Schema Models for Unity

**Date:** 2026-07-07
**Status:** Draft — awaiting user review
**Scope:** `atlas-world-svc` (codegen + package); consumed later by `joymify-unity`
**Parent:** `2026-07-05-joymify-platform-architecture-design.md` §4 (Contract pipeline)

<div class="callout danger">
<strong>The problem, verified 2026-07-07:</strong> <code>colyseus-server/generated/csharp/</code> is <mark>not actually generated</mark> — it is hand-maintained, ~7 months stale, and has <strong>index-breaking drift</strong> (C# <code>GameState</code> is missing <code>npcs</code> and <code>zoneEffects</code>, shifting every later field index → would break Colyseus binary decoding at runtime). The <code>client:csharp</code> npm script is a no-op <code>echo</code>. This spec establishes <em>real</em> codegen so drift becomes impossible, then packages the output as a versioned Unity UPM package.
</div>

## 1. Goal

Replace hand-maintained, drifted C# with an **automated, single-source-of-truth pipeline**: `src/schemas/*.ts` → `schema-codegen` → generated C# → versioned Unity UPM package consumed by `joymify-unity` via git URL + tag. Drift becomes structurally impossible (CI regenerates and fails on any diff).

## 2. Decisions (locked during brainstorm 2026-07-07)

| Decision | Choice |
|---|---|
| Codegen | Official `@colyseus/schema` **`schema-codegen`** CLI (not custom, not hand-maintained). Verified it runs. |
| Package scope | **Models only.** Package contains 100% generated schema models. Runtime (WebSocket/client) comes from the **official Colyseus Unity SDK** as a separate dependency. No hand-written code in the package. |
| Location | In `atlas-world-svc`; consumed via **git-URL UPM** (subfolder path), pinned by tag `contracts-vX.Y.Z`. |
| Versioning | Manual semver bump on schema change → git tag `contracts-vX.Y.Z`. |
| Drift guard | CI job regenerates and fails if committed output differs from fresh generation. |

## 3. Verification already done (2026-07-07)

`schema-codegen` was run against the real schemas. Results:

<div class="callout success">
<strong>Works on 10 of 13 files.</strong> <code>schema-codegen src/schemas/WorldObject.ts --output … --csharp --namespace AtlasWorld.Schema</code> → <code>generated: WorldObject.cs</code>. Standard v3 <code>@type('string')</code> decorator style parses fine.
</div>

<div class="callout warn">
<strong>3 files crash the parser</strong> — <code>GameState.ts</code>, <code>Mob.ts</code>, <code>NPC.ts</code> → <code>TypeError: Cannot read properties of undefined (reading 'escapedText')</code> in <code>@colyseus/schema/lib/codegen/parser.js</code>. <code>PlayerInput.ts</code> generates nothing (plain message class, no <code>@type</code> — expected).
</div>

<div class="callout danger">
<strong>Root cause — CONFIRMED 2026-07-07 (deeper than "3 buggy files"):</strong> <code>schema-codegen</code> recursively parses the <em>entire import graph</em>. The three crashing schema classes import server <strong>runtime/logic modules</strong> (<code>Mob</code>→<code>EventBus</code>, <code>BattleManager</code>, <code>MobCombatSystem</code>, …), and <mark>those runtime files</mark> are what crash the parser — verified by running <code>schema-codegen</code> directly on each: <code>events/EventBus.ts</code>, <code>modules/BattleManager.ts</code>, <code>systems/MobCombatSystem.ts</code> all throw the same <code>escapedText</code> error, while isolated field/method/interface/inline-type constructs all parse cleanly. So the schema <em>data</em> classes are <strong>entangled with server <em>logic</em> via imports</strong>. Making codegen work requires decoupling data from logic for the codegen source — a decision with live-game blast radius, <strong>pending user choice</strong> (preprocess/isolate for codegen only [lowest risk] · lean base classes · full decouple). The plan is blocked on this decision. The <code>WorldLife.battleStatuses</code> <code>@type({ map: X })</code> map parses fine — maps are not the issue.
</div>

## 4. Target package structure

Rewrite `colyseus-server/generated/csharp/` into a clean UPM package:

```
colyseus-server/generated/csharp/        (git-URL UPM root)
├── package.json                 UPM manifest — name com.atlasworld.contracts, clean (drop duplicate "unity" key)
├── AtlasWorld.Contracts.asmdef  assembly definition (currently MISSING — required for UPM)
├── Runtime/
│   └── *.cs                     100% schema-codegen output, namespace AtlasWorld.Schema
├── CHANGELOG.md                 version history, tied to contracts-vX.Y.Z tags
└── README.md                    single install/usage doc (replaces the 7 redundant READMEs)
```

**Removed** (do not belong in a Unity UPM package): `AtlasWorld.Client.csproj` (net6.0 NuGet — a different distribution model), the committed `obj/` build artifacts, the hand-written runtime helpers (`AtlasWorldClient.cs`, `AtlasWorldUnityClient.cs`, `AtlasWorldGameManager.cs`, `SimpleUnityExample.cs`, `SimpleWebSocketClient.cs`), the stale hand-written `AtlasWorldModels.cs`, redundant docs, `.DS_Store`.

## 5. Codegen wiring

```mermaid
flowchart LR
    SCH["🧬 src/schemas/*.ts<br/>@colyseus/schema (source of truth)"] --> GEN["⚙️ npm run client:csharp<br/>schema-codegen --csharp"]
    GEN --> OUT["📁 generated/csharp/Runtime/*.cs"]
    OUT --> TAG["🏷️ git tag contracts-vX.Y.Z"]
    TAG --> UNI["🎮 joymify-unity<br/>UPM git-URL, pinned"]
    OUT -.->|CI regenerate + git diff| GATE["🛡️ drift check<br/>fail on diff"]
```

- Replace the `echo` `client:csharp` script with a real invocation: `schema-codegen` over the schema set, `--csharp --namespace AtlasWorld.Schema --output generated/csharp/Runtime`.
- Add a CI job: run the same command into a temp dir, `git diff --exit-code` against committed `Runtime/` → **red on drift**.

## 6. Consumer contract (joymify-unity, later)

`Packages/manifest.json`:
```json
"com.atlasworld.contracts": "https://github.com/montionugera/atlas-world-svc.git?path=colyseus-server/generated/csharp#contracts-v0.1.0"
```
Plus the official Colyseus Unity SDK dependency for the runtime. Actually consuming this (Gate 1 room join) is a **separate plan**, not this spec.

## 7. Version & runtime compatibility

- `@colyseus/schema` server version: **`^3.0.0`**; `colyseus ^0.16.4`.
- <strong>Open risk to resolve in the plan:</strong> the Colyseus Unity SDK version pinned by the package must be wire-compatible with `@colyseus/schema` v3. The stale `.csproj` pinned `Colyseus 0.16.4` NuGet — must confirm the correct Unity SDK version for v3 and document it in the package README.

## 8. Known bug to resolve

**Duplicate `WorldObject` class:** defined in *both* `src/schemas/WorldObject.ts` and `src/schemas/Entity.ts` with identical fields. This is a latent server bug and confuses codegen (two classes, same name). The plan resolves it (pick one, delete the other, fix imports) — a small, verified server change gated by the jest suite.

## 9. Testing — unified `test_all.sh`-style runner

Modeled on `quant/scripts/test_all.sh`: one orchestrator script runs every check, captures each exit code, prints a ✅/❌ summary, and exits non-zero if any fail. It is the **single entry point** for both local dev and CI (CI just calls the script).

**`colyseus-server/scripts/test_contracts.sh`** (also exposed as npm `test:contracts`) runs, in order:

| # | Check | Pass condition |
|---|---|---|
| 1 | **Codegen runs** | `schema-codegen` over all schemas exits 0 and writes `Runtime/*.cs` (incl. the 3 currently-crashing files once fixed) |
| 2 | **Drift check** | regenerate into a temp dir, `git diff --exit-code` vs committed `Runtime/` → fail on any diff |
| 3 | **Smoke assertions** | drift-sentinel fields present in output: `GameState` has `npcs`+`zoneEffects`; `WorldLife` has `teamId`+`resistances`+`battleStatuses`; `Player` has all 18 synced fields; `NPC`/`ZoneEffect`/`BattleStatus` classes exist |
| 4 | **Schema jest suite** | existing jest passes (gates the duplicate-`WorldObject` fix) |
| 5 | **Package manifest valid** | `package.json` parses, has `.asmdef`, no stray `.csproj`/`obj/` |

```bash
# shape (mirrors quant/scripts/test_all.sh)
run() { echo "▶ $1"; bash "$SCRIPTS/$2"; echo $?; }
CODEGEN=$(run "codegen"        gen_csharp.sh)
DRIFT=$(run   "drift check"    check_drift.sh)
SMOKE=$(run   "smoke asserts"  smoke_contracts.sh)
JEST=$(...jest...)
MANIFEST=$(run "package check" check_package.sh)
# ✅/❌ summary table; exit 1 if any != 0
```

- **CI:** a GitHub Actions job calls `test_contracts.sh` → red on drift or codegen regression. (Unity import-compiles via GameCI is a *nice-to-have* follow-up, not gating.)
- Each sub-check is its own small script (like quant's `test_api.sh`/`test_fe.sh`/`check_config_drift.py`) so failures are isolated and the runner stays a thin orchestrator.

## 10. Out of scope

- The Unity runtime-client rewrite and Gate 1 room join (own plan).
- Bridge (Flutter↔Unity) message contracts (platform spec §4 defers these).
- `joymify-unity` repo extraction (own plan).
- TypeScript/other-language client generation (only C# here).

## 11. Blast radius & reversibility

- Server runtime behavior: **untouched** except the duplicate-`WorldObject` resolution (jest-gated). Codegen and packaging are additive/CLI-side.
- The package rewrite deletes committed hand-written C# that is already stale/broken and unused by the live Unity path (Unity keeps its own hand copy today) — low risk, fully reversible via git.
- First tag `contracts-v0.1.0` establishes the baseline; nothing consumes it until the Gate 1 plan.
