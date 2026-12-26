#!/usr/bin/env python3
"""Desktop mirror of the Swift parsers, for testing without a device.

Usage: python3 tools/parse_check.py Tests/Fixtures/history.log [dpkg.log]
"""
import re
import sys
from datetime import datetime

KINDS = {"Install": "install", "Upgrade": "upgrade", "Remove": "remove",
         "Purge": "purge", "Reinstall": "reinstall"}


def split_top_level(s):
    out, depth, cur = [], 0, ""
    for ch in s:
        depth += (ch == "(") - (ch == ")")
        if ch == "," and depth == 0:
            out.append(cur); cur = ""
        else:
            cur += ch
    if cur.strip():
        out.append(cur)
    return out


def parse_item(item):
    m = re.match(r"\s*([^:(]+)(?::\S+)?\s*(?:\((.*)\))?\s*$", item)
    return (m.group(1), m.group(2) or "") if m else (item.strip(), "")


def parse_apt(text):
    events, date, command, block = [], None, "", []

    def flush():
        if not date:
            return
        for line in block:
            for prefix, kind in KINDS.items():
                if not line.startswith(prefix + ":"):
                    continue
                for item in split_top_level(line[len(prefix) + 1:]):
                    pkg, versions = parse_item(item)
                    detail, final = versions, kind
                    if kind == "upgrade" and "," in versions:
                        old, new = [v.strip() for v in versions.split(",", 1)]
                        detail = f"{old} → {new}"
                    events.append((date, final, pkg, detail, command))

    for raw in text.splitlines():
        line = raw.strip()
        if line.startswith("Start-Date:"):
            flush(); block, command = [], ""
            date = datetime.strptime(
                re.sub(r"\s+", " ", line[11:].strip()), "%Y-%m-%d %H:%M:%S")
        elif line.startswith("Commandline:"):
            command = line[12:].strip()
        elif line.startswith("End-Date:"):
            flush(); block, date, command = [], None, ""
        elif line:
            block.append(line)
    flush()
    return events


def parse_dpkg(text):
    actions = {"install", "remove", "purge", "upgrade", "downgrade"}
    events = []
    for line in text.splitlines():
        p = line.split()
        if len(p) >= 6 and p[2] in actions:
            date = datetime.strptime(f"{p[0]} {p[1]}", "%Y-%m-%d %H:%M:%S")
            detail = p[5] if p[4] == "<none>" else f"{p[4]} → {p[5]}"
            events.append((date, p[2], p[3].split(":")[0], detail, ""))
    return events


if __name__ == "__main__":
    for path in sys.argv[1:]:
        text = open(path, encoding="utf-8").read()
        events = parse_dpkg(text) if "dpkg" in path else parse_apt(text)
        for date, kind, pkg, detail, cmd in sorted(events, reverse=True):
            print(f"{date:%Y-%m-%d %H:%M:%S} [{kind}] {pkg} {detail}"
                  + (f"  ({cmd})" if cmd else ""))
