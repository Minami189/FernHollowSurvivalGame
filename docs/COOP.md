# Campaign co-op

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
For private play over Radmin VPN, join the same private VPN network.
In Room, cycle through LAN addresses with Next until the address matches
the host's Radmin window. Share that address and the game room code.
All players and dedicated servers must update together.
Alternatively launch directly from PowerShell with the server address.

    & ".\Fern Hollow.exe" -- --join 127.0.0.1 --code RoomCode42 --username Fern

Move with WASD, aim with the mouse and dash with Space. Left-click to
use the selected item or attack. Select hotbar slots with 1–8. Use F to
interact, E for inventory, C to craft, R for reload or repair, V for
the map and L for augments. Menus leave the world running.

Colored names identify teammates. Hold F near a teammate’s grave for two seconds to revive
a downed friend at 20 HP. While downed, use WASD to spectate as a ghost. The grave stays at the death location. A team wipe restores the dawn checkpoint. Mobile allies stop attacking when their owner is down.
The dedicated server pauses when empty. The dedicated server prints LAN addresses on startup. Add --public-ip to
request a public address lookup via ipify. It saves the shared forest
in user://dedicated and imports the old campaign_coop.dat on first use.
Backpacks, discoveries and mobile parties are personal. Chest contents belong to the world. One player at a time can edit each chest or craft using its contents. Close the menu to pass access to a teammate. Older guest chest stacks merge on world load, with overflow dropped by the chest.

F3 shows round-trip milliseconds to the host or to each guest. Motion playback adjusts its buffer to packet timing. The relay sheds stale movement updates under congestion, while inventory changes use reliable delivery.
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


## Relay deployment and tests

[Deploy to Render](https://render.com/deploy?repo=https://github.com/Minami189/FernHollowSurvivalGame) using the [private repository setup](https://render.com/docs/deploy-to-render) and [free service limits](https://render.com/docs/free). Keep one instance. Room membership is in memory. The HTTP health check is /health and the WebSocket path is /fern/v1.

Use Node 24 in tools/relay. Run npm ci --ignore-scripts and node --test test.cjs to check authorization, room capacity, routing, disconnects and expired invites. For editor integration testing only, run node server.cjs with LOCAL_TEST=1, PORT=18947 and a disposable random HOST_KEY. Give the host the same environment key. Use isolated profiles and the usual tests/expedition.gd commands, adding --relay --local-relay to both. The host test writes user://test_invite.txt. Pass its 16 hex digits as the guest's --code with --join localhost. Loopback transport is restricted to the editor. Production builds require WSS.

Before wider testing, connect through the deployed URL on two separate networks. Verify movement, revival, saves and a new invite on reconnect. Record latency during a night wave.

## Shared projectiles

Use the same build on every machine. The host chooses a visible living player for wild Spittermelon and Rosebalm attacks, shares their aim and warning, and checks hits for the entire party. Seeds, petals, quills and Frost Maw shots share one reliable stream of launches and removals. Guests animate travel between updates. A side shot can hit a different player from the one being targeted.

Run tests/shared_bullets.gd with a playing host and two guests using separate profiles and the same connection arguments as tests/expedition.gd. All three should see the warning and four shot types. The central and side seeds each deal nine damage to a different guest. Check user://Seeds.png on each graphical client and confirm all three report cleanup.

Teammates appear on the V map in their roster colors. Lantern Imps provide light for the party. The host grants each augment and vault reward to the first eligible player who claims it. Vault rewards and augment drops are shared world objects.


## Crossroads co-op

Host and guests need the same version. Footsteps, swings, shots, eating, crafting, stoking and player hit sounds fade between 80 and 620 units. A separate set of audio players keeps teammates from interrupting your own sounds. On exit, the game stops the music before closing the audio driver.

Hover over the campfire within 200 units and press M to begin a move. Click an open grid tile near your character to place it, or cancel with Esc. The host checks that the fire is still at the selected location and the destination is usable. The old location keeps providing warmth until placement. Fuel and position are shared and saved with the world.
