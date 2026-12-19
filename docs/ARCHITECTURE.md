# Architecture proposal

scenes/main.tscn owns a fixed tree layout, movable resource colliders and a debug-only readout. scenes/player.tscn combines a floating CharacterBody2D with a bounded Camera2D, avatar drawing and a replaceable Desktop controller. Desktop calls advance once per physics tick with movement, facing and dash intent. The body owns dash direction and timers. Future player snapshots must include position, aim, velocity, both timers and dash direction. Keep presentation and device state transient. Add scenes by feature, scripts/components for shared behavior, data for typed Resource definitions and assets by medium as needed. Keep tests outside production scenes.

## Ownership and flow

- Stage 1 composes a test world, player body, camera and debug overlay. A device adapter supplies movement intent, aim and dash requests. The body resolves physics on fixed ticks. Presentation reads results. This boundary permits later touch input without binding simulation to a local device.
- From Stage 2 a session owns time and active areas so area transitions cannot reset the clock. Survival queries logical emitter coverage independently of rendering. HUD reads the session each frame.
- Inventory owns slots referencing stacks or unique instances. Resolve immutable definition IDs through a catalog. Validate costs, capacity and outputs together before committing crafting or transfer changes. Equipment references instance IDs.
- World occupancy owns placement validity. Navigation consumes changed cells. AI reads targets and routes, then submits attacks to damage handlers. The wave director consumes time and valid entrances.

## Persistence contract from the first stateful feature

Give authored entities explicit unique keys and generated entities a saved ID counter. Save plain records keyed by ID, never node paths or engine object IDs. Each feature defines capture, restore and a round-trip test as it arrives. See GAME_DESIGN section 5.17 for coverage. Include area IDs, active actions, cooldowns, wave queues, RNG streams and pending events.

At a completed simulation tick capture a detached snapshot. Each slot generation contains schema version, sequence, immutable dawn snapshot and exact resume snapshot. At dawn replace both together. On death or restart discard resume and rebuild from dawn, including discoveries. Suppress spawn rewards during restore. Validate IDs and definitions, instantiate once, resolve references in a second pass, rebuild derived caches and notify views once.

Under user:// write a temporary generation with checksum, flush, close and verify before same-directory atomic rename to a fresh generation name. Retain the previous valid generation. Ignore incomplete writes, migrate supported older schemas in memory and reject newer formats without overwriting. Verify rename and crash recovery on target filesystems in Stage 8. Test interrupted writes, repeated restores and conservation of items across rollback.

## Stage 2 implementation

Session runs after movement, owns survival.gd and passes actual motion and campfire distance to the simulation. The clock splits elapsed time at phase, fuel and exposure boundaries. A radial shader uses the same radius in viewport coordinates. Its pixels never decide safety. The in-memory snapshot covers survival only. Player motion and scene state remain separate.

## Stage 3 implementation

The survival model owns one Pack. Its first eight indices form the hotbar. Refueling spends from this pack. Item Resources in data define limits, gathering and repair costs. Runtime dictionaries carry counts and per-instance fields. Pack validates room before insert, moves entire records on swaps and deep-copies split stacks. Foraging owns the chest, authored site IDs, drop IDs and timers. Its detached snapshot complements the survival snapshot. PackUI keeps source indices until a destination click without removing items from simulation.

Forest registers each solid layout cell with Foraging using its grid coordinates. Site changes and snapshot restores synchronize collision and rendering. Trees and boulders defer regeneration while the player overlaps their footprint. Harvest creates a timed drop independent of pack capacity.

## Stage 4 combat

Combat samples player aim after movement and before survival advances. Shared Vitality rejects friendly damage. Layer 1 is terrain, 2 player and 4 briars. Swept spore queries check terrain and briars. Directional melee checks sight lines. Only direct hits send alerts. The creature view renders the destination captured at windup. AStarGrid2D routes around blocked terrain and is invalidated by site changes. In-memory combat records retain spawn identity, actor state, active spores and recovery. Rebuild paths after restore. Inventory records retain ammo.

## Stage 5 crafting

Recipe Resources define stable IDs, costs, station, discovery item, output and refill behavior. Foraging provides current range checks, nearby storage and discovery snapshots. Crafting simulates ingredient removal and output insertion on detached Pack copies. Commit replaces both slot arrays only after success. Preview uses the same validation. Refills update one selected instance. UI stores indices and reads current stacks each frame.

## Action feedback

Foraging emits struck only for accepted resource hits. Recipe previews never emit processed. Successful workbench actions use the saw cue. Deconstruction recipes opt into bubbling through the deconstruct flag. Effects owns per-cue audio players, cosmetic randomness, short-lived fragments and draw offsets. Crafting also draws the live bubbles in its panel so they remain visible over the world. Collision, drop positions and save data are independent of feedback.

ResourceScatter owns a separate RNG whose state is captured with gathering sites. Placement checks buildings, other sites, tree crowns, player, enemies and drops. Exhausted retries defer a site rather than bypassing clearance. Boulder redraws and collision updates use the saved position and invalidate combat navigation. Ambience uses independent cosmetic randomness.

Combat emits attacked for successful actions. ActionEffects plays cast and swing sounds and tracks distance walked. Forest classifies the ground from the authored path curve. BriarView handles animation and positional calls independently from patrol RNG. Briars check prospective movement against physics before wandering and resume idling near home after losing the player.

The forest and Combat use Y sorting. Independent Sprite2D nodes share obstacle ground positions. Ground shadows, stumps and rubble stay in the base drawing. Hit offsets affect sprites and leave physics fixed. Harvest timers use regrow_days times two configured phases and snapshot remaining seconds.

## Stage 6
Garden owns the placement grid and live Plant bodies. Its preview has no collision layer. Foraging snapshots include plant records. Combat invalidates cached routes on topology changes, and physics rays check intervening cover. The HUD projects sources into the night shader. Survival uses world distance independently of the gradient. Player recoil passes through move_and_slide.


## Stages 8 and 9

Journal joins the capture methods after the forest populates. Its physics priority of 50 runs after Session and Waves. Each slot has an independent generation sequence under user://journeys. SaveSlots verifies the payload checksum before decoding plain variants. SaveCheck checks the two records against the current forest layout, catalog, party and encounter definitions. The forest is the single area. Restore resets transient UI and effects, resynchronizes resource colliders and bridges, restores party IDs and actors, then rebuilds the navigation grid lazily. Static plant actions use target coordinates. Boss volleys remember companion names across restore.

Atlas.ROLES maps each recipe plant to its companion role. Garden handles deployment, persistent IDs, shared commands and support effects. Companion handles movement, engagement and rendering. Keep new combinations in FLORA and ROLES together.


## Companion ability update

BotanicalArt supplies the same pixel glyphs to Icons and CompanionView. Companion owns timed actions, target keys and impact positions. Garden provides area queries, combat effects and auras. FireFlora updates both wild and friendly plants. Save format 2 includes plant heat, ally skill state, player bush duration and enemy stun. Version 1 loads with those actions idle. The old file is unchanged until the next successful save.
