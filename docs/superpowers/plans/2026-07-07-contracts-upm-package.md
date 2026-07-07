# Contracts UPM Package Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the hand-maintained, drifted C# schema models with an automated `src/schemas/*.ts → C# → Unity UPM package` pipeline whose output cannot drift (CI regenerates and fails on any diff).

**Architecture:** **Option 1 — preprocess/isolate for codegen only** (zero live-game blast radius). A TypeScript "isolator" reads each `@colyseus/schema` class and emits a *stripped* copy containing only its `@type` fields (in exact index order) with imports rewired to other stripped schemas — no runtime-module imports. `schema-codegen` runs on the stripped copies (which parse cleanly), emitting C# into a clean UPM package. The live game's fat schema classes are never modified (except deleting one duplicate class, jest-gated).

**Tech Stack:** TypeScript, `ts-morph` (new devDependency, AST manipulation), `@colyseus/schema` `schema-codegen` CLI, jest + ts-jest (existing), bash test orchestrator, GitHub Actions.

## Global Constraints

- `@colyseus/schema`: **`^3.0.0`**; `colyseus`: **`^0.16.4`** (from `colyseus-server/package.json`). C# namespace: **`AtlasWorld.Schema`**.
- **Field/index order is sacred** — Colyseus decodes by field index. The isolator MUST preserve `@type` property declaration order and the `extends` chain exactly, or the C# binary decoding breaks.
- **Zero live-game blast radius:** do NOT change runtime behavior of any schema class. The only server-source edit permitted is deleting the duplicate `WorldObject` in `Entity.ts` (Task 3), gated by the full jest suite.
- Package root: `colyseus-server/generated/csharp/` (git-URL UPM subfolder). Generated C# lands in its `Runtime/`.
- Isolator output (stripped intermediate `.ts`) goes to `colyseus-server/generated/.schema-src/` — **gitignored**, never committed.
- **Repo is ps-release-workflow** (`.release.json` present). Implementation must happen in a **claimed feature worktree** (`/ps-release-workflow:claim --next` or claim a specific F-NNN), NOT on `atlas-world-svc` main. All paths below are relative to that worktree's `colyseus-server/`.
- Trunk-based, squash-merge, conventional commits. Never `git commit --amend`.

---

### Task 1: Schema isolator (the pivotal tool)

**Files:**
- Create: `colyseus-server/scripts/codegen/isolate-schemas.ts`
- Create: `colyseus-server/src/tests/codegen/isolate-schemas.test.ts`
- Modify: `colyseus-server/package.json` (add `ts-morph` devDependency)
- Modify: `colyseus-server/.gitignore` (add `generated/.schema-src/`) — create the file if absent

**Interfaces:**
- Produces: `isolateSchemas(inputDir: string, outputDir: string): string[]` — reads all `*.ts` under `inputDir`, writes one stripped `.ts` per schema class to `outputDir`, returns the list of written file paths. A "stripped" class keeps: the class name, its `extends` clause, and only `@type`-decorated property declarations in source order. It drops: constructors, methods, non-`@type` properties, and every import except `@colyseus/schema` primitives and other schema classes referenced by `extends` or by a `@type(...)` class argument.

- [ ] **Step 1: Add ts-morph and gitignore the intermediate dir**

```bash
cd colyseus-server
npm install --save-dev ts-morph
printf '\ngenerated/.schema-src/\n' >> .gitignore
```

Run: `node -e "require.resolve('ts-morph'); console.log('ok')"`
Expected: `ok`

- [ ] **Step 2: Write the failing test**

`src/tests/codegen/isolate-schemas.test.ts`:

```ts
import * as fs from 'fs'
import * as os from 'os'
import * as path from 'path'
import { isolateSchemas } from '../../../scripts/codegen/isolate-schemas'

function tmp(): string {
  return fs.mkdtempSync(path.join(os.tmpdir(), 'iso-'))
}

describe('isolateSchemas', () => {
  it('strips runtime imports/methods, keeps @type fields in order, rewires schema imports', () => {
    const inDir = tmp()
    const outDir = tmp()
    // A fat class like Mob: runtime imports + methods + non-@type fields
    fs.writeFileSync(path.join(inDir, 'Base.ts'),
      `import { Schema, type } from '@colyseus/schema'\n` +
      `export class Base extends Schema {\n` +
      `  @type('string') id: string = ''\n` +
      `}\n`)
    fs.writeFileSync(path.join(inDir, 'Fat.ts'),
      `import { type } from '@colyseus/schema'\n` +
      `import { Base } from './Base'\n` +
      `import { EventBus } from '../events/EventBus'\n` +
      `export class Fat extends Base {\n` +
      `  @type('string') tag: string = ''\n` +
      `  combatSystem: EventBus\n` +
      `  @type('number') speed: number = 5\n` +
      `  update(): void { this.combatSystem.emit() }\n` +
      `}\n`)

    const written = isolateSchemas(inDir, outDir)

    const fat = fs.readFileSync(path.join(outDir, 'Fat.ts'), 'utf8')
    // keeps @type fields in order
    expect(fat.indexOf('tag')).toBeLessThan(fat.indexOf('speed'))
    // drops runtime import + non-@type field + method
    expect(fat).not.toContain('EventBus')
    expect(fat).not.toContain('combatSystem')
    expect(fat).not.toContain('update()')
    // keeps schema import rewired to sibling
    expect(fat).toContain(`import { Base } from './Base'`)
    expect(fat).toContain('extends Base')
    expect(written.map(p => path.basename(p)).sort()).toEqual(['Base.ts', 'Fat.ts'])
  })
})
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `npx jest src/tests/codegen/isolate-schemas.test.ts`
Expected: FAIL — `Cannot find module '../../../scripts/codegen/isolate-schemas'`

- [ ] **Step 4: Implement the isolator**

`scripts/codegen/isolate-schemas.ts`:

```ts
import { Project, ClassDeclaration, PropertyDeclaration, SyntaxKind } from 'ts-morph'
import * as fs from 'fs'
import * as path from 'path'

function hasTypeDecorator(prop: PropertyDeclaration): boolean {
  return prop.getDecorators().some((d) => d.getName() === 'type')
}

// Collect identifiers referenced inside the @type(...) decorator (class args like
// `@type(BattleStatus)` or `@type({ map: Player })`) so we can keep their imports.
function typeClassRefs(prop: PropertyDeclaration): string[] {
  const refs: string[] = []
  for (const d of prop.getDecorators()) {
    if (d.getName() !== 'type') continue
    d.getArguments().forEach((arg) => {
      arg.getDescendantsOfKind(SyntaxKind.Identifier).forEach((id) => {
        const t = id.getText()
        if (/^[A-Z]/.test(t)) refs.push(t) // PascalCase => a schema class
      })
    })
  }
  return refs
}

export function isolateSchemas(inputDir: string, outputDir: string): string[] {
  fs.mkdirSync(outputDir, { recursive: true })
  const project = new Project({ compilerOptions: { allowJs: false } })
  project.addSourceFilesAtPaths(path.join(inputDir, '*.ts'))

  // Names of all schema classes across the input (to know which imports to keep).
  const schemaClassNames = new Set<string>()
  for (const sf of project.getSourceFiles()) {
    sf.getClasses().forEach((c) => {
      if (c.getExtends()) schemaClassNames.add(c.getName() || '')
    })
  }

  const written: string[] = []
  for (const sf of project.getSourceFiles()) {
    const classes = sf.getClasses().filter((c) => c.getExtends())
    if (classes.length === 0) continue

    const keptSchemaImports = new Set<string>() // sibling schema class names to import
    const primitives = new Set<string>(['Schema', 'type']) // always from @colyseus/schema
    const bodies: string[] = []

    for (const cls of classes) {
      const name = cls.getName()!
      const ext = cls.getExtends()?.getText()
      if (ext && schemaClassNames.has(ext)) keptSchemaImports.add(ext)

      const fieldLines: string[] = []
      for (const prop of cls.getProperties()) {
        if (!hasTypeDecorator(prop)) continue
        // Preserve the decorator + declaration, drop any initializer that references runtime.
        const decos = prop.getDecorators().map((d) => `@${d.getText().replace(/^@/, '')}`).join(' ')
        const propName = prop.getName()
        const typeNode = prop.getTypeNode()?.getText()
        // Detect collection types to emit valid initializers/types.
        if (/ArraySchema|MapSchema/.test(typeNode || '')) {
          if (/ArraySchema/.test(typeNode!)) primitives.add('ArraySchema')
          if (/MapSchema/.test(typeNode!)) primitives.add('MapSchema')
        }
        typeClassRefs(prop).forEach((r) => { if (schemaClassNames.has(r)) keptSchemaImports.add(r) })
        const typeStr = typeNode ? `: ${typeNode}` : ''
        fieldLines.push(`  ${decos} ${propName}${typeStr}`)
      }
      const extClause = ext ? ` extends ${ext}` : ''
      bodies.push(`export class ${name}${extClause} {\n${fieldLines.join('\n')}\n}`)
    }

    // Build imports: @colyseus/schema primitives + sibling schema classes (relative).
    const importLines: string[] = [
      `import { ${[...primitives].join(', ')} } from '@colyseus/schema'`,
    ]
    for (const dep of keptSchemaImports) {
      if (classes.some((c) => c.getName() === dep)) continue // self
      importLines.push(`import { ${dep} } from './${dep}'`)
    }

    const outPath = path.join(outputDir, path.basename(sf.getFilePath()))
    fs.writeFileSync(outPath, `${importLines.join('\n')}\n\n${bodies.join('\n\n')}\n`)
    written.push(outPath)
  }
  return written.sort()
}
```

- [ ] **Step 5: Run the test to verify it passes**

Run: `npx jest src/tests/codegen/isolate-schemas.test.ts`
Expected: PASS. If a sibling schema class lives in a file named differently from the class (e.g. `WorldObject` inside `Entity.ts`), the `./${dep}` import may not resolve — that is Task 3's duplicate-class cleanup; note it and continue.

- [ ] **Step 6: Commit**

```bash
git add scripts/codegen/isolate-schemas.ts src/tests/codegen/isolate-schemas.test.ts package.json package-lock.json .gitignore
git commit -m "feat(codegen): schema isolator — strip @colyseus/schema classes to @type fields for codegen"
```

---

### Task 2: End-to-end codegen pipeline

**Files:**
- Create: `colyseus-server/scripts/codegen/gen-csharp.sh`
- Create: `colyseus-server/src/tests/codegen/gen-csharp.test.ts`
- Modify: `colyseus-server/package.json` (replace the `client:csharp` echo script)

**Interfaces:**
- Consumes: `isolateSchemas` (Task 1).
- Produces: `scripts/codegen/gen-csharp.sh` — isolates schemas → runs `schema-codegen` on the stripped dir → writes C# to `generated/csharp/Runtime/`. Idempotent; safe to re-run.

- [ ] **Step 1: Write the pipeline script**

`scripts/codegen/gen-csharp.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"          # colyseus-server/
SRC="$ROOT/src/schemas"
STRIP="$ROOT/generated/.schema-src"
OUT="$ROOT/generated/csharp/Runtime"

rm -rf "$STRIP"; mkdir -p "$STRIP" "$OUT"
# 1. isolate (strip runtime coupling)
npx ts-node -e "require('$HERE/isolate-schemas').isolateSchemas('$SRC','$STRIP')"
# 2. generate C# from the clean stripped schemas
npx schema-codegen "$STRIP"/*.ts --output "$OUT" --csharp --namespace AtlasWorld.Schema
echo "codegen: wrote C# to $OUT"
```

```bash
chmod +x scripts/codegen/gen-csharp.sh
```

- [ ] **Step 2: Write the failing test (drift-sentinel fields present after codegen)**

`src/tests/codegen/gen-csharp.test.ts`:

```ts
import { execSync } from 'child_process'
import * as fs from 'fs'
import * as path from 'path'

const OUT = path.resolve(__dirname, '../../../generated/csharp/Runtime')

describe('gen-csharp pipeline', () => {
  beforeAll(() => {
    execSync('bash scripts/codegen/gen-csharp.sh', { cwd: path.resolve(__dirname, '../../..') , stdio: 'inherit' })
  }, 120000)

  const read = (f: string) => fs.readFileSync(path.join(OUT, f), 'utf8')

  it('generates the previously-crashing classes', () => {
    expect(fs.existsSync(path.join(OUT, 'GameState.cs'))).toBe(true)
    expect(fs.existsSync(path.join(OUT, 'Mob.cs'))).toBe(true)
    expect(fs.existsSync(path.join(OUT, 'NPC.cs'))).toBe(true)
  })

  it('GameState has npcs and zoneEffects (the drift sentinels)', () => {
    const gs = read('GameState.cs')
    expect(gs).toMatch(/npcs/)
    expect(gs).toMatch(/zoneEffects/)
  })

  it('WorldLife has teamId, resistances, battleStatuses', () => {
    const wl = read('WorldLife.cs')
    expect(wl).toMatch(/teamId/)
    expect(wl).toMatch(/resistances/)
    expect(wl).toMatch(/battleStatuses/)
  })
})
```

- [ ] **Step 3: Run to verify it fails**

Run: `npx jest src/tests/codegen/gen-csharp.test.ts`
Expected: FAIL — files missing / sentinel fields absent (pipeline not wired yet, or Task 3 duplicate blocks it).

- [ ] **Step 4: Wire the npm script**

In `package.json`, replace the echo `client:csharp`:

```json
"client:csharp": "bash scripts/codegen/gen-csharp.sh",
```

- [ ] **Step 5: Run to verify it passes**

Run: `npx jest src/tests/codegen/gen-csharp.test.ts`
Expected: PASS. If GameState/Mob/NPC still fail to generate, the cause is the duplicate `WorldObject` (Task 3) breaking the isolator's sibling-import resolution — do Task 3, then re-run.

- [ ] **Step 6: Commit**

```bash
git add scripts/codegen/gen-csharp.sh src/tests/codegen/gen-csharp.test.ts package.json
git commit -m "feat(codegen): end-to-end isolate->schema-codegen pipeline (real client:csharp)"
```

---

### Task 3: Resolve the duplicate `WorldObject` class

**Files:**
- Delete: the duplicate `WorldObject` definition in `colyseus-server/src/schemas/Entity.ts` (keep the canonical one in `WorldObject.ts`)
- Modify: any importer that imports `WorldObject` from `./Entity` → repoint to `./WorldObject`

**Interfaces:**
- Consumes: nothing. Produces: a single canonical `WorldObject` so the isolator's `./${dep}` imports resolve and Colyseus has one class per name.

- [ ] **Step 1: Find who imports WorldObject from Entity**

Run: `grep -rn "from './Entity'\|from '.*schemas/Entity'" src | grep -i worldobject`
Record the importers.

- [ ] **Step 2: Confirm the two definitions are field-identical (safe to dedup)**

Run: `diff <(grep '@type' src/schemas/WorldObject.ts) <(grep '@type' src/schemas/Entity.ts)`
Expected: no differences (per exploration both have the same 10 `@type` fields). If they differ, STOP and surface — dedup is not safe without reconciling.

- [ ] **Step 3: Repoint importers and remove the duplicate**

Edit each importer found in Step 1 to import `WorldObject` from `./WorldObject`. If `Entity.ts` contains only the duplicate `WorldObject`, delete the file; otherwise delete just the `class WorldObject { ... }` block from it.

- [ ] **Step 4: Verify the server still builds and tests pass**

Run: `npx tsc --noEmit && npx jest`
Expected: typecheck clean, full jest suite PASS (this is the live-game safety gate for the only server-source change in this plan).

- [ ] **Step 5: Re-run the codegen pipeline test**

Run: `npx jest src/tests/codegen/gen-csharp.test.ts`
Expected: PASS — GameState/Mob/NPC now generate.

- [ ] **Step 6: Commit**

```bash
git add -A src/schemas
git commit -m "refactor(schemas): remove duplicate WorldObject (Entity.ts); single canonical class"
```

---

### Task 4: Clean UPM package structure

**Files:**
- Create: `colyseus-server/generated/csharp/AtlasWorld.Contracts.asmdef`
- Modify: `colyseus-server/generated/csharp/package.json` (fix duplicate `unity` key; point at `Runtime/`)
- Delete: `AtlasWorld.Client.csproj`, `obj/` (committed build artifacts), hand-written runtime `.cs` (`AtlasWorldClient.cs`, `AtlasWorldUnityClient.cs`, `AtlasWorldGameManager.cs`, `SimpleUnityExample.cs`, `SimpleWebSocketClient.cs`), stale `AtlasWorldModels.cs`, redundant READMEs (keep one), `.DS_Store`
- Create: `colyseus-server/generated/csharp/README.md` (single install/usage doc), `CHANGELOG.md`

**Interfaces:**
- Produces: a valid Unity UPM package whose `Runtime/` holds only generated C#.

- [ ] **Step 1: Write the failing package-shape test**

`src/tests/codegen/package-shape.test.ts`:

```ts
import * as fs from 'fs'
import * as path from 'path'
const PKG = path.resolve(__dirname, '../../../generated/csharp')
describe('UPM package shape', () => {
  it('has a valid package.json with no stray net6.0 csproj/obj', () => {
    const pj = JSON.parse(fs.readFileSync(path.join(PKG, 'package.json'), 'utf8'))
    expect(pj.name).toBe('com.atlasworld.contracts')
    expect(fs.existsSync(path.join(PKG, 'AtlasWorld.Contracts.asmdef'))).toBe(true)
    expect(fs.existsSync(path.join(PKG, 'AtlasWorld.Client.csproj'))).toBe(false)
    expect(fs.existsSync(path.join(PKG, 'obj'))).toBe(false)
    expect(fs.existsSync(path.join(PKG, 'AtlasWorldModels.cs'))).toBe(false)
  })
})
```

- [ ] **Step 2: Run to verify it fails**

Run: `npx jest src/tests/codegen/package-shape.test.ts`
Expected: FAIL — `.asmdef` missing / `.csproj` still present.

- [ ] **Step 3: Create the `.asmdef`**

`generated/csharp/AtlasWorld.Contracts.asmdef`:

```json
{
  "name": "AtlasWorld.Contracts",
  "rootNamespace": "AtlasWorld.Schema",
  "references": [],
  "autoReferenced": true
}
```

- [ ] **Step 4: Rewrite `package.json` (remove duplicate `unity` key)**

`generated/csharp/package.json`:

```json
{
  "name": "com.atlasworld.contracts",
  "version": "0.1.0",
  "displayName": "Atlas World Contracts",
  "description": "Generated C# schema models for the Atlas World Colyseus server. Auto-generated — do not edit by hand.",
  "unity": "2021.3"
}
```

- [ ] **Step 5: Delete the cruft**

```bash
cd generated/csharp
git rm -r --cached obj 2>/dev/null || true
rm -rf obj
git rm AtlasWorld.Client.csproj AtlasWorldModels.cs AtlasWorldClient.cs AtlasWorldUnityClient.cs AtlasWorldGameManager.cs SimpleUnityExample.cs SimpleWebSocketClient.cs 2>/dev/null || true
git rm README-Final.md README-Unity.md README-Unity-Import.md Unity-Setup-Guide.md Unity-Installation-Guide.md Unity-No-Dependencies-Guide.md Property-Names-Fix.md .DS_Store 2>/dev/null || true
cd ../..
```

- [ ] **Step 6: Write the single README + CHANGELOG**

`generated/csharp/README.md`: install via UPM git URL `…/atlas-world-svc.git?path=colyseus-server/generated/csharp#contracts-vX.Y.Z`; note it requires the official Colyseus Unity SDK (record the version confirmed compatible with `@colyseus/schema ^3.0.0`); "generated — do not edit."
`generated/csharp/CHANGELOG.md`: `## 0.1.0 — baseline generated models`.

- [ ] **Step 7: Run tests + re-run codegen (ensure Runtime/ intact)**

Run: `npx jest src/tests/codegen/package-shape.test.ts && bash scripts/codegen/gen-csharp.sh`
Expected: PASS + `Runtime/` regenerated.

- [ ] **Step 8: Commit**

```bash
git add -A generated/csharp
git commit -m "chore(contracts): clean UPM package — asmdef, single package.json/README, drop csproj/obj/stale"
```

---

### Task 5: Smoke + drift sub-scripts

**Files:**
- Create: `colyseus-server/scripts/codegen/smoke_contracts.sh`
- Create: `colyseus-server/scripts/codegen/check_drift.sh`

**Interfaces:**
- Produces two exit-code scripts: `smoke_contracts.sh` (assert sentinel fields in generated C#), `check_drift.sh` (regenerate into temp, diff vs committed `Runtime/`, non-zero on drift).

- [ ] **Step 1: Write `smoke_contracts.sh`**

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
R="$ROOT/generated/csharp/Runtime"
fail=0
check() { grep -q "$2" "$R/$1" || { echo "❌ $1 missing $2"; fail=1; }; }
check GameState.cs npcs
check GameState.cs zoneEffects
check WorldLife.cs teamId
check WorldLife.cs resistances
check WorldLife.cs battleStatuses
for c in NPC ZoneEffect BattleStatus; do [ -f "$R/$c.cs" ] || { echo "❌ $c.cs absent"; fail=1; }; done
[ $fail -eq 0 ] && echo "✅ smoke: sentinel fields present"
exit $fail
```

- [ ] **Step 2: Write `check_drift.sh`**

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
STRIP="$(mktemp -d)"
npx ts-node -e "require('$ROOT/scripts/codegen/isolate-schemas').isolateSchemas('$ROOT/src/schemas','$STRIP')"
npx schema-codegen "$STRIP"/*.ts --output "$TMP" --csharp --namespace AtlasWorld.Schema >/dev/null
if diff -r "$TMP" "$ROOT/generated/csharp/Runtime" >/dev/null; then
  echo "✅ drift: generated output matches committed"
else
  echo "❌ drift: committed Runtime/ differs from fresh generation — run npm run client:csharp and commit"
  diff -r "$TMP" "$ROOT/generated/csharp/Runtime" || true
  exit 1
fi
```

```bash
chmod +x scripts/codegen/smoke_contracts.sh scripts/codegen/check_drift.sh
```

- [ ] **Step 3: Verify both pass on the committed output**

Run: `bash scripts/codegen/gen-csharp.sh && bash scripts/codegen/smoke_contracts.sh && bash scripts/codegen/check_drift.sh`
Expected: `✅ smoke…` then `✅ drift…` (exit 0 both).

- [ ] **Step 4: Verify drift detection actually fires (negative test)**

Run: `echo "// drift" >> generated/csharp/Runtime/GameState.cs && ! bash scripts/codegen/check_drift.sh; git checkout generated/csharp/Runtime/GameState.cs`
Expected: `check_drift.sh` exits non-zero (the `!` makes the line succeed), then the file is restored.

- [ ] **Step 5: Commit**

```bash
git add scripts/codegen/smoke_contracts.sh scripts/codegen/check_drift.sh
git commit -m "test(contracts): smoke (sentinel fields) + drift-check sub-scripts"
```

---

### Task 6: `test_contracts.sh` orchestrator

**Files:**
- Create: `colyseus-server/scripts/test_contracts.sh` (modeled on `quant/scripts/test_all.sh`)
- Modify: `colyseus-server/package.json` (add `"test:contracts": "bash scripts/test_contracts.sh"`)

**Interfaces:**
- Produces: one entry point that runs every contracts check, prints a ✅/❌ summary, exits non-zero if any fail.

- [ ] **Step 1: Write the orchestrator**

`scripts/test_contracts.sh`:

```bash
#!/usr/bin/env bash
# Unified contracts test suite (mirrors quant/scripts/test_all.sh)
SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPTS/.." && pwd)"
cd "$ROOT"

echo "▶ codegen";       bash scripts/codegen/gen-csharp.sh;       GEN=$?
echo "▶ smoke";         bash scripts/codegen/smoke_contracts.sh;  SMOKE=$?
echo "▶ drift";         bash scripts/codegen/check_drift.sh;      DRIFT=$?
echo "▶ schema jest";   npx jest src/tests --silent;             JEST=$?
echo "▶ package shape"; npx jest src/tests/codegen/package-shape.test.ts --silent; PKG=$?

echo ""
echo "==========================================="
echo "   Contracts Test Summary"
echo "==========================================="
row() { [ "$2" -eq 0 ] && echo "✅ $1" || echo "❌ $1"; }
row "codegen        " $GEN
row "smoke fields   " $SMOKE
row "drift check    " $DRIFT
row "schema jest    " $JEST
row "package shape  " $PKG

[ $GEN -eq 0 ] && [ $SMOKE -eq 0 ] && [ $DRIFT -eq 0 ] && [ $JEST -eq 0 ] && [ $PKG -eq 0 ] || exit 1
exit 0
```

```bash
chmod +x scripts/test_contracts.sh
```

- [ ] **Step 2: Add the npm alias**

In `package.json` scripts: `"test:contracts": "bash scripts/test_contracts.sh",`

- [ ] **Step 3: Run the full suite**

Run: `npm run test:contracts`
Expected: all five rows ✅, exit 0.

- [ ] **Step 4: Commit**

```bash
git add scripts/test_contracts.sh package.json
git commit -m "test(contracts): unified test_contracts.sh runner (quant test_all.sh style)"
```

---

### Task 7: CI workflow + first tag

**Files:**
- Create: `.github/workflows/contracts.yml` (repo root)

**Interfaces:**
- Produces: CI that runs `test:contracts` on PRs touching schemas/codegen; the `contracts-v0.1.0` tag baseline.

- [ ] **Step 1: Write the workflow**

`.github/workflows/contracts.yml`:

```yaml
name: contracts
on:
  pull_request:
    paths: ['colyseus-server/src/schemas/**', 'colyseus-server/scripts/codegen/**', 'colyseus-server/generated/csharp/**']
jobs:
  contracts:
    runs-on: ubuntu-latest
    defaults: { run: { working-directory: colyseus-server } }
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: '20' }
      - run: npm ci
      - run: npm run test:contracts
```

- [ ] **Step 2: Verify the workflow runs the suite locally (proxy for CI)**

Run: `cd colyseus-server && npm ci && npm run test:contracts`
Expected: exit 0, all ✅.

- [ ] **Step 3: Commit**

```bash
git add .github/workflows/contracts.yml
git commit -m "ci(contracts): run test:contracts on schema/codegen changes"
```

- [ ] **Step 4: Ship via ps-release-workflow, then tag the baseline**

Merge the feature per ps-release-workflow (`/ps-release-workflow:ship`), and after it reaches the release/main line, tag:

```bash
git tag contracts-v0.1.0
git push origin contracts-v0.1.0
```

Expected: `contracts-v0.1.0` visible in `git tag`. This is the pinnable version for the (separate) Gate 1 Unity-consumer plan.

---

## Self-Review

**Spec coverage:** §2 codegen(T1–2) · scope models-only(T4) · location/versioning(T4,T7) · drift guard(T5) · §3 crashing-files fix via isolate(T1–2) · §4 package structure(T4) · §5 codegen wiring(T2) · §6 consumer(out of scope, noted) · §7 runtime-compat(T4 README) · §8 duplicate WorldObject(T3) · §9 test runner(T5–6) + CI(T7). All covered.

**Known residual risk:** the isolator (T1) is the novel code — its handling of every real `@type` form (`['string']`, `{ map: X }`, class refs, inheritance order) is exercised by T2's generate-all-13 test and T5's drift/smoke, so a gap surfaces as a red test, not silent bad output. If T2 reveals an unhandled decorator form, extend the isolator and re-run — do not hand-edit generated C#.

**Runtime-compat open item (T4 Step 6):** the exact Colyseus Unity SDK version compatible with `@colyseus/schema ^3.0.0` must be confirmed and written into the package README before the Gate 1 consumer plan relies on it.
