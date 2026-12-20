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

The separate expedition mode is a camp-defense game in the central forest.
It uses its own server save. It does not import personal journeys, bosses,
inventory, workshops or implants. Use the same build on all machines.

Host & Play
Press F5 then F9, check Host & Play, enter a room code and select Save and host. Friends join with your address and code. Closing the host game ends the session. Both hosting modes share the expedition dawn save and UDP port.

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

WASD moves. Your character has a ring. Aim with the mouse, click to slash
and press Space to dash. Hold F near a downed friend for two seconds to
revive them at 50 HP. F also gathers supplies and stokes the campfire.
X spends a shared berry to heal. C places a sentry with two pulp and one
husk from the team stash. Defeat enemies for husks. Stay near the fire at
night. Close the client to disconnect, then rejoin with the same code.

Only a team wipe rolls everyone back to dawn. World time stops with no
players. A server restart loads the latest dawn from user://expedition.dat.
Rejoining takes a vacant player slot. Slots have no permanent identity.
