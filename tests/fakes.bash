# shellcheck shell=bash
# Sourced after termius-rpm: points it at the test downloads and replaces only
# what would change the system. Verification, unpacking and rpmbuild stay real.
#   $T/installed     the installed "termius version-script version" (absent = none)
#   $T/app-running   how many more checks report the app as open
#   $T/calls.log     every dnf / notify / sleep call, in order
# shellcheck disable=SC2034 # these are the script's own globals
REPO="file://$T/repo"
SITE_DEB="file://$T/site/Termius.deb"
CURL=(curl -fsS)
CACHE="$T/cache"
LOCK="$T/lock"
NET_WAIT_MIN=2
trusted_keys() { cat "$KEYS"; }
log_call() { echo "$*" >> "$T/calls.log"; }
installed() { cat "$T/installed" 2>/dev/null || echo none; }
app_running() {
  local n; n=$(cat "$T/app-running" 2>/dev/null || echo 0)
  [ "$n" -gt 0 ] || return 1
  echo $((n - 1)) > "$T/app-running"
}
dnf() { log_call "dnf $1 $(rpm -qp --qf '%{NAME}-%{VERSION}' "${!#}" 2>/dev/null)"; }
notify() { log_call "notify $*"; }
sleep() { log_call "sleep $*"; }
sudo() { "$@"; }
