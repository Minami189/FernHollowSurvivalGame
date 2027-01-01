# Stage 14 Â· Android first

Keep one campaign, one simulation, the existing multiplayer protocol and the Windows release workflow. Start in landscape with the existing 960 Ã— 540 logical canvas, expanded to fit the screen. Keep physics at its existing rate. A desktop preview tests routing and layout. It cannot establish phone performance.

## Try the first prototype

On Windows, launch `Fern Hollow - Touch Preview.cmd` from the project root. The launcher uses the installed Godot editor and sets a temporary app data directory under `.godot/touch-profile` for that process. Clearing the editor cache can clear this test progress. The preview has no cheats, Windows update prompt or room launcher. Use the mouse as one finger. WASD is available for testing movement while aiming.

| Gesture | Result |
| --- | --- |
| Tap the opening scene | Wake immediately |
| Drag the left stick and tap Dash | Move and dodge |
| Tap a tree, a drop or a building | Approach and gather or interact with the target |
| Tap Open, Gather or Break | Use the contextual action for the nearby building, pickup or resource |
| Hold a mobile ally for 0.55 seconds | Check HP and abilities or return it to your pack with its current health. Hold the Lantern Imp to ride or dismount |
| Hold a planted ally for 0.55 seconds | Fill the ring, then tap Move and place it again, or tap Destroy to dismantle it. Tap elsewhere to cancel |
| Equip Bloom Compass and tap Use | Ping a species you have hit for 60 seconds. Switch items freely. Cooldown starts on activation and lasts 180 seconds |
| Select a hotbar slot | Equip, then tap the large right button to use, attack or gather |
| Hold Attack or drag from it | Aim at a visible hostile or override the direction manually. Aim manually for passive wildlife and sleeping bosses |
| Hold then release the Ice Blaster | Charge and fire. Canceling the finger or opening the pack cancels the charge |
| Tap the backpack, map, hammer or book | Open that screen. Use Back to close |
| Drag between pack and chest cells | Move stacks. Releasing outside cancels |
| Hold a pack item for about half a second | Select half a stack for transfer or open a weapon's sockets |
| Equip a kit, tap a tile, tap Place | Confirm construction. Turn changes free wall orientation |
| Tap the ally order or the new augment notice | Cycle orders or open the corresponding choice or review |

The touch layer lives in `scripts/touch_controls.gd`. Movement, aim, attack and contextual interaction feed existing campaign logic. Only menu gestures use translated pointer events. The action button for nearby interactions shares the desktop F path. The Android preset disables automatic touch-to-mouse duplication through a platform-specific project setting. The normal Windows release ignores the preview flag.

## Build the Android playtest

Double-click **Fern Hollow - Build APK.cmd** on Windows. The script exports a debug-signed solo playtest to `build/fern-hollow-android.apk` and checks the signature, package name and architectures before replacing the previous APK. It uses a separate editor profile in `.godot/apk-profile`. Logs go to `.godot/apk-export.log`.

This machine has the Godot 4.8 stable Android debug template, Android Studio JDK 21, SDK platform 36, platform tools, command-line tools (latest), Build Tools 36.0.0 and an existing standard Android debug key in `%USERPROFILE%\.android\debug.keystore`. Keep that key outside Git and reuse it for in-place updates. Override Godot, Jdk, Sdk or Key via the matching parameters of `tools/build_android.ps1` on another machine. This is not a store signing configuration.

Transfer the APK to a 64-bit Android device and open it, or use `adb install -r build/fern-hollow-android.apk` on an authorized test device. Package `com.minami189.fernhollow.playtest` supports ARM64 and x86-64 with minimum API 24. Check the opening scene, simultaneous movement and attacks, crafting and background recovery before distributing it.

## Open issues before a phone playtest

- Confirm installation, launch, background recovery and frame times on a physical phone. No device was connected for the local export check.
- Solo background saves use the existing validated save path. Measure that synchronous write on a phone. A simulated pause cannot verify OS termination timing.
- The desktop room menu and co-op exit flow restart the process with command-line arguments. Plan an in-process session switch for Android. Joystick spectating and held revive input are wired for future testing, but the touch preview only offers solo slots.
- The first pass covers common prompts. Some secondary screens retain keyboard labels, hover-only information and small hit areas. The safe-area conversion covers the new controls. Existing hotbar, menus and HUD still need device checks at the screen edges.

## Audit and rollout

1. **First playable controls.** Desktop currently feeds Player.advance, but Combat also polls the left mouse button. Add independent touch IDs for movement and attacks, a dash tap, nearest visible hostile aim with manual drag override, and an action for nearby interactions. Keep weapon cooldown, Ice Blaster release, hunger, stamina and collision in the existing simulation. Keep auto-walk for gathering. Protect hotbar selection and menu taps from firing weapons. Clear input when a finger is canceled, focus changes, the player dies or a modal opens. Reuse the move vector for ghosts and hold interaction for revival.
2. **Finish the survival loop.** PackUI, Recipes, Guide, SocketPanel and FieldBook use hand-drawn hit rectangles. Replace hover with selection details, expose split, drop, stack transfer and sockets, and require confirmation before dropping outside the pack. Recheck all 26 pack slots and 30 chest slots. Replace keyboard-only prompts, enable a software keyboard for filters and room fields, and test the cooks, compass, augment choices and pet commands. Add map pinch, pan and a distinct ping action. Give construction a movable preview with confirm, rotate, cancel, move, dismantle and wire controls. Protect world actions while menus are open.
3. **Android lifecycle and packaging.** Keep the Windows update helper out of Android. Handle system Back, focus loss, resume and process death. Verify asynchronous dawn saves, exact solo resume and rollback. Do not save over a guest's host. Test reserved names on a fresh device, dropped connections, rejoining through invites and exclusive chest edits with a Windows host. Mobile hosting needs separate suspension tests. Keep tools editor-only. Prepare a separately signed Android test package with internet permission, verify imported textures and preserve the application ID and signing key between updates. No change to automatic Windows publishing.
4. **Device validation.** Check 16:9 and 20:9 phones, a 4:3 tablet, cutouts, gesture navigation and text entry. Test repeated movement, aim, dash and interrupted charge with real fingers. Measure frame-time percentiles, memory and heat on a phone from first spawn through dusk, a day 11 giant wave, a crowded base, Rimefang, a blizzard and dawn. Compare solo and guest. Target 60 FPS (16.7 ms per frame). Profile world chunks, lighting, transparent layers, AI routing and saves before reducing cosmetic work. Verify play without a physical keyboard from a fresh slot to a crafted shelter and first night.

## Implementation references

- [Godot touch input](https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html) and [event propagation](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html) inform touch ownership and menu precedence.
- [Godot scaling](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html) and [safe display bounds](https://docs.godotengine.org/en/stable/classes/class_displayserver.html#class-displayserver-method-get-display-safe-area) guide placement. Check actual devices against [Android touch target guidance](https://developer.android.com/guide/topics/ui/accessibility/apps) of at least 48 dp. Logical game units are not dp.
- [Android setup](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html), [network permissions](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html) and [lifecycle handling](https://docs.godotengine.org/en/stable/tutorials/inputs/handling_quit_requests.html) cover packaging and interruption risks.

## What to measure on the first phone

Use [Godot's GPU optimization guide](https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html) and [Android game optimization tools](https://developer.android.com/games/optimize/overview) to distinguish frame pacing, rendering cost, simulation spikes and thermal throttling. Record the phone, resolution, game version and save used for each comparison.

| Situation | Compare | Next experiment if slow |
| --- | --- | --- |
| Lit base at dusk | Same camera, 1, 8 and 32 light sources | `night.gdshader` loops over up to 128 emitters per screen pixel. Try a lower-resolution lighting layer while keeping the world and controls sharp. Preserve logical light coverage. |
| Day 11 with giants | Before and after a distant giant begins pursuit, then while placing walls | Profile `combat.gd` grid rebuilds and `hunt_planner.gd` jobs. Compare simulation time with rendering time. |
| Holding Attack in a crowded base | Standing still, auto aim and manual aim | Measure the six-tick scans and line-of-sight tests. If costly, narrow candidates with local spatial queries before testing visibility. |
| Blizzard and boss projectiles | Same fight at native and reduced render resolution | Check transparent particle overdraw. Reduce cosmetic density before touching gameplay cues. |
| Dawn and interruptions | Warm autosave, backgrounding, force-stop and resume | Compare save duration with the previous checkpoint. Verify no duplicated stacks, missing buildings or revived enemies after normal resume. |

## Repeatable checks

Run `tests/smoke.ps1` with the Godot 4.8 console executable. It includes `tests/touch_controls.gd` and `tests/touch_journey.gd`. The journey test supplies known drops near the starting position and uses touch input to pick them up, craft cord and a bench, place it, open the station, and check that suspension saves the bench only in the resume snapshot. It uses its own save folder. Test acquisition and thumb reach in a normal unseeded world separately.
