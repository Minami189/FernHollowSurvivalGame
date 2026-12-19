# Fern Hollow

A single-player survival game built in Godot 4.8. Gather materials, defend a campfire, grow allies and explore three regions.

## Windows download

[Download the latest Windows ZIP](https://github.com/Minami189/FernHollowSurvivalGame/releases/latest/download/Fern-Hollow-Windows.zip) or browse [all builds](https://github.com/Minami189/FernHollowSurvivalGame/releases). Sign in with a GitHub account that can access this repository. Extract the full folder and start Fern Hollow.exe. The playtest is unsigned.

## Run the game

Import `project.godot` in Godot 4.8 and press F5. For a standalone Windows build, install matching export templates and use the Windows Playtest preset. Keep the exported executable and PCK together.

## Controls

| Input | Action |
| --- | --- |
| WASD, mouse | Move and aim |
| Left click | Attack, harvest, use food or medicine, plant, or summon |
| Space | Dash or skip the opening |
| 1–8, wheel | Select an item |
| F | Interact with the marked target or collect |
| E | Open inventory |
| C | Craft by hand or at a nearby workbench |
| V | View explored territory |
| J | Cycle ally orders |
| X | Use selected consumable or equip armor |
| P, F5 | Pause or open the journey menu |

Drag between visible slots to transfer, swap or merge stacks. Right-click splits stacks. Shift-click transfers items to or from an open chest.

## Automatic releases

A push to main starts [Windows release](https://github.com/Minami189/FernHollowSurvivalGame/actions/workflows/windows-release.yml). The workflow imports the project, runs the smoke tests, exports Windows x64, checks that the game starts, packages the controls and notices, and publishes Fern-Hollow-Windows.zip to GitHub Releases. Each build has a separate tag. The download link above follows the most recent successful release.

To rebuild without a new commit, use Actions → Windows release → Run workflow on main. The workflow uses the built-in GitHub token. The ZIP is produced on the runner and stays out of Git history.

## Development

Run the editor binary with `--path . -- --dev-tools` to enable the F6 test menu. Exported games keep these controls disabled.

On Windows, run `./tests/smoke.ps1 -Godot <path-to-Godot-console.exe>` from PowerShell. The tests include save migration, restart, combat, crafting, companions and exploration. The Windows preset excludes tests, tooling, documentation and previews.

See [progress](docs/PROGRESS.md), [balancing](docs/BALANCING.md), [roadmap](docs/ROADMAP.md) and [audio credits](docs/AUDIO_CREDITS.md).
