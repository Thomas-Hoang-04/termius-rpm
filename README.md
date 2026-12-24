# termius-rpm

[![Tests](https://github.com/Thomas-Hoang-04/termius-rpm/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Thomas-Hoang-04/termius-rpm/actions/workflows/ci.yml)
[![Release](https://github.com/Thomas-Hoang-04/termius-rpm/actions/workflows/release.yml/badge.svg)](https://github.com/Thomas-Hoang-04/termius-rpm/actions/workflows/release.yml)
[![GitHub Release](https://img.shields.io/github/v/release/Thomas-Hoang-04/termius-rpm)](https://github.com/Thomas-Hoang-04/termius-rpm/releases/latest)
[![SemVer 2.0.0](https://img.shields.io/badge/semver-2.0.0-blue)](https://semver.org/spec/v2.0.0.html)

Installs the **Termius** desktop SSH client on Fedora (x86_64) as a single RPM
that keeps itself up to date. Termius ships a `.deb` whose in-app updater is
switched off on Linux. The RPM built here holds the unmodified app, this script
and a systemd timer; each update is built with the same script inside. One
self-contained script: the RPM spec, systemd units and Termius's signing keys
are embedded.

## Install (any Fedora machine)

Download the script and its checksum from the
[latest release](https://github.com/Thomas-Hoang-04/termius-rpm/releases/latest),
check it, then run it as your normal user:

```bash
curl -fLO https://github.com/Thomas-Hoang-04/termius-rpm/releases/latest/download/termius-rpm
curl -fLO https://github.com/Thomas-Hoang-04/termius-rpm/releases/latest/download/SHA256SUMS
sha256sum -c SHA256SUMS
chmod +x termius-rpm
./termius-rpm install
```

With wget instead of curl:

```bash
wget https://github.com/Thomas-Hoang-04/termius-rpm/releases/latest/download/termius-rpm
wget https://github.com/Thomas-Hoang-04/termius-rpm/releases/latest/download/SHA256SUMS
sha256sum -c SHA256SUMS
chmod +x termius-rpm
./termius-rpm install
```

`sha256sum -c` must print `termius-rpm: OK`; if it does not, delete the file and
download it again. To pin a version, replace `latest/download` with
`download/vX.Y.Z` (for example `download/v1.0.0`).

`install` then:

1. installs the build tools that are missing (`rpmbuild`, `ar`, …) with `dnf`;
2. downloads the `.deb` from
   [Termius's website](https://termius.com/download/linux) and checks it against
   Termius's signed repository. If you already have the current `Termius.deb`,
   skip the download with `./termius-rpm install --deb path/to/Termius.deb`;
3. builds `termius-<ver>-<script ver>.<dist>.x86_64.rpm` and installs it with
   `dnf`, which asks for your password. It is a regular package
   (`dnf list installed termius`, `dnf remove termius` work as usual);
4. the package turns on the auto-update timer.

You can delete the downloaded script afterwards: the package includes its own
copy.

### What the package contains

| Path                                                     | Purpose                                                                                                                                                                                |
| -------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/opt/Termius/`                                          | Termius's app, unchanged except `resources/package-type` (removed so an in-app updater does not try `dpkg`) and the AppArmor profiles                                                  |
| `/usr/bin/termius`                                       | command                                                                                                                                                                                |
| `/usr/bin/termius-rpm`                                   | this script                                                                                                                                                                            |
| `/usr/share/applications/termius.desktop`                | app menu entry, `termius://` handler; its name and `StartupWMClass=termius` match the window's Wayland app id, so the desktop shows the right icon (the `.deb` calls it `termius-app`) |
| `/usr/share/icons/hicolor/{16…512}/apps/termius-app.png` | icons in 8 sizes                                                                                                                                                                       |
| `/usr/lib/systemd/system/termius-update.{service,timer}` | auto-update                                                                                                                                                                            |
| `/usr/lib/systemd/system-preset/85-termius.preset`       | turns the timer on at the first installation                                                                                                                                           |

The `.deb`'s cron job is left out: it only sets up `apt`. Icon, desktop and MIME
caches are refreshed by Fedora's own RPM file triggers, exactly as for any other
package; the menu updates without logging out.

## Auto-update

A **system** timer (`termius-update.timer`) runs:

- about 2 minutes after every boot (if the network is not up yet — e.g. laptop
  Wi-Fi that connects only after login — it retries every minute for 30 min),
- daily at midnight while the machine stays on (`Persistent=true` catches up a
  missed run at the next boot).

Each run looks up the current version in Termius's apt repository
(`https://deb.termius.com`), downloads the `.deb`, builds the next RPM and
installs it with `dnf`. If
Termius is open, you get a notification and it installs as soon as you quit
(waits up to 24 h). You also get a notification if an update fails.

### Where the `.deb` comes from

`install`, `build` and every update use the same link as the "Download .DEB"
button on Termius's website: `https://termius.com/download/linux/Termius.deb`.
The website publishes no checksum, so the file must match the one in Termius's
signed apt repository. If the website is unreachable or its file does not match,
for example in the minutes around a release, the repository's own copy is
downloaded instead.

### What is checked

Nothing is installed unless all of these pass:

1. the repository's index is signed by one of Termius's two keys, which are built
   into the script (valid until 2029 and 2032);
2. the package list matches the SHA-256 in that index;
3. the `.deb` matches the SHA-256 in that list;
4. the version is newer than the installed one;
5. the files the RPM needs are where they are expected.

A build needs ~1.5 GB free in `/var/cache` temporarily. The built package is kept
in `/var/cache/termius-rpm` only until it is installed.

## Commands

| Command                                | Root |                                                                                 |
| -------------------------------------- | ---- | ------------------------------------------------------------------------------- |
| `termius-rpm install [--deb FILE]`     | asks | build the RPM and install it (see above); also used to move to a newer script   |
| `termius-rpm check`                    | no   | installed vs latest; exit 100 = update available                                |
| `termius-rpm update [--wait]`          | yes  | build + install latest now (`--wait`: wait for the app to close)                |
| `termius-rpm build [--deb FILE] [DIR]` | no   | only build the RPM into `DIR` (default `./dist`)                                |
| `termius-rpm auto-update on\|off`      | yes  | turn the timer on/off (updates respect an earlier `off`)                        |
| `termius-rpm status`                   | no   | versions, next run, last run log                                                |
| `termius-rpm version`                  | no   | the script's own version                                                        |
| `dnf remove termius`                   | yes  | remove the app, this script, the timer and the cache; your Termius data is kept |

Logs: `journalctl -u termius-update.service`. Run now:
`sudo systemctl start termius-update.service`.

## Updating the script itself

The timer updates Termius, not this script. To move to a newer script release,
quit Termius, download and check the script as in
[Install](#install-any-fedora-machine), then run `./termius-rpm install` again.
The script's version is the RPM's release number, so `dnf` treats the new package
as an update even when Termius's version is the same. Changes per version are in
[CHANGELOG.md](CHANGELOG.md).

## Testing

The tests are [bats](https://github.com/bats-core/bats-core) files in `tests/`.
They need no network and no root: each test sets up a fake Termius website and a
small apt repository with its own signing key (`tests/helpers.bash`), and
`tests/fakes.bash` stands in for `dnf` and notifications. Signature checks and
package builds use the real `gpgv` and `rpmbuild`.

```bash
sudo dnf install bats ShellCheck rpm-build binutils desktop-file-utils gnupg2 cpio
bats tests/
```

`.github/workflows/ci.yml` runs them in a Fedora container on x86_64 for every
push that changes more than docs, for every pull request, and before every
release.

`tests/system.sh` is a longer check to run by hand before a release. It installs,
updates and removes the real package in a container running systemd (needs
`podman`, takes about 3 minutes):

```bash
tests/system.sh path/to/Termius.deb
```

## Releasing

Add a `## [X.Y.Z] - YYYY-MM-DD` section to `CHANGELOG.md`, set `VERSION=X.Y.Z` in
`termius-rpm`, commit, and push a `vX.Y.Z` tag:

```bash
git tag v1.0.0 && git push origin v1.0.0
```

`.github/workflows/release.yml` runs the tests, then creates the release `vX.Y.Z`
with that changelog section as its notes and attaches `termius-rpm` and
`SHA256SUMS`. It fails without releasing if `VERSION` does not match the tag or
the changelog has no section for it. The built RPM is never attached: it contains
Termius's proprietary app.

## Acknowledgements

Follows [antigravity-rpm](https://github.com/Thomas-Hoang-04/antigravity-rpm),
which was inspired by
[claude-desktop-rpm](https://github.com/ajithakdev/claude-desktop-rpm) by
[ajithakdev](https://github.com/ajithakdev): one self-contained script that
installs the vendor's own Linux build only after verifying it, and keeps it up to
date with a systemd timer.

## Notes

This is an unofficial project, not affiliated with Termius Corporation. The
license covers this script, not the Termius app.

The packages are unsigned; `dnf` installs local RPMs without a GPG check by
default (`localpkg_gpgcheck=0`).
