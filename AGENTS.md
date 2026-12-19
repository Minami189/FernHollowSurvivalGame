# Forest Survival

Offline PC first. Use stable Godot 4.8 and typed GDScript. Protect the biological acquisition loop. Read docs/PROGRESS.md, GAME_DESIGN, ROADMAP, ARCHITECTURE, DECISIONS and BALANCING before editing. Stages 0–9 implemented. See docs/ATLAS.md and docs/STAGE_8_9.md. Await Stage 10 approval.

Use snake_case files, functions and variables, PascalCase classes and nodes, UPPER_SNAKE_CASE constants and tabs in GDScript. Type parameters and returns. Keep mutable state separate from shared Resources. Prefer focused scenes and composition. Add folders and components only with real consumers. Avoid global dependencies and third-party packages. Preserve user changes. Update docs with each change and never silently revise the design.

Run tests/smoke.ps1 with a Godot console executable. Follow the manual checklist in PROGRESS. Keep debug tools out of releases.

# 9. Testing requirements

Test each system as it is introduced.

Use automated tests where practical, particularly for:

- Inventory transactions.
- Stack handling.
- Crafting transactions.
- Item instance serialization.
- Damage calculations.
- Weapon replenishment.
- Upgrade calculations.
- Recipe unlocking.
- Biological combination validation.
- Ally capacity.
- Wave configuration.
- Save serialization.
- Daily rollback.
- Resource conservation.

Use integration test scenes for systems requiring Godot physics, navigation, lighting, or scene interaction.

Maintain a manual playtesting checklist.

When available, run Godot in headless mode to validate scripts and scenes.

Do not claim tests passed unless they were actually executed.

If a test cannot be executed because of an environmental limitation, clearly state that limitation.

# 10. Debugging tools

Introduce practical development-only tools as systems become available.

Examples:

- Change time of day.
- Accelerate time.
- Spawn an enemy.
- Spawn a mutated plant.
- Grant resources.
- Grant equipment.
- Replenish ammunition.
- Toggle invulnerability.
- Inspect light coverage.
- Inspect navigation paths.
- Inspect enemy targets.
- Inspect ally commands.
- Start a night wave.
- Trigger player death.
- Create and restore a checkpoint.
- Inspect persistent entity identifiers.

Debug functionality must be disabled or excluded from production builds.

# 11. Important design risks

Actively identify and mitigate the following risks.

## Scope creep

Do not implement every planned feature simultaneously.

Protect the vertical slice from unnecessary content expansion.

## Biological combination complexity

Use explicitly supported combinations.

Avoid exponential combinations that require excessive unique behavior and balancing.

## Maintenance fatigue

Avoid making the player spend most of their time refuelling, repairing, replenishing, or replacing equipment.

Report when a mechanic creates repetitive chores.

## Passive automation

Turrets and mobile allies should complement active player participation rather than completely replace it.

## Exploration versus base defense

Night waves must not make exploration feel pointless or impossible.

The exact hybrid wave targeting policy must be designed and approved before implementation.

## Daily rollback

The rollback system must be reliable, understandable, and resistant to duplication bugs.

Report situations where rollback may create excessive frustration or unintended incentives.

## Navigation

Player-built structures must not permanently break enemy or ally navigation.

## Mobile usability

Avoid interfaces that depend on precise mouse input or excessive simultaneous controls.

# 12. Workflow for every development stage

Before implementation:

1. Read AGENTS.md and relevant documentation.
2. Inspect existing code and repository status.
3. Identify the authorized stage.
4. Review dependencies and existing functionality.
5. Present a concise implementation plan.
6. Identify unresolved decisions that genuinely block implementation.
7. Proceed within the approved scope.

During implementation:

- Make focused, reviewable changes.
- Reuse existing working systems.
- Avoid unrelated refactoring.
- Keep the project runnable.
- Update documentation when behavior changes.
- Test important functionality.
- Preserve existing user changes.
- Do not delete unrelated files.
- Do not perform destructive Git operations.

After implementation, provide a stage completion report containing:

1. Stage completed.
2. Summary of implemented functionality.
3. Important files created or modified.
4. Architecture and design decisions.
5. Tests executed and their actual results.
6. Manual testing instructions.
7. Acceptance criteria status.
8. Known issues and limitations.
9. Technical debt.
10. Recommended next stage.

Do not mark incomplete acceptance criteria as completed.

Stop after the report and wait for approval.

# 13. Decision-making rules

When encountering ambiguity:

- Follow confirmed game design decisions.
- Use documented recommendations as provisional defaults where reasonable.
- Keep balancing values configurable.
- Document minor reversible implementation decisions.
- Ask for approval before making significant architectural or gameplay changes.
- Do not repeatedly ask about decisions already documented.
- Do not ask unnecessary questions when a safe, reversible default exists.

If you discover a better implementation approach, explain its benefits and trade-offs.

Do not change the game's identity to accommodate an implementation shortcut.
