# Stage dependencies

Stage 0 has no predecessor. Each subsequent stage requires the previous gate and explicit approval. Stages 15 and 16 also require separate acceptance criteria before work begins.

# 8. Development roadmap

Follow the listed stages in order. Stage 13 follows Stage 11. Later stage numbers are preserved for existing references.

Each stage must produce a testable result.

Do not advance to the next stage until I explicitly approve.

## Stage 0 — Project inspection and foundation

Objectives:

- Inspect the existing repository.
- Identify installed development tools.
- Determine whether a Godot project already exists.
- Identify existing code and assets.
- Establish project organization.
- Create the required documentation.
- Define coding conventions.
- Propose the initial architecture.
- Define the persistence strategy.
- Identify technical risks and unresolved decisions.
- Establish a basic runnable project if the repository is empty.

Acceptance criteria:

- The project opens successfully in the selected Godot version.
- A minimal scene can run.
- Required documentation exists.
- The implementation roadmap is documented.
- Major architectural decisions are explained.
- No unnecessary gameplay systems have been implemented.

## Stage 1 — Player movement and test environment

Objectives:

- Create a small placeholder forest test scene.
- Implement continuous top-down player movement.
- Implement collision.
- Implement mouse aiming.
- Implement camera following.
- Implement the dash ability.
- Establish PC input mappings.
- Establish an input abstraction suitable for mobile controls.
- Add a minimal debug interface.

Acceptance criteria:

- Player movement is responsive.
- Diagonal movement does not produce unintended speed increases.
- The player cannot move through solid obstacles.
- Mouse aiming behaves correctly.
- Dash cooldown functions correctly.
- Movement is independent of rendering frame rate.
- The scene runs without errors.

## Stage 2 — Time, lighting, and survival

Objectives:

- Implement the global day/night clock.
- Implement day/night visual transitions.
- Implement gameplay light detection.
- Implement the starting campfire.
- Implement wood-based campfire fuel.
- Implement darkness warnings and lethal damage.
- Implement health and hunger.
- Implement hunger-based health regeneration.
- Implement basic survival HUD.
- Add debug time controls.

Acceptance criteria:

- Daylight and nighttime each occupy half the cycle.
- The campfire creates a valid safe area.
- Darkness becomes dangerous at night.
- The player receives a warning before lethal damage.
- Returning to light correctly prevents darkness damage.
- Campfire fuel depletes correctly.
- Hunger depletion and regeneration behave according to configuration.
- All balancing values are editable without modifying system logic.

## Stage 3 — Inventory, items, and gathering

Objectives:

- Implement item definitions and runtime item instances.
- Implement the 15-slot inventory.
- Implement the eight-slot hotbar.
- Implement stack management.
- Implement item pickup and dropping.
- Implement resource nodes.
- Implement gathering tools and durability.
- Implement food consumption.
- Implement resource regeneration.
- Implement a basic storage container.

Acceptance criteria:

- Items can be picked up, moved, split, merged, dropped, and consumed.
- Inventory capacity is enforced.
- Hotbar selection works.
- Gathering produces correct resources.
- Tools lose durability correctly.
- Storage transfers work without item duplication or loss.
- Item-specific runtime state is preserved.

## Stage 4 — Core combat and enemies

Objectives:

- Implement reusable health and damage behavior.
- Implement melee combat.
- Implement ranged combat.
- Implement projectiles.
- Implement ammunition-based weapon durability.
- Implement a basic melee enemy.
- Implement enemy targeting and attack behavior.
- Implement attack telegraphs.
- Implement nearby enemy aggro sharing.
- Implement enemy component drops.

Acceptance criteria:

- Players can move while attacking.
- PC mouse aiming is accurate.
- Weapons consume ammunition correctly.
- Empty weapons remain in inventory.
- Friendly fire is disabled.
- Enemies can detect, pursue, attack, and lose targets.
- Enemy attacks are readable.
- Aggro sharing remains bounded.
- Enemies drop their defined components.

## Stage 5 — Crafting and biological processing

Objectives:

- Implement data-driven crafting recipes.
- Implement inventory crafting.
- Implement the crafting workstation.
- Implement the stationary deconstructor.
- Implement biological material definitions.
- Implement plant and enemy deconstruction.
- Implement biological weapon crafting.
- Implement weapon ammunition replenishment.
- Implement basic recipe discovery.

Acceptance criteria:

- Crafting validates and consumes correct materials.
- Crafting cannot duplicate resources.
- Workstation requirements are enforced.
- Biological organisms can be converted into components.
- Biological weapons can be crafted and replenished.
- Recipe discovery persists correctly.
- Crafting can use nearby storage where applicable.

## Stage 6 — Mutated plants and base construction

Objectives:

- Implement the construction grid.
- Implement placement previews.
- Implement placement validation.
- Implement construction, relocation, repair, and demolition.
- Implement hostile Light Plants.
- Implement hostile Hardened Pumpkins.
- Implement hostile Spittermelons.
- Implement acquisition of defeated plants.
- Implement stationary plant placement.
- Implement crafted light posts.
- Implement stationary turret behavior.
- Integrate dynamic navigation around structures.

Acceptance criteria:

- Hostile plants can be fought and acquired.
- Acquired plants can be placed or deconstructed.
- Light Plants provide self-sustaining light.
- Hardened Pumpkins function as walls.
- Spittermelons only attack while illuminated.
- Light posts require Light Plant matter.
- Invalid construction is prevented.
- Structures can be repaired, relocated, and demolished.
- Navigation updates correctly after construction changes.

## Stage 7 — Night wave survival

Objectives:

- Implement designated spawn entrances.
- Implement the wave director.
- Implement wave timing and breaks.
- Implement directional warnings.
- Implement ranged and heavy enemy archetypes.
- Implement enemy attacks against structures.
- Implement hybrid targeting behavior.
- Implement dawn retreat.
- Implement initial difficulty progression.

Acceptance criteria:

- Nighttime produces multiple distinct waves.
- Spawn locations vary.
- Enemies do not spawn inside invalid defensive areas.
- Enemies can navigate toward valid targets.
- Enemies can destroy blocking walls.
- The player can survive using active combat and defenses.
- The first five nights provide increasing challenge.
- Wave state can be represented in persistent gameplay data.

## Stage 8 — Persistence and daily rollback integration

Persistence foundations should already exist before this stage.

Objectives:

- Complete beginning-of-day snapshot creation.
- Implement death rollback.
- Implement intentional daily restart.
- Implement exact mid-day save and resume.
- Implement multiple save slots.
- Implement save versioning.
- Validate persistent state across all existing systems.

Acceptance criteria:

- Death restores the complete beginning-of-day state.
- Items acquired during a failed day disappear.
- Destroyed structures are restored when applicable.
- Fuel, ammunition, and durability return to checkpoint values.
- World timers and resource state are restored.
- Saving and quitting resumes the correct mid-day state.
- Repeated save and load operations do not duplicate entities.
- Invalid or corrupted saves are handled safely.

## Stage 9 — Mobile allies and biological combinations

Objectives:

- Implement compatible biological combination recipes.
- Implement armored allies.
- Implement ranged allies.
- Implement healing allies.
- Implement damage-reduction allies.
- Implement ally capacity.
- Implement follow, guard, and passive commands.
- Implement darkness immunity.
- Implement light-based regeneration.
- Implement permanent death.
- Implement ally persistence.

Acceptance criteria:

- Valid combinations create the correct ally.
- Invalid combinations are rejected.
- Capacity limits are enforced.
- Allies follow commands reliably.
- Allies navigate around structures.
- Allies do not take darkness damage.
- Allies regenerate within illuminated areas.
- Identical support effects do not stack.
- Dead allies free their capacity slots.
- Daily rollback correctly restores ally state.

## Stage 10 — Equipment and organism progression

Objectives:

- Implement standard weapon upgrades.
- Implement weapon mutations.
- Implement mutation replacement.
- Implement armor and armor durability.
- Implement armor upgrades and mutations.
- Implement accessory equipment.
- Implement ally upgrades.
- Implement stationary plant upgrades.
- Implement campfire upgrades.
- Implement blueprint-based recipe unlocking.

Acceptance criteria:

- Upgrades consume the correct resources.
- Weapons retain their original replenishment material.
- Mutation replacement removes the previous mutation.
- Standard upgrade levels are retained.
- Equipment instance state survives inventory transfers and saves.
- Upgraded organisms retain their intended gameplay roles.
- Progression values are data-driven.

## Stage 11 — Forest exploration

Objectives:

- Expand the test forest into a handcrafted playable region.
- Add designated plant regeneration areas.
- Add abandoned camps.
- Add enemy nests.
- Add hidden locations.
- Add progression-gated areas.
- Add exploration map discovery.
- Add a basic minimap.
- Add exploration rewards and blueprints.

Acceptance criteria:

- Exploration provides meaningful progression.
- Resource areas regenerate correctly.
- Enemy nests influence local activity.
- Abandoned camp rewards cannot be duplicated.
- Players can navigate the forest without excessive confusion.
- Map discoveries persist and roll back correctly.
- Building does not obstruct critical world locations.

## Stage 13 — Vertical slice integration

Objectives:

- Connect all implemented systems into a cohesive experience.
- Balance the first five nights.
- Balance resource availability.
- Balance weapon replenishment.
- Balance ally creation and survival.
- Balance light maintenance.
- Improve onboarding.
- Add basic audiovisual feedback.
- Identify repetitive or frustrating mechanics.
- Resolve major gameplay and technical defects.

Target vertical slice:

- One handcrafted forest region.
- Three mutated plant species.
- Three ordinary enemy archetypes.
- Four mobile ally combinations.
- Three weapons.
- Approximately eight initial buildable structures.
- Two crafting workstations.
- Overworld biome bosses.
- Five progressively difficult nights.

Acceptance criteria:

- A new player can understand and play the game without developer assistance.
- The core biological acquisition and combination loop is enjoyable.
- The player has meaningful preparation decisions.
- Night survival requires active participation.
- Exploration provides worthwhile rewards.
- No critical progression blockers exist.
- No known item duplication or save corruption issues exist.
- The complete vertical slice is playable from a fresh save.

## Stage 14 — Mobile controls and optimization

Objectives:

- Implement the virtual movement joystick.
- Implement automatic closest-enemy targeting.
- Implement optional manual targeting.
- Adapt inventory and crafting interfaces for touch.
- Adapt construction controls.
- Adapt ally commands.
- Optimize lighting, AI, navigation, and rendering.
- Validate different screen sizes.
- Test mobile exports.

Acceptance criteria:

- The game is comfortably playable using touch controls.
- Automatic targeting is predictable.
- Players can move and attack simultaneously.
- Construction and inventory operations are practical on mobile.
- UI scales correctly.
- Performance is acceptable on selected target devices.

## Stage 15 — Full game content expansion

Only begin after the vertical slice is validated.

Potential objectives:

- Additional forest biomes.
- Additional mutated plants.
- Additional enemy species.
- Additional compatible biological combinations.
- Additional weapons and mutations.
- Additional regions and bosses.
- Expanded progression.
- Final boss.
- Endgame survival.
- Complete audiovisual presentation.
- Accessibility and quality-of-life improvements.

Do not expand content merely to increase feature counts.

Every addition should contribute to meaningful gameplay.

## Stage 16 — Future cooperative multiplayer

Do not implement this stage during initial single-player development.

When authorized, evaluate:

- Authoritative game state.
- Player-hosted sessions.
- Entity synchronization.
- Input and movement replication.
- Inventory and crafting synchronization.
- Enemy and ally synchronization.
- Construction synchronization.
- Shared world persistence.
- Day/night synchronization.
- Multiplayer death and rollback rules.
- Disconnect and reconnect behavior.

Multiplayer death rules require separate game design approval.
