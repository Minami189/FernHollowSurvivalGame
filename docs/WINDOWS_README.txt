FERN HOLLOW    /    Windows 64-bit playtest

Extract the entire folder, then open Fern Hollow.exe.
Keep Fern Hollow.pck beside the executable. Godot is not required.

The game checks GitHub for updates at startup. Choose Download in the
notification or Later to dismiss it for this session. You can also check
from Updates on the journey menu or pause menu. After downloading, confirm
the restart. Close any other copies first. The game needs a writable
folder and Windows PowerShell. Saves are stored separately in AppData.
If automatic installation is unavailable, download the ZIP from
https://github.com/Minami189/FernHollowSurvivalGame/releases/latest
and extract it to a new folder.

Choose a save slot to begin. Collect sticks, flint and grass fiber.
Braid 3 fibers into cord, craft a workbench, then equip it and right-click
the spot where you want to place it. If a target is out of reach, you
walk closer before acting. WASD, dash or another click cancels that walk.

WASD         Move
Mouse        Aim and left-click to attack, gather, or use selected food or medicine
Right-click  Place or use buildings, open storage, repair walls or connect wires
Middle or M  Move the building under the pointer, then right-click to place
Delete       Dismantle the building under the pointer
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


CAMPAIGN CO-OP PLAYTEST • 2–4 players

Co-op uses the campaign forest, HUD and controls. Use the same build on
every computer. Personal solo save slots are separate from the shared world.

Online invites • Host setup once per PC
Use the Render deployment for a private playtest. The host runs the world.
The relay passes traffic between players and keeps no world saves. Guests
only need this build and an invite. No VPN or router setup is required.

1. Open https://render.com/deploy?repo=https://github.com/Minami189/FernHollowSurvivalGame
   Sign into Render and give its GitHub app access to the private game
   repository. Review render.yaml and deploy one free web service.
2. In Render, copy the service URL and get HOST_KEY from Environment.
   Keep the key private. Enter it only in the host's game on a trusted PC.
   It is stored locally in user://online_host.cfg as plain text.
3. In Fern Hollow open F5, F9, Online hosting. Paste the service URL and
   HOST_KEY and save. Only the built-in *.onrender.com URL is supported.
   Uncheck the hosting option and save to remove the key and use direct IP.
4. Open a world slot. A sleeping service can take a minute to wake up.
   Once connected, press Esc and select Copy invite.
5. Friends open F5, F9, Join a friend's world and paste the full FH-
   invite in the first field. Select Join. No room password is needed.

Anyone with the invite can join until the host leaves or the relay restarts.
Use only trusted friends and trusted relay operators. The connection uses
TLS to the service. The operator can see game traffic. A disconnected host
can save and reopen the world to create a fresh invite. Guests can return with their username.
The free service has usage limits. Monitor bandwidth in the Render dashboard.

Direct IP • Host & Play
Open the journey menu with F5 and select Multiplayer worlds (F9).
Choose one of three separate world slots. For a new world, keep the
suggested room code or set your own, then select Host & Play. Selecting
an existing world starts hosting immediately with its saved room code.

Press Esc or click Room. Use Copy LAN IP for friends on the same network.
Use Next to cycle through network adapters. For friends elsewhere, select
Find public IP and then Copy public IP. The lookup contacts api.ipify.org
only on request and sends no room code. Copy the code separately and share
both privately. Looking up the address does not open a port on your router.

Use Save world at any time. Save & return to worlds and Save & quit both
save your progress and disconnect guests. Closing the host window also
saves. The room stays live while the menu is open. Hosted saves include
the host's inventory, the world, the room code and a separate checkpoint
for team wipes. They are stored under user://multiplayer. Clear removes
a world and its backup after confirmation. Solo slots remain independent.

Dedicated server
On an internet-reachable Windows PC, extract the game. In PowerShell in the
folder containing the executable, run the command below. Replace RoomCode42
with a private room code of 6–64 letters or digits.

& ".\Fern Hollow.exe" --headless -- --dedicated --code RoomCode42

For either hosting method, allow incoming UDP 28741 to the server and forward that port to the machine
if it is behind a router. Keep the server running. Use a trusted private group.
The code travels without encryption and is visible in the command line.
Do not use an account password. This direct mode bypasses the relay.

Join by IP
Open the journey menu with F5, then press F9. Enter the server hostname or
IPv4 address and room code under Join a friend’s world (J), then select Join.
Use Esc to leave for multiplayer worlds or quit the game.
For a local test on the same computer, enter 127.0.0.1.
Alternatively launch directly from PowerShell with the server address.

& ".\Fern Hollow.exe" -- --join 127.0.0.1 --code RoomCode42 --username Fern

Move with WASD, aim with the mouse and dash with Space. Left-click to
use the selected item or attack. Select hotbar slots with 1–8. Use F to
interact, E for inventory, C to craft, R for reload or repair, V for
the map and L for augments. Menus leave the world running.

Colored names identify teammates. Hold F near a teammate’s grave for two seconds to revive
a downed friend at 20 HP. Use WASD to spectate as a ghost while downed.
Only a team wipe returns everyone to dawn. F3 shows network round-trip time.
The dedicated server pauses when empty. The dedicated server prints LAN addresses on startup. Add --public-ip to
request a public address lookup via ipify. It saves the shared forest
in user://dedicated and imports the old campaign_coop.dat on first use.
Backpacks, discoveries and mobile parties are personal. Chests are shared.
Close the chest or crafting menu to let another player use that chest.
Equip the Bloom Compass and press X to select Plants or Monsters.
One matching extract or monster drop tracks the target for one game day.
Choose a username when hosting a new world or joining. Use 1–16 English
letters, digits or underscores. Fern and fern count as the same name in
one world. A different world can have its own Fern. The host keeps the
name chosen for that slot. For command-line play add --username Fern.

Rejoin the same world on your original computer with the same username.
Your items, discoveries, gear, companions, augments, position and explored
map belong to that character. A new invite works. A different name starts
a separate character. The server checks a private key on your computer.
When moving computers, transfer user://multiplayer_names.cfg privately
with your game data. Losing that file loses access to reserved names.

Guests send progress roughly once a second. The host saves about every
30 seconds, at dawn and on departure. Leave via Esc to confirm the save.
Abrupt disconnects can lose recent changes. Clearing a world also clears
its guest characters. Old versions did not store guest progress.

Use trusted friends only. Clients control their own movement and inventory.
