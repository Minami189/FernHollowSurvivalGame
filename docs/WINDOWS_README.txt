FERN HOLLOW    /    Windows 64-bit playtest

Extract the entire folder, then open Fern Hollow.exe.
Keep Fern Hollow.pck beside the executable. Godot is not required.

Choose a save slot to begin. Collect sticks, flint and vines to craft
a workbench. Equip it in your hotbar to place it.

WASD         Move
Mouse        Aim and left-click to attack, gather, or use selected food or medicine
Space        Dash or skip the opening
1-8          Select a hotbar slot
F            Interact with the marked target or collect
E            Inventory
C            Craft or use the nearby workbench
V            Explored map
F5           Journey menu
M            Save and return to slots from the journey menu

Hover an item for stats. Drag between slots to move or swap items.
Switch items during the eating animation to cancel it.

If you find a bug, please note the biome, day, and what you were doing.


DEDICATED CO-OP PLAYTEST • 2–4 players

Co-op uses the campaign forest, HUD and controls. Use the same build on
every computer. Personal solo save slots are separate from the shared world.

Host & Play
Press F5 then F9, check Host & Play, enter a room code and select Save and host. Friends join with your address and code. Closing the host game ends the session. Both hosting modes share the campaign co-op dawn save and UDP port.

Dedicated server
On an internet-reachable Windows PC, extract the game. In PowerShell in the
folder containing the executable, run the command below. Replace RoomCode42
with a private room code of 6–64 letters or digits.

& ".\Fern Hollow.exe" --headless -- --dedicated --code RoomCode42

Allow incoming UDP 28741 to the server and forward that port to the machine
if it is behind a router. Keep the server running. Use a trusted private group.
The code travels without encryption and is visible in the command line.
Do not use an account password. There is no matchmaking or relay.

Join
Open the journey menu with F5, then press F9. Enter the server hostname or
IPv4 address and the room code. Save and join restarts the game in co-op.
For a local test on the same computer, enter 127.0.0.1.
Alternatively launch directly from PowerShell with the server address.

& ".\Fern Hollow.exe" -- --join 127.0.0.1 --code RoomCode42

Move with WASD, aim with the mouse and dash with Space. Left-click to
use the selected item or attack. Select hotbar slots with 1–8. Use F to
interact, E for inventory, C to craft, R for reload or repair, V for
the map and L for augments. Menus leave the world running.

Colored markers identify teammates. Hold F nearby for two seconds to revive
a downed friend at 50 HP. Only a team wipe returns everyone to dawn.
The dedicated server pauses when empty. The server saves the shared forest
at dawn to user://campaign_coop.dat. The old camp-defense save is untouched.
Backpacks, chest storage, discoveries and mobile parties are personal.
Guests start fresh when reconnecting. Close the game to disconnect.

Use trusted friends only. Clients control their own movement and inventory.
