# LAN transfer engine

Standalone Windows x64 Rust process. Flutter launches
`lan_transfer_engine.exe --data-dir <directory>` and uses newline-delimited
JSON RPC on stdin/stdout; logs use stderr.

The engine interface is `flsteamlua-engine/2`. LAN transfer uses LocalSend v2.2
HTTPS endpoints with FlSteamLua game-plan, chunk and installation extensions.
The application settings configure ports, discovery and parallel transfers.
Optional performance probes write reports only to task logs.

Build from this directory:

```powershell
cargo test --locked --target-dir ../../build/lan_transfer_engine
cargo build --release --locked --target-dir ../../build/lan_transfer_engine
```

`scripts/build-windows.ps1` deploys the executable with the application.
Original third-party notices remain in `assets/licenses` and are collected by
`scripts/collect-lan-licenses.py`.
