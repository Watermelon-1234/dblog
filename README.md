# dblog

**A debug timeline for jailbroken iOS** — see what you just installed,
removed, or changed in settings, as one searchable timeline, so you can
trace back quickly when something breaks.

## Features

- 📦 **Package history**: parses apt `history.log` (install / remove / purge /
  upgrade / downgrade / reinstall, with version changes and the triggering
  command); falls back to `dpkg.log` when apt history is missing
- ⚙️ **Preference changes**: iOS has no global settings-change log, so dblog
  snapshots preference plists and diffs them on later launches to find added /
  changed / removed keys. **Only key names and hashes are recorded — actual
  values are never stored or shown**, so tokens can't leak into exports
- 🔍 Grouped by day, keyword search, type filters, event details with the raw
  log line
- 📤 Export the filtered timeline as plain text for issues / Discord help
- 🩺 A "Data Sources" page shows which paths are readable, so permission
  problems are obvious at a glance

## Compatibility

| Environment | Status |
| --- | --- |
| iOS 15–16, Dopamine (rootless) | Primary target |
| iOS 15–16, palera1n rootless | Same `/var/jb` layout, should work |
| Rootful jailbreaks | Probes the `/` layout; CI builds a rootful package |
| Non-jailbroken / TrollStore only | Cannot read system paths; timeline stays empty |

Minimum iOS 15.0. The app needs `platform-application` +
`com.apple.private.security.no-sandbox` entitlements to read
`/var/jb/var/log/...` and other apps' preference directories, which is why it
can only be installed as a jailbreak `.deb`.

Paths probed, in order:

- `/var/jb/var/log/apt/history.log` (including the `.1` rotation),
  `/var/log/apt/history.log`
- `/var/jb/var/log/dpkg.log`, `/var/log/dpkg.log` (fallback only, to avoid
  duplicates with apt)
- Preference directories such as `/var/mobile/Library/Preferences/*.plist`

## Building

Requires [Theos](https://theos.dev) and an iOS SDK.

```sh
# Dopamine / rootless
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

# rootful
make package FINALPACKAGE=1
```

The `.deb` lands in `packages/`; install it with Sileo / Zebra / Filza.
GitHub Actions builds both rootless and rootful packages automatically
(see `.github/workflows/build.yml`).

Verify the parsers on desktop (no device needed):

```sh
python3 tools/parse_check.py Tests/Fixtures/history.log Tests/Fixtures/dpkg.log
```

## Known limitations

- Preference history only accumulates after the **first launch establishes a
  baseline**; earlier changes only show the plist's last modification time
- `.gz`-rotated apt logs are not parsed yet (only uncompressed
  `history.log` / `.1`)
- Not yet verified on a real device; CI build and on-device testing are next
  (see `PROGRESS.md`)

## License

MIT

---

*Developed with the assistance of Muse AI (iterator).*
