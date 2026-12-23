# Operation backups and restoration

[中文](BACKUP_RECOVERY.md)

The data-management toolbar's operation recovery entry collects restoration workflows. Lua editing, content import, kernel cleanup, installation mode, cloud plugins and save migration also provide their own recovery actions.

## Retention scope

Backups protect manual content overwrite, program replacement and deletion: Lua/DLC edits, import overwrite, kernel residue cleanup, installation-directory overwrite, save conflicts and plugin replacement/removal. Reinstalling identical DLL contents does not create duplicate history.

Ordinary Steam, account, friend-status, kernel TOML, version-lock and storage-profile settings do not continuously create historical backups. Writes still use atomic replacement with transaction rollback data where needed.

## Restoration entries

| Entry | Scope |
| --- | --- |
| Lua and import | Selected files with source/destination preview; current files saved before overwrite and library refreshed afterward. |
| Kernel residue cleanup | Recorded files/directories restored individually; explicitly select Steam when target metadata is missing. |
| Installation overwrite | Replaced destination contents, without switching installation mode. |
| Save migration | Overwritten conflicts, preserving other additions and matching storage identity. |
| Cloud plugin | DLL, trusted installation record and enabled state, without overwriting storage profiles or credentials. |

Restoration previews affected paths, confirms and closes Steam when required. Digested backups validate first; changed destinations require a fresh preview. Current contents are backed up and failed writes roll back.

Lua/import backups without original paths require a destination among configured content directories. Restoring an unprovenanced bare DLL clears installation records and leaves it disabled until checked and re-enabled.

Kernel snapshots, ordinary saves, tickets, Steam client versions and patches retain their corresponding workflows. See [kernel management](KERNEL_MANAGEMENT.en.md) for retention and [game patches](GAME_PATCHES.en.md) for game-file restoration.
