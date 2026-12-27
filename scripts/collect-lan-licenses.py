#!/usr/bin/env python3
"""Collect original license texts for the Windows Rust engine dependencies."""

from __future__ import annotations

import argparse
import json
import os
import re
import stat
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import quote, urlsplit


REPOSITORY = Path(__file__).resolve().parents[1]
PLATFORM = "x86_64-pc-windows-msvc"
MAX_LICENSE_BYTES = 16 * 1024 * 1024
LICENSE_PREFIXES = ("LICENSE", "LICENCE", "COPYING", "UNLICENSE")
NOTICE_PREFIXES = LICENSE_PREFIXES + ("NOTICE", "COPYRIGHT")
CRATES_IO_SOURCES = {
    "registry+https://github.com/rust-lang/crates.io-index",
    "registry+https://index.crates.io/",
}


@dataclass(frozen=True)
class Package:
    name: str
    version: str
    spdx: str
    features: tuple[str, ...]
    root: Path
    license_file: str | None


@dataclass(frozen=True)
class OriginalText:
    name: str
    text: str
    license: bool


@dataclass
class PackageTexts:
    package: Package
    files: list[OriginalText]
    problems: list[str]
    supplement_source: tuple[str, str] | None = None

    @property
    def missing_license(self) -> bool:
        return not any(original.license for original in self.files)


def metadata(arguments: argparse.Namespace, manifest: Path) -> dict:
    command = [
        arguments.cargo,
        "metadata",
        "--locked",
        "--offline",
        "--format-version=1",
        "--filter-platform",
        arguments.platform,
        "--manifest-path",
        str(manifest),
    ]
    if arguments.features:
        command.extend(["--features", arguments.features])
    if arguments.no_default_features:
        command.append("--no-default-features")
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", timeout=120)
    if result.returncode:
        raise ValueError(result.stderr.strip() or "Cargo metadata failed")
    value = json.loads(result.stdout)
    if not value.get("resolve") or not value.get("workspace_members"):
        raise ValueError("Cargo metadata must identify the workspace members")
    return value


def dependency_packages(value: dict) -> tuple[list[Package], tuple[str, ...]]:
    resolve = value["resolve"]
    nodes = {node["id"]: node for node in resolve["nodes"]}
    packages = {package["id"]: package for package in value["packages"]}
    selected: set[str] = set()
    pending = list(value["workspace_members"])
    while pending:
        identifier = pending.pop()
        if identifier in selected:
            continue
        selected.add(identifier)
        for dependency in nodes[identifier]["deps"]:
            if any(kind["kind"] in (None, "build") for kind in dependency["dep_kinds"]):
                pending.append(dependency["pkg"])
    selected.difference_update(value["workspace_members"])
    output = []
    for identifier in selected:
        package = packages[identifier]
        name, version = package["name"], package["version"]
        if not re.fullmatch(r"[A-Za-z0-9_-]+", name) or not re.fullmatch(r"[A-Za-z0-9_.+-]+", version):
            raise ValueError("Cargo metadata contains an invalid package name or version")
        if package.get("source") not in CRATES_IO_SOURCES:
            raise ValueError(f"{name} {version}: expected a crates.io dependency source")
        output.append(Package(
            name=name,
            version=version,
            spdx=package.get("license") or "Not declared in Cargo metadata",
            features=tuple(sorted(nodes[identifier]["features"])),
            root=Path(package["manifest_path"]).parent,
            license_file=package.get("license_file"),
        ))
    output.sort(key=lambda package: (package.name, package.version))
    features = {feature for member in value["workspace_members"] for feature in nodes[member]["features"]}
    return output, tuple(sorted(features))


def linked(information: os.stat_result) -> bool:
    return stat.S_ISLNK(information.st_mode) or bool(getattr(information, "st_file_attributes", 0) & 0x400)


def checked_file(root: Path, candidate: Path) -> tuple[Path, str]:
    root = Path(os.path.abspath(root))
    candidate = Path(os.path.abspath(candidate if candidate.is_absolute() else root / candidate))
    try:
        relative = candidate.relative_to(root)
    except ValueError as error:
        raise ValueError("Declared license-file escapes its source directory") from error
    current = root
    information = current.lstat()
    if linked(information) or not stat.S_ISDIR(information.st_mode):
        raise ValueError("License source root must be an ordinary directory")
    for component in relative.parts:
        current /= component
        if linked(current.lstat()):
            raise ValueError(f"Linked license content is not read: {relative.as_posix()}")
    if not stat.S_ISREG(candidate.lstat().st_mode):
        raise ValueError(f"License content is not an ordinary file: {relative.as_posix()}")
    return candidate, relative.as_posix()


def originals(root: Path, declared: str | None = None) -> tuple[list[OriginalText], list[str]]:
    root = Path(os.path.abspath(root))
    information = root.lstat()
    if linked(information) or not stat.S_ISDIR(information.st_mode):
        raise ValueError("License source root must be an ordinary directory")
    candidates: dict[str, bool] = {}
    problems = []
    pending = [(root, False, False)]
    while pending:
        directory, notice_directory, license_directory = pending.pop()
        with os.scandir(directory) as entries:
            for entry in entries:
                information = entry.stat(follow_symlinks=False)
                name = entry.name.upper()
                notice = name.startswith(NOTICE_PREFIXES)
                license = name.startswith(LICENSE_PREFIXES)
                relative = Path(entry.path).relative_to(root).as_posix()
                if linked(information):
                    if notice or notice_directory:
                        problems.append(f"Linked license content is not read: {relative}")
                    continue
                if stat.S_ISDIR(information.st_mode):
                    pending.append((Path(entry.path), notice_directory or notice, license_directory or license))
                elif stat.S_ISREG(information.st_mode) and (notice or notice_directory) and not name.startswith("README"):
                    candidates[relative] = license or license_directory
    if declared:
        try:
            _, relative = checked_file(root, Path(declared))
            if Path(relative).name.upper().startswith("README"):
                raise ValueError("Declared license-file is a README; a standalone original license text is required")
            candidates[relative] = True
        except (OSError, ValueError) as error:
            problems.append(error.strerror if isinstance(error, OSError) else str(error))
    output = []
    for relative, license in sorted(candidates.items()):
        try:
            source, _ = checked_file(root, Path(relative))
            with source.open("rb") as handle:
                content = handle.read(MAX_LICENSE_BYTES + 1)
            if len(content) > MAX_LICENSE_BYTES:
                raise ValueError("Original license text exceeds the size limit")
            text = content.decode("utf-8")
            if not text.strip():
                raise ValueError("Original license text is empty")
            output.append(OriginalText(relative, text, license))
        except (OSError, UnicodeError, ValueError) as error:
            reason = error.strerror if isinstance(error, OSError) else str(error)
            problems.append(f"{relative}: {reason}")
    return output, sorted(problems)


def collect(packages: list[Package], supplement: Path | None) -> list[PackageTexts]:
    output = []
    if supplement is not None:
        information = supplement.lstat()
        if linked(information) or not stat.S_ISDIR(information.st_mode):
            raise ValueError("Supplement directory must be an ordinary directory")
    for package in packages:
        files, problems = originals(package.root, package.license_file)
        source = None
        if supplement is not None and not any(original.license for original in files):
            directory = supplement / f"{package.name}-{package.version}"
            try:
                directory.lstat()
            except FileNotFoundError:
                pass
            else:
                added, issues = originals(directory)
                if added:
                    source_file, _ = checked_file(directory, Path("SOURCE.json"))
                    with source_file.open("rb") as handle:
                        data = handle.read(64 * 1024 + 1)
                    if len(data) > 64 * 1024:
                        raise ValueError("Supplement source metadata exceeds the size limit")
                    metadata = json.loads(data.decode("utf-8"))
                    if not isinstance(metadata, dict):
                        raise ValueError("Supplement source metadata must be an object")
                    repository, revision = metadata.get("repository"), metadata.get("revision")
                    if not isinstance(repository, str) or not isinstance(revision, str):
                        raise ValueError("Supplement source repository and revision must be strings")
                    if repository != repository.strip() or any(ord(character) < 32 for character in repository):
                        raise ValueError("Supplement source repository must be a single public URL")
                    url = urlsplit(repository)
                    if url.scheme not in ("https", "http") or not url.netloc or url.username or url.password:
                        raise ValueError("Supplement repository must be a public source URL")
                    if not re.fullmatch(r"[0-9a-f]{40}", revision):
                        raise ValueError("Supplement source must identify a fixed Git revision")
                    source = (repository, revision)
                files.extend(OriginalText(f"Supplemental/{original.name}", original.text, original.license) for original in added)
                problems.extend(issues)
        output.append(PackageTexts(package, files, sorted(problems), source))
    return output


def artifact(packages: list[PackageTexts], platform: str, features: tuple[str, ...], component: str = "LAN transfer engine") -> bytes:
    parts = [
        f"Rust {component} third-party licenses and notices\n",
        f"Platform: {platform}\n",
        f"Root package features: {', '.join(features) or '(none)'}\n",
        "Dependency scope: reachable normal and build dependencies; development-only edges excluded.\n",
        "Workspace packages and Rust standard-library licenses are outside this collection.\n",
        "Original upstream license and notice texts follow, without changing their contents.\n",
        f"Packages: {len(packages)}\n\n",
    ]
    for entry in packages:
        package = entry.package
        parts.extend([
            "=" * 80 + "\n",
            f"{package.name} {package.version}\n",
            f"SPDX declaration: {package.spdx}\n",
            f"Source: https://crates.io/crates/{quote(package.name)}/{quote(package.version)}\n",
            f"Resolved features: {', '.join(package.features) or '(none)'}\n\n",
        ])
        if entry.supplement_source:
            repository, revision = entry.supplement_source
            parts.append(f"Supplemental repository: {repository}\nSupplemental revision: {revision}\n\n")
        for original in entry.files:
            parts.append(f"----- BEGIN {original.name} -----\n")
            parts.append(original.text)
            if not original.text.endswith("\n"):
                parts.append("\n")
            parts.append(f"----- END {original.name} -----\n\n")
        if entry.missing_license:
            parts.append("MISSING ORIGINAL LICENSE TEXT: the collected source files contain no standalone license.\n\n")
        for problem in entry.problems:
            parts.append(f"UNREAD ORIGINAL FILE: {problem}\n")
        if entry.problems:
            parts.append("\n")
    missing = [entry for entry in packages if entry.missing_license]
    if missing:
        parts.append("=" * 80 + "\nMissing original license texts\n")
        for entry in missing:
            parts.append(f"{entry.package.name} {entry.package.version}: {entry.package.spdx}\n")
    return "".join(parts).encode("utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cargo", default=os.environ.get("CARGO", "cargo"), help="Cargo executable; inherits the caller's SDK environment")
    parser.add_argument("--manifest", type=Path, default=REPOSITORY / "native/lan_transfer_engine/Cargo.toml")
    parser.add_argument("--output", type=Path, default=REPOSITORY / "assets/licenses/Rust-LAN-Third-Party.txt")
    parser.add_argument("--platform", default=PLATFORM)
    parser.add_argument("--features", help="Root package features enabled for the release")
    parser.add_argument("--no-default-features", action="store_true")
    parser.add_argument("--supplement", type=Path, default=REPOSITORY / "native/lan_transfer_engine/licenses", help="Original upstream licenses and SOURCE.json in <package>-<version> subdirectories")
    parser.add_argument("--check", action="store_true", help="Verify that the asset matches the current locked dependencies")
    arguments = parser.parse_args()
    try:
        packages, features = dependency_packages(metadata(arguments, arguments.manifest))
        collected = collect(packages, arguments.supplement)
        component = "Meridian engine, CLI and plugins" if arguments.manifest.parent.name.lower() == "meridian" else "LAN transfer engine"
        expected = artifact(collected, arguments.platform, features, component)
        if arguments.check:
            if arguments.output.read_bytes() != expected:
                raise ValueError("License asset differs from the current locked release dependencies")
        else:
            arguments.output.parent.mkdir(parents=True, exist_ok=True)
            arguments.output.write_bytes(expected)
        missing = [entry for entry in collected if entry.missing_license]
        problems = [(entry.package, problem) for entry in collected for problem in entry.problems]
        print(f"Collected {len(collected)} packages and {sum(len(entry.files) for entry in collected)} original files for {arguments.platform}.")
        for entry in missing:
            print(f"Missing original license: {entry.package.name} {entry.package.version} ({entry.package.spdx})", file=sys.stderr)
        for package, problem in problems:
            print(f"{package.name} {package.version}: {problem}", file=sys.stderr)
        return 1 if missing or problems else 0
    except (OSError, UnicodeError, ValueError, KeyError, subprocess.SubprocessError) as error:
        print(f"License collection failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
