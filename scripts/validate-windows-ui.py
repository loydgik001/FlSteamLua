"""Render an isolated Windows UI scenario, then restore the production build."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import time
import uuid


ROOT = Path(__file__).resolve().parent.parent
SCENARIOS = ROOT / "tool/visual_validation"
RELEASE = ROOT / "build/windows/x64/runner/Release"


class ProcessCleanupError(RuntimeError):
    """An owned process tree may still be using the shared build directory."""


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_scenario(name: str) -> tuple[Path, list[str], int]:
    if re.fullmatch(r"[a-z][a-z0-9_-]*", name) is None:
        raise ValueError("Scenario must be a name under tool/visual_validation")
    entry = SCENARIOS / f"{name}.dart"
    if not entry.is_file():
        raise ValueError(f"Scenario entry does not exist: {entry}")
    manifest = json.loads((SCENARIOS / f"{name}.json").read_text(encoding="utf-8"))
    captures = manifest["captures"]
    timeout = manifest["timeout_seconds"]
    if not isinstance(captures, list) or not captures or any(
        not isinstance(name, str)
        or re.fullmatch(r"[A-Za-z0-9_-]+\.png", name) is None
        for name in captures
    ) or len(set(captures)) != len(captures):
        raise ValueError("captures must contain unique PNG filenames")
    if type(timeout) is not int or timeout <= 0:
        raise ValueError("timeout_seconds must be a positive integer")
    return entry, captures, timeout


def stop_owned_process(child: subprocess.Popen) -> None:
    if child.poll() is None:
        try:
            subprocess.run(
                ["taskkill", "/PID", str(child.pid), "/T", "/F"],
                capture_output=True, timeout=15, check=True,
                creationflags=subprocess.CREATE_NO_WINDOW,
            )
            child.wait(timeout=15)
        except (OSError, subprocess.SubprocessError) as error:
            raise ProcessCleanupError(f"Could not stop owned process tree PID {child.pid}: {error}") from error


def run_process(
    command: list[str], *, cwd: Path, environment: dict[str, str],
    log: Path, timeout: int,
) -> dict:
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = subprocess.SW_HIDE
    started = time.monotonic()
    timed_out = False
    with log.open("wb") as destination:
        child = subprocess.Popen(
            command, cwd=cwd, env=environment,
            stdout=destination, stderr=subprocess.STDOUT,
            startupinfo=startup, creationflags=subprocess.CREATE_NO_WINDOW,
        )
        try:
            child.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            stop_owned_process(child)
        except KeyboardInterrupt:
            stop_owned_process(child)
            raise
    return {
        "command": command, "pid": child.pid, "exit": child.returncode,
        "timed_out": timed_out,
        "elapsed_seconds": round(time.monotonic() - started, 3),
        "log": str(log), "log_sha256": digest(log),
    }


def check_process(result: dict, stage: str) -> None:
    if result["timed_out"] or result["exit"] != 0:
        log = Path(result["log"])
        print(log.read_text(encoding="utf-8", errors="replace")[-4000:], flush=True)
        raise RuntimeError(f"{stage} failed; see {log}")


def isolate_runner(runtime: Path, token: str) -> Path:
    runner = runtime / "fl_steam_lua.exe"
    original = "Local\\FlSteamLua.Application".encode("utf-16le")
    isolated = f"Local\\FlSteamLua.{token[:11]}".encode("utf-16le")
    binary = runner.read_bytes()
    if len(original) != len(isolated) or binary.count(original) != 1:
        raise RuntimeError("Cannot isolate the copied runner's singleton mutex")
    runner.write_bytes(binary.replace(original, isolated))
    return runner


def check_render(output: Path, captures: list[str]) -> list[dict]:
    result = json.loads((output / "render-result.json").read_text(encoding="utf-8"))
    assertions = result.get("assertions")
    if (
        result.get("exit") != 0 or result.get("errors") != []
        or not isinstance(assertions, dict) or not assertions
        or any(value is not True for value in assertions.values())
    ):
        raise RuntimeError(f"Rendering assertions/errors failed: {output / 'render-result.json'}")
    if any(result.get(key) is not False for key in ("steamIpc", "network", "inputInjection")):
        raise RuntimeError("Scenario did not report isolated, offline execution")
    if sorted(result.get("captures", [])) != sorted(captures):
        raise RuntimeError("Rendered captures do not match the scenario manifest")
    artifacts = []
    for name in captures:
        path = output / name
        header = path.read_bytes()[:24]
        if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
            raise RuntimeError(f"Missing or invalid PNG capture: {path}")
        width, height = struct.unpack(">II", header[16:24])
        if not width or not height:
            raise RuntimeError(f"Empty PNG capture: {path}")
        artifacts.append({"path": str(path), "width": width, "height": height, "sha256": digest(path)})
    return artifacts


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scenario", required=True, help="Dart/JSON scenario name under tool/visual_validation")
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("This renderer requires Windows")
    try:
        entry, captures, timeout = load_scenario(args.scenario)
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.error(str(error))
    powershell = shutil.which("pwsh")
    if powershell is None:
        parser.error("PowerShell 7 is required; install pwsh and add it to PATH")

    token = uuid.uuid4().hex
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    work = ROOT / ".temp/visual-validation" / args.scenario / f"{stamp}-{token[:8]}"
    output = work / "output"
    runtime = work / "runtime"
    fixture = output / "fixture"
    for directory in (work / "temp", fixture / "temp", fixture / "roaming", fixture / "local"):
        directory.mkdir(parents=True, exist_ok=True)
    # Pass environments to children; never mutate the caller's environment.
    build_environment = dict(
        os.environ, TEMP=str(work / "temp"), TMP=str(work / "temp"),
    )
    runtime_environment = dict(
        build_environment, FLSTEAMLUA_VISUAL_OUTPUT=str(output),
        FLSTEAMLUA_VISUAL_VALIDATION="1",
        APPDATA=str(fixture / "roaming"), LOCALAPPDATA=str(fixture / "local"),
        TEMP=str(fixture / "temp"), TMP=str(fixture / "temp"),
    )
    receipt = {
        "scenario": args.scenario, "entry": str(entry), "entry_sha256": digest(entry),
        "output": str(output), "input_injection": False,
        "errors": [], "production_restored": False, "success": False,
    }
    build_command = [powershell, "-NoProfile", "-File", str(ROOT / "scripts/build-environment.ps1"),
                     "flutter", "--suppress-analytics", "build", "windows", "--release", "--target"]
    print(f"Run: {work}", flush=True)
    render_passed = False
    cleanup_failed = False
    try:
        print(f"Building scenario: {args.scenario}", flush=True)
        receipt["build"] = run_process(
            [*build_command, entry.relative_to(ROOT).as_posix()], cwd=ROOT,
            environment=build_environment, log=work / "build.log", timeout=900,
        )
        check_process(receipt["build"], "Scenario build")
        shutil.copytree(RELEASE, runtime)
        runner = isolate_runner(runtime, token)
        receipt["exe_sha256"] = digest(runner)
        receipt["app_payload_sha256"] = digest(runtime / "data/app.so")
        print("Rendering offscreen with isolated data", flush=True)
        receipt["runtime"] = run_process(
            [str(runner)], cwd=runtime, environment=runtime_environment,
            log=work / "runtime.log", timeout=timeout,
        )
        check_process(receipt["runtime"], "Scenario runtime")
        receipt["captures"] = check_render(output, captures)
        render_passed = True
        print(f"Captured {len(captures)} images; rendering assertions passed", flush=True)
    except (OSError, ValueError, TypeError, KeyError, RuntimeError, subprocess.SubprocessError, KeyboardInterrupt) as error:
        cleanup_failed = isinstance(error, ProcessCleanupError)
        receipt["errors"].append(f"{type(error).__name__}: {error}")
    finally:
        print("Restoring production Release: lib/main.dart", flush=True)
        try:
            if cleanup_failed:
                raise ProcessCleanupError("Restore blocked until the owned process tree is stopped; shared build directory may be in use")
            receipt["restore"] = run_process(
                [*build_command, "lib/main.dart"], cwd=ROOT,
                environment=build_environment, log=work / "restore.log", timeout=900,
            )
            check_process(receipt["restore"], "Production restore")
            receipt["production_restored"] = True
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError, KeyboardInterrupt) as error:
            receipt["errors"].append(f"Restore {type(error).__name__}: {error}")
        receipt["success"] = render_passed and not receipt["errors"] and receipt["production_restored"]
        (work / "receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")

    for error in receipt["errors"]:
        print(error, flush=True)
    print(f"Receipt: {work / 'receipt.json'}", flush=True)
    if receipt["success"]:
        print(f"PASS. Production Release restored. Inspect screenshots in: {output}", flush=True)
        return 0
    print("FAIL. Check receipt and logs.", flush=True)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
