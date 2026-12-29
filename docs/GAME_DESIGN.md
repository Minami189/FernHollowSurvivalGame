# Design baseline

This is the target design. See PROGRESS for actual implementation.

- Confirmed core rules include handcrafted regions, biological acquisition and conversion, lethal darkness and whole-world daily rollback.
- Tentative values include hunger rates and ally limits. Examples are candidates. See BALANCING.
- Deferred work includes mobile controls, additional content, optional features and cooperative play. See ROADMAP for timing.
- Open decisions include wave targeting across bases, multiplayer death rules, difficulty caps and exact recipe costs. See DECISIONS.

# 3. Game vision

The game is a top-down survival adventure set in a dangerous handcrafted forest populated by hostile mutated organisms.

During daylight, players explore, gather resources, hunt organisms, craft equipment, and prepare defenses.

During nighttime, darkness becomes lethal and enemies attack in increasingly difficult waves.

Players must establish illuminated territory, construct defenses, create biological weapons, and combine organisms into mobile allies.

The ultimate objective is to explore the regions, defeat their bosses, unlock progression rewards, and eventually defeat the final boss.

Players may continue surviving and exploring after defeating the final boss.

## Core differentiator

The central mechanic is biological acquisition, deconstruction, and combination.

Hostile organisms are not simply enemies or sources of loot. They can become:

- Stationary defensive structures.
- Light sources.
- Weapons.
- Armor.
- Biological crafting materials.
- Mobile allies.
- Equipment mutations.
- Upgrade materials.

This biological ecosystem must remain central to the game's identity.

Other systems should support this mechanic rather than overshadow it.

# 4. Core gameplay loop

1. Begin a new day.
2. Gather ordinary resources.
3. Explore the forest.
4. Fight and acquire mutated plants and enemies.
5. Decide whether to place, deconstruct, or combine acquired organisms.
6. Craft and replenish equipment.
7. Construct and repair defenses.
8. Prepare light sources.
9. Survive nighttime enemy waves.
10. Begin the next day.
11. Explore deeper regions as capabilities improve.
12. Defeat bosses and unlock additional progression.

# 5. Game design specification

## 5.1 Player controls

PC:

- WASD movement.
- Free mouse aiming.
- Mouse-based attacks.
- Number keys and mouse wheel for hotbar selection.
- Mouse-based building placement.
- Configurable action hotkeys.

Mobile:

- Virtual movement joystick.
- Attack button that automatically targets the closest valid enemy.
- Optional manual target selection.
- Touch-based hotbar selection.
- Touch-friendly construction controls.
- Landscape orientation.

General:

- Players can move while attacking.
- Attacking does not lock movement.
- Attacks should not introduce unnecessary action interruptions.
- Include a dash ability with a cooldown.
- Movement speed can be improved through equipment.
- Use an input abstraction that supports both PC and mobile controls.

## 5.2 Day and night

- One complete cycle lasts 10 real-time minutes.
- Day 1 starts with seven minutes of daylight followed by three minutes of night.
- Each new day adds 12 seconds to the night and removes 12 seconds of daylight until both last five minutes on day 11.
- The day/night cycle uses a fixed timer.
- Players cannot skip daytime.
- The game can be manually paused.
- Opening the inventory does not pause the game.
- Difficulty increases through both days survived and boss progression.
- Difficulty eventually reaches a reasonable cap.

All timing values must be configurable for development and balancing.

Provide debug controls for accelerating time and switching between day and night.

## 5.3 Player survival

The player has:

- Health.
- Hunger.

Both have fixed maximum capacities.

Do not introduce thirst, stamina, temperature, sanity, or paranoia meters.

Hunger:

- Hunger depletion depends on movement.
- Initial tentative depletion rate while stationary: 1% every 30 seconds.
- Initial tentative depletion rate while moving: 2% every 30 seconds.
- At zero hunger, the player gradually loses health.
- Players naturally regenerate health when sufficiently fed.
- Food does not spoil.
- Food may be consumed raw or cooked.
- Different foods provide different hunger restoration values and temporary buffs.

Treat hunger rates and regeneration thresholds as configurable balancing values.

## 5.4 Light and darkness

Darkness is a central environmental threat.

During nighttime, the player must remain within illuminated areas or use portable lighting.

When entering complete darkness:

- Provide a brief, understandable warning.
- Apply lethal darkness damage after the warning period.
- Allow the player an opportunity to return to light.
- Do not implement a separate darkness or sanity meter.

Unilluminated terrain may have faint silhouettes, but visibility must remain significantly restricted.

Gameplay light detection must be reliable and independent of purely visual lighting effects.

Overlapping light sources expand safe coverage but do not increase gameplay light intensity.

### Campfire

- The player starts with one permanent campfire.
- Additional campfires cannot be crafted.
- The starting campfire cannot be relocated.
- Enemies cannot destroy it.
- It requires wood as fuel.
- It can be upgraded.
- It provides a circular illuminated safe area.

### Light Plant

- A hostile mutated plant found naturally in the forest.
- Can be acquired after combat.
- Can be placed as a stationary light source.
- Produces light without fuel.
- Can be destroyed by enemies.
- Can be deconstructed into Light Plant matter.
- Remains illuminated during daytime.

### Light post

- Crafted using biological materials obtained from Light Plants.
- Cannot be destroyed by enemies.
- Requires Light Plant matter as fuel.
- Automatically deactivates during daylight in the forest.
- Cannot be upgraded.
- Multiple light posts can be constructed.
- Initially requires individual refuelling.
- Centralized fuel distribution may be introduced later.

### Portable lighting

- Players can equip portable light sources in a dedicated equipment slot.
- Portable lighting must not prevent weapon usage.
- Fuel requirements depend on the portable light source.
- Provide low-fuel warnings for applicable light sources.

## 5.5 Forest and world design

- The forest is handcrafted, not procedurally generated.
- Include distinct forest regions or biomes.
- Some regions are gated by progression.
- Enemies and hostile plants become more dangerous farther from the starting area.
- Specific mutated plants naturally regenerate in designated areas.
- Players cannot cultivate mutated plants.
- Include abandoned camps, enemy nests, hidden locations, and environmental storytelling.
- Abandoned camps contain one-time loot.
- Enemy nest destruction can reduce local enemy activity.
- Include an exploration-revealed world map.
- Include a minimap and custom map markers eventually.
- Unlockable fast travel may be introduced later.
- Weather is initially cosmetic.
- Region-specific hazards may be introduced later.

Do not implement the entire world during early development.

## 5.6 Resources and gathering

Initial ordinary resources:

- Wood, also used as firewood.
- Stone.
- Flint.
- Plant Fiber from tall grass.
- Food.

Additional biological resources:

- Acquired mutated plants.
- Enemy remains.
- Deconstructed plant matter.
- Deconstructed enemy components.

Gathering:

- Certain resources require appropriate tools.
- Gathering uses repeated tool strikes.
- Tools have durability.
- Tools can be repaired using their original materials.
- Ordinary resources regenerate according to resource type.
- Mutated plants regenerate according to plant species.
- Enemy component drops are guaranteed.
- Gathering is permitted at night.

Keep the initial resource roster small.

Every resource should have a clear gameplay purpose.

## 5.7 Inventory and storage

- Starting inventory capacity: 15 slots.
- Eight slots form the general-purpose hotbar.
- The hotbar is part of the inventory, not additional capacity.
- Any usable item can occupy a hotbar slot.
- Item-dependent stack sizes.
- Whole organisms have small stack limits.
- Multiple backpack upgrade tiers.
- No weight system.
- Dropped items eventually despawn.
- One initial storage container type.
- Crafting can access nearby storage.
- Destroyed storage containers drop their contents.

Support item operations such as:

- Pickup.
- Drop.
- Move.
- Swap.
- Split stack.
- Merge stack.
- Equip.
- Consume.
- Transfer between inventory and storage.

Inventory items must support instance-specific state where applicable, including durability, ammunition, upgrades, and mutations.

## 5.8 Crafting

Use a tiered crafting system.

### Inventory crafting

Basic items and emergency supplies can be crafted anywhere.

### Crafting workstation

Advanced ordinary equipment and structures require a stationary crafting workstation.

Enemies can destroy the crafting workstation.

### Deconstructor

The deconstructor is a stationary, buildable biological processing workstation.

Enemies cannot destroy it.

It supports:

- Deconstructing acquired plants.
- Deconstructing enemy remains.
- Crafting biological equipment.
- Combining biological components.
- Creating mobile allies.
- Upgrading weapons.
- Applying weapon mutations.
- Replacing weapon mutations.
- Upgrading mobile allies.

### Recipe discovery

- Basic survival recipes are available from the beginning.
- Biological recipes unlock through organism or material discovery.
- Advanced recipes may require blueprints or boss rewards.
- Essential survival recipes must not depend on difficult encounters.
- Recipes should clearly communicate required ingredients and workstation requirements.

Use data-driven recipe definitions rather than hardcoded crafting logic.

## 5.9 Mutated plants

All plants belonging to the biological gameplay system are mutated organisms from the beginning.

They are hostile organisms that the player must fight and acquire.

Do not introduce a separate ordinary-versus-mutated category for these organisms.

Acquired plants can be placed in their original form or deconstructed into biological matter.

Plants placed in their original form remain stationary.

Initial species:

### Light Plant

- Stationary biological light source.
- Self-sustaining.
- Destructible.
- Provides Light Plant matter when deconstructed.

### Hardened Pumpkin

- Stationary defensive wall.
- Destructible.
- Provides biological matter suitable for armor and defensive equipment.
- Initially the only wall type.

### Spittermelon

- Stationary ranged turret.
- Destructible.
- Can only shoot while illuminated.
- Has unlimited ammunition while illuminated.
- Automatically targets the closest valid enemy.
- Provides biological matter suitable for ranged weapons.

Stationary plants:

- Can be repaired using compatible plant matter.
- Can be upgraded.
- Do not receive additional mutation slots.
- Regenerate health within illuminated areas.
- Do not count toward mobile ally capacity.
- Have no fixed population limit initially.

## 5.10 Biological combination system

Mobile allies are created by combining deconstructed enemy components with compatible plant matter.

Do not treat stationary plants as mobile allies.

Use explicitly defined compatible combinations rather than generating every possible enemy and plant combination.

Example combinations:

- Basic enemy component + Hardened Pumpkin matter = armored mobile ally.
- Basic enemy component + Spittermelon matter = ranged mobile ally.
- Support-compatible enemy component + Light Plant matter = area-healing mobile ally.
- Support-compatible enemy component + Hardened Pumpkin matter = damage-reduction mobile ally.

These are initial design examples, not an exhaustive content list.

Combination definitions must specify:

- Required components.
- Resulting organism.
- Base statistics.
- Abilities.
- Upgrade requirements.
- Compatibility rules.

## 5.11 Mobile allies

Mobile allies operate autonomously.

They support three commands:

- Follow: Follow the player and engage nearby enemies.
- Guard: Defend a designated position.
- Passive: Follow without initiating combat.

Commands can eventually target individual allies or groups.

Mobile allies:

- Are completely immune to darkness damage.
- Naturally regenerate health within illuminated areas.
- Can receive healing from support allies in darkness.
- Require no food, fuel, ammunition, or recurring upkeep.
- Die permanently when health reaches zero.
- Can receive standard statistical upgrades through the deconstructor.
- Do not receive additional weapon-style mutations.
- Should not physically obstruct player movement.
- Must have sensible engagement and pursuit limits.
- Must not stack identical support effects.

Ally capacity increases through progression, blueprints, or boss rewards.

Tentative capacity progression:

- Early game: 2.
- Mid game: 4.
- Late game: 6.
- Endgame: 8.

These numbers are configurable and subject to playtesting.

Ally deaths free their capacity slots.

The daily rollback system restores ally state to the beginning-of-day snapshot when the player dies.

## 5.12 Combat

Combat is primarily ranged, with melee as a backup option.

General combat rules:

- No friendly fire.
- Friendly structures do not block friendly projectiles.
- Enemies damage players through explicit attacks, not mere contact.
- No random critical hits.
- Enemy attacks should have readable telegraphs.
- Basic status effects such as poison and slowing may be introduced.
- Hitting an enemy alerts other enemies within a defined radius of that enemy.
- Aggro sharing does not propagate indefinitely.

### Ranged weapons

A ranged weapon's ammunition represents its durability.

- Firing consumes ammunition.
- Zero ammunition makes the weapon unusable.
- Empty weapons are not destroyed.
- Ammunition can be replenished anywhere.
- Replenishment uses the same original plant matter used to create the weapon.
- Replenishing a weapon should be more economical than crafting a replacement.
- Upgraded weapons retain their original replenishment material.

### Melee weapons

- Provide backup combat capability.
- The normal sword and Thorn Blade break after 45 swings. The ice sabre and pike have unlimited durability.
- Should not outperform ranged weapons in every situation.

### Weapon progression

Weapons support hybrid progression:

- Standard upgrade levels.
- One active biological mutation.

Initial standard upgrade limit: three levels.

Mutations modify weapon behavior using compatible plant matter.

Examples:

- Armor-piercing projectiles.
- Illuminating projectiles.
- Additional projectiles.
- Modified firing behavior.

Mutations can be replaced through the deconstructor.

Previous mutation materials are lost when replaced.

Standard upgrade levels are retained.

### Equipment

- One armor slot.
- One accessory slot.
- Dedicated portable light slot.
- Armor has durability.
- Armor supports standard upgrades and biological mutations.

## 5.13 Enemy AI

Enemies use hybrid targeting behavior.

Each enemy species has preferred targets.

When the player enters an enemy's detection range, the enemy prioritizes the player.

When the player leaves detection range, the enemy returns to its preferred target when appropriate.

If a preferred target is unavailable, select another valid target.

Initial enemy archetypes:

- Basic melee enemy.
- Ranged enemy.
- Heavy structure-breaking enemy.

Additional archetypes may be introduced later.

AI must support:

- Target acquisition.
- Target switching.
- Movement and navigation.
- Attack telegraphs.
- Attack cooldowns.
- Aggro sharing.
- Structure attacks.
- Obstacle handling.
- Path recovery.
- Retreat behavior where applicable.

Enemies must be able to attack obstructing walls rather than becoming permanently stuck.

Use stronger enemy variants for progression instead of relying exclusively on increasing health.

## 5.14 Night waves

Nighttime uses traditional enemy waves.

- Multiple waves occur throughout the night.
- Short breaks occur between waves.
- Waves become progressively more difficult.
- Wave compositions use curated enemy groups with controlled random variation.
- Enemies spawn from designated forest entrances.
- Spawn entrances vary between waves and nights.
- Later waves may attack from multiple directions.
- Provide directional warnings before waves.
- Enemies must not spawn inside defensive structures or illuminated defensive areas.
- Enemies remaining at dawn generally retreat.
- Wave rewards primarily consist of enemy components.
- Elite enemies and special boss waves may be introduced later.

Wave targeting uses a hybrid approach involving the starting base, player location, and established outposts.

The precise targeting policy remains a design decision requiring approval before implementation.


Do not scale wave difficulty directly with the number of structures the player owns.

## 5.15 Base building

- Grid-based placement.
- Construction is allowed throughout valid forest terrain.
- Construction is instantaneous.
- Players and organisms retain continuous free movement.
- Structures can occupy one or multiple grid tiles.
- Prevent overlapping structures and invalid terrain placement.
- Prevent obstruction of critical transitions and spawn entrances.
- Display transparent placement previews.
- Display valid and invalid placement indicators.
- Display light and turret ranges during placement.
- Structures can be freely relocated.
- Demolition returns a portion of original materials.
- Repairs require original compatible materials.
- Structures do not deteriorate naturally over time.

Initial structures:

- Starting campfire.
- Light Plant.
- Light post.
- Hardened Pumpkin wall.
- Spittermelon turret.
- Crafting workstation.
- Deconstructor.
- Storage container.

Gates, doors, single-use traps, and resettable traps can be added after basic construction is stable.

Navigation must respond correctly to newly constructed, relocated, or destroyed structures.

## 5.16 Overworld bosses

The vertical slice uses the three existing biome arenas. The Swamp Puppy, Rimefang and Cinder Maw each have a second phase. Defeated bosses stay defeated unless daily rollback restores them. Boss materials support biological combinations. Further progression rewards remain open.

## 5.17 Death and persistence

When the player dies, the entire world returns to its state at the beginning of the current day.

This includes:

- Player position and statistics.
- Inventory.
- Equipment.
- Ammunition.
- Durability.
- Resources.
- Structures.
- Structure health.
- Light source fuel.
- Mobile allies.
- Ally health and upgrades.
- Enemy state.
- Discoveries.
- Unlocked recipes.
- Boss progression.
- Relevant world timers.
- Relevant random number generator state.

Progress from successfully completed previous days remains intact.

Discoveries and boss victories obtained during a failed day are rolled back.

Support:

- Automatic beginning-of-day checkpoints.
- Exact mid-day save and resume.
- Multiple save slots.
- Intentional restart of the current day.
- Save format versioning.
- Safe, atomic save operations.

Do not rely on serializing the entire Godot scene tree blindly.

Use explicit serializable gameplay state and stable entity identifiers.

Design persistence early because it affects nearly every gameplay system.

## 5.18 User experience

Eventually provide:

- Contextual tutorials.
- Health and hunger indicators.
- Day/night timer.
- Hotbar.
- Inventory.
- Crafting interface.
- Deconstructor interface.
- Structure placement interface.
- Ally command interface.
- Ally health indicators.
- Enemy health bars when damaged.
- Optional damage numbers.
- Biological organism encyclopedia.
- Recipe tracking.
- Main progression objectives.
- Adjustable camera zoom.
- Configurable controls.
- Dynamic soundtrack.
- Stylized biological combat effects.

Prioritize readable gameplay and intuitive controls over decorative interface complexity.
