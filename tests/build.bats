#!/usr/bin/env bats
# What ends up in the RPM (real rpmbuild, small fake .deb).
load helpers
build() { trpm "cmd_build $* '$T/out'"; }
rpmfile() { ls "$T"/out/termius-*.rpm; }

@test "builds one RPM holding the app, the updater and its timer" {
  run build; echo "$output"
  [ "$status" -eq 0 ]
  run rpm -qpl "$(rpmfile)"
  for f in /opt/Termius/termius-app /opt/Termius/resources/app.asar /usr/bin/termius /usr/bin/termius-rpm \
    /usr/lib/systemd/system/termius-update.service /usr/lib/systemd/system/termius-update.timer \
    /usr/lib/systemd/system-preset/85-termius.preset /usr/share/applications/termius.desktop \
    /usr/share/icons/hicolor/512x512/apps/termius-app.png; do
    grep -qxF "$f" <<<"$output" || { echo "missing $f"; false; }
  done
}
@test "the menu entry is named after the app's window, so the desktop shows its icon" {
  # Termius's window identifies itself as "termius"; its .deb names the entry termius-app.
  build
  mkdir "$T/x"; (cd "$T/x" && rpm2cpio "$(rpmfile)" | cpio -idm --quiet)
  entry=$T/x/usr/share/applications/termius.desktop
  grep -qx 'StartupWMClass=termius' "$entry"
  [ ! -e "$T/x/usr/share/applications/termius-app.desktop" ]
  desktop-file-validate "$entry"
}
@test "leaves out the cron job, the AppArmor profiles and the in-app updater's marker" {
  build
  run rpm -qpl "$(rpmfile)"
  [[ $output != *cron* ]]; [[ $output != *apparmor* ]]; [[ $output != *package-type* ]]
}
@test "the packaged updater is an exact copy of the script that built it" {
  build
  mkdir "$T/x"; (cd "$T/x" && rpm2cpio "$(rpmfile)" | cpio -idm --quiet)
  cmp "$SCRIPT" "$T/x/usr/bin/termius-rpm"; [ -x "$T/x/usr/bin/termius-rpm" ]
}
@test "the package version is Termius's and its release is the updater's version" {
  build
  [ "$(rpm -qp --qf '%{NAME} %{VERSION} %{RELEASE}' "$(rpmfile)" | sed 's/\.fc.*//')" = "termius 1.2.3 $(script_version)" ]
}
@test "everything in the package belongs to root and nothing is setuid" {
  build
  run rpm -qp --qf '[%{FILEUSERNAME}:%{FILEGROUPNAME}\n]' "$(rpmfile)"
  [ "$(sort -u <<<"$output")" = root:root ]
  run rpm -qplv "$(rpmfile)"
  [[ $output != *rws* ]]
}
@test "downloads the .deb from Termius's website" {
  rm "$T"/repo/pool/*.deb
  run build; echo "$output"
  [ "$status" -eq 0 ]; [ -f "$(rpmfile)" ]; [[ $output != *"instead"* ]]
}
@test "uses the repository's copy when the website serves another version" {
  echo "another version" > "$T/site/Termius.deb"
  run build; echo "$output"
  [ "$status" -eq 0 ]; [ -f "$(rpmfile)" ]; [[ $output == *"repository instead"* ]]
}
@test "uses the repository's copy when the website is unreachable" {
  rm "$T/site/Termius.deb"
  run build; echo "$output"
  [ "$status" -eq 0 ]; [ -f "$(rpmfile)" ]; [[ $output == *"repository instead"* ]]
}
@test "reports a failed download as temporary (75) when neither has the .deb" {
  rm "$T/site/Termius.deb" "$T"/repo/pool/*.deb
  run build
  [ "$status" -eq 75 ]; [[ $output == *"could not download"* ]]
}
@test "refuses a .deb whose checksum differs from the signed list" {
  echo tampered | tee -a "$T/site/Termius.deb" >> "$T/repo/pool/termius-app_1.2.3_amd64.deb"
  run build
  [ "$status" -ne 0 ]; [[ $output == *"checksum"* ]]; [ ! -e "$T/out" ] || [ -z "$(ls "$T/out")" ]
}
@test "stops with a clear message when Termius changes the package layout" {
  publish 1.2.4 opt/Termius/termius-app
  run build
  [ "$status" -ne 0 ]; [[ $output == *"layout"*"opt/Termius/termius-app"* ]]
}
@test "--deb uses a local file when it is the current release" {
  mv "$T/repo/pool/termius-app_1.2.3_amd64.deb" "$T/local.deb"; rm "$T/site/Termius.deb"
  run build --deb "$T/local.deb"
  [ "$status" -eq 0 ]; [ -f "$(rpmfile)" ]
}
@test "--deb refuses any other file" {
  echo x > "$T/local.deb"
  run build --deb "$T/local.deb"
  [ "$status" -ne 0 ]; [[ $output == *"checksum"* ]]
}
