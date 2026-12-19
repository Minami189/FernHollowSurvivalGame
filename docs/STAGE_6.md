# Stage 6 · Mutated plants and base construction

## Playtest route

1. Equip the Thorn Blade or caster and travel east or west from camp. Look for the coral triangle over a wild plant. Dodge its marked strike, defeat it, then click its drop nearby. A successful enemy hit should produce one low thump and a short push away from the attacker. Check the push against a tree.
2. Equip an intact plant on the hotbar. Switch items with number keys or the wheel. Check the preview against camp, an occupied tile and open grass. Left click a green tile within 200 units. Switch to a tool to leave.
3. Place a Light Plant beside a Spittermelon and a Hardened Pumpkin across the approach. Lure a briar. Check that the turret picks the nearest visible enemy and the wall intercepts attacks. Try moving the wall during windup.
4. Hover over a structure's base. M starts relocation and left click commits. Right click cancels relocation. H spends matching plant matter on repair. Delete removes a structure and drops one salvage item.
5. Take a second Light Plant to the deconstructor southeast of camp. Press C to process it. At the workbench spend one glow and three wood on a post. Keep the remaining glow in the pack. Place the post and use U over it to fuel it.
6. In a debug build use N for night and B for day. Confirm the post lights at night, pauses during daylight and protects the player away from the fire. Check that a turret without light falls silent. Compare darkness at the edges of both light sources.

## Acceptance coverage

- Combat and acquisition use the same attack paths and pack drops as other encounters. Whole organisms can be planted or processed using the existing deconstructor recipes.
- Light Plants sustain themselves. Pumpkins block movement and take hits. Spittermelons use instant ranged hits with a short tracer and require illumination. Light posts consume glow at night and resist enemies.
- Construction uses 40-unit cells, collision bodies and the existing AStarGrid2D. Placement protects stations, resources, creatures and existing spawn points. A relocation retains health and fuel. Topology changes invalidate cached routes.
- See scripts/garden.gd, scripts/plant.gd, scripts/combat.gd, scripts/player.gd, scripts/night.gdshader and tests/garden.gd. Run the garden test with a window and audio enabled.

## Limits and next stage

See ATLAS.md for the expanded roster and regional encounters. Regeneration zones belong to Stage 11. Plant upgrades belong to Stage 10. The lighting shader displays up to 128 on-screen sources. Survival checks all active lights. Snapshots are in memory until Stage 8. Before adding Stage 7 night waves, decide how enemies prioritize the player, base and outposts. Test large-base upkeep and full-night balance manually.

## Verification
Godot 4.8 passed 238 checks across garden (27), depth (8), soundscape (10), forest (13), effects (36), crafting (39), combat (26), inventory (46), movement (11) and survival (22). Game and editor smoke passed with isolated editor ports. Reviewed the rendered construction preview. The full-night route and subjective sound balance remain manual checks.
