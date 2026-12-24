# shellcheck shell=bash
# Loaded by every test file. Each test gets its own signed apt repository under
# $T/repo, laid out like https://deb.termius.com, and a copy of the .deb in
# $T/site, standing in for termius.com. Both are served over file://.
ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
SCRIPT=$ROOT/termius-rpm

# One signing key pair per test file: generating them is the slow part.
setup_file() {
  export GNUPGHOME=$BATS_FILE_TMPDIR/gnupg
  mkdir -m 700 "$GNUPGHOME"
  local who
  for who in trusted stranger; do
    gpg --batch --quiet --passphrase '' --quick-generate-key "$who" ed25519 sign never 2>/dev/null
  done
  gpg --batch --export trusted > "$BATS_FILE_TMPDIR/trusted.gpg"
}

setup() {
  T=$BATS_TEST_TMPDIR
  KEYS=$BATS_FILE_TMPDIR/trusted.gpg
  export T KEYS
  mkdir -p "$T/repo/dists/squeeze/main/binary-amd64" "$T/repo/pool" "$T/site"
  publish 1.2.3
}

# Runs bash code with the script's functions loaded and fakes.bash on top.
# Use with bats' run:  run trpm 'cmd_check'
trpm() { bash -c 'source "$1"; source "$2"; eval "$3"' termius-rpm "$SCRIPT" "$ROOT/tests/fakes.bash" "$1"; }
script_version() { sed -n 's/^VERSION=\([0-9.]*\).*/\1/p' "$SCRIPT"; }
calls() { cat "$T/calls.log" 2>/dev/null || true; }

# A small .deb with the same layout as the real one. $1 version, $2 file to leave out.
make_deb() {
  local d="$T/debroot" f
  rm -rf "$d"; mkdir -p "$d/root"
  for f in opt/Termius/termius-app opt/Termius/chrome-sandbox opt/Termius/resources/app.asar \
    opt/Termius/resources/package-type opt/Termius/resources/apparmor-profile \
    opt/Termius/resources/termius.apparmor etc/cron.daily/termius-app \
    usr/share/icons/hicolor/512x512/apps/termius-app.png usr/share/applications/termius-app.desktop; do
    [ "$f" = "${2:-}" ] || install -Dm755 <(echo "$1 $f") "$d/root/$f"
  done
  [ "${2:-}" = usr/share/applications/termius-app.desktop ] || printf '%s\n' '[Desktop Entry]' Type=Application \
    Name=Termius 'Exec=/opt/Termius/termius-app %U' Icon=termius-app StartupWMClass=Termius 'Categories=Network;' \
    > "$d/root/usr/share/applications/termius-app.desktop"
  tar -cJf "$d/data.tar.xz" -C "$d/root" .
  tar -cJf "$d/control.tar.xz" -T /dev/null
  echo 2.0 > "$d/debian-binary"
  rm -f "$T/repo/pool/termius-app_$1_amd64.deb"
  (cd "$d" && ar rc "$T/repo/pool/termius-app_$1_amd64.deb" debian-binary control.tar.xz data.tar.xz)
}

# entry VERSION [PACKAGE] [FILENAME]: one stanza of the package list.
entry() {
  local file=${3:-pool/termius-app_$1_amd64.deb} sum=0000
  [ -f "$T/repo/$file" ] && sum=$(sha256sum "$T/repo/$file" | cut -d' ' -f1)
  printf 'Package: %s\nVersion: %s\nFilename: %s\nSHA256: %s\nDescription: \n  SSH client\n\n' "${2:-termius-app}" "$1" "$file" "$sum"
}

# sign_repo [KEY]: writes InRelease for the current package list.
sign_repo() {
  local list=$T/repo/dists/squeeze/main/binary-amd64/Packages rel=$T/repo/dists/squeeze
  { echo 'Codename: squeeze'; echo 'MD5Sum:'; echo " 00 1 main/binary-amd64/Packages"; echo 'SHA256:'
    printf ' %s %s main/binary-amd64/Packages\n' "$(sha256sum "$list" | cut -d' ' -f1)" "$(stat -c %s "$list")"
    echo 'SHA512:'; echo " 11 1 main/binary-amd64/Packages"; } > "$T/Release"
  gpg --batch --yes --quiet --passphrase '' -u "${1:-trusted}" --clearsign -o "$rel/InRelease" "$T/Release"
}

# publish VERSION [left-out file]: make VERSION the only release, in both places.
publish() {
  make_deb "$@"
  cp "$T/repo/pool/termius-app_$1_amd64.deb" "$T/site/Termius.deb"
  entry "$1" > "$T/repo/dists/squeeze/main/binary-amd64/Packages"
  sign_repo
}
