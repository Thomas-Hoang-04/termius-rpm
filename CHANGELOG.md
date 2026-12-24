# Changelog

All notable changes to `termius-rpm` are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

To release: add a `## [X.Y.Z] - YYYY-MM-DD` section below, set `VERSION=X.Y.Z`
in `termius-rpm`, commit, then push the tag `vX.Y.Z`. The release workflow
publishes that section as the release notes.

## [Unreleased]

## [1.0.0] - 2026-12-24

First release.

### Added

- `install [--deb FILE]`: one command that sets up a machine. It installs
  missing build tools, builds the latest Termius as a regular `termius` RPM and
  installs it with `dnf`.
- One RPM holds everything: the unmodified app, this script and the update
  timer. Every update is built with the same script inside, and
  `dnf remove termius` removes it all.
- `update [--wait]`, `check`, `build [--deb FILE] [DIR]`, `status`,
  `auto-update on|off` and `version` commands.
- Downloads the `.deb` from Termius's website
  (`https://termius.com/download/linux/Termius.deb`). If the website is
  unreachable or serves another version, the copy in Termius's apt repository is
  used instead.
- Checks every download against that repository: first its signature with
  Termius's two signing keys, then the package list, then the `.deb`. Installs
  nothing if a check fails.
- System timer `termius-update.timer`: runs about 2 minutes after boot and daily
  at midnight, catches up missed runs, and waits up to 30 minutes for the
  network. `auto-update off` survives updates.
- If Termius is open, the update waits for it to close (up to 24 hours) and
  sends desktop notifications. A failed update also sends one.
- The RPM installs to `/opt/Termius` with `/usr/bin/termius`, a menu entry
  matching the window's Wayland app id (`termius`), the `termius://` link
  handler and icons in 8 sizes.
- Leaves out the `.deb`'s apt cron job, its AppArmor profiles and
  `package-type`, which would make an in-app updater try `dpkg`.
- Refuses to install a lower version than the installed one.
- Test suite (`tests/`, bats) and CI on x86_64; a release is published only
  after the tests pass.

[Unreleased]: https://github.com/Thomas-Hoang-04/termius-rpm/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/Thomas-Hoang-04/termius-rpm/releases/tag/v1.0.0
