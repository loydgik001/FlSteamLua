# Multiplayer and plugins

[中文](MULTIPLAYER.md)

Open **Tools → Multiplayer** and select a plugin. If the game supports direct connections by address, use **Port sharing** to specify ports or track the game automatically. Choose **Virtual LAN** to discover LAN games. For Minecraft with other launchers that support Scaffolding, choose an EasyTier Scaffolding room.

## Host or join a room

1. Select a plugin under **Connection method**. Hover over the avatar in the top right to check your identity. Click it to open **Player profile** and sign in, switch to anonymous mode or edit a local nickname and avatar. Use **Plugin settings** for network mode and routing.
2. The host clicks **Host a room**. In the side panel, you can switch the **Connection method**, choose a local game, configure the room or apply a saved preset. Click the game artwork to switch games or the × in the upper right to clear the selection. In native Steam, EasyTier or Tailscale rooms with **Port sharing**, you can open an empty room and select **Configure ports** after the game starts.
3. Once the room is ready, the host copies the invite code and shares it with the other players. You can copy the code while it is hidden. Guests click **Join a room** and enter the code. If the plugin offers a room browser, you can search by room or host, switch between **All rooms** and **Friends**, hide full or password-protected rooms, or select **Join by code**. Enter a password if required.
4. For port sharing, approve the ports you need under **Local ports** and connect in the game to the displayed address and local port. For virtual LAN, search for LAN games or connect to the host’s virtual address. In Scaffolding rooms, copy the **Game address** directly into Minecraft.

Wide windows show members and chat side by side. Drag the dividers to adjust the width of the member list and the height of the port panel. In narrow windows, select **Members**, **Room chat** or **Game ports** to switch panels. The available panels depend on the features supported by the room.

You can also click **Host a room** on a game’s details page in the library. This selects the game and fills in the room name if the plugin supports one. Hosting from game details or switching plugins with a game selected starts port sharing with a fresh list, then adds the game if automatic tracking is enabled.

Once the room is ready, click **Launch game** at the top to start the installed game with your default method. In narrow windows, look for the play icon. The adjacent **Other launch methods** button opens the same menu as the game details page. Choose **Goldberg LAN play** for a single session. See [Game patches](GAME_PATCHES.en.md) for setup and restoration.

### Return to a room or end a session

The room page opens when you host or join. Click **Cancel** to stop connecting. Going back or switching tabs keeps the session active. To return, open **Tools → Multiplayer**, choose **Return to room** on a game’s details page or click the multiplayer icon in the title bar.

Expand **Live Activities** in the title bar. The multiplayer card shows the plugin, connection status, session duration and player count when available. It continues to update after the room is ready. Select **Return to room** to open the room page or **Copy invite code** if a code is available.

On the card or the room page, hosts can select **Close room** and guests can select **Leave room**. When the session ends, the room page switches back to the multiplayer home page. Exiting the app also ends the local session.

### Room appearance

Open **Core settings → Room appearance**, click the palette at the top of the room page or open your own member details. By default, the room background uses the selected game’s artwork, falling back to the game cover and then **Orbit**. You can choose a background such as **Sunset** or **Peaks** and preview your nameplate, avatar frame and name color. Saved changes appear only on this device.

## Connection methods and accounts

All players in a native Meridian room use the same plugin and network mode. The host chooses **Network mode** under **Plugin settings** or **Host a room**. The default is **Port sharing**. When joining with EasyTier or Tailscale, paste the complete invite code to select the protocol and applicable network mode automatically. This guide covers version 0.2.0 of the external plugins. Check the version in the installation preview.

| Plugin | Invite code | What you need |
| --- | --- | --- |
| Steam (built in, ID `steam`) | 10 characters for a signed-in host, 10 or 11 for an anonymous host. Lowercase letters are accepted | By default, sign in to the Steam client and ensure you can run App 480. Anonymous mode is also available |
| [EasyTier](https://github.com/loydgik001/Meridian-EasyTier) (external) | `ET2-` for port sharing, `ETL2-` for virtual LAN, `U/` for Scaffolding | Use a local nickname without signing in. Bootstrap node selection is automatic by default |
| [Tailscale](https://github.com/loydgik001/Meridian-Tailscale) (external) | `TS2-` for port sharing, `TSL2-` for virtual LAN | On each PC, authorize the bundled tsnet node on the same tailnet through a browser. Allow TCP and UDP port 45542 between nodes in the tailnet policy |

Under **Plugin settings → EasyTier network**, adjust the bootstrap node, IPv6 and latency preference. Leaving **Bootstrap node** blank uses the same group of public nodes as Terracotta. When using your own node, all players need the same reachable address. **Connection** defaults to **Automatic (allow relays)**. **Direct only** requires a P2P connection between the host and each guest. Native EasyTier rooms use a local signing key to bind each member’s room identity to their EasyTier peer hostname.

**Player profile** saves a separate identity for each plugin. Hosting, joining, reopening a session from history and applying a room preset all use your current player profile.

EasyTier accepts a PNG up to 4 MiB and 2048 pixels per side under **Player avatar**. Native rooms and Scaffolding rooms with the profile extension share the same nickname and avatar.

Use **Player profile** to authorize Tailscale in a browser, refresh the status or sign out. Rooms identify each authorized node by its `NodeID` and display its node name.

### EasyTier Scaffolding rooms for Minecraft

EasyTier defaults to the Meridian protocol. To host for players using different launchers, create a Scaffolding room.

1. Open your Minecraft world to LAN or start a server. Note the listening TCP port.
2. Select **Scaffolding** under **Host a room → Room protocol**. Optionally enter a room name and description. In **Choose ports**, select just that TCP port. The primary port locks when the room opens. Create a new room if the game port changes.
3. Share the `U/XXXX-XXXX-XXXX-XXXX` invite. Players enter the code in a launcher that supports this format. In FlSteamLua, copy the full **Game address** from the room page and paste it into Minecraft’s **Direct Connection** field.

Anyone with the invite can connect directly to the game port. Choose a native Meridian room if you need a room password or the ability to kick or ban members.

Standard clients and clients with Meridian extensions can play together and see the roster. When joining a standard host through the EasyTier plugin, you can test latency to the host. Room chat, member probes, room descriptions, game names, avatars and extra ports become available automatically when both sides support them. Check **Member details** for chat support.

The host can edit the name and description in **Room settings**. Changes appear for members supporting the room information extension. Select **Configure extra ports** to share TCP or UDP ports for services such as voice mods. Process tracking skips the locked primary TCP port. Players supporting the feature can approve, remap or revoke them under **Extra ports**. Extra ports last for this session.

### Steam rooms

Hosts using a Steam account can choose **Invite code only**, **Steam friends only** or **Public lobby**. Selecting a room in the Steam browser automatically applies its network mode.

Hosts signed in to Steam can click **Invite friends** in the lobby to send the invite code in a Steam message. The side panel lists all friends by default, with online friends first and names sorted within each group. Select **Hide offline friends** at the top of the panel to see only online friends. Select **Show offline friends** to restore the full list.

Enable **Anonymous mode** in **Player profile** to request a temporary identity through the official Steam Game Server API. Enter a nickname or leave the field blank to generate one. Anonymous players use invite codes. The host can toggle Allow anonymous players. Friends-only rooms require a verified Steam friendship. Anonymous mode depends on the Steam game server runtime and connectivity to Steam services.

### Steam connection settings

- Steam supports automatic routing, Steam relay, custom STUN or custom TURN. Enter a custom server as `host:port` and supply a username and password for TURN. Open Relay location to measure or refresh latency and select a location or automatic routing. Location selection applies only to Steam relay connections. The connection options follow [Porthole](https://github.com/SeStudio/porthole).
- Under Bandwidth and connection, set upload and download limits per peer in KiB/s. Use `0` for unlimited. You can toggle small packet coalescing and set a disconnect timeout of 20–120 seconds.

## Rooms and members

### Native Meridian rooms

All three plugins support **Room chat** in native rooms. Hosts can open **Room settings** to change the name, capacity (2–17 players including the host, default 8) and password immediately. Steam hosts can also change visibility and anonymous access.

Hosts can set a failed password attempt limit and time window in **Plugin settings**. The default is five attempts in 60 seconds. When you reach the limit, wait for the count to drop before trying again. Each identity has its own count. Anonymous Steam players share a single count.

Click a player under **Members** to see their avatar, room role and plugin version. You can copy the ID of any non-anonymous member. For Steam accounts, select **Open profile** to view the player’s Steam Community profile.

Hosts can right-click another member and choose **Kick** or **Ban**. A kicked player can rejoin. A ban removes the player and blocks that identity for the current room. To lift a ban, open **Banned players** to the right of the **Members** heading and click **Unban**. Closing the room clears the list.

### Check routes and test latency

Member cards and **Member details** show the current route. A host-to-guest connection shows **Direct P2P** or **Relay**, or **Unknown route** if the plugin cannot determine the path. Guest-to-guest connections in native rooms show **Via host**. Scaffolding rooms can also show routes based on peer information supplied by players.

Select **Test latency to all members** beside **Members** to measure the end-to-end round-trip time to each eligible player. For one player, right-click their card or open **Member details** and select **Test latency**. Each test times out independently after 5 seconds.

End-to-end RTT measures a room message and its reply, including the trip through the host between guests. **Transport ping** measures the underlying connection. **Member details** also shows incoming and outgoing quality when available.

The Meridian CLI supports `ping [ID]`. In a room, enter `ping` to test everyone or run `members` to find an ID and enter `ping ID` to test one member.

## Virtual LAN

On each PC, approve the Windows prompt for `lan_adapter.exe` to create a temporary Wintun adapter with administrator privileges. Virtual LAN pauses port sharing and tracking for this session. Games can discover LAN rooms through broadcast or multicast, or connect directly to the host’s virtual IPv4 address `10.214.x.1` under **Game address** on the room page. The host can choose `x` (0–255) in `10.214.x.0/24` or leave it blank for random selection. Guests can find their assigned address under **Your virtual IP**.

Configure your adapter under **Core settings → Virtual LAN → Virtual adapter**. With virtual LAN mode selected, you can also open the same panel from **Plugin settings → Virtual adapter**. All three plugins share these settings. The app saves them separately from room presets and applies them to your next virtual LAN session. Set the MTU to 576–1500 bytes or leave it blank to use the plugin default of 1280 for Steam or 1200 for EasyTier and Tailscale.

Play with trusted peers. Each player can configure adapter priority for discovery, broadcast, multicast, ICMP and inbound filtering on the local virtual adapter. To limit new connections to game ports, turn on **Allow listed ports only** under **Extra inbound protection** and enter rules such as `7777,tcp:25565,udp:27015-27030` under **Allowed ports**. The SDK always drops IPv4 fragments and blocks TCP and UDP traffic to ports 0–1023, 3389, 5985 and 5986.

## Configure ports

The plugin and current room protocol determine when hosts choose ports. Native port sharing in Steam, EasyTier and Tailscale uses `deferred`. EasyTier Scaffolding rooms use `fixed` for a single primary TCP port and a separate `deferred` list for extra ports.

| Port selection policy | When hosting | After the room opens |
| --- | --- | --- |
| `deferred` | The list can be empty | Add, remove or clear ports at any time |
| `required` | Choose at least one valid port | Edit the list while keeping at least one valid port |
| `fixed` | Enter ports manually or detect listeners on a running process | The list is locked and process tracking stops |

When a plugin requires ports up front, select an EXE and wait for the app to detect a valid listening port, or enter a port manually. The plugin’s `max_ports` limit counts each protocol and port pair separately. For example, TCP 7777 and UDP 7777 count as two endpoints.

### Track the selected game automatically

**Core settings → Host a room → Auto-track the selected game** is on by default. In **Port sharing** mode, tracking starts whether you host from a game’s details or choose the game in the host panel.

- The app prefers the running EXE identified by the library, then the full EXE path in the library entry. With `deferred`, you can host even if the path is unknown. Tracking starts when the library identifies the executable. You can also select the EXE manually in **Choose ports**.
- Switching games or detecting a different running EXE updates the automatic entry. Clearing the game removes that entry. Manually added ports and tracked programs are independent of the game selection.
- To stop automatic tracking for this selection, open **Choose ports → Selected**, remove the automatically added EXE and click **Done**. Select the game again to resume tracking.
- The automatic entry lasts for this session only. The app saves only manually added ports and tracked programs in port preferences and room presets. Applying a preset uses the current game’s tracking state.

### Share and track ports as the host

Open **Choose ports** and search by process name or port. Click a port to add it individually, or click the program name to add all visible ports for that program. For manual entries, choose TCP, UDP or both, then enter a local or LAN IPv4 address, the game port and a mapped port. Hostnames resolve to local or LAN IPv4 addresses first. Valid ports range from 1 to 65535. Mapped ports must be unique within each protocol.

Tracking matches the full program path. You can select an EXE before starting the game. The engine scans every 2 seconds by default and supports intervals of 1–30 seconds. In Core settings → Port tracking, choose 1, 2, 3, 5, 10, 15 or 30 seconds and enter separate global exclusions for TCP and UDP. The picker also accepts exclusions for the current profile, such as `80,443,9000-9010`. Exclusions apply only to tracking. Manual entries take priority. The ephemeral port and background service filters affect only the list view.

Each profile supports up to 32 tracked programs. All three plugins support up to 128 ports in native port sharing. Scaffolding rooms can share up to 128 extra ports. During continuous tracking, the engine withdraws tracked ports when the game closes and shares the current listeners after it restarts.

### Approve or revoke ports as a guest

In **Port sharing** mode, each port requires approval by default. Select Approve under Local ports to use the host’s mapped port. If it is busy, choose Change local port and select an available one, then copy the resulting address into the game. For example, the host maps UDP 27015 to 27016. A guest can use UDP 27017 locally and connect to `127.0.0.1:27017`.

Select Reject for a pending port or Revoke to close an active listener. By default the plugin remembers approvals, rejections, remaps and revocations when the same protocol and port reappear during the session. Leaving the room clears these choices. Under Plugin settings → Guest · Local ports, you can turn off session memory or enable automatic approval for trusted hosts. The default bind address is `127.0.0.1`. Use a local LAN IPv4 address to let other devices on that subnet connect.

## Core settings, presets and history

- In **Core settings**, you can toggle title bar status, player avatars and session history.
- **Core settings → Host a room → Remember room settings** is on by default and saves manual ports and programs you manually select for tracking. Under **Remember ports**, you can choose to save just one of these groups or start empty each time.
- Turning off **Remember room settings** and saving disables **Remember ports** and clears each plugin’s saved manual ports, tracked programs and profile-specific exclusions. The next time you host, you can still apply a room preset. **Auto-track the selected game** controls automatic tracking independently.
- **Plugin settings** store connection options by plugin, including fields for each role. Connection changes made in a room apply to the next session. Hosts can select **Room presets** at the bottom of the host panel to name and save the current configuration.
- The home page lists the three most recent sessions. Open Session history to host or join again, delete individual entries or clear the list. Up to 50 records store the time, plugin, role, game, room and host. Hosting or joining again from history restores the previous network mode. Rejoining a private room requires a valid invite.

The engine writes preferences, the selected plugin, each plugin’s role and settings, port rules, presets and history to `%LOCALAPPDATA%/FlSteamLua/multiplayer/multiplayer.toml`. The `[adapter]` table in that file holds the shared virtual adapter settings. Account data lives alongside it in `accounts/<provider>`. Invite codes, room passwords and TURN passwords use `secret` fields passed to the plugin for the current session only.

## Manage plugins

Open **Manage multiplayer plugins** after ending any active sessions. Switch between Built-in plugins and External plugins to enable, disable or configure a plugin. Choose **Install** to enter a GitHub repository URL, select a local ZIP or select a folder containing `plugin.toml`. You can also drop ZIP files or plugin folders directly onto the manager. If you drop several items, the app asks you to confirm each in turn. **Cancel** skips the current item and stops the rest of the batch.

Plugins can run programs on your computer. Before confirming, check the icon, name, description, version, plugin ID, entry point, source and installation location in the preview. Updates show both the installed and incoming versions. The preview lists the GitHub release tag separately when it differs from the plugin version.

GitHub installation looks for one matching Windows x64 ZIP in the latest stable release, such as `Meridian-EasyTier-windows-x64.zip` or `Meridian-Tailscale-windows-x64.zip`. The manager shows the source repository and version and checks that repository for updates. For local installs, choose a source when updating. Use the external plugin’s menu to open its folder or uninstall the entire directory.

Built-in plugins live in `data/multiplayer` beside the executable. External plugins live in `data/multiplayer` under the data root. For manual installation, put each plugin in its own subdirectory and click Refresh plugins. The engine scans built-in plugins first and loads the first valid plugin for each ID.

## Check tasks and troubleshoot connections

Open **Tasks** and expand **Show logs** on the relevant task to select and copy log entries. With **Capture application logs** enabled, you can also open **Settings → Other → Logs**, filter by **Application** and search for the plugin name, an error code or the task module `task:<id>`.

- Plugin downloads continue after you leave the manager. The task shows the release check, download progress, package check and installation result. You can cancel a download there. When you see **Waiting for installation confirmation**, review the plugin in the dialog. Click a successful installation task to open the plugin folder. If GitHub reports a request limit, try again later or download the Windows x64 ZIP from the repository’s Releases and drop it onto the manager.
- You can cancel **Host a room** and **Join a room** tasks while connecting. These tasks finish when the room is ready. Check the task log for the plugin ID, version and network mode. On failure, check the error code in brackets and the accompanying message. Manually closing or leaving a room creates a separate task.
- Once the room is ready, search the application logs for `multiplayer:<plugin-id>` (for example, `multiplayer:steam`) to see changes in player and shared port counts as well as plugin notices.
- Sign-in, sign-out, account refresh, room browsing and relay latency checks each have their own task. If sign-in is waiting for authorization, reopen the authorization page under **Multiplayer account**.

### Common EasyTier errors

| Log code | What to check |
| --- | --- |
| `dependency`, `core_start`, `cli_start` | Check the bundled EasyTier files and execution permissions. Reinstall the plugin if files are missing. |
| `rpc_timeout` | The local RPC service timed out during startup. Try again. |
| `node_timeout` | The connection to the bootstrap node timed out. Check the node address and network connection. |
| `host_register`, `host_conflict` | Host registration timed out or host information conflicts. Ask the host to create the room again. |
| `host_timeout` | Check that the room is open and copy the full invite code including its prefix. If you specified a custom bootstrap node, check that it matches the other players’ settings. |
| `game_offline`, `not_started` | Ask the host to start the game service and verify the Scaffolding room’s primary TCP port. |
| `avatar` | Verify that the Scaffolding avatar is a readable PNG within the file size and dimension limits. |
| `address_timeout` | EasyTier found the host but timed out assigning a local virtual address. Join again. |
| `p2p_timeout` | Check that both networks allow direct P2P connections. If relays are acceptable, set **Connection** to **Automatic (allow relays)** on both sides and reconnect. |
| `peer_identity` | Check the bootstrap node, full invite code and plugin versions on both sides. |
| `forward` | Could not set up forwarding to the host. Rejoin the room. |

## Engine and development

FlSteamLua uses the Meridian multiplayer engine. The [Windows build script](../scripts/build-windows.ps1) fetches the `third_party/meridian` submodule at the commit recorded by FlSteamLua and builds the multiplayer components. Visit the [Meridian wiki](https://github.com/loydgik001/Meridian/blob/main/wiki/Home.en.md) for CLI, plugin and protocol references and the [development guide](https://github.com/loydgik001/Meridian/blob/main/wiki/Development.en.md) for standalone builds and debugging.
