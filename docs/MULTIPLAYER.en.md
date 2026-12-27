# Multiplayer and plugins

[中文](MULTIPLAYER.md)

Open **Tools → Multiplayer** and select the same plugin and network mode as the other players. If the game supports direct connections by address, use **Port sharing** to specify ports or track the game automatically. Choose **Virtual LAN** to discover LAN games.

## Host or join a room

1. Select a plugin by its icon and name under **Connection method**. Hover for a description. Open **Plugin settings** to configure the account, routing and other options.
2. The host clicks **Host a room**. In the side panel, you can switch the **Connection method**, choose a local game, configure the room or apply a saved preset. Click the game artwork to switch games or the × in the upper right to clear the selection. With Steam or Tailscale in **Port sharing** mode, you can open an empty room and select **Configure ports** after the game starts.
3. Once the room is ready, the host copies the invite code and shares it with the other players. You can copy the code while it is hidden. Guests click **Join a room** and enter the code. If the plugin offers a room browser, you can search by room or host, switch between **All rooms** and **Friends**, hide full or password-protected rooms, or select **Join by code**. Enter a password if required.
4. As a guest, connect in the game using the address and local port on the room page, or discover the game over the virtual LAN. Depending on the plugin, you can view members, chat and invite friends. Drag the dividers to resize the member list and port panel in larger windows. In narrow windows, scroll through the panels.

You can also click **Host a room** on a game’s details page in the library. This selects the game and fills in the room name if the plugin supports one. Hosting from game details or switching plugins with a game selected starts port sharing with a fresh list, then adds the game if automatic tracking is enabled.

### Return to a room or end a session

The room page opens when you host or join. Click **Cancel** to stop connecting. Going back or switching tabs keeps the session active. To return, open **Tools → Multiplayer**, choose **Return to room** on a game’s details page or click the multiplayer icon in the title bar. If the icon is collapsed, expand the status cards to find it.

The multiplayer card shows the plugin, connection status and player count when available. On the card or the room page, hosts can select **Close room** and guests can select **Leave room**. When the session ends, the room page switches back to the multiplayer home page. Exiting the app also ends the local session.

### Room appearance

Open **Core settings → Room appearance**, click the palette at the top of the room page or open your own member details. By default, the room background uses the selected game’s artwork, falling back to the game cover and then **Orbit**. You can choose a background such as **Sunset** or **Peaks** and preview your nameplate, avatar frame and name color. Saved changes appear only on this device.

## Connection methods and accounts

| Plugin | How it works | What you need |
| --- | --- | --- |
| Steam (built in, ID `steam`) | Port sharing or virtual LAN | By default, sign in to the Steam client and ensure you can run App 480. Anonymous mode is also available |
| [EasyTier](https://github.com/loydgik001/Meridian-EasyTier) (external) | Shares a single game port via a Scaffolding lobby | Use local nicknames, the same bootstrap node and a `U/` invite code. The host enters the game port. Guests connect to the displayed `127.0.0.1:port` for TCP and UDP |
| [Tailscale](https://github.com/loydgik001/Meridian-Tailscale) (external) | Shares ports or creates a virtual LAN over a bundled userspace tsnet node | Use the same plugin version on both devices. Sign in to the same tailnet through a browser and allow TCP and UDP 45542 between the nodes. Use Multiplayer account to refresh status or sign out of this node |

### Network modes for Steam and Tailscale

The host chooses **Network mode** under **Plugin settings** or **Host a room**. The default is **Port sharing**. Guests joining by code select the matching mode.

- Selecting a Steam room in the browser automatically applies its mode. Steam checks the mode when you join by code. Signed-in hosts get a 10-character code. Anonymous hosts get a code of 10 or 11 characters. Lowercase letters are accepted.
- For Tailscale, choose **Port sharing** for codes starting with `TS1-` and **Virtual LAN** for `TSL1-`.

### Steam rooms

Hosts using a Steam account can choose **Invite code only**, **Steam friends only** or **Public lobby**.

Hosts signed in to Steam can click **Invite friends** in the lobby to send the invite code in a Steam message. The side panel lists all friends by default, with online friends first and names sorted within each group. Select **Hide offline friends** at the top of the panel to see only online friends. Select **Show offline friends** to restore the full list.

Anonymous mode requests a temporary identity through the official Steam Game Server API. Enter a nickname or leave the field blank to generate one. Anonymous players use invite codes. The host can toggle Allow anonymous players. Friends-only rooms require a verified Steam friendship. Anonymous mode depends on the Steam game server runtime and connectivity to Steam services.

Hosts can use Room settings in the lobby to change the room name, capacity (2–17 players, default 8), password, visibility and anonymous access. In Plugin settings, adjust the failed password attempt limit and time window. The default is five attempts in 60 seconds. Each Steam account has a separate count, and anonymous players share one count.

### View profiles and manage members

Left-click a player in **Members** to see their avatar, room role, plugin version and any **You** or **Anonymous mode** labels. For Steam accounts you can copy the member ID or select **Open profile** to view their Steam Community profile. The app hides IDs and profile links for anonymous members. When measurements are available, the list shows round-trip latency and the details include incoming and outgoing quality. Hosts can check their connection to each guest. Guests can check their connection to the host.

Hosts can right-click another member and choose **Kick** or **Ban**. A kicked player can rejoin. A ban removes the player and blocks that identity for the current room. To lift a ban, open **Banned players** to the right of the **Members** heading and click **Unban**. Closing the room clears the list.

### Steam connection settings

- Steam supports automatic routing, Steam relay, custom STUN or custom TURN. Enter a custom server as `host:port` and supply a username and password for TURN. Open Relay location to measure or refresh latency and select a location or automatic routing. Location selection applies only to Steam relay connections. The connection options follow [Porthole](https://github.com/SeStudio/porthole).
- Under Bandwidth and connection, set upload and download limits per peer in KiB/s. Use `0` for unlimited. You can toggle small packet coalescing and set a disconnect timeout of 20–120 seconds.

### Virtual LAN with Steam and Tailscale

On each PC, approve the Windows prompt for `lan_adapter.exe` to create a temporary Wintun adapter with administrator privileges. Virtual LAN pauses port sharing and tracking for this session. Guests can discover LAN games or connect to the host’s virtual IPv4 address. The host can choose `x` (0–255) in `10.214.x.0/24` or leave it blank for random selection. The host uses `10.214.x.1` and guests receive addresses automatically. In a Tailscale room, **LAN devices** lets you copy your virtual IP and those of directly connected devices.

Configure your adapter under **Core settings → Virtual LAN → Virtual adapter**. With virtual LAN mode selected, you can also open the same panel from **Plugin settings → Virtual adapter**. Both plugins share these settings. The app saves them separately from room presets and applies them to your next virtual LAN session. Set the MTU to 576–1500 bytes or leave it blank to use the plugin default of 1280 for Steam or 1200 for Tailscale.

Play with trusted peers. Each player can configure adapter priority for discovery, broadcast, multicast, ICMP and inbound filtering on the local virtual adapter. To limit new connections to game ports, turn on **Allow listed ports only** under **Extra inbound protection** and enter rules such as `7777,tcp:25565,udp:27015-27030` under **Allowed ports**. The SDK always drops IPv4 fragments and blocks TCP and UDP traffic to ports 0–1023, 3389, 5985 and 5986.

## Configure ports

### Track the selected game automatically

**Core settings → Host a room → Auto-track the selected game** is on by default. In **Port sharing** mode with Steam or Tailscale, tracking starts whether you host from a game’s details or choose the game in the host panel.

- The app prefers the running EXE identified by the library, then the full EXE path in the library entry. If the path is unknown, you can host first. Tracking starts when the library identifies the executable. You can also select the EXE manually in **Choose ports**.
- Switching games or detecting a different running EXE updates the automatic entry. Clearing the game removes that entry. Manually added ports and tracked programs are independent of the game selection.
- To stop automatic tracking for this selection, open **Choose ports → Selected**, remove the automatically added EXE and click **Done**. Select the game again to resume tracking.
- The automatic entry lasts for this session only. The app saves only manually added ports and tracked programs in port preferences and room presets. Applying a preset uses the current game’s tracking state.

### Share and track ports as the host

Open **Choose ports** and search by process name or port. Click a port to add it individually, or click the program name to add all visible ports for that program. For manual entries, choose TCP, UDP or both, then enter a local or LAN IPv4 address, the game port and a mapped port. Hostnames resolve to local or LAN IPv4 addresses first. Valid ports range from 1 to 65535. Mapped ports must be unique within each protocol.

Tracking matches the full program path. You can select an EXE before starting the game. The engine scans every 2 seconds by default and supports intervals of 1–30 seconds. In Core settings → Port tracking, choose 1, 2, 3, 5, 10, 15 or 30 seconds and enter separate global exclusions for TCP and UDP. The picker also accepts exclusions for the current profile, such as `80,443,9000-9010`. Exclusions apply only to tracking. Manual entries take priority. The ephemeral port and background service filters affect only the list view.

Each profile supports 32 tracked programs and 128 concurrent shared ports. When a game closes, the engine withdraws its tracked ports and shares the current listeners after it restarts. Hosts can edit port selections in the lobby at any time.

### Approve or revoke ports as a guest

In **Port sharing** mode, Steam and Tailscale require approval for each port by default. Select Approve under Local ports to use the host’s mapped port. If it is busy, choose Change local port and select an available one, then copy the resulting address into the game. For example, the host maps UDP 27015 to 27016. A guest can use UDP 27017 locally and connect to `127.0.0.1:27017`.

Select Reject for a pending port or Revoke to close an active listener. By default the plugin remembers approvals, rejections, remaps and revocations when the same protocol and port reappear during the session. Leaving the room clears these choices. Under Plugin settings → Guest · Local ports, you can turn off session memory or enable automatic approval for trusted hosts. The default bind address is `127.0.0.1`. Use a local LAN IPv4 address to let other devices on that subnet connect.

## Core settings, presets and history

- In **Core settings**, you can toggle title bar status, player avatars and session history. By default, the app remembers room settings, manual ports and the programs you chose to track manually. You can keep only manual ports, keep only tracked programs or start empty. Tracking and memory preferences take effect the next time you host.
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
- **Host a room** and **Join a room** tasks run for the entire session. Their logs show the plugin ID, version, network mode, connection status and changes to player and shared port counts. Cancelling the task ends the session. On failure, check the error code in brackets and the accompanying message.
- Sign-in, sign-out, account refresh, room browsing and relay latency checks each have their own task. If sign-in is waiting for authorization, reopen the authorization page under **Multiplayer account**.

### Common EasyTier errors

| Log code | What to check |
| --- | --- |
| `dependency`, `core_start`, `cli_start` | Check the bundled EasyTier files and execution permissions. Reinstall the plugin if files are missing. |
| `rpc_timeout` | The local RPC service timed out during startup. Try again. |
| `node_timeout` | The connection to the bootstrap node timed out. Check the node address and network connection. |
| `host_register`, `host_conflict` | Host registration timed out or host information conflicts. Ask the host to create the room again. |
| `host_timeout` | Check that the room is open and both players use the same **Bootstrap node**. Copy the full `U/` invite code again. |
| `address_timeout` | EasyTier found the host but timed out assigning a local virtual address. Join again. |
| `p2p_timeout` | The direct connection to the host timed out. Check that both networks allow direct P2P connections. |
| `handshake`, `handshake_timeout` | The plugin retries the lobby handshake for up to 10 seconds after a temporary disconnection. If it still fails, check the room status and both players’ plugin versions. |
| `forward`, `game_tcp`, `game_udp` | The guest needs a local port available for both TCP and UDP. The plugin tries another port if UDP is busy. If forwarding fails, join again and use the `127.0.0.1:port` shown on the room page. |

## Engine and development

FlSteamLua uses the Meridian multiplayer engine. The [Windows build script](../scripts/build-windows.ps1) fetches the `third_party/meridian` submodule at the commit recorded by FlSteamLua and builds the multiplayer components. Visit the [Meridian wiki](https://github.com/loydgik001/Meridian/blob/main/wiki/Home.en.md) for CLI, plugin and protocol references and the [development guide](https://github.com/loydgik001/Meridian/blob/main/wiki/Development.en.md) for standalone builds and debugging.
