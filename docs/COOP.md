# Campaign co-op

CAMPAIGN CO-OP PLAYTEST • 2–4 players

Co-op uses the campaign forest, HUD and controls. Use the same build on
every computer. Personal solo save slots are separate from the shared world.

Host & Play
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
Do not use an account password. There is no matchmaking or relay.

Join
Open the journey menu with F5, then press F9. Enter the server hostname or
IPv4 address and room code under Join a friend’s world (J), then select Join.
Use Esc to leave for multiplayer worlds or quit the game.
For a local test on the same computer, enter 127.0.0.1.
For private play over Radmin VPN, join the same private VPN network.
In Room, cycle through LAN addresses with Next until the address matches
the host's Radmin window. Share that address and the game room code.
All players and dedicated servers must update together.
Alternatively launch directly from PowerShell with the server address.

    & ".\Fern Hollow.exe" -- --join 127.0.0.1 --code RoomCode42

Move with WASD, aim with the mouse and dash with Space. Left-click to
use the selected item or attack. Select hotbar slots with 1–8. Use F to
interact, E for inventory, C to craft, R for reload or repair, V for
the map and L for augments. Menus leave the world running.

Colored markers identify teammates. Hold F near a teammate’s grave for two seconds to revive
a downed friend at 50 HP. Only a team wipe returns everyone to dawn.
The dedicated server pauses when empty. The dedicated server prints LAN addresses on startup. Add --public-ip to
request a public address lookup via ipify. It saves the shared forest
at dawn to user://campaign_coop.dat. The old camp-defense save is untouched.
Backpacks, chest storage, discoveries and mobile parties are personal.
Guests start fresh when reconnecting.

Use trusted friends only. Clients control their own movement and inventory.

## Verification

Run tests/expedition.gd with separate Godot processes and disposable profiles.
Use one dedicated server and two clients, or one playing host and one client.
Run one joining client with graphics enabled to capture the campaign screen.
The test checks menus, movement, a guest pickup, workbench placement, revival and a team wipe.


Run tests/network_motion.gd without room arguments to exercise simulated
jitter, packet loss, reordering and teleports. For the rendering benchmark,
launch two graphical processes using disposable profiles, one with --host
and one with --join 127.0.0.1, with the same --code value. It counts rendered
frames with a moving remote avatar, walking animation and a moving enemy.
This measures local rendering and separate processes on one machine.
