# Game patches and offline configuration

[中文](GAME_PATCHES.md)

The patch entry manages online acquisition, local packages, deployment and restoration. Offline patching separately manages Goldberg and Steamless. Downloads, tool installations and game modifications have independent lifetimes; see [data management](DATA_MANAGEMENT.en.md) for locations.

## Downloads and installation plans

Inventory distinguishes catalogue, OnlineFix and local sources, with stable `resourceId` and SHA-256 content versions. New content imported from the same path updates one resource; same-named files in different directories are separate resources. Local packages copy into managed storage. VBS/VNS remain configuration scripts and are not installed or run automatically.

Downloads in an explicit game context can bind to that game; general browsing requires a target at installation. Targets include AppID, directory and installed Build; an article title is not an AppID. OnlineFix search can resolve SteamCMD names without replacing manual queries.

Preparation aligns patches from every source against existing game files, removing matched packaging wrappers while preserving actual game subdirectories and documentation at the package root. If no unique mapping can be established, installation uses the original archive structure. An explicit `archiveRoot` can select the extraction starting point. Confirmation shows the target, aligned file mapping, executable choices and known compatibility. Execution reuses that plan and rechecks game Build, installation records, archive and affected file digests.

Direct installation supports ZIP (including passwords), TAR, TAR.GZ/TGZ, RAR and 7z. RAR/7z use the bundled independent 7-Zip tool. Multi-volume packages and EXE installers can still be downloaded, imported and opened in their folder, but are not deployed directly.

## Layered installation and recovery

`.flsteamlua-patches.json` records game Build, installation order, resources and deployment hashes. The first modification preserves an adjacent `<file>.bak`; later layers never overwrite that original, and packages cannot deploy to `.bak` destinations. Each layer separately retains deployed-byte snapshots.

Removing a layer replays the latest remaining owner's snapshot. Removing the last layer restores the original and consumes its `.bak`, or deletes unchanged patch additions. Restoration does not reopen the downloaded archive or require its password. Existing records use only the original snapshot they explicitly reference.

Game-directory operations and explicit recovery share ownership. Reading a list does not automatically recover transactions; failed recovery blocks further writes. Undo journals and snapshots persist before writes. Reliable replacement of the installation manifest is the commit point: earlier failure or cancellation rolls back, while later cleanup failure retains committed state and recovery work.

External edits, changed game Builds and missing originals preserve affected files and report incomplete restoration. One missing original does not block restoring others or removing unchanged additions. Steam verification is a separate follow-up for official files; its request result is separate from patch restoration.

## Installed package configuration

Packages containing `OnlineFix.ini`, including local imports, expose configuration. Editing preserves unrelated INI fields and comments. The language override switch comments or restores its value, with common codes and manual entry available. Inventory retains source links, instructions and passwords; successful download does not establish installability.

## Goldberg deployment and drafts

### Temporary LAN play

Download Goldberg from **Patch tools → Offline patch → Goldberg versions**. On the game details page or in a ready room, open **Other launch methods** and choose **Goldberg LAN play** for this session. This mode requires a game that uses the Steam API and supports the relevant multiplayer interfaces.

FlSteamLua uses the OnlineFix compatibility preset, matches each Steam API DLL’s architecture and starts the game executable directly. If deployment is cancelled, startup fails or all processes in the game directory exit, it restores the DLLs, AppID files and settings changed for this launch. Existing patches and saves remain available. If FlSteamLua exits first, the next library scan checks for pending restoration and waits for the game to exit.

If another program edits a temporary file, FlSteamLua skips that file and displays a library warning. The original file digests and relative paths are in `backups/goldberg-lan/<AppID>/launch.json` under the data directory. Move the conflicting file to a separate location and launch the game again to retry restoration.

### Manual deployment

Goldberg and Steamless install independently from their release histories and are not bundled. Replacing a tool version changes only its directory. The deployment form accepts game directory, AppID, account, language and save path, with `regular`, `experimental`, `onlineFix` or `steamClient` layouts.

The service checks PE architecture, installs matching Steam API DLLs or loader, reads original interface versions and records actual `steam_settings` locations and digests. `regular` and `experimental` deploy settings beside each actual Steam API DLL; `steamClient` uses the configuration for the root loader. `regular` is FlSteamLua's single-player preset, restricting LAN/overlay categories; this does not imply every upstream regular binary lacks LAN support. `onlineFix` uses the `experimental` binaries with `disable_lan_only=1`, `disable_networking=0` and `offline=0` preset. It enables the GBE experimental overlay by default for LAN friend invitations in games supporting Steam invitation APIs, while allowing multiplayer patches to access external sign-in services. `experimental` and `steamClient` explicitly write `disable_lan_only=0`.

All four GBE deployment modes read the `REG_BINARY` value `ETicket` from `HKCU\Software\Valve\Steam\Apps\<AppID>` for the game's AppID during each deployment. The service Base64-encodes the complete bytes and writes `ticket` under `[user::general]` in every actual `steam_settings/configs.user.ini`. Deployments with a missing or empty registry value use the existing `ticket`. The SteamID uses the value selected in the deployment form.

The get icon on the editor's encrypted app ticket row opens a side sheet for dropping or selecting a TXT/CW authorization file, or finding a registry ticket for the current game's AppID. Filling updates the draft at the selected configuration location, and Save writes it with the currently edited account value.

The editor defaults to the first recorded active DLL/loader location and can switch when more than one applies. Each saves independently. Visual and raw modes share a draft; opening creates no missing files or example deployment. Save validates and writes changed files only at the selected location, preserving untouched comments, unknown properties and original types. Leaving or switching locations confirms unsaved changes.

Account, AppID, language and avatar actions stage drafts first. Accounts and avatars come from local Steam configuration and avatarcache; language prefers the game's `UserConfig.language`. Avatar selection changes neither identity nor its enable switch. Save handles competing PNG/JPEG formats through the same `.bak` transaction.

## Information generation

Generation uses the application's Steam CM and official HTTP endpoints for AppInfo, achievement/statistic definitions, inventory definitions, controller VDFs and images. When online schema is unavailable, it can read the matching shared schema cache. Player statistics, unlock state and owned inventory are not exported.

Local manifests supply installed Build, mounted branch and verified installation paths. Interface versions come only from original Steam API `.bak` files at the selected location. Categories independently report complete, partial, unavailable or empty results; complete retrieval is not guaranteed.

TaskCenter retains generation and results. Closing a report does not cancel it; reopening does not fetch or merge again. Existing values and unsaved edits take precedence, with missing definitions merged into the selected draft. Controller text and image bytes also remain in memory until explicit Save writes them with other configuration.

## Offline restoration and Steamless

`.flsteamlua-offline-patch.json` records managed paths, original-existence states, created directories and deployment metadata, without duplicating original contents. First `.bak` files survive redeployment. Restoration copies originals, removes managed additions and empty directories, then removes consumed backups and the manifest. Unrelated `.bak` files are not a recursive restoration list.

Steamless is an explicit manual operation on a selected EXE. Its form controls keepbind, keepstub, realign, recalcchecksum and exp. Cancellation saves no options and changes no game files. Confirmation invokes the independent CLI with `--quiet` and selected switches on a temporary copy, verifies `<input>.unpacked.exe`, then replaces the EXE through the shared backup transaction and Goldberg's game restoration entry.
