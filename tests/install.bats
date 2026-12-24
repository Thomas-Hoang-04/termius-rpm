#!/usr/bin/env bats
# The first-time setup command.
load helpers

@test "install builds the RPM from a local .deb, installs it and leaves no copy behind" {
  mv "$T/repo/pool/termius-app_1.2.3_amd64.deb" "$T/local.deb"; rm "$T/site/Termius.deb"
  mkdir "$T/cwd"; cd "$T/cwd"
  run trpm "cmd_install --deb '$T/local.deb'"; echo "$output"
  [ "$status" -eq 0 ]; [ "$(calls)" = "dnf install termius-1.2.3" ]
  [ -z "$(ls "$T/cwd")" ]; [ -z "$(ls -d /var/tmp/termius* 2>/dev/null)" ]
}
@test "install gets Termius from its website by default" {
  rm "$T"/repo/pool/*.deb
  run trpm cmd_install; echo "$output"
  [ "$status" -eq 0 ]; [ "$(calls)" = "dnf install termius-1.2.3" ]
}
@test "install refuses while Termius is open" {
  echo 9 > "$T/app-running"
  run trpm cmd_install
  [ "$status" -ne 0 ]; [[ $output == *"running"* ]]; [ -z "$(calls)" ]
}
