[Exploration and five-night balance](STAGE_10_11.md) • [Dedicated multiplayer](COOP.md)

# Night threat portraits

The top-center wave banner shows the direction, countdown and portraits from scripts/night_art.gd. Scouting shows a brief preview and the Dusk Bell reveals the lineup before dusk. Each player sees a silhouette until a living specialist enters their view during play. Previously fought species also count. The personal learned dictionary persists these sightings separately from compass unlocks.

Check the final wave of night 6 with a returning player and a new guest. Compare the Rootbreaker and Lantern Moth portraits before and after contact. Confirm the preview stays clear of the ally command, cooking progress and guide.

# Night encounters and augment limits

The host schedules specialists and tracks one hunt in scripts/waves.gd. See [night tuning](BALANCING.md) for the schedule and recipes. Approach assignments in scripts/raid_tactics.gd are temporary. Attack state, scouting, lures and the surviving Gardener persist through world snapshots. Clients draw warnings and reconstruct hedge collision from host positions. Existing saves can omit the new fields. Offensive picks are reconciled per survivor in scripts/trials.gd.

Automated coverage includes tests/night_roles.gd for caps and saved picks, shielding, staggering, the Piper, pollen, buds, hunts, scouting and Night Seed recipes. tests/raid.gd checks wave spending and escalation.

Manual playtest checklist

1. In a solo test world open F6, use G to advance the day, close the menu and press N. F7 advances to the next warning. Compare nights 3, 6, 7 and 9 in an open field and at a garden with a single gate.
2. Approach tracks in daylight. Check the forecast and first escort count. Check that repeated frontal Storm Bell hits allow the Rootbreaker to finish its bite. Attack from behind to interrupt it and draw it away from the plant. Break the Piper’s sight with a wall.
3. Cut one bud, walk around the other hedge and let the Gardener survive dawn. Save, reload and follow the hunt marker. Each participant should receive one trophy. Check both workbench options.
4. Repeat with separated players on a real network and on Android. Check for lag around dawn, readable warnings, crowded gates and usable dodge routes. Compare sword, shotgun and ally-heavy builds before changing the caps.

# Enemy windups and encounter mix

See [enemy size and encounter mix](BALANCING.md) for tuning. Species size is shared by the local spawn, save restore and multiplayer replica paths. Mottle uses the existing host-driven barrage system. Skipper afterimages use a short history of rendered positions on each client. The changes do not require new save fields.

Check tests/field_update.gd for timing, single hits, wall interception, body sizes, den counts and seeded encounter frequencies. In a two-player run, watch the soil fracture and the Skipper brace, then step sideways as the crystals or glint appear. Verify that inactive afterimages stay behind the moving Skipper. Check a giant at a doorway, then compare Briar and boar warnings with their previous arcs. Test on the phone and a high-latency connection before release.

# Combat and environment polish

Thornburst is a two-shot workbench shotgun. Craft with 3 Barbs from Burr Crown, 4 Wood and 2 Cord. One Barb reloads up to two shots. Nine projectiles each deal 6 base damage across a 73° fan over 185 units with a 1.35 second interval. Splinter keeps its narrower wood spread. Existing weapon damage, collision, drops and world generation are unchanged.

The avatar retains its silhouette and gains gun recoil. The body-only hit response, directional sparks, bouncing damage totals, heavy-hit camera kick and sound layers follow [Svarog’s combat breakdown](https://www.youtube.com/watch?v=vIyxvBYd5ng). The impact layer culls offscreen events, groups hits per target for 85 ms and caps the queue at 28. Host and guest share heavy gun cues on reliable channel 4. Peers derive other hit numbers from health snapshots, so closely spaced hits can combine. The new art uses the existing glyph renderer, with nest themes informed by [The Nest](https://zaebucca.itch.io/adventure-below-the-nest) and [Bug Caverns](https://drozd-studios.itch.io/bug-caverns). Burning Axolotls still emerge from pits. Tree details are cached on load and woodland flowers belong to the terrain draw list.

## Verification and playtest

- Run the normal smoke suite and the additional test in tests/mire_gear.gd. Check the nine-shot spread, the last-slot Barb reload, charged shattering and flame damage.
- Run tests/sun_bench.gd with vsync disabled, then repeat with the user argument --combat-fx to draw the flame jet, charge, barbs and repeated impacts together. Check the captured frame size because the texture dimensions can overreport resolution. On a GTX 1660 at 1920 × 1080, standalone runs averaged 119 / 110 FPS for field / day-12 boss, then 114 / 103 with extra effects. All four 600-frame samples stayed within 16.67 ms. Background workloads, phones and different hardware can vary.
- In a two-player room fire both ways, listen for the shotgun and glass break at close range and check that distant shots fade. Check damage labels against enemies on dark and light terrain. Test the mix, readability and frame pacing on an Android phone and over the relay before release.

# Android touch preview · Stage 14 in progress

See [mobile plan and test checklist](MOBILE.md). Run `Fern Hollow - Touch Preview.cmd` on Windows for a separate solo test profile. The normal Windows launch still uses the desktop controller. Run Fern Hollow - Build APK.cmd for a signed Android debug playtest. Local signature and package checks passed. Device launch and phone performance remain unverified.

Run `tests/touch_controls.gd` with Godot 4.8 at fixed 60 FPS to check touch ownership, aim, dash, charge interruption, pack gestures and basic placement. Check two-thumb reach and input cancellation on an actual phone before accepting the controls.

The touch journey test checks the opening through a placed workbench and a simulated background save. The separate aggro test now uses a known clear layout and checks both sight lines. With seed 27, fiber grass at (1056, 481) intersected the test tower at (1060, 480) and blocked retaliation. Live resource generation is unchanged.

# Windows sprite consistency

The sprite reader normalizes Windows line endings before measuring rows. Git also checks out the multiline art file with LF. Run `tests/catalog_ui.gd` to compare Windows and Unix rows and verify pickup dimensions, inventory centering and ingredient navigation.

# Giant hunts and den placement

The camera controls which scenery is drawn. In co-op, player positions determine active simulation cells and each player's view determines nearby network updates. A distant giant follows its planned route without casting a long visibility ray every tick. Local steering and physical collisions still apply.

Leech founders reuse shoreline candidates from world setup. They check nearby sites first and recheck live obstacles before founding a den. Other founders narrow their spacing checks to dens within reach of their search. Pioneers that have already built today stay out of the night placement queue.

To retest, run `tests/daily_giants.gd` for settlement, reload and shoreline obstruction. Run `tests/boss_load.gd` with `--fixed-fps 60` and each of `-- stag`, `-- queen` and `-- maw` to check pursuit during boss fights. For a rendered check, keep the camera still at dusk in a late save with surviving giants. Check frame times, approach routes, den creation and the next dawn save.

# Desktop interactions and night performance

Right-click to place or use a structure. Middle-click or M starts a move. Left-click still gathers resources, attacks and plants allies. A distant action remembers the original target, walks into range and checks availability before committing. Movement, another command or a slot change cancels the walk.

Tutorial searches check the nearest candidates first and limit partial paths to a local area. The combat grid reuses terrain and site footprints. Local replanning is budgeted, long hunts use a separate grid, and a raider stalled for 0.85 seconds can attack a reachable defense in its way. Basic enemy bodies reuse animated sprite layers. Wildlife and den work is spread across ticks. Dawn and periodic co-op saves write snapshots in the background. Manual saves, loading and shutdown wait for outstanding writes.

Manual checks for this pass

- With guidance on, gather fiber and wood, walk to a distant resource and cancel halfway with WASD. Verify the inventory stays unchanged on cancellation.
- Place a workbench from outside build range. Move the pointer while walking and check that the preview stays on the chosen tile. Rotate a wall, repair it and move it with the middle button.
- Put a Plant Box behind a closer chest and right-click each from solo and guest sessions. Confirm each opens its own storage. Check a door, post, campfire, cooking station and a wire chain.
- At night after day 5, leave one opening in a defended base. Check that isolated raiders use it, crowded raiders can hit an adjacent defense, and enemies replan when the wall breaks. Cross dawn and reopen the saved journey.
- Windows packaging checks the staged PCK against the imported textures before creating a ZIP. Keep the EXE and PCK from the same release together. For a release playtest, compare the meadow and frost berry bushes with the editor.

# Wide view and interface

F11 toggles fullscreen. The camera expands with the available aspect ratio. Check the atlas with V, scroll around the pointer, drag the map, Shift-click a ping and use the player portrait to recenter. Recipes use a five-column grid, arrows, search, and the Ready filter. Gourmet shows every discovered combination together. Green tiles indicate sufficient stock. Check backpack, chest and workbench alignment at 16:9 and wider ratios. Run tests/interface.gd for hit testing. Water highlights are grouped by 384-unit cells, updated every 0.16 seconds and drawn only near the viewport.

# Winter encounters

The surface marker for Rimefang anchors the northern lip of an ice chasm. The ladder descends along the back wall. Moving the marker also moves the collision strips. Regenerate banks and terrain after edits. Swamp lily pads grow in staggered groups over a continuous closed barrier. Atlas.home(1) is the underground encounter. The cave uses separate collision and a baked crystal floor in assets/rime_floor.png. Run the existing terrain generator when editing its outline. The main atlas projects underground players onto the ladder.

Boss entrance timers travel with the existing room snapshots. The host decides when to wake or reset a guardian. Clients draw the room, block movement and display the boss bar locally. The storm schedule follows the shared day clock. Cold and shelter are local to each player.

Run tests/winter.gd for storm, shelter, freeze, travel, barrier and checkpoint checks. The three-player tests/arena_party.gd scenario checks two guests combining damage to interrupt Furball and keeps the host outside while the guests go down one at a time. Confirm the lily pad barrier stays closed for the surviving guest and open after the second falls.

# Northern Mirewood

Reed Narrows and its side ponds, sign and path are retired. Verify open ground at (723, -744), two optional fords, and the reward route from Lantern Island through the grove to Swamp Puppy. Wild planting now tries 96 scattered sites plus two per grove, with additional coverage near paths. The host still generates the shared roster.

Version 16 migrates older guardian homes, adjusts saved pit indices for the two removed pools and fills gaps in existing woodland populations while reserving pending regrowth. Version 15 gets a .before-north-marsh backup when replaced. In a two-player session walk through Willow Ford and listen for local and nearby splashes, then move apart to check attenuation.

# Previous phases 3 and 4

Mirewood now has continuous shallows, deep pockets, an island grove and a reward camp that activates shared ferry travel. The terrain bake blends both sides of a submerged depth boundary independently of the shoreline. See docs/ATLAS.md for the new camp and weather rules.

Save version 15 rebuilds affected site lists, preserves shared storage and adds the island to older four-camp saves. The original fire's presence is saved separately. Additional fires use the existing building records. The host schedules Cinder Vale hazards and applies hits to players still in range. Match client and host versions.

Run tests/floodplain.gd for routes, island rewards, fire lifecycle, saving, cold and quakes. Run tests/flood_party.gd with separate host and guest profiles to check shared camp actions, reward unlock and quake warnings. Inspect the shallow transition at (1440, -1260) and the basin around (-1940, -5280).

# Open waterways and co-op chunks

At this stage three fords crossed short streams. Biome boundaries control climate independently. There are 75 pool shapes including marsh water, ice canyons and pits. Tests in tests/progression.gd close all three fords together and check dry routes to every grove, vault and lair.

Save version 14 updates resource placement, relocates surviving guardians with their remaining HP and checks player positions against new ponds. Version 13 files get a .before-headwaters backup on replacement. Use matching host and guest versions.

WorldChunks indexes sites in 640-unit cells. The camera draws nearby sites with a margin. Collision and growth remain world-wide. The host merges each player's 5 × 5 area, skips distant idle wildlife and sends nearby ordinary enemies and wild attack warnings per guest. Bosses and projectiles stay shared. Run tests/chunk_party.gd in two separate profiles with --host and --join 127.0.0.1 and the same room code. Verify 50 disjoint cells merge to 25 at camp and the guest sees the correct local scout.

# Previous river prototype and square world

The 14,400 × 14,400 world uses 16 terrain sections, a square overview and a 720 × 720 navigation grid. The river starts near snow and ends in wetland. Three walkable crossings replace bridge gates. Unconnected side paths reach outer groves. Green and red signs distinguish Willow Ford from the two riskier routes. The lab still anchors the main trail.

Version 13 expands legacy fog at the old world coordinates, rebuilds resource sites, and retains old repair flags as region visits. Co-op shares region discovery and compresses the joining snapshot. Use matching versions. For a local check run tests/river_party.gd with a host and guest in separate profiles. Check tests/progression.gd with MAP_SEED 407 and 24317. Walk the green crossing, follow the stones to the vault, inspect the southern reed beds and follow the snow trail around the ice canyon. Check V and Map Studio Fit.

The later floodplain changes supersede this prototype.

# World painting tools

Launch [Map Studio](MAP_STUDIO.md) from the project folder. The editor loads the playable scene in a separate viewport and writes only drafts until Apply. Layout-specific save folders keep the existing world intact. The editor and test runner stay under tools and tests, outside release exports.

Run Godot with --headless --script res://tests/map_studio.gd --quit-after 60 to check brush strokes, resources, collision, undo and draft persistence on the stock world. Add -- --stage without the frame limit for an isolated terrain regeneration. Check a painted bank and a filled gap in Playtest, then reload the original draft. Confirm a fresh game can gather placed items and that the previous layout still has its original saves.

# Border and guardian pass

Save version 11 refreshes outer resource placements from the current terrain template when loading versions 9 and 10. The three arena outlines, natural borders, atlas and encounter timings are described in [the atlas](ATLAS.md#guardian-battles). Regenerate the ground and ice wall textures together using the terrain instructions there.

Run the smoke suite and tests/guardians.gd. For multiplayer, launch tests/arena_party.gd with one --host and two --join 127.0.0.1 processes, separate profiles and usernames, and the same --code. Check for a PASS on all three. The scenario steps through the torrent, a geyser, the farthest-player leap, simultaneous ice falls, and a lava ring with one safe player. For visual checks open V, follow both sides of the crossings and watch the warning circles from opposite sides of each room.

# Blessings, arena trials and traveling projectiles

Version 8 converts legacy enemy ingredients in the pack, chest, loose drops and discovery list. Plants still require processing. Run tests/trials.gd for pickup and redeployment, repairs, hostile targeting, bullet travel, victory rewards, saved choices and a full trial circuit. Inspect the seven dash bars after two quick taps, listen for the rising fanfare and check the alternate lanes in Gurgle. Press Y after each guardian and follow the gold ring after the third.

# Guide bar and enemy facing

The top notification bar pairs the current objective with its arrow. During gathering, check the icon, action and remaining quantity for sticks, vines and flint. Try Space during the intro, then dash after waking. Only a successful dash clears the lesson. Save and reload to check it stays dismissed.

Cross behind a Quillback, Spittermelon or boss during windup. The attack marker should follow until commitment while the sprite keeps its starting orientation. Melee sprites stay upright during turns.

# Ranged attack warnings

Enemies aim during windup. A gold marker means the target has locked. Check a Quillback by crossing its facing direction before release, then changing direction after launch. Try leaving a Frost Maw field during its last 0.30 seconds and standing inside for the next cast. Check simultaneous boss warnings for separate lock times.

# Automated Windows builds

The Windows release workflow publishes a tested ZIP on pushes to main and on manual runs from main. The packaging script also works locally with the Godot 4.8 console executable, matching Windows templates and an output directory outside the project. Check the release asset, extract the folder and launch the game to verify distribution.

# Field and survival update

The pack holds 20 items including the eight hotbar slots. Chests share a separate 30-slot store. Hover for stats, click for a fading item name and switch slots to cancel a consumable during its 0.45-second use. The workbench shows item purposes. The guide in scripts/field_guide.gd follows missing materials, crafting, placement, processing, mixing and deployment. Returning to the fire takes priority near dusk.

Wild plants reseed near their former location after one or three dawns. Save version 4 preserves the regrowth queue, exploration, hit reactions, current charge and tutorial progress. Older inventories expand without moving their items. Save version 5 shortens each full cycle to ten minutes. Nights grow from three to five minutes. Earlier saves retain the fraction of the current phase and resource regrowth already completed. Verify that the day 1 clock reaches dusk at seven minutes and that day 11 splits evenly.

Manual checks
- Fill the last pack and chest slots and compare item stats on hover.
- Switch away during the eating animation, then finish a second attempt.
- Dodge a Skipper after its charge starts. Step out of a Mottle thrust and check the double glow and follow-up timing on Swamp Puppy.
- Check Rose Sprite healing after two seconds, Glass Reed petals and the mobile Lantern Imp at night.
- Follow the arrows from an empty pack through the first ally. Check the return and stoke reminders at dusk.

Stage 10 remains next. The current mobile party limit is two and has no progression unlock.

# Exploration and equipment

V now opens a fogged atlas with a percentage explored. Each journey records visited cells, including its dawn checkpoint. Version 4 reads earlier saves, reveals the saved position and restores 45 uses to legacy normal swords and Thorn Blades in inventory, chests and loose drops.

Hold left-click on any occupied slot, then release over another visible slot. The hotbar, backpack and chest all support dragging both ways. Shift-click transfers to the other container and right-click selects half. Dragging outside cancels.

Manual checks
- Try a chest swap after selecting another item, then cancel a drag outside the pack.
- Follow a winding path and reopen V. Save and resume to verify the route and hidden landmarks.
- Check the warning whispers, then the claw and growl together on darkness damage. Repeat with a Lantern Imp nearby to verify shelter.
- Hit a nearby enemy as it turns home, then stop attacking and let the chase expire.

# Deconstructor and combat controls

The deconstructor uses the same searchable recipe list as the workbench. Each ingredient circle shows available and required quantities, including a nearby chest. Gray icons mean the ingredient is short. Select Mix or press Enter. The hovering F marker tracks the same nearest target as interaction. Left-click with food or medicine selected uses one dose. X still works.

For local testing, double-click Fern Hollow - Test Tools.cmd in the workspace above outputs. F6 opens the field guide after entering a journey. Use arrows to browse, Enter to spawn, I for a drop or item, R for ingredients and A for an ally kit. This launcher uses the installed Godot editor and local saves. Keep it outside the Windows package.

Manual checks
- Stand between the bench and deconstructor. Move closer to each and press F.
- Try one, two and three ingredients, including a shortage and a chest supplying the balance.
- Try food at full hunger, a patch when hurt, and dragging a sword on the hotbar.
- Check one and two targets with the normal sword and confirm normal walking speed returns after the swing.
- Find a wild Rosebalm in the starting basin. Save after harvesting and check it stays gone on reload.

# Windows playtest

Use the Windows Playtest release preset. Ship the executable and PCK together with the controls and notices. The release excludes tests, tools, documentation and previews. Run tools/notices.gd with an absolute output filename after `--` to generate engine notices and append the audio credits.

Development shortcuts are off by default. To enable them locally, launch the Godot editor binary from the project folder with `--path . -- --dev-tools`. Exported games ignore this option. The ordinary map, save slots and journey controls remain available. Tests/playtest.gd checks the default controls, boss recovery and compatibility with saves from before this change.

# Rimefang encounter

[Expanded ice arena](../previews/IceArena.png). The rock ring, pursuit limits, ability boundaries and music range have grown by 30% in radius. Both entrances remain open. The starting layout still uses the previous sampling mask to keep resource keys compatible with existing saves. Tests/ice_probe.gd checks site identity, clearance, engagement and the 15-frame Ravage intervals at 60 Hz. Snowballs move at twice their previous speed. Tests/guardians.gd checks the 20% attack speed increase and two-second recovery, including queued claw follow-ups and overlapping casts.

# Journey menu and field music

F5 opens the [journey controls](../previews/PauseJourney.png). M saves and returns to [slot selection](../previews/ClearJourney.png). Select Clear, then Erase permanently to remove a slot and its backups. Esc cancels. F5 from the defeat screen returns to the slots with the dawn checkpoint. A new journey begins with the wake-up animation. Press Space to skip, release it before dashing.

[Repeat pickups](../previews/SmallPickup.png) show an icon and count. [Discoveries](../previews/SwordSweep.png) retain their banner. The blade keeps its equipped size and the shorter slash retains its damage and reach. Four outer dens join the opening region. Existing worlds add missing outskirts on load while retaining destroyed den records.

The Score node handles exploration, combat, darkness and boss priorities. A single music player fades fully out before it switches loops. Tests/journey_menu.gd uses a temporary folder for destructive slot checks and verifies wake-up, track selection, handoff and wave audio.

# Wilderness and combat update

See the [encounter and equipment guide](ATLAS.md#survival-and-equipment), [in-game lineup](../previews/Frontier.png) and [filtered workbench](../previews/RecipeSearch.png). These notes supersede the earlier recipes, encounter and hunger rules below.

F interacts or collects a nearby drop or resource. C uses a workbench in reach. Click Search or press / in the pack, chest or crafting screen. Enter ends text entry. The Ready tab checks the actual materials available, including nearby storage. Discovering each ingredient once is enough to retain the recipe. F6 in debug builds lets you spawn creatures or grant new equipment.

Save version 3 migrates earlier snapshots in memory. Boss health keeps its previous fraction. Existing dens start their three-day clock on the day of migration. The smoke script includes tests/frontier.gd.

## Manual checks

- Try a final axe swing, then cook one piece of meat at a lit fire. Check the new sounds, hunger and health changes.
- Search a chest with a full pack. Dots reserve the positions of filtered stacks. Clear search before moving those items.
- Approach a den, kill one defender, leave and watch survivors return. Revisit before and after dawn. Shoot a leech nest from shore.
- Watch a companion keep its target, then move far enough to recall it. Dodge the final part of a hex and stay near the plant.
- Leave light for five seconds, then return. Watch for eyes, whispers, one 50 HP hit and a reset.

# Controls and party movement

[HUD preview](../previews/FieldHUD.png). F interacts, E opens inventory and C opens hand crafting. Both dials show points out of 100. Enemy walking speed has an 85% floor. Companions roam and reposition in combat. Save records include the remaining shared Hart cooldown and companion movement goals. See [field notes](ATLAS.md) for details.

# Orchard Hart and healing

The [grass shield and healing preview](../previews/GrassGuard.png) shows a staged combat encounter. Survival routes incoming damage through the deployed Hart check. Saves retain the remaining immunity time, capped at two seconds when loading the former berry transformation. Removing the Hart prevents future triggers. The current shield lasts to expiry.

# Companion artwork and abilities

See [the field notes](ATLAS.md#companion-field-notes) for the revised eleven hybrids and both fire plants. The [lineup](../previews/Companions.png) and [staged in-game view](../previews/HybridPreview.png) come from the Godot renderer. The party limit and recipes are unchanged. Save version 2 migrates existing version 1 snapshots in memory on load. Tests/hybrids.gd covers skills, effects, migration and all eleven textures. Tests/lineup.gd renders the roster.

# Stages 8 and 9 · Journeys and companions

[Stage report, controls and remaining playtests](STAGE_8_9.md). F5 opens saves and daily restart. R after death restores dawn. J cycles party orders. The next stage is equipment and organism progression.

# Stage 7 · Night wave survival

See [Stage 7](STAGE_7.md) for encounter rules, extension points and test controls. The player is the primary wave target. Blocking defenses are secondary targets. Stage 8 now persists both directors.

## Forest atlas expansion history

See [the atlas and field lab guide](ATLAS.md) for current controls, combinations and manual tests. Equipping a plant or kit activates placement. The 20× area expansion, regional bosses and deployable hybrids follow the player’s request ahead of the wave stage. These additions cover parts of the later ally and exploration roadmap. No night waves or disk saves were added.

## Stage 6 — Mutated plants and base construction

Use the [Stage 6 report](STAGE_6.md) for controls, validation and outstanding playtests. The camp chest now starts without organism samples. Acquire intact plants from combat first. Stage 7 was subsequently requested.

## Stage 5 history

Stages 0 through 5 implemented. Eleven recipes, two fixed stations, discovery, nearby chest costs and selected caster refills are active. All seven Stage 5 criteria passed within the current in-memory save scope. Godot 4.8 windowed at a 100 FPS cap passed 30 crafting, 26 combat, 41 inventory, 11 movement and 22 survival checks. Both game and editor smoke passed on the final run. Reviewed camp and recipe screen captures. Run Godot console with --path . --script res://tests/crafting.gd to repeat crafting tests.

Manual checks
- [ ] Press K with no supplies, then with a single vine. Check the empty list and the short Braided Cord recipe. Collect flint and a stick and check C at the workbench for tools.
- [ ] Select 5, spend charges outside the menu, move away, press K and refill. Check only the selected caster changes.
- [ ] Process a collected briar husk, braid cord from vines and craft a caster. Check a full pack and out-of-range stations reject crafts without consuming anything.
- [ ] Test the wooden bench north of spawn with two berries and one cord. X consumes the resulting ration from the selected hotbar slot.

Finite plant samples, passable preplaced stations and in-memory discoveries are intentional test limits. Replace samples when plant acquisition arrives. Building and station damage await their roadmap stages. Revisit the fixed-size recipe list before adding more recipes.

## Historical Stage 4

Stages 0 through 4 implemented. Stage 5 subsequently authorized. All nine core combat criteria passed automated checks. Godot 4.8 windowed at a 100 FPS cap passed 26 combat, 41 inventory, 11 movement and 22 survival checks. Game smoke passed. Strict editor smoke still failed on socket binding. Reviewed attack warning frame. Repeat via --path . --script res://tests/combat.gd with the console executable.

Manual playtest pending

- [ ] Head east. Select 5 and hold left mouse while moving. Confirm charges fall and trees stop spores.
- [ ] Use 6 near a briar. Dodge the red mark before impact. Check readability in darkness.
- [ ] Click the husk to pick it up. Test empty caster transfers.
- [ ] Assess dense forest pursuit and overlapping attacks. Three placed creatures only. No respawn, refill or save files yet.

## Historical Stage 3

Stages 0 through 3 implemented. Stage 4 subsequently authorized. The fire now fades smoothly and uses real inventory wood. The pack, hotbar, storage and world resources are active. All seven Stage 3 criteria passed automated checks. Godot 4.8 ran 30 inventory and 22 survival checks windowed plus 11 movement checks headless at a 30 FPS cap. Game smoke passed. Editor smoke still fails on socket binding. Reviewed night and chest frames.

Run Godot console with --path . --script res://tests/inventory.gd from the project folder. Use default tuning. Inventory snapshots are in memory. Save files, tool crafting, upgrades and storage destruction are deferred. Lost starter tools cannot yet be replaced after despawn. New input shortcuts are hardcoded in foraging.gd pending configurable controls. Validate smaller windows and prolonged play by hand.

- [ ] Walk southwest to a tree trunk. Select axe with 1, click three times, then click the drop to collect the wood. Check wood and tool wear.
- [ ] Select pickaxe with 2 near a boulder. Left-click to gather. Try hand gathering flint, vines and berries.
- [ ] Use 1 through 8 or wheel to select. Q drops one, Shift+Q drops all, click to retrieve. X eats. R repairs the selected tool while alive.
- [ ] Open I or Tab. Click source then destination. Right-click source to move half. Escape closes. Confirm time still runs.
- [ ] C by chest northeast of fire. Shift-click to transfer. Leave range to close. Verify the first eight pack slots appear only in the hotbar.
- [ ] At night compare the gradual light fade with the safety message. Confirm danger closes the pack.

## Historical Stage 2

Stages 0 through 2 implemented. Stage 3 was subsequently authorized. The clock, fire, hunger, health, grace period, HUD, pause and debug time controls are active. Replace temporary wood in Stage 3. Full save and rollback remain deferred. Before balancing, assess day fuel drain, warning clarity and first-night difficulty by hand.

Godot 4.8 ran tests/survival.gd windowed (22 checks) and tests/movement.gd headless at 30 FPS cap (11 checks). Game smoke passed. Strict editor smoke still reports socket binding errors. Tested phase boundaries by advancing simulated time. Full real-time cycle and mobile layouts remain untested.

Run the console executable with --path . --script res://tests/survival.gd from the project folder. Use default tuning for these regression tests.

- [ ] F5 then E near the fire. Confirm one less wood and up to two minutes added.
- [ ] P to pause and resume. F3 reveals controls. T toggles acceleration. B and N reset day or night in debug builds.
- [ ] At normal speed press N, leave the ring and return within three seconds. Repeat and stay outside until death. R starts fresh.
- [ ] Compare hunger drain while moving and stationary. Check transition colors, fire expiry, and relighting.

## Historical Stage 1 complete — Fern Hollow

Stages 0 and 1 complete. Stage 2 was subsequently authorized.

The forest replaces the title screen. All seven Stage 1 criteria passed automated checks on Godot 4.8. Both smoke modes passed. Ran tests/movement.gd with 11 passes per run at 30 FPS cap headless and 120 FPS cap windowed (vsync disabled). Reviewed the rendered frame. Caps are test settings, not performance measurements. Repeat with the console executable and --path . --script res://tests/movement.gd --max-fps 30 --headless or replace the last two arguments with 120 --disable-vsync. Graphical tests save forest.png in the project .godot cache.

Manual playtest pending
- [ ] F5, move with WASD, compare diagonal and straight speed, release to stop.
- [ ] Circle the mouse while moving and at camera limits. Check the white chevron.
- [ ] Tap Space moving and idle. Check amber recovery and mint ready ring.
- [ ] Try sliding and dashing against trunks, rocks and edges. Check F3 visibility.
- [ ] Evaluate speed, dash feel, edge visibility and resizing. Placeholder art and fixed camera limits need review before expanding terrain. Mobile adapter and persistence remain deferred.

# Stage 0 — foundation

Stage 0 complete on Godot 4.8 stable. The launch scene and required documents are present. No gameplay or external dependencies. Stage 1 was subsequently authorized.

## Earlier validation on 4.5.1

Empty workspace except work and outputs. Git 2.54 could not inspect the parent due to access restrictions. PowerShell and Node 24 available. Verified portable Godot 4.5.1 against the release SHA-512 digest. Counted 17 roadmap stages.

Headless editor opened main.tscn and exited 0 with Windows get_system_dir errors. Strict smoke check remains red for these errors. Initial game launch failed writing user://logs. With process-local APPDATA pointing at work and an explicit writable log, the headless game loaded main.tscn for three iterations and exited 0 without errors. No graphical check or user data persistence test. Recheck normal profile paths before relying on saves.

## Godot 4.8 validation

The supplied Downloads installation reported 4.8.stable.official.6b1d9928d. The first editor run loaded the main scene with Windows folder lookup errors. Subsequent strict headless game and editor checks passed using process-local APPDATA and LOCALAPPDATA under work and a project cache log. Windowed game startup ran five iterations on GTX 1660 OpenGL Compatibility and exited 0. Visual appearance, resizing and normal profile paths remain manual checks. Fresh sandbox profiles may repeat the first-run errors.

## Repeat checks

From the project folder run tests/smoke.ps1 with the full Godot 4.8 console executable path as its argument in PowerShell. Expect both game and editor to pass on an unrestricted desktop. The test fails on engine errors.

- [ ] Import project.godot in Godot 4.8 stable and inspect the Output panel.
- [ ] Press F5. Historical title check superseded by the Stage 1 forest checklist.
- [ ] Resize the window, check centering, then stop with F8 and inspect errors.
- [ ] Add stage-specific regression checks before each subsequent approval.


## Stage 1 art revision

Replaced placeholder scenery and avatar, added a segmented cooldown display and hid debug text until F3. Reviewed the windowed frame and reran all 11 movement checks at both caps successfully. Game smoke passed. Strict editor smoke flagged socket binding errors with other Godot processes active. Recheck on an isolated editor launch. Verify edge visibility and scarf motion in manual play.

## Morning art revision

Leaf-green ground, neutral paving and golden shafts of light that fade over the first 45% of daylight. No changes to survival timing or safe coverage. Reviewed day and night renders and reran all 22 survival checks successfully.

## Stage 3 visual revision

Simplified the meadow, dirt path, trees, rocks, scout and chest. World items and inventory use the same cached sprites with per-material colored outlines. Moved several gathering sites clear of trees and removed dark drop tiles. Reviewed morning, night and storage frames. Godot 4.8 passed 30 inventory, 22 survival and 11 movement checks after the revision.

## Stage 3 gathering revision

All forest trees and boulders now supply wood and stone. Approach the trunk or rock, click three times with the correct tool, then click the drop to collect. Check for passable stumps and rubble. Bushes, vine tangles and flint outcrops also leave pickups. Single loose repair supplies remain collectible by hand. Godot 4.8 windowed rerun passed 41 inventory, 11 movement and 22 survival checks. Reviewed tree harvest and ground loot visually.

## Stage 5 action feedback

Seven original synthesized WAV effects cover wood, stone, flint, vines, berries, deconstruction and workbench crafting. Godot 4.8 windowed at a 100 FPS cap passed 36 effects tests including master audio capture and all 130 existing checks. The first test quit mid-saw with active playback. Effects now stop on scene removal and the test verifies completion. Final run had no engine warnings or errors. Repeat using --path . --script res://tests/effects.gd with audio enabled.

- [ ] Listen for pitch variation when repeatedly gathering. Check material colors and local shake.
- [ ] Process a plant and verify bubbles beside the result. Press a trail ration at the bench and listen for sawing.
- [ ] Adjust Effects volume_db in main.tscn after listening on target hardware.

## Interaction and foliage revision

C toggles the closest reachable building using the same target as the HUD. Walking away closes its menu. Bench and deconstructor views filter recipes and K shows hand crafting. Chest access uses the existing interaction radius independently of crafting supply reach. Vine and berry hits now use layered leaf rustles. Nine new crafting checks cover proximity, switching, filtering and closing. The inventory test allows simultaneous impact sounds to finish before shutdown.

## Forest ambience and click gathering

Left-click each strike and loose pickup within reach. Only intermittent daytime bird calls remain in the ambience. Non-tree nodes move on new runs and regrowth. Tree positions and dropped items stay authored or player-directed. The 175 existing checks and 12 forest checks passed, including 50 layouts, restored RNG state and attack suppression. Run tests/forest.gd with the Godot console using --path . --script res://tests/forest.gd. Test scenes now drain playing audio before quitting.

- [ ] Compare bird level against gathering in daylight, then press N to verify ambient silence.
- [ ] Click a canopy and trunk near the player, collect the result and try a distant target.

## Soundscape and idle behavior

Quieter daytime bird mix, dirt and grass steps, spore and thorn sounds, positional briar calls, idle breathing, blinking and short wandering trips. Combat snapshots include home, waypoint, idle time, return mode and random state. Fixed terrain hit type checking and immediate pursuit loss. Windowed Godot checks passed across eight scripts including tests/soundscape.gd. Review the mix by walking off the path and watching the creatures east of camp. Footstep classification approximates the painted path edge.

## Depth and resource timing

Trees and boulders now sort against the player and briars. Timers count elapsed simulation cycles from harvest. Godot 4.8 passed 211 checks across nine suites, including tests/depth.gd comparing rendered overlap and one-cycle returns. The tree timer assertion now runs immediately after harvest before a screenshot advances time. Inventory checks verify three-cycle timers, safe regrowth and collision. Manual check: walk around a canopy from north to south and verify front/back transitions.

### Recorded forest audio
Grass cycles through six recorded steps. Stone and flint use rock breakage. Daytime ambience blends a 48-second field recording with quiet bird calls. See AUDIO_CREDITS.md. All 203 checks passed across soundscape, forest, effects, crafting, combat, inventory, movement and survival.

## River progression playtest

The Level Design Book chapters on [gates](https://book.leveldesignbook.com/process/layout/typology/gates) and [wayfinding](https://book.leveldesignbook.com/process/blockout/wayfinding) informed the repair requirements, recognizable landmarks and one-way return routes. See [the atlas](ATLAS.md). The winding banks and partial reveals also draw on [Radiator’s open-world design analysis](https://www.blog.radiator.debacle.us/2017/10/open-world-level-design-spatial.html).

Tests/progression.gd measures reachability from camp, not just room-to-room distance. Tested seeds 407, 1, 20, 137, 560, 1197, 2391, 3728 and 6145. The graphical seed 407 pass additionally checks dashes, alternate latch access and boss access before opening return routes. Boss kills and materials are simulated. Follow up with human playtests to measure discovery time, crafting fatigue and encounter difficulty.

## Empty start and Mirewood

Fresh runs open with a skippable wake-up animation. No starting items or bird loop. Collect sticks and loose flint and harvest vines by hand for the first tools. The axe doubles as a melee weapon. Equipped items appear in hand. The first pickup shows newly available recipes and plays a discovery chime. The starter basin has at most one den. The west bank is now swamp terrain with cypress and willow variants.

Run tests/beginning.gd with a graphical Godot build for the opening, crafting, den limit, sound triggers, axe damage and rendered previews. Tests that need equipment use tests/fixture.gd.

## Stage 7 crafting and lab revision

Current recipes and controls are in [the atlas](ATLAS.md). Recipe.matches checks which material types are in reach. Crafting.transact validates exact quantities and available space. Foraging keeps the one-time unlocks and field lab recovery flag in its snapshot. The old per-recipe discovery field has been removed. The workbench remains in camp. A Deconstructor Core is unique to the field lab and is recoverable after salvage.

- [ ] Start empty. Gather sticks, vines and flint. Verify the first complete set triggers a notification and that K excludes the axe and pickaxe.
- [ ] Move a required ingredient to the chest. Verify the workbench can use it in range and the hand menu updates outside storage reach.
- [ ] Walk northeast of camp to the flask sign. Press C twice and confirm a single Deconstructor Core. Return to camp, craft with 4 stone, 2 sticks and 2 flint, place the kit and process an intact plant.
- [ ] Salvage the machine and collect its core. A dropped core or machine kit should persist beyond the normal drop lifetime.

Run tests/beginning.gd and tests/crafting.gd with a graphical build for the opening, station selection, filtered lists and construction checks.

## Stage 7 plant sketch revision

The field sprites, held plants and icons use scripts/botanical_art.gd. See docs/ATLAS.md for the revised effects and previews/Roster.png for the designs. Boss silhouettes draw on the broad antlers of moose, luna moth wings and alligator snapping turtle shells. The player sketch supplied the plant designs and behavior changes.

Use F6 to compare hostile and placed specimens. Check a wild Loomfern slow, a Honeyhazel cast and recovery, a Stormbell strike at night and Burr Crown contact before and after the central plant dies. tests/atlas.gd covers the timing and trait changes.

## Stage 7 plant motion and sound

All eleven species sway or breathe in place. Windups gather colored particles and play a rising cue. Wild ranged attacks lock the target position for 0.62 seconds. Burr Crown checks contact during a 0.14-second windup. Placed attackers check range and line of sight again on release. Cooldowns account for the windup to preserve repeat attack timing.

Use F6 to compare wild and placed plants. Dodge a Stormbell circle, let Honeyhazel hit and watch for leaves, then step away from a Burr Crown before contact resolves. The staged video is previews/PlantAttacks.mp4. The effects test captures the master audio bus and checks particle cleanup. Allow at least 2500 frames when running it at 100 FPS.

## Stage 7 field interface

The heart and food rings show the fraction remaining. Hover for exact amounts. The time pointer travels clockwise from the left edge through daylight on top and night below. Hover for time until dusk or dawn. Fire fuel is shown above the hearth and turns red at one log of remaining fuel. The round map, hammer and pack buttons support clicks and V, K and I. The large item icon follows the selected hotbar slot.

Run tests/hud.gd with graphical Godot. Check the map, crafting and inventory buttons, inspect dials while crafting, and compare the fire at full, low and zero fuel. See previews/FieldHUD.png and previews/NightHUD.png.

## Stage 7 exploration and combat revisions

Fresh runs require a hand-crafted workbench. Follow the flask signs north to the damaged lab. Trails branch around lakes and rejoin near the main objectives. The [Level Design Book on flow](https://book.leveldesignbook.com/process/layout/flow) informed the reconnecting paths. Its [cover chapter](https://book.leveldesignbook.com/process/combat/cover) informed the paired exits and open fighting floors. Crags block movement, projectiles and enemy navigation. Bosses return to their clearings. Remote wildlife detection grows gradually. A released attack spends its cooldown even if the target dodges.

- [ ] Gather the workbench materials and place it from the hotbar. Use both northern routes on the trip to recover the core and return.
- [ ] Visit all three clearings and draw the guardian toward each exit. Check visibility behind rocks, wild pursuit and safe return paths.
- [ ] Dodge wild Honeyhazel and move a target out of range of a placed Spittermelon before release. Check that only the canceled charge retries immediately.
- [ ] In tests/progression.gd vary MAP_SEED to check the gates, groves, bosses and access to the lab. Tests/terrain.gd sweeps each marked segment with a player collider.


## Biome and treasure pass

Added snow-covered crowns and ridges, fractured ice, ember pits and a shared trail mask. Three optional rock enclosures hold escalating guard groups and one-time rewards. Tests in tests/progression.gd cover bridge gating, treasure reachability, full packs and snapshot restoration. All 92 checks passed across each of nine map seeds. See [Atlas](ATLAS.md) for locations and rewards.

Rosebalm petals, Spittermelon seeds and the pumpkin stomp have separate animations. The garden test distinguishes canceled charges from released attacks that miss. Compare previews/Bloom.png, Fork.png, Frost.png, Watch.png and Ravine.png.


## Shallows and guardians

Fixed the split-color pond beside the western fork and added a bake check against new ponds spanning a palette boundary. Snow coverage now preserves tufts and patches of underlying grass. The Swamp Puppy arena uses passable shallows matched to the movement and avatar masks.

Added three original boss sprites and twelve attacks from the reference sheet. tests/guardians.gd checks movement, telegraphs, damage, timing, tracking, interruption and move state. See previews/Pond.png, Snow.png, Puppy.png, Gurgle.png, Screech.png and Meteor.png.

- [ ] Compare the difficulty of a melee-only run and a ranged run against each guardian.
- [ ] Check warning readability during a night wave.


## Guardian projectiles

Added expanding Smack bubbles, directional snow on every claw and Ravage swipe, and sand volleys timed to Cinder Maw's dives and returns. Reviewed previews/Smack.png, Ravage.png and Breach.png. All 96 guardian assertions passed, along with combat, atlas, encounters, progression and game/editor smoke checks.

- [ ] Compare melee and ranged survivability when sand rings overlap.


## Guardian size and attack speed

Enlarged boss bodies and colliders by 50%, sped up attacks by 25% and increased Rimefang pursuit speed by 30%. Gurgle now has a widening cone and the swamp shallows obscure Swamp Puppy's legs. Reviewed GurgleWide.png, PuppyWet.png, RimeLarge.png and MawLarge.png in previews. All 156 guardian checks passed. Combat, atlas, progression and game/editor smoke passed.


## Guard patrols, hotbar dragging and boss variation

Added two guards to each treasure enclosure and a three-enemy patrol at the ruined lab. The starter basin now favors Light Plants. All nine tested seeds passed 97 progression checks each. Reviewed previews/LabPatrol.png and previews/MireGuards.png.

Drag between hotbar slots with the left mouse button. The inventory suite checks moves, swaps, merges, cancellation and dragging with the pack open. See previews/HotbarDrag.png.

Weighted boss choices replace the fixed rotations. The guardian suite samples 10,000 choices per boss and checks each normal move's rapid repeat, cooldown and chain limit. [Atlas](ATLAS.md) lists the weights.


## Guardian half-health phase

Added the [half-health phase](ATLAS.md#half-health-phase), enlarged Rimefang's attacks and expanded Meteor. The growl can be regenerated with node tools/growl.cjs. Reviewed previews/MarshRage.png, TripleBite.png, IceRage.png, FireRift.png and FireRage.png. All 236 guardian checks passed along with combat, atlas, progression, encounters, soundscape, effects and game/editor smoke.

- [ ] Compare melee survival against overlapping triple attacks and ranged survival against paired ice casts.


## Guardian cooldowns and balance

Each guardian tracks ability cooldowns in gameplay seconds across both phases and combat snapshots. Swamp Puppy's double chance is now 10%. Rimefang's slash reach and attack speed were reduced by 20% from the previous balance pass, with pursuit unchanged. Cinder Maw's Devour deals 110 damage within 102 units. Rift reaches 89.1 units. See [Atlas](ATLAS.md) for all cooldowns. The 283 guardian checks passed.

- [ ] Check the difficulty of dodging Devour after a Rift slow with dash on cooldown.

## Augment update

Added tiered den, boss and trial drafts and the L augment viewer. Restored Frost Maw’s ice field and changed Quillback to a five-shot burst. Existing Quickstep stacks still apply.

## Weapon implants and rewards

Added physical augment drops, first-time guidance, per-weapon XP and implant sockets. R reloads the selected ranged weapon. Frost Maw now locks aim 1.5 seconds before impact. Orchard Hart immunity lasts five seconds.

Starter guidance now checks routes and supplies missing tutorial materials near camp. Weapon levels trigger a socket lesson. Select a socket to replace its drop. R takes 1.5 seconds to reload while moving at 40% speed. Hit flashes are confined to enemy bodies. Sunspire uses healing marks and chance modifiers now add percentage points. In the developer menu, L raises the held weapon by one level.

## Field book, settings and old lab

- Click the small book beside the backpack. Filter by All, Found or Unread and select a known recipe result to open its entry. Esc pauses solo games or opens the live co-op room. Use the small gear there for settings. Esc returns to the menu before resuming. Collect a stick, inspect its gold badge and check that reading it clears only that entry. Discover a sword and reopen the book to see the recipe above hidden results. Scroll each pane independently. Old enemy extracts appear only in saves that discovered them.
- Settings stores Music, Game sounds and Skip tutorial on this device. Both sliders span 0–150% with 100% as the original mix. Skip suppresses guide prompts and removes tutorial crafting locks. It preserves normal recipe discovery and progress. Re-enable to resume.
- The old lab has two Briars. Dens stay at least 800 units away. Older saves relocate nearby active dens when a valid site is available.
- Run tests/field_book_test.gd with an isolated, fresh Godot profile. Run tests/progression.gd and tests/encounters.gd for the lab and surrounding wilderness.

## Co-op combat and exploration

Teammate markers are shown on the V map. Mobile lanterns light the ground for teammates, and co-op companions share ability visuals. Resource and creature sounds fade with distance. Sword swings take precedence over resource interactions. The host handles single claims for augment drops and guarded vault rewards. Downed players' mobile companions stop attacking. Revives and team-wipe respawns return with 20 HP.

Planted allies and mobile companions have twice their previous base HP. Base ally damage is halved before augments. Bosses have triple their previous HP. Existing boss saves retain their remaining health percentage.

To check co-op interactions, run tests/coop_interactions.gd with a local playing host and one guest, each with a fresh profile.

## Night lighting

At night, place a Light Plant about 235 units from a lit campfire and walk a Lantern Imp past both. Verify smooth falloff between sources, including when the plant crosses the screen edge. Darkness damage still uses the individual shelter radii.


## Crossroads, co-op audio and equipment

The old lab now links three gated routes with guarded detours and return bridges. The terrain generator uses the same borders as collision and the atlas. Save version 9 rebuilds the wilderness and fog for old maps. Characters and pets return to the clearing with inventory, unlocks and trophies. Structures and planted allies move to open tiles in the clearing. The first save retains the previous file with a .before-crossroads suffix.

Manual checks
- Walk the three forks, check each shortcut from both banks and inspect the V map.
- Hover the campfire and press M, then walk and click a green tile. Check Esc, fuel, darkness, resuming a save and dawn rollback.
- Connect a guest, move the fire and compare positions. Walk and swing close together, then repeat beyond 620 units.
- Level a worn tool, check the additional uses, repair it and compare the tooltip after reloading.

## Winter audio, combat and pickups

- Cold stacks play a frost cue. The local blizzard loop fades in and out. Ravage opens with a wolf roar and marks ten staggered arcs using shared arena hazards.
- Rimefang alternates claws with non-roll abilities. The cave stays bright and sheltered while the surface clock continues. Boss HP scales with the connected party.
- Returning enemies respond to damage and alert neighbors. Defeated plants shake before the host resolves their drops. Pending outcomes persist across saves.
- Updated weapon timing, durability, companion recipes, field book previews, stack limits and drag-out drops. Placed fires share the starter artwork and HUD gauge. Removed the waterfall over the snow-edge pond.
- Regression coverage includes tests/rebalance.gd and tests/arena_party.gd with a host and two clients.

## Rimefang reinforcements

Tail Whip reaches 207.5 units and Screech reaches the cave rim. Every icicle volley drops one giant Frost Maw shared by the party. Frost Maws commit to the marked ground immediately and cast at 1.5 times the old rate. Giant enemies now use their enlarged sprite and hitbox on clients too.

## Arena recovery and icefall balance

Empty arenas restore 5% of boss maximum health per second immediately. Each icicle volley rolls once for a 50% chance to summon one ordinary Frost Maw. Existing icefall giants load as normal Frost Maws at the same health percentage.

## Rimefang follow-up fix

When all three eligible skills are cooling down after Claw, Rimefang warns and fires a snowball fan instead of stopping in melee range. The cast preserves existing skill cooldowns and the 0.17-second recovery.

Rimefang can start Tail Whip anywhere within its 207.5-unit damage radius. The previous 81-unit trigger could keep him chasing a player already inside the attack. Icicle volleys now roll once at 50% for a normal Frost Maw.

## Frame timing

F3 samples completed rendering frames over the last second. It reports FPS, average, 99th percentile and worst frame duration in milliseconds, and physics frequency. Movement uses physics interpolation between ticks. Co-op actors already smoothed from snapshots use their network motion directly.

## Homestead

At a workbench craft a timber wall with two wood and one stone or a timber door with three wood and one cord. Craft one floor in the pack from one wood or one stone. Craft stone walls at the workbench for four stone each. Click to snap to the 40-unit grid within 200 units. Walls and doors automatically align with adjacent panels and form corners or junctions. R rotates free-standing walls and doors. Floors remain fixed at 40 by 40. Adjacent walls and doors shift inward so the inner face meets the floor edge. Place one building on a floor tile. The building takes selection priority and moving or dismantling it keeps the floor intact. Use F or left-click to open or close a nearby door. Wood and stone impacts and the door latch are audible nearby. Step out of the doorway first. Left-click timber walls and doors with wood or stone walls with stone. M moves a piece and Delete salvages it.

Manual checks: place neighboring pieces along both axes, cross both floor types and walk through a doorway. Save and reload. Confirm the door stays open. Seal the room, watch a wave breach it, then repair another wall from inside. Check the same changes from a guest. At night check that a distant giant pursues a living player. Automated scenarios are tests/homestead.gd and tests/homestead_party.gd.

Artwork uses original pixel drawing routines. Reference for timber caps, doors and floor patterns: [Meadowkeep Interior](https://yetiancai.itch.io/meadowkeep-interior-588-tiles-autotile-walls-animated-furniture-16x16-godot-4).

## Public performance overlay and night modifiers

F3 toggles frame timing for everyone. Developer controls and their hints still require testing mode. Wave enemies now have host-selected, saved modifiers with animated tells. Legacy saves retain a single modifier when present. The current format stores up to three distinct modifiers per wave attacker. Electric uses the Stormbell strike animation and a fixed dodge marker. Check tests/aggro.gd for first-attacker priority and tests/plant_decay.gd for six-day planted lifetimes. Check tests/night_traits.gd and run tests/night_party.gd on a host and a guest. Manually compare a normal opening wave to the later enlarged monochrome bodies, electric side arcs, pulsing turquoise silhouette afterimages, green leaf collars, scarlet horns, body flames and rising embers and violet crystal crests. Check combinations at rest and while moving. Swift uses recent positions and clears on teleports. Ember draws fire behind the body and along its lower edge. Frenzied moves Electric arcs outward. Confirm attack warnings retain their original range, especially on enlarged Skippers and Frost Maws. Check F3 twice in a standard game and verify that N, B and T remain locked. In F6 select a Foe, check up to three modifiers and press Enter or click Spawn. The selection persists between spawns. Clear all returns to normal spawns. Drops & uses shows the previous recipe information. Bosses and wildlife ignore selections. See tests/modifier_menu.gd. For solo testing with --dev-tools, open F6 and press G or click the day button repeatedly to skip to the next dawn. Resume to run daily updates and save the new dawn. N sets night and F7 advances to the wave warning. Test nights 4 and 9 for the second and third modifier unlocks.

The L reminder appears after each augment selection, including repeat upgrades, and clears when the player opens the augment list. Only the first selection gets the tutorial arrow.

Night hunts beyond 800 units use one background path search at a time on a separate obstacle grid. Nearby enemies still use local steering. Run Godot with `--headless --fixed-fps 60 --script res://tests/boss_load.gd -- stag` and repeat with `queen` and `maw` to compare day 1 and day 12 combat times. This benchmark excludes rendering. Use F3 to check frame times during gameplay.

### Plant storage and creature motion

- Craft a Plant Box at the workbench with 4 wood and 2 cord. The first planting shows a 16-second tip with tutorials enabled. A placement ring marks the 240-unit collection radius.
- Each box stores 15 stacks of plant extracts. Once a second the host collects eligible ground stacks that fit. Personal rewards, whole plants and excess stacks stay on the ground. Collection pauses while a guest edits the box. F opens it and dismantling spills its contents.
- Coalroot produces Ember every two minutes. Removed its extra flint timer. The chest, workbench, deconstructor and Plant Box have distinct kit icons.
- Restored the previous creature, plant and boss animations after sprites stretched during play.
- Verify with tests/plant_box.gd. For visual checks, plant beside water, place a box inside the ring, then compare ground and flying allies while moving and fighting.

### Waking up and reclaiming space

- Restored the original sleeping and wake-up animation. Space still skips the sequence.
- One extra axe hit clears the stump and releases its building footprint. It costs one durability and gives no extra wood. Clearing persists until the normal regrowth timer relocates the tree.
- Delete returns the matching kit for all buildings, including the initial fire, floors, walls, doors and posts. Remaining fuel and the post switch travel with the kit. Contents spill separately. Enemy destruction still destroys walls.
- Run tests/recovery.gd and tests/chest_storage.gd for recovery and persistence. In co-op, a guest should be able to clear a stump and dismantle a workbench with the host seeing one kit.

The Plant Box uses a smaller sprite and shadow. Its shaded 240-unit collection circle follows the placement preview and appears when hovering a placed box. Verify both states in tests/plant_box.gd.

### Crafting, station art and scenery

- Workbench, chest and deconstructor have dedicated pixel sprites. Inventory, hotbar, storage, recipe slots and ground pickups use native sprite dimensions with transparent padding excluded for centering. Slot limits only shrink art that exceeds its bounds. Verify all items with tests/catalog_ui.gd.
- Select a highlighted ingredient or mixer input to see its unlocked recipe. Previous recipe returns to the prior selection and filter. Crafting still checks the nearby station, tutorial, materials and inventory space.
- Terrain, water, trees, boulders, crags, grass and work stations use two world units per source pixel. Low ledges have their own silhouettes. Fiber grass uses the original bramble sprite with its original height and mirror variations. Regenerate with node tools/foliage.cjs and the terrain workflow in ATLAS.md. Keep the map editor brush preview at the same density.
- Mineable stone samples each destination pixel to avoid gaps where the rock face tilts. tests/catalog_ui.gd checks all three rock silhouettes for enclosed transparency.
- Sprite outlines use dark foliage, bark, rock or ice colors on exposed pixels. Bake the contour before the translucent shadow so shadows never have outlines.
- Static contact shadows return on dry ground. Removed directional lighting and the video toggle. Wind, waterline tint, nighttime darkness and light radius gameplay remain independent. Run tests/catalog_ui.gd for density checks and tests/sun_bench.gd with --disable-vsync for a rendered movement sample in the clearing and near the swamp boss.

### Light Wire

- Craft three Light Wires at the workbench from one cord and one Light Plant matter. Select wire and click a Plant Box or post, then the receiving post. Each link costs one wire per 120 world units rounded up. The preview shows required and available wire. While holding wire, right-click to cancel, or right-click a post without an active preview to reclaim its input.
- The host checks connected boxes once a second. Each Light Plant matter adds 60 seconds, distributed nearest in the chain first up to 120 seconds per post. Partial units carry forward to downstream posts. No matter is spent until at least 60 seconds fit across the network. Manually switched-off posts stay off. Moving or dismantling a node drops its connected wires.
- Test crafting, priority, recovery and persistence with tests/light_wire.gd. Run tests/wire_coop.gd in separate local host and guest profiles to check guest wiring and host fueling.

### Field resources and wildlife

- Light posts have a copper lantern, with blue glass when unlit and a gold core when lit. Fiber grass and berry bushes block movement at the roots (6 and 19 world units). Passing within 36 units bends grass, which settles over 0.46 seconds. Harvest disables collision and regrowth moves it.
- Plains use the original fiber grass. Swamp foliage, snow caps and cinder-colored variants use the resource's current biome, including after regrowth. Run tools/foliage.cjs to regenerate the sprites. Check tests/foliage_contact.gd for root collision and movement.
- Chickens and crabs wander until damage makes them and same-species neighbors within 190 units flee for three seconds at 85% of player speed. Fatal hits also alarm the group. Check tests/gourmet.gd.
