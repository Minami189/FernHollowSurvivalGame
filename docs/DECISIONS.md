# Stage 0 decisions

- Provisional working title Forest Survival. Target Godot 4.8 stable standard edition with Compatibility rendering for a simple 2D baseline. Verify effects and frame costs on mobile later. Start at 960 by 540 with nearest filtering. Revisit integer scaling when sprite sizes are known.
- Keep startup declarative. Empty component libraries would impose interfaces before gameplay tests. Introduce persistence records early to avoid retrofitting identity in Stage 8. Full snapshots favor correctness at a memory cost. Measure before optimizing.
- Require approval for wave targeting before Stage 7. Compare base, outpost and player pressure during exploration. Check that blocked paths expose attackable walls. Multiplayer death and rollback require separate approval before Stage 16.
- During slice tests measure upkeep time, idle defense success, losses on late death and whether exploration is rewarding. Limit combinations to authored recipes. Test touch reach and navigation load before expanding content.

## Stage 1

Provisional Space dash uses movement or idle aim, locking travel direction while allowing free aim. Cooldown begins on activation. Use the same collision response for both speeds to prevent crossing obstacles. No invulnerability. Camera clamps to the clearing. Cosmetic flecks are seeded, solid terrain is hand-authored. Player and animation tuning need hands-on review.

## Stage 1 art revision

Original two-pixel-scale forest textures use nearest filtering. The glade, tree crowns and rune stones are cosmetic. Trunk and rock centers still drive collision. Sort actors and scenery by their ground positions so trunks, canopies and rocks occlude actors behind them. The seven cyan segments show dash recharge. F3 reveals the initially hidden debug overlay.

## Stage 2

The starting fire is fixed and passable. Six temporary logs cover the first full night with a margin. Fuel burns by day too. Refueling near capacity consumes a full log and displays the capped gain. Stage 3 will replace the counter with inventory transactions. Darkness kills after three uninterrupted seconds and light resets exposure. Starvation drains health gradually. Death pauses play until R starts a fresh run. Daily rollback belongs to Stage 8. Debug time affects survival including exposure, leaving movement at normal speed.

## Stage 3

The soft shader falloff replaces the rim. Safety retains the configured radius and warning. Inventory stays live and closes during exposure. Left-click targets a visible drop or resource. A click on a creature takes combat priority. Loose wood and stone keep repairs available without a working tool. Harvest spends durability and creates a ground stack. Full-pack rejection leaves the drop in place until pickup or expiry. The fixed chest is passable for this test. Drops and regeneration follow survival time including debug acceleration.

## Stage 4

Provisional starter equipment occupies slots 5 and 6 for testing before crafting. Left mouse repeats the selected attack. The blade remains usable when spores run out. Replenishment waits for Stage 5. Three hand-placed briars east of camp allow voluntary encounters. The pursuit limit accommodates nearby responders to a ranged hit. Attack locations lock during windup to reward movement. Defeat yields one briar husk.

## Stage 5

Use finite chest samples before Stage 6 instead of implementing hostile plants early. Proximity to stored materials counts as discovery. Discovered recipes survive ingredient consumption and participate in rollback snapshots. Spend pack ingredients before nearby storage. Put results in the pack. K opens the live menu. Workbench and deconstructor positions are provisional. Light Plant matter is reserved for later lighting recipes.


## Stages 8 and 9

The requested roadmap cut removes the standalone cave milestone. Keep existing biome bosses and preserve the remaining stage numbers. Three independent slots use full snapshots and retain a previous valid generation. New games use an empty slot. Copying to an empty slot switches to that copy. Loading over progress and restarting a day require confirmation. No automatic deletion of player journeys.

The existing eleven authored recipes provide all four roles. Orders apply to the whole party. Passive companions keep supporting the group. Armored allies can close to melee while the other roles keep formation and attack from a distance.
