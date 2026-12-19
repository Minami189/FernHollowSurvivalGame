# Stage 7 · Wilderness and night raids

## Playtest

Start fresh. Camp should have no preplaced attackers. Only the three remote guardians exist at load. The starting basin has at most one den. V shows dens as colored rings. Approach one to read its preferred species. A den is a habitat marker, so it can be temporarily empty. Try the F6 lab for individual species.

In a debug run, N starts night, F7 advances to the next warning, T toggles accelerated survival time and B switches to day. F7 also starts night from daytime. Avoid skipping ahead while surrounded. The warning names the expected compass directions. Attackers can change approaches if terrain, construction or player movement blocks an entrance.

Keep light and fuel available. Watch for orange marks beside raider health bars. Mottles take more hits. Later Skippers telegraph a ranged strike. Move off the mark before impact. Enemies chase the player, attack destructible plants in the way and retreat at dawn. Distant bases do not pull separate waves. Defeated enemies drop their normal unprocessed remains. Retreats award nothing.

## Tuning

The Godot resource data/encounters.tres uses exported defaults from scripts/encounter_rules.gd. The two directors share the rules and maintain separate timers, random streams and snapshots.

- 42 wild plants replace the previous 101. Ten grow in groves and 32 scatter. Three scatter rolls favor the starting basin beyond camp. The remaining rolls favor the outer forest. Special plants still respect regional progression.
- The 640-unit camp exclusion applies to natural spawns. The first population attempt occurs after 15 game seconds. Subsequent attempts alternate between dens and the wild. Den rolls favor their species 82% of the time. Blocked dens fall back to open wilderness. Dens are not destructible.
- The daytime roaming target starts at 18 and increases by four per day to a cap of 62. Night adds six to the target before the cap. Ordinary wildlife stays at dawn. Spawning pauses above target until losses create space.
- The first five nights schedule 20, 25, 39, 45 and 63 attackers across 5, 5, 6, 6 and 7 waves. Groups increase by one per wave. Growth caps at 10 waves, 16 attackers per group and 30 simultaneous raiders. Congestion or inaccessible entrances can reduce actual arrivals. Dawn cancels outstanding groups.
- There is a 12-second warning. Entrances are directional sectors around the player. Raiders start offscreen, clear of structures, with a navigable approach. The director retries if no entrance is safe. It never bypasses river collisions. Movement uses ordinary physics time even when the survival clock is accelerated.

## Extending the roster

Add an enemy definition in scripts/atlas.gd under FAUNA, including the drop and component. Non-boss entries automatically join the roaming, den and wave pools. Set opening and late weights in the rules resource. Optional ranged variants supply their attack reach. Assign an appropriate FLORA partner to support biological combinations. Dedicated artwork and new attack mechanics need their own implementation.

Add a plant to FLORA, including matter, companion partner and color. Use TRAITS for hp, light, healing, resource production or turret behavior. A species is common unless included in SPECIAL. Registration, generic plant art, inventory, placement, lab recipes and the scrolling field guide use these definitions. Keep at least one common species and one non-boss enemy.

## Verification and limits

Tests/encounters.gd exercises density, den rolls, warnings, pursuit, snapshots and regional spawns. Tests/raid.gd runs a physical attack, dawn retreat and wall breach before stepping through the first five nights with groups removed between dispatches. Tests/holdout.gd simulates the first night with prepared defenses and automated melee at fivefold survival speed. Run the last two headless with --fixed-fps 60. These simulations establish mechanical feasibility. Human difficulty and pacing still need playtesting.

Combat snapshots include both directors. Disk persistence and daily rollback remain Stage 8 work.
