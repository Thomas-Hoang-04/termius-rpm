#!/usr/bin/env bash
# The whole life of the package in a throwaway Fedora container running systemd:
# install, automatic update, switching updates off, waiting for the app, removal.
# Uses the real Termius release and downloads a few hundred MB.
#   tests/system.sh path/to/Termius.deb      (needs podman and rpm-build)
# shellcheck disable=SC2016 # the single-quoted commands are for the container's shell
set -euo pipefail
cd "$(dirname "$0")/.."
deb=$(realpath "${1:?usage: tests/system.sh path/to/Termius.deb}")
tmp=$(mktemp -d /var/tmp/termius-system.XXXXXX)
box=termius-rpm-system-test
trap 'podman rm -f -t 0 "$box" >/dev/null 2>&1; rm -rf "${tmp:?}"' EXIT
failed=0
in_box() { podman exec "$box" "$@"; }
check() { # DESCRIPTION COMMAND...
  if in_box bash -c "$2" >/dev/null 2>&1; then echo "ok   $1"; else echo "FAIL $1"; failed=1; fi
}
wait_for_update() { in_box bash -c 'while [ "$(systemctl is-active termius-update.service)" = activating ]; do sleep 1; done'; }

# The current .deb labelled as older versions, so that a real update is waiting.
for v in 0.0.1 0.0.2; do
  bash -c 'source ./termius-rpm; build_rpm "$1" "$2" "$3"' _ "$v" "$deb" "$tmp/$v" >/dev/null 2>&1
done

podman build -q -t termius-rpm-sys - >/dev/null 2>&1 <<'IMAGE'
FROM registry.fedoraproject.org/fedora:latest
RUN dnf install -y -q --setopt=install_weak_deps=False systemd
CMD ["/sbin/init"]
IMAGE
podman run -d --name "$box" --systemd=always --security-opt label=disable -v "$tmp:/rpms:ro" termius-rpm-sys >/dev/null
in_box systemctl is-system-running --wait >/dev/null 2>&1 || true

echo "--- install"
in_box dnf install -y -q --setopt=install_weak_deps=False /rpms/0.0.1/out.rpm >/dev/null 2>&1
wait_for_update
check "installed" "rpm -q termius"
check "the timer is on" "systemctl is-enabled termius-update.timer && systemctl is-active termius-update.timer"
check "every library the app needs is there" "! ldd /opt/Termius/termius-app | grep 'not found'"
check "the menu entry is registered for termius:// links" "grep -q 'x-scheme-handler/termius=termius.desktop' /usr/share/applications/mimeinfo.cache"
check "the units are valid" "systemd-analyze verify termius-update.service termius-update.timer"

echo "--- update by the packaged service while Termius is open"
in_box systemctl stop termius-update.service
in_box dnf install -y -q /rpms/0.0.2/out.rpm >/dev/null 2>&1 # in case the first run already updated
in_box bash -c 'cp /usr/bin/sleep /opt/Termius/fake-app; systemd-run -q --unit=fake-app /opt/Termius/fake-app infinity'
in_box systemctl start --no-block termius-update.service
in_box timeout 300 bash -c 'until journalctl -u termius-update -o cat | grep -q "once it is closed"; do sleep 1; done' || true
check "waits while Termius is open" "[ \$(systemctl is-active termius-update.service) = activating ] && rpm -q termius | grep -q termius-0.0.2"
in_box systemctl stop fake-app
wait_for_update
check "the update succeeded" "[ \$(systemctl show -P Result termius-update.service) = success ]"
check "the .deb came from termius.com" "journalctl -u termius-update -o cat | grep 'from termius.com' && ! journalctl -u termius-update -o cat | grep 'repository instead'"
check "a newer version is installed" "rpm -q termius && ! rpm -q termius | grep termius-0.0"
check "the timer is still on" "systemctl is-enabled termius-update.timer && systemctl is-active termius-update.timer"
check "the new package carries the same updater" "rpm -V termius && termius-rpm check"
check "no packages are left in the cache" "[ -z \"\$(find /var/cache/termius-rpm -type f)\" ]"

echo "--- auto-update off survives an update"
in_box termius-rpm auto-update off 2>/dev/null
in_box dnf downgrade -y -q /rpms/0.0.2/out.rpm >/dev/null 2>&1
in_box termius-rpm update >/dev/null 2>&1 || true
check "a manual update works" "rpm -q termius && ! rpm -q termius | grep termius-0.0"
check "the timer is still off" "! systemctl is-enabled termius-update.timer && ! systemctl is-active termius-update.timer"

echo "--- removal, with the timer on"
in_box termius-rpm auto-update on 2>/dev/null
in_box journalctl -u termius-update -o cat --no-pager > "$tmp/log"
in_box rm -f /opt/Termius/fake-app
left='ls -d /opt/Termius /usr/bin/termius* /usr/lib/systemd/system/termius* /usr/lib/systemd/system-preset/*termius* /etc/systemd/system/*/termius* /var/cache/termius-rpm /usr/share/applications/termius* /usr/share/icons/hicolor/*/apps/termius* /etc/cron.daily/termius* /termius.list 2>/dev/null'
check "the package's files are found before removal" "[ \$($left | wc -l) -ge 10 ]"
in_box dnf remove -y -q termius >/dev/null 2>&1
check "nothing is left" "[ -z \"\$($left)\" ]"
check "the timer is gone" "! systemctl is-active termius-update.timer"
if [ "$failed" = 1 ]; then echo "--- service log"; cat "$tmp/log"; fi
exit "$failed"
