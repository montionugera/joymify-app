# Gate 0: iOS Unity Embed End-to-End Implementation Plan

> **✅ COMPLETED 2026-07-06 — Gate 0 PASSED.** Unity 6000 embedded in Flutter ran on a physical iPad with the bridge working both directions, from a headless export. Two plan assumptions proved wrong and were corrected during execution: (1) `flutter_embed_unity 1.3.1` needs **no** manual UnityFramework "Embed & Sign" (that's a 2.0.0 requirement) — Task 3 collapsed to just setting the signing team; (2) the real work was **finishing the headless iOS exporter** (Task 2 — the FlutterEmbed batch tooling only wired Android). Follow-ups (magenta shaders / touch forwarding / demo NRE) are tracked in spec §9.1 and are not Gate 0 blockers.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove the Unity 6000 → Flutter iOS embed end-to-end (build on a physical device, bridge messages both directions) — the go/no-go gate for the entire Joymify platform architecture.

**Architecture:** Fresh Unity iOS export from `unity/cube-6000` via the in-repo `BatchModeExporter`, wire `UnityFramework` into the Runner Xcode target (the verified missing piece — Runner.pbxproj has zero UnityFramework references today), then a device run exercising the existing `EmbedUnity` bridge in `lib/main.dart`.

**Tech Stack:** Flutter (SDK `^3.7.0`), `flutter_embed_unity 1.3.1` + `flutter_embed_unity_6000_0_android 1.0.0` + `flutter_embed_unity_2022_3_ios 1.0.2`, Unity 6000.0.46f1 (installed at `/Applications/Unity/Hub/Editor/6000.0.46f1`), CocoaPods 1.16.2, Xcode.

**Spec:** `docs/superpowers/specs/2026-07-05-joymify-platform-architecture-design.md` §9.1. This plan covers **Gate 0 only** — contracts UPM package, `joymify-unity` extraction, and the export pipeline get their own plans after this gate passes.

**Spec correction discovered during research (2026-07-05):** `flutter_embed_unity_2022_3_ios` is the Unity-6000-compatible iOS package **by design** — the package docs state iOS needs no version-specific dependency; only Android has a `_6000_0` variant. The spec §9.1 "smoking gun" framing is wrong about the package (naming is misleading, not broken); the gate itself (unproven iOS embed) still stands. Task 5 amends the spec.

## Global Constraints

- **Do NOT upgrade any dependency during Gate 0.** `flutter_embed_unity` 2.0.0 exists but requires Flutter ≥3.35/Dart ≥3.9 and changes the iOS embedding procedure. Gate 0 proves the embed on the pinned 1.3.1 stack. Upgrading is a separate, later task (spec §7: never big-bang upgrades).
- Unity version: **6000.0.46f1** exactly (matches `unity/cube-6000/ProjectSettings/ProjectVersion.txt`).
- iOS minimum: **13.0** (already set in `ios/Podfile:2`).
- Work happens in a **fresh worktree** of `joymify-app` on branch `feature/gate0-ios-embed` off `main` (the main checkout is mid-work on dirty `fix/mob-y-offset` — do not touch it).
- `ios/unityLibrary/` is **gitignored** (`.gitignore:56`) and stays that way — it is a build artifact (718MB), regenerated per machine. Never `git add -f` it.
- Never `git commit --amend`. New commits only.
- ⚠️ **OPERATOR steps:** Tasks 3–4 include Xcode GUI actions and a physical-device run that need the user at the machine (signing team, device unlock). Each has a command-line verification so completion is still evidence-based.

---

### Task 1: Worktree + preflight + clean stale generated configs

**Files:**
- Create: worktree `../joymify-app-gate0` (branch `feature/gate0-ios-embed`)
- Delete (untracked artifacts): `ios/Flutter/Generated 2.xcconfig`, `ios/Flutter/Generated 3.xcconfig`

**Interfaces:**
- Produces: a clean worktree at `/Users/pasitnusso/workspace/repos/joymify-app-gate0` — all later tasks run inside it.

- [ ] **Step 1: Create the worktree**

```bash
cd /Users/pasitnusso/workspace/repos/joymify-app
git worktree add ../joymify-app-gate0 -b feature/gate0-ios-embed main
cd ../joymify-app-gate0
```

Expected: `HEAD is now at <sha> ...` and a checkout with `ios/`, `unity/`, `lib/` present.

- [ ] **Step 2: Verify the Unity iOS build-support module is installed**

```bash
ls /Applications/Unity/Hub/Editor/6000.0.46f1/PlaybackEngines/iOSSupport/ | head -3
```

Expected: directory listing (e.g. `Trampoline/`, `UnityEditor.iOS.Extensions.Xcode.dll`, …).
If it errors with "No such file or directory": ⚠️ OPERATOR — install "iOS Build Support" for 6000.0.46f1 via Unity Hub, then re-run. **Do not proceed without it** (the exporter's `#if UNITY_IOS` code compiles only with this module).

- [ ] **Step 3: Remove stale generated xcconfigs pointing at another machine**

First confirm they are untracked (expected output: empty):

```bash
git ls-files "ios/Flutter/Generated 2.xcconfig" "ios/Flutter/Generated 3.xcconfig"
```

Then (only if the above printed nothing):

```bash
rm -f "ios/Flutter/Generated 2.xcconfig" "ios/Flutter/Generated 3.xcconfig"
```

(These are duplicate artifacts whose line 3 hardcodes `/Users/montionugera/...` from another dev's machine. The real `Generated.xcconfig` is regenerated by the next step.)

- [ ] **Step 4: Regenerate Flutter config + install pods**

```bash
flutter pub get
cd ios && pod install && cd ..
```

Expected: `pod install` ends with `Pod installation complete!` listing `flutter_embed_unity_2022_3_ios`.

- [ ] **Step 5: Baseline check — Flutter iOS build config resolves**

```bash
grep -n "FLUTTER_APPLICATION_PATH" ios/Flutter/Generated.xcconfig
```

Expected: path pointing at `/Users/pasitnusso/workspace/repos/joymify-app-gate0` (this worktree), not another machine.

- [ ] **Step 6: Commit (worktree bookkeeping only — nothing tracked changed yet, so commit only if `git status --porcelain` shows tracked changes; otherwise skip)**

```bash
git status --porcelain
```

Expected: empty or only untracked noise. No commit needed if empty.

---

### Task 2: Fresh Unity iOS export from cube-6000

**Files:**
- Create (generated, gitignored): `unity/cube-6000/ios/unityLibrary/` → synced to `ios/unityLibrary/`
- Create (log, untracked): `unity_export_ios.log`

**Interfaces:**
- Consumes: worktree from Task 1.
- Produces: populated `ios/unityLibrary/` containing `Unity-iPhone.xcodeproj/`, `UnityFramework/UnityFramework.h`, `Data/`, `Classes/`, `Libraries/`, `Il2CppOutputProject/` — required by Task 3.

- [ ] **Step 1: Run the batch export (entry point verified: `BatchModeExporter.ExportIOS` at `unity/cube-6000/Assets/FlutterEmbed/Editor/BatchModeExporter.cs:99`; it switches build target to iOS, sets Release config, and exports to `<unity-project>/ios/unityLibrary`)**

```bash
cd /Users/pasitnusso/workspace/repos/joymify-app-gate0
/Applications/Unity/Hub/Editor/6000.0.46f1/Unity.app/Contents/MacOS/Unity \
  -batchmode -quit \
  -projectPath "$PWD/unity/cube-6000" \
  -executeMethod BatchModeExporter.ExportIOS \
  -logFile "$PWD/unity_export_ios.log"
echo "exit: $?"
```

Expected: `exit: 0` and log ending without `Error building Player` / `Aborting batchmode`. This takes several minutes (IL2CPP).

**Known fallback:** `ExportIOS` routes through `ProjectExporterMenuItem.ExportProjectIos()` whose pre-checker may open an editor dialog that batch mode cannot answer. If the log shows a dialog/pre-check abort: ⚠️ OPERATOR — open `unity/cube-6000` in Unity Hub (6000.0.46f1), menu **Flutter Embed → Export project to flutter app (iOS)**, choose folder `/Users/pasitnusso/workspace/repos/joymify-app-gate0/ios/unityLibrary`, then skip Step 3 (the GUI export writes directly to the final location).

- [ ] **Step 2: Verify export output exists**

```bash
ls unity/cube-6000/ios/unityLibrary/
```

Expected: `Unity-iPhone.xcodeproj`, `UnityFramework`, `Data`, `Classes`, `Libraries`, `Il2CppOutputProject` (names verified against the previous machine-local export).

- [ ] **Step 3: Sync export into the app's ios/ folder (batch path only)**

```bash
rsync -a --delete unity/cube-6000/ios/unityLibrary/ ios/unityLibrary/
ls ios/unityLibrary/UnityFramework/UnityFramework.h
```

Expected: the `.h` path prints (file exists).

- [ ] **Step 4: Verify the exporter's post-processing ran (bridge symbol + Data target membership are what `ProjectExporterIos.cs` patches)**

```bash
grep -c "FlutterEmbedUnityIos_sendToFlutter" ios/unityLibrary/Unity-iPhone.xcodeproj/project.pbxproj
```

Expected: `1` or more (the `-Wl,-U,_FlutterEmbedUnityIos_sendToFlutter` linker flag). If `0`, the export did not run the FlutterEmbed post-processor — re-run Step 1 via the OPERATOR fallback before continuing.

- [ ] **Step 5: Commit — nothing to commit (all outputs gitignored). Record evidence instead: paste the last 5 lines of `unity_export_ios.log` into the task notes.**

---

### Task 3: Wire UnityFramework into the Runner target

**Files:**
- Modify: `ios/Runner.xcodeproj/project.pbxproj` (via Xcode GUI — adds UnityFramework embed + build-phase order)
- Verify unchanged: `ios/Runner.xcworkspace/contents.xcworkspacedata` (already references `group:unityLibrary/Unity-iPhone.xcodeproj` — verified 2026-07-05)

**Interfaces:**
- Consumes: `ios/unityLibrary/` from Task 2.
- Produces: a Runner target that links + embeds `UnityFramework.framework` — required for Task 4's device run.

- [ ] **Step 1: Confirm the workspace already references the Unity project**

```bash
grep unityLibrary ios/Runner.xcworkspace/contents.xcworkspacedata
```

Expected: a line containing `group:unityLibrary/Unity-iPhone.xcodeproj`. (If missing: in Xcode, File → Add Files to "Runner" → select `ios/unityLibrary/Unity-iPhone.xcodeproj`.)

- [ ] **Step 2: ⚠️ OPERATOR — embed the framework in Xcode**

```bash
open ios/Runner.xcworkspace
```

In Xcode:
1. Select **Runner** project → **Runner** target → **General** tab → *Frameworks, Libraries and Embedded Content* → **+** → `Unity-iPhone` → `UnityFramework.framework` → set **Embed & Sign**.
2. **Build Phases** tab → drag **Thin Binary** phase *below* **Embed Frameworks** (prevents the cyclic-dependency build error).
3. In the **Unity-iPhone** sub-project → select the `Data` folder → File Inspector → *Target Membership*: check **UnityFramework** (the exporter should have done this — just confirm the checkbox).
4. Runner target → **Signing & Capabilities** → select your development team.

- [ ] **Step 3: Verify the pbxproj now references UnityFramework**

```bash
grep -c "UnityFramework" ios/Runner.xcodeproj/project.pbxproj
```

Expected: `2` or more (framework file ref + embed phase entry). Was `0` before this task.

- [ ] **Step 4: Verify it compiles (no signing needed for the check)**

```bash
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`. On failure, capture the first error line — common causes: Thin Binary ordering (re-do Step 2.2), missing Data membership (Step 2.3).

- [ ] **Step 5: Commit the wiring**

```bash
git add ios/Runner.xcodeproj/project.pbxproj
git commit -m "feat: embed UnityFramework in Runner target for iOS Unity embed (Gate 0)"
```

---

### Task 4: Physical-device run + bridge round-trip

**Files:**
- None modified — this is the gate's verification run using the existing bridge in `lib/main.dart` (`EmbedUnity` widget at lines 148-149, `_handleUnityMessage` at line 101, `sendToUnity('SceneManagerObject','LoadScene', …)` at line 128).

**Interfaces:**
- Consumes: everything above.
- Produces: the Gate 0 verdict + log evidence.

- [ ] **Step 1: ⚠️ OPERATOR — connect an iPhone (unlocked, developer mode on) and list devices**

```bash
flutter devices
```

Expected: a physical iOS device row. Copy its device id.

- [ ] **Step 2: Run on the device**

```bash
flutter run -d <DEVICE_ID> 2>&1 | tee gate0_device_run.log
```

Expected: app installs and launches; no `symbol not found ... _FlutterEmbedUnityIos_sendToFlutter` crash (that symbol's linker flag was verified in Task 2 Step 4).

- [ ] **Step 3: ⚠️ OPERATOR — exercise the bridge, both directions**

In the running app:
1. Toggle the Unity view on (the UI control gated by `_showUnity`). Expected: Unity scene renders inside the Flutter screen.
2. **Unity → Flutter:** watch `gate0_device_run.log` for the `loaded`/`ready` message handled by `_handleUnityMessage` (main.dart:101).
3. **Flutter → Unity:** trigger the scene-load action (calls `sendToUnity('SceneManagerObject','LoadScene', …)`, main.dart:128). Expected: scene changes in Unity AND a `scene_loaded:` message appears back in the log.

- [ ] **Step 4: Record the evidence**

```bash
grep -n "loaded\|ready\|scene_loaded\|error" gate0_device_run.log | head -20
```

Expected: at least one Unity→Flutter line and one `scene_loaded:` line, zero `error:` lines. Paste this output into the task notes — **this output IS the Gate 0 verdict.**

- [ ] **Step 5: Commit — nothing tracked changed; keep `gate0_device_run.log` untracked as evidence.**

---

### Task 5: Verdict, docs, spec amendment

**Files:**
- Modify: `POC_PLAN.md` (check off §5.2 iOS Configuration items that now pass; note actuals)
- Modify: `README.md` (iOS status: ⏳ "In progress" → ✅ with the one-line wiring summary, or ❌ with the failure)
- Modify (in the `joymify-app-docs` worktree): `docs/superpowers/specs/2026-07-05-joymify-platform-architecture-design.md` §9.1

**Interfaces:**
- Consumes: Gate 0 verdict from Task 4.
- Produces: recorded go/no-go that unblocks (or blocks) plans 2–3 (contracts UPM, unity extraction, export pipeline).

- [ ] **Step 1: Update `README.md` iOS platform-support section (lines ~111-114) with the actual result and the three wiring facts: UnityFramework Embed & Sign, Thin Binary ordering, Data → UnityFramework membership.**

- [ ] **Step 2: Check off `POC_PLAN.md` §5.2 items ("Add UnityLibrary to Xcode workspace" line 366, deployment-target line 367) that now pass.**

- [ ] **Step 3: Amend the spec §9.1 in `/Users/pasitnusso/workspace/repos/joymify-app-docs`:** replace the `2022_3_ios`-package "smoking gun" sentence with: "`flutter_embed_unity_2022_3_ios` is the Unity-6000-compatible iOS package by design (only Android has a `_6000_0` variant); the gate risk was the unwired Runner target, since fixed." Record PASS/FAIL + date.

- [ ] **Step 4: Commit both repos**

```bash
cd /Users/pasitnusso/workspace/repos/joymify-app-gate0
git add README.md POC_PLAN.md
git commit -m "docs: record Gate 0 iOS embed result"
cd /Users/pasitnusso/workspace/repos/joymify-app-docs
git add docs/superpowers/specs/2026-07-05-joymify-platform-architecture-design.md
git commit -m "docs: amend spec §9.1 with Gate 0 verdict and iOS package correction"
```

- [ ] **Step 5: If PASS → next plans in order: (a) contracts UPM package from atlas-world-svc, (b) `unity/cube-6000` → `joymify-unity` extraction + room join, (c) `export.sh` pipeline. If FAIL → stop; the failure mode decides whether the fix is in-plan (wiring) or architectural (revisit spec §8 Approach C).**
