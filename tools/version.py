#!/usr/bin/env python3
"""Single source of truth for the dblog version.

Usage:
  python3 tools/version.py            # print current version
  python3 tools/version.py bump       # patch +1 (0.1.2 -> 0.1.3)
  python3 tools/version.py bump minor # 0.1.2 -> 0.2.0
  python3 tools/version.py bump major # 0.1.2 -> 1.0.0
  python3 tools/version.py set 1.2.3

Syncs VERSION, control (Version:) and Resources/Info.plist
(CFBundleShortVersionString) so they can never drift apart.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
VERSION_FILE = ROOT / "VERSION"
CONTROL = ROOT / "control"
INFO = ROOT / "Resources" / "Info.plist"


def current() -> str:
    return VERSION_FILE.read_text().strip()


def sync(version: str) -> None:
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        sys.exit(f"invalid version: {version}")
    VERSION_FILE.write_text(version + "\n")
    control = CONTROL.read_text()
    control = re.sub(r"^Version:.*$", f"Version: {version}", control, flags=re.M)
    CONTROL.write_text(control)
    info = INFO.read_text()
    info = re.sub(
        r"(<key>CFBundleShortVersionString</key>\s*<string>)[^<]*(</string>)",
        rf"\g<1>{version}\g<2>",
        info,
    )
    INFO.write_text(info)
    print(version)


def bump(part: str) -> None:
    major, minor, patch = (int(x) for x in current().split("."))
    if part == "major":
        major, minor, patch = major + 1, 0, 0
    elif part == "minor":
        minor, patch = minor + 1, 0
    else:
        patch += 1
    sync(f"{major}.{minor}.{patch}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args:
        print(current())
    elif args[0] == "bump":
        bump(args[1] if len(args) > 1 else "patch")
    elif args[0] == "set" and len(args) == 2:
        sync(args[1])
    elif args[0] == "sync":
        sync(current())
    else:
        sys.exit(__doc__)
