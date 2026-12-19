# Stages 8 and 9 · Journeys and companions

This report describes the original stage release. The [current field notes](ATLAS.md#companion-field-notes) supersede the initial role table. Save schema 2 now supports migration from schema 1.

The cave milestone was removed. Stage 13 follows Stage 11 so later references remain stable. The three overworld bosses stay in their biome arenas. Stage 10, equipment and organism progression, is next and has not been started.

## Play and verify

1. Start a new journey. The first run uses slot 1. Subsequent launches offer saved journeys and any unused slots. Each dawn saves automatically.
2. Gather a few materials, move away from camp, then close inventory and press F5. Use S to save, Q to save and quit, or choose an empty slot to copy the run and continue there. Choose a saved slot twice to discard unsaved changes and load it. Esc cancels a confirmation or closes the menu. A normal window close also attempts to save.
3. Relaunch and select the journey. Check position, clock, supplies and any ongoing wave. F5 followed by R twice restarts the current day. After death, press R once to return to dawn. The failed day’s loot, discoveries, deaths and building changes roll back together.
4. At the deconstructor, combine two units of a plant’s matter with one compatible enemy component. See [the recipe table](ATLAS.md). Equip the result and left-click. In a debug build, F6 and A on a selected plant grant its ally item. Debug changes persist, so use a separate slot.
5. Deploy two allies. Try to summon a third and check that the item stays in the pack. Hover the party order to see roles and health. J cycles Follow, Guard at the current player location and Passive. Passive allies follow without attacking and keep supporting the group.
6. Walk around a wall. Check that followers take a route around it. Leave a guard behind and return after dark. Allies are immune to darkness. Light restores 1 HP per second. A fallen ally frees a slot immediately and stays dead through later saves unless the day rolls back to before its death.

| Role | Plants | Behavior |
|---|---|---|
| Armored | Hardened Pumpkin, Burr Crown, Coalroot | 80 HP, 40% less incoming combat damage, closes to melee |
| Ranged | Spittermelon, Glass Reed, Stormbell | Attacks from up to 235 units |
| Healer | Light Plant, Rosebalm, Sunspire | Adds 2 HP per second within 148 units, including in darkness |
| Protector | Loomfern, Honeyhazel | Reduces incoming combat damage by 25% within 148 units |

Identical auras apply once. Armor and protection are separate and multiply. These values and the two-ally starting limit are provisional.

## Implementation and acceptance

- Stage 8 covers automatic dawn capture, death and voluntary rollback, mid-day resume, slot isolation, repeated restoration and damaged-file recovery. The tests compare whole simulation records, including equipment charges, durability, structures, loot, party IDs, pending waves, random streams, spells and boss volleys.
- Stage 9 covers all eleven partner recipes and rejection of wrong components, four roles, capacity, three orders, wall routing, darkness, light regeneration, duplicate support, death and rollback. The party test crossed a three-block wall by walking around it.
- The main scene and forest initialize Journal after population. Scripts journal.gd, save_slots.gd and save_check.gd manage the menu, slot generations and schema validation. Session and HUD handle death and controls. Combat, Garden and Foraging restore simulation state. Atlas, Companion, Guide and ResourceScatter provide roles, navigation, field notes and spawn clearance.
- Schema 1 uses plain Godot variants, a SHA-256 checksum, and a verified temporary file renamed within user://journeys. Each slot keeps its previous valid generation. Unknown newer versions refuse writes. No older public file format exists. The UI, held inputs, visual effects and debug speed reset on load.

## Verification and limitations

Godot 4.8 on Windows passed the game and editor smoke checks, 19 save checks, 34 party checks and a separate process restart. The journey test saved and quit from the menu, then a new Godot process loaded the elapsed time and inventory. Other passing scripts were guardians, HUD, inventory, crafting, beginning, survival, atlas, garden, encounters, progression, terrain, depth, soundscape, forest, effects, combat, movement and raid. The former survival checks for a new game after death were updated to verify restoration in place.

The accelerated stationary solo test in tests/holdout.gd died during wave five after 17 defeats. Its optional --party scenario with a Pip Archer and a Lantern Imp defeated 20 raiders, kept both allies alive and reached dawn with a minimum player health of 70.65. Enemy balance and the solo setup were unchanged. This result describes one prepared defense. Human difficulty and late-game balance still need playtesting.

Run tests/smoke.ps1 with the Godot console executable. Use --headless --fixed-fps 60 for raid.gd and holdout.gd. Append -- --party to holdout.gd for the companion scenario.

Saves are synchronous and limited to three journeys with no in-game deletion. Profile larger bases before widening that limit. Recovery tests simulate incomplete and corrupted files on Windows. Sudden power loss during filesystem writes and other platforms remain untested. Future layout or schema changes will need migrations.
