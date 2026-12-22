"""Exercise the App-owned helper and the independent plugin CLI offline."""
from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def run(argv: list[str], expected: int = 0, env: dict[str, str] | None = None) -> None:
    result = subprocess.run(argv, capture_output=True, timeout=10, env=env)
    assert result.returncode == expected, (
        argv, result.returncode, result.stdout, result.stderr
    )


def main() -> None:
    worker, helper, cli_fixture, helper_fixture, fake_steam = sys.argv[1:]
    with tempfile.TemporaryDirectory(prefix="FlSteamLua 云存档 路径 ") as tmp:
        root = Path(tmp)
        helpers = root / "FlSteamLua 安装目录"
        helpers.mkdir()
        helper_path = helpers / "cloud760_tool.exe"
        fixture_path = helpers / "fixture helper.exe"
        shutil.copy2(helper, helper_path)
        shutil.copy2(helper_fixture, fixture_path)
        result_file = root / "结果.json"
        request_file = root / "请求.json"
        plugin = root / "独立插件目录"
        plugin.mkdir()
        dll = plugin / "cloud_redirect.dll"
        shutil.copy2(cli_fixture, dll)
        request = '{"operation":"delete","account_id":123,"files":["st/12/存档 1.sav"]}'
        request_file.write_text(request, encoding="utf-8")
        env = dict(os.environ, FL_CLOUD760_HELPER_MODE="echo")

        steam = subprocess.Popen([fake_steam])
        try:
            arguments = [worker, "--steam760", str(root) + "\\", str(fixture_path),
                         str(request_file), str(result_file)]
            run(arguments, env=env)
            managed = json.loads(result_file.read_text(encoding="utf-8"))
            assert managed["ok"] is False and managed["accepted"] == 2
            assert managed["failed"] == 1
            assert managed["steam_path"] == str(root) + "\\"
            assert managed["request"] == request

            # No DLL path is supplied or loaded for management. The real helper
            # rejects invalid business JSON before it opens any Steam interface.
            request_file.write_text('{"operation":"invalid"}', encoding="utf-8")
            run([worker, "--steam760", str(root), str(helper_path),
                 str(request_file), str(result_file)])
            assert json.loads(result_file.read_text(encoding="utf-8"))["error"] == "invalid_operation"
            request_file.write_text(request, encoding="utf-8")

            for mode, error in (("exit-failure", "helper_failed"),
                                ("no-result", "steam760_invalid_result"),
                                ("nul-result", "steam760_invalid_result"),
                                ("bad-utf8", "steam760_invalid_result")):
                result_file.write_text('{"ok":true}', encoding="utf-8")
                run(arguments, expected=8, env=dict(env, FL_CLOUD760_HELPER_MODE=mode))
                assert json.loads(result_file.read_text(encoding="utf-8"))["error"] == error

            for invalid in (b"", b"{}\x00", b"\xff", b" " * (4 * 1024 * 1024 + 1)):
                request_file.write_bytes(invalid)
                run(arguments, expected=2, env=env)
                assert json.loads(result_file.read_text(encoding="utf-8"))["error"] == "invalid_request_file"
            request_file.write_text(request, encoding="utf-8")
            run(arguments[:-1] + [str(request_file)], expected=2, env=env)
            assert request_file.read_text(encoding="utf-8") == request
            alias = root / "request alias.json"
            os.link(request_file, alias)
            run(arguments[:-1] + [str(alias)], expected=2, env=env)
            assert request_file.read_text(encoding="utf-8") == request

            run([worker, "--steam760", str(root), str(root / "missing.exe"),
                 str(request_file), str(result_file)], expected=7)
            assert json.loads(result_file.read_text(encoding="utf-8"))["error"] == "steam760_start_failed"

            # Plugin capabilities now use the existing provider-info CLI.
            run([worker, "--cli", str(dll), str(result_file), "provider-info", "steam760"])
            assert json.loads(result_file.read_text(encoding="utf-8")) == {
                "success": True, "command": "provider-info", "argument": "steam760"}
            run([worker, "--cli", str(dll), str(result_file), "provider-quota", "steam760"])
            assert json.loads(result_file.read_text(encoding="utf-8")) == {
                "success": True, "command": "provider-quota", "argument": "steam760"}
            shutil.copyfile(cli_fixture, dll)  # Process exit releases the pinned DLL.
            run([worker, "--cli", str(dll), str(result_file), "list-all-stats", "数据源 带空格"])
            assert json.loads(result_file.read_text(encoding="utf-8")) == {
                "success": True, "command": "list-all-stats", "argument": "数据源 带空格"}
            run([worker, "--cli", str(dll), str(result_file), "migrate", "folder", "s3"], expected=6)
            assert json.loads(result_file.read_text(encoding="utf-8"))["error"] == "steam_must_be_closed"
        finally:
            steam.kill()
            steam.wait(timeout=5)

        run([worker, "--cli", str(root / "missing.dll"), str(result_file), "provider-info", "steam760"], expected=3)
        assert json.loads(result_file.read_text(encoding="utf-8"))["error"] == "plugin_load_failed"
    print("PASS: App-owned helper, Unicode transport, request/result boundaries and independent CLI isolation.")


if __name__ == "__main__":
    main()
