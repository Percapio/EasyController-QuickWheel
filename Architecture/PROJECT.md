# EasyController - Quick Wheel — project facts

Revised 2026-12-25 (2).

Claude reads this file through an import in `CLAUDE.md`; the auditor (`.github/copilot-instructions.md`) reads it
before every audit. Plans and audits quote the Revised line near their top, so a missed read shows; bump it with every
change. `Architecture/` is pushed to GitHub: keep account, realm, character and guild names out of this file.

- **Facts:** the client, the UI export, `patch_check.py status` and EasyController's code outrank this file, and this
  file outranks Claude's memory. When they disagree, fix the lower-ranked source in the same change.
- **Rules:** this file's Rules outrank a plan's D-numbered decisions. A decision that departs from a Settled entry
  updates that entry in the same change.
- **Entries:** one line where possible. Cite a file with a symbol (function, field, constant), not a line number, which
  moves; plans cite lines in the pinned copy ("Conventions"). A statement about Blizzard's code names the premise that
  re-checks it.
- **Paths:** a path beginning `Blizzard_` is in the UI export, under `_forever_/BlizzardInterfaceCode/Interface/AddOns/`.
  One beginning `EasyController/` or `PersonalAddon/` is a sibling of this folder in `_forever_/Interface/AddOns/`. Every
  other path starts at this folder.

## Domain
A companion addon for WoW Forever, in Lua 5.1. It changes EasyController, a third-party gamepad addon under the MIT
licence ("the dev's"), at run time and from outside, without editing its files. What works is shared with the dev, who
may merge it into EasyController.

| Fact | Where to read it |
|---|---|
| Game type `camelot`, in the `mainline` family | `PersonalAddon/Tools/config.toml` |
| Client build, export date, accepted build | `python Tools/patchcheck/patch_check.py status`, run from `PersonalAddon/` |
| Which exported files load for `camelot` | `PersonalAddon/Tools/common/load_set.py`, `resolve_load_set` |
| TOC interface | `## Interface` in `EasyController - Quick Wheel.toc`; EasyController's own TOC sets the same |
| EasyController's version | `## Version` in `EasyController/EasyController.toc` |
| The EasyController version a patch was checked against | `## X-EasyController-Verified` in our TOC |
| Offline Lua: `lupa.lua51` (Lua 5.1) from lupa on Python 3.12; plain `lupa.LuaRuntime` is Lua 5.5 here | `CLAUDE.md`, "This machine" |

This file records no client build, export date or version number: each client patch changes them, and a stale one here
would be believed. Read them where the table says.

- Forever is its own game. Classic and Mainline knowledge isn't evidence for it. Read the client, the export or the
  user's `/dump`, or ask; a fact that can't be read offline becomes a question or a gated in-game check.
- EasyController updates through the CurseForge app, which replaces its folder. Nothing of ours lives there (R1). Our
  harness loads its installed copy, so an update that breaks us fails the harness.

## Conventions
- Plans are `Architecture/YYYYMMDD-PatchNN.md`, each audited in a sibling `…Audit.md`. A plan records its decisions as
  D-numbers and answers its audit in an "Audit dispositions" section. Their shape follows PersonalAddon's Phase 21/22
  and Patch 05 (`PersonalAddon/Architecture/`).
- Versions: Patch NN takes `0.NN.0` and sets `## X-Patch: NN` (Patch 01: `0.1.0`); `ns.VERSION` in `Core.lua` reads
  `"0.1.0-patch01"`. A patch built again after in-game checks takes the next third digit (Patch 01's revision 4:
  `0.1.1`, `"0.1.1-patch01"`), so the saved diagnostics say which build ran. `## X-EasyController-Verified` names the
  EasyController version the patch was checked against.
- A plan cites EasyController's code in a pinned copy, `Reference/EasyController-<version>/<file>:<line>`, copied byte
  for byte with EasyController's licence when the plan is written, so its lines survive an update. `.gitattributes`
  keeps git from converting its line endings. The game never loads `Reference/`.

## Rules

### The companion
- **R1** Never edit EasyController's files; nothing of ours goes in its folder.
- **R2** Read EasyController only through `_G.ControllerKeyboard` and the internals listed below, each checked before
  use. A missing one stands its feature down with one chat line per session and an entry in `/ecqw`, never a Lua error.
- **R3** A handler of EasyController's that we take over is wrapped: EasyController's runs first, with the same
  arguments, and its answer stands unless the feature needs to change it.
- **R4** Every feature has a switch under `/ecqw`, saved per account. Installing the companion is the opt-in, so
  switches default to on (S2).
- **R5** Only the files the TOC lists load. `Architecture/`, `Tools/`, `Reference/` and `.github/` never do, and no other
  TOC goes in this folder.

### Taint (PersonalAddon's README rules 1–9, as they apply here)
- **R6** Blizzard code never calls ours inline, and we never write Blizzard's variables, tables, frames or settings
  (CVars). The one exception is slash command registration (`SLASH_*`, `SlashCmdList`). Chat output goes through
  `DEFAULT_CHAT_FRAME:AddMessage`, never global `print()`. No pages in Blizzard's Options.
- **R7** Hooks on Blizzard functions are post-hooks (`hooksecurefunc`) doing O(1) work. A post-hook on EasyController's
  functions is allowed under R2.
- **R8** No protected calls from our code, no secure snippets and no key bindings, unless a plan names why (Patch 02
  will). A protected-action refusal attributed to either addon after our change is a critical defect.

### Secret values and premises
- **R9** A client value that can be secret is tested with `issecretvalue` before any comparison, arithmetic or
  concatenation. Secret means unknown, never false.
- **R10** A design relying on Blizzard behaviour adds a row to "Premises", with evidence from files that load for
  `camelot`. The harness's `premises` session re-reads it.

### Invariants
- No design or test may rely on Blizzard's source until `patch_check.py status` reports `UpToDate`. Until then a plan is
  marked not buildable.
- Accepting a client build (`patch_check.py accept`, in PersonalAddon) is the user's decision and the user's command.

## EasyController internals
What the companion reads, as of the version in our TOC's `## X-EasyController-Verified`. A design that reads another one
adds it here in the same change. Files are EasyController's, in `ConsumableWheel.lua` unless named.

| Internal | What it is | Where | Used by |
|---|---|---|---|
| `_G.ControllerKeyboard` | EasyController's namespace (`CK`) | `Core.lua`, its first lines | all |
| `.ConsumableWheel` (`W`) | the wheels module | `CK.ConsumableWheel = W` | Patch 01 |
| `W.Build` | makes the wheel's frames, once, out of combat: from `W:Init` at login, or first from `W:Toggle`, `W:MiniToggle`, `W:PartyToggle`, `W:Fill` or `W:StartPlacement` (placing the wheel from the panel, which shows it) | `function W:Build()` | Patch 01: post-hooked |
| `W.Fill` | fills the wheels' attributes; does its work only out of combat and with `.db` loaded | `function W:Fill()` | Patch 01: post-hooked, to check the stick attributes |
| `.db` | EasyController's saved settings, loaded at its `ADDON_LOADED` | `Core.lua`, `CK:InitDB` | Patch 01: read only to tell whether `W:Fill` did its work |
| `W.frame` | the wheel frame, `ControllerKeyboardWheel` | `W:Build` | Patch 01: attributes read |
| `W.view` | the wheel's drawing frame; its `OnShow` takes the sticks for a wheel other than a D-pad one; its `OnUpdate` calls `W:Track()` | `W:Build` | Patch 01: `OnShow` and `OnUpdate` post-hooked; its capture let go and taken back |
| `W.hold` | holds the sticks up to `HOLD_MAX` after a wheel closes with its aiming stick still pushed; its `OnShow` takes them, its `OnHide` gives them back | `W:BuildHold` | Patch 01: as `W.view` |
| `W.isSmall`, `W.isDpad` | tests of a wheel id: a party or stick mini wheel; a D-pad wheel | near the top of the file | Patch 01 |
| attribute `wheel` | the open, or last open, wheel's id: `c`, `u`, `1`–`8`, `m1`–`m8`, `d1`–`d8`, `p<spell id>`, and from 1.29.0 the tabbed wheel's tabs: `h`, `o`, `i`, `e`, `q<language>`, `w1`–`w8`; EasyController reads nil as `"c"` | `W:Build` sets `"c"`; the `TOGGLE` and `PAGE` snippets; `W:Fill`, when the open wheel is emptied | Patch 01: checked to be a string at every install |
| attributes `ck-stick`, `ck-pstick` | the stick index that aims big wheels; the camera stick's index, which aims party and mini wheels | `W:Fill`, `W:MiniToggle`, `W:PartyToggle` | Patch 01: checked to be numbers after each `W:Fill` that did its work |

## Premises
Blizzard behaviour a design relies on. The harness's `premises` session checks each against the export; a failure means
re-read before building.

| ID | Statement | Evidence | Since |
|---|---|---|---|
| STICK-CAPTURE-ALL | `EnableGamePadStick` takes every stick or none: its one argument is `enable` | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua`, `EnableGamePadStick` | Patch 01 |
| CAPTURE-TOGGLE | An addon can turn the stick capture of its own unprotected frame on and off, in combat too: `EnableGamePadStick` is protected only as `Frame:Show` is (`IsProtectedFunction`, no `HasRestrictions`) | `SimpleFrameAPIDocumentation.lua`, `EnableGamePadStick` and `Show`; EasyController does it from its drawing frame's `OnShow`, which runs when a wheel opens in combat (`EasyController/ConsumableWheel.lua`, `W:TakeSticks`); in game, in combat too (S11) | Patch 01 r4 |
| MOVEMENT-STICK-READABLE | `C_GamePad.GetDeviceMappedState()` gives each stick's `len`, and `C_GamePad.StickIndexToConfigName(i - 1)` names stick `i`, the movement stick `"Movement"` | `Blizzard_GamepadSharedUtility/InputBindingStack/InputAxisBinding.lua`, `IsStickCentered`; `Blizzard_APIDocumentationGenerated/GamePadDocumentation.lua` (neither returns a secret); EasyController's `stickIndex` | Patch 01 r4 |
| SCRIPTS-NEED-SUPPORT | `HookScript` needs a script the region can take (`RequiresAssignableScript`); `HasScript` says whether it can | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua`, `HookScript` and `HasScript` | Patch 01 r4 |
| ~~STICK-HANDLER-TRUE-PASSES~~ | ~~Returning `true` from a stick handler hands that stick back~~ Retired with revision 4: true of Blizzard's own handlers only; the client ignores an addon's answer (S6) | `Blizzard_SharedXML/Blizzard_RadialWheel.lua`, `ProcessGamepadStickInput`; S4, S6 | Patch 01 r1–r3 |
| ~~STICK-NAMES~~ | ~~The handler's second argument names the stick~~ Retired with revision 4: nothing reads the names any more; the client sends `Left`, `Movement`, `Right`, `Camera` (S7) | S7 | Patch 01 r2–r3 |
| ~~FLYOUTS-RIGHT-STICK~~ | ~~The game's class flyouts aim with the right stick only~~ Retired with revision 4: no document relies on it | `Blizzard_GamepadActionBars/FlyoutRadial.lua`, `GamepadFlyoutMixin:OnLoad` | Patch 01 r1–r3 |
| ~~GETSCRIPT-NEEDS-SUPPORT~~ | ~~`GetScript` raises for a script the region doesn't support~~ Retired with revision 4, which calls `HookScript`, not `GetScript`: see SCRIPTS-NEED-SUPPORT | `SimpleScriptRegionAPIDocumentation.lua`, `GetScript` | Patch 01 r2–r3 |

## Review checklist
Claude checks a plan against this list before handing it to the auditor, and the auditor checks it again.

- **Coupling** (R2, R3): an EasyController internal not in the table above; one used without a check and a stand-down
  path; a wrapped handler that doesn't run EasyController's first.
- **Taint** (R6–R8): Blizzard code calls ours inline, reads a value we wrote, or handles our frames; a write to
  Blizzard's state; a protected call.
- **Synchronous events:** a client call that changes shared state runs listeners, EasyController's included, inside the
  call.
- **Secret values** (R9): a comparison, arithmetic or concatenation on a value that can be secret; secret treated as
  false; no stated behaviour in combat or on restricted maps.
- **Premises** (R10): reliance on Blizzard code with no row above, or evidence from a file that doesn't load for
  `camelot`.
- **Handlers:** work above O(1), or a table or closure built, on a per-frame or per-input path. `OnGamePadStick` fires
  per stick event.
- **Re-entrancy:** state shared by handlers, hooks, timers and EasyController's code, when one runs inside another.
- **Lifecycle:** no stated state after `/reload` (in combat too), login, a loading screen, the start and end of combat,
  EasyController updated or disabled, or the companion disabled. SavedVariables reach disk only at `/reload`, logout or
  exit.
- **Bounds:** a table with no removal path or cap; a SavedVariable with no cap.
- **Silent degradation:** a stood-down feature with no chat line and no `/ecqw` entry.
- **Failure paths:** an internal or client read with no branch for missing, raised, secret or nil.
- **Structure:** coupling across files; an abstraction with one caller; an assumption the plan relies on without stating
  it; a hardcoded value that should be a switch.
- **Hand-over:** a feature whose README section doesn't say how the same change would look inside EasyController.
- **Publication:** account, realm, character or guild names in anything pushed (`Architecture/`, `README.md`, the TOC).

## Hazards
- Docs aren't proof of absence: before calling a client API absent, find a Blizzard caller that runs on this client.
- The API docs give `IsProtectedFunction = true` to `Show` and `Hide` as well as `EnableGamePadStick`; on an addon's own
  unprotected frame all three run in combat. `HasRestrictions = true` means refused from tainted code (PersonalAddon's
  PROJECT.md).
- EasyController's comments call its stick capture "like the game's own wheels". On this client the game's wheels keep
  only the right stick (STICK-HANDLER-TRUE-PASSES, FLYOUTS-RIGHT-STICK).
- When a wheel is already open, EasyController shows the next one without hiding its frame, so the drawing frame keeps
  the previous wheel's stick capture (Patch 01 §2.3). Placing the wheel from its panel (`W:StartPlacement`) shows it
  with the last wheel's capture too.
- `GetScript` and `HookScript` on a region that can't take the script raise (SCRIPTS-NEED-SUPPORT): test `HasScript`
  first, and call them in a `pcall`.
- An addon's frame can't hand one stick back by its handler's answer: in game the client ignored 908 `true` answers
  from the companion while the character stood (S6), where Blizzard's own handlers do it (S4). For gamepad buttons
  EasyController found the same, and that only `SetPropagateKeyboardInput(true)` on the frame lets them through
  (`EasyController/ConsumableWheel.lua`, the comment above `FLYOUTS`). For sticks that flag lets both through, the answer
  still ignored (S8). So an addon frame that captures the sticks either keeps both or passes both: never one. The flag
  is also refused from addon code in combat, so it can't follow which wheel is open.
- The game's own camera setting for the right stick is Options › Gamepad, Camera Yaw Speed and Camera Pitch Speed
  (`Blizzard_SettingsDefinitions_Shared/Gamepad.lua`, `RegisterGamepadCameraSettings`: 0.5 to 5, defaults 1.3 and 1).
  The stick's dead zones and the threshold at which it sends its direction keys are gamepad config values that the
  options don't show and only `C_GamePad.SetConfig` changes, which is refused from addon code (`HasRestrictions`).
  No setting holds a camera-stick dead zone either: the client's own strings name dead zones or thresholds only for the
  follow camera's pitch (`CameraFollowPitchDeadZone`), analog targeting (`GamepadTargetingAnalogDeadzone`), walking and
  backpedalling, the cursor, and a test setting (a scan of `Wow.exe` 71427, 2026-12-14). So a camera dead zone that
  applies only while a wheel is open is out of an addon's reach.
- Among override bindings, EasyController observes that "the latest priority binding wins" (`EasyController/Mapping.lua`,
  the comment in `M:Apply`). Patch 02 will rely on it, and must add a premise for it first.

## Verification
- Offline: `python Tools/harness/run.py` from this folder's root. It needs lupa importable by the `python` that runs it
  (`CLAUDE.md`, "This machine").
- The harness loads EasyController's own wheel files (`ConsumableWheel.lua`, and from 1.29.0 `WheelTabs.lua` and
  `WheelLooks.lua`; `EC_WHEEL_FILES` in `Tools/harness/run.py`): every check runs against the installed copy and the
  pinned copy the plan cites, each in a fresh runtime, so no check inherits another's state.
- A new check proves it bites with a mutation pass: one deliberate breakage at a time, a failing check for each, every
  file restored byte for byte.
- After an in-game run, read `EasyControllerQuickWheelDB` from the SavedVariables file, EasyController's `/ec wheel` log
  (it lives only in chat: the user pastes it) and BugGrabber's log. BugGrabber records only the first block per addon
  per UI load (PersonalAddon's PROJECT.md).

## Settled
S-numbers are never reused: a retired entry stays, struck through, with the reason.

| # | Kind | Statement | Evidence |
|---|---|---|---|
| S1 | Decision | The companion never edits EasyController's files. It is shared with the dev first; a merge into EasyController is the dev's call, and then the work moves into their code | Round one, Q2 B (user, 2026-12-14) |
| S2 | Decision | Switches default to on in the companion; a version merged into EasyController defaults them off | Round one, Q3 A; round two, assumption not objected to (2026-12-14) |
| S3 | Decision | Patch 02, LB, RB and A choosing on D-pad wheels with the top slot left to the D-pad, is planned after Patch 01 has been used | Round two, Q5 A; round one, Q4 A (2026-12-14) |
| S4 | Fact | In game, the ping wheel (R3 held) leaves the left stick walking while the right stick picks | User, 2026-12-14 |
| S5 | Fact | EasyController 1.28.4: a D-pad mini wheel leaves the sticks free and the character walks; a stick mini wheel takes them | The user's `/ec wheel` log, 2026-12-14: `open d1 … sticks taken false`; `open m1 … sticks taken true` |
| S6 | Fact | The client ignores an addon's `OnGamePadStick` handler answering `true`: with a stick mini wheel open, the companion's wrapper answered `true` for the movement stick 908 times and the character didn't move | Patch 01, in-game check 2 (user, 2026-12-14, client 71427); `EasyControllerQuickWheelDB.diag`, read off disk: `installs` 2, `missing` empty, `walk` on, `passed` 908 |
| S7 | Fact | The stick handler gets both naming schemes: `Left`, `Movement`, `Right` and `Camera` were all seen (STICK-NAMES) | The same `diag.stickNames`, 2026-12-14 |
| S8 | Fact | `SetPropagateKeyboardInput(true)` on EasyController's drawing frame lets both sticks through while a stick mini wheel is open: the character walks and the camera turns, whatever the handler answers | Patch 01 §9.5's test (user, 2026-12-14, client 71427) |
| S9 | Decision | Walking while a right-stick wheel aims is worth the camera turning with the right stick meanwhile | The user, 2026-12-14, after S8: "I'd rather have this then no walking at all" |
| S10 | Decision | The capture is let go only while the left stick is pushed, so a right-stick wheel keeps the camera still when you stand; and the camera's speed is the game's own setting (Options › Gamepad, Camera Yaw Speed and Camera Pitch Speed): the companion never writes it | Patch 01 round three, Q7 A and Q8 A (user, 2026-12-14) |
| S11 | Fact | The companion can let EasyController's capture go and take it back, in combat too: with a stick mini wheel open the character walks while the left stick is pushed, and the camera holds while it rests | Patch 01 revision 4, in-game checks 2 and 3 (user, 2026-12-14, client 71427); the saved diagnostics: `released` 13, `retaken` 3, `failed` 0; BugGrabber: no block |
| S12 | Declined | "Hold the camera while aiming": taking the sticks back while the right stick is pushed past a chosen point. It would stop the character for the whole flick, a few tenths of a second, and a run starts and stops instantly, so every aim would show as a stutter | Patch 01 round four, Q9 (user, 2026-12-14: "If the new setting means that I stop walking completely in such a way that is noticeable to a gamer's perception, then no.") |
| S13 | Declined | Holding only the camera while a right-stick wheel aims and the character walks, with a second frame that catches just the `Camera` stick event, as HealWheel Forever does | The user's test, 2026-12-25, client 71619: no event caught. It couldn't tell whether the watching frame heard the stick at all, so it doesn't show the method impossible. Dropped by the user the same day |
