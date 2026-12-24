#!/usr/bin/env bats
# When an update is installed, delayed or refused. dnf itself is faked here;
# tests/system.sh runs the real thing.
load helpers

@test "does nothing when the latest version is installed" {
  echo "1.2.3-$(script_version)" > "$T/installed"
  run trpm 'cmd_update'
  [ "$status" -eq 0 ]; [[ $output == *"up to date"* ]]; [ -z "$(calls)" ]
}
@test "installs a newer version" {
  echo 1.2.2-1 > "$T/installed"
  run trpm 'cmd_update'; echo "$output"
  [ "$status" -eq 0 ]; [ "$(calls)" = "dnf install termius-1.2.3" ]
}
@test "installs the same Termius version when the updater itself is newer" {
  echo 1.2.3-0.9.9 > "$T/installed"
  run trpm 'cmd_update'
  [ "$status" -eq 0 ]; [ "$(calls)" = "dnf install termius-1.2.3" ]
}
@test "refuses to go back to an older version" {
  echo 1.10.0-1 > "$T/installed"
  run trpm 'cmd_update'
  [ "$status" -ne 0 ]; [[ $output == *"older"* ]]; [ -z "$(calls)" ]
}
@test "the timer run steps aside while the package is still being installed" {
  run trpm 'cmd_update auto'
  [ "$status" -eq 0 ]; [ -z "$(calls)" ]
}
@test "a timer run tells the user the update was installed" {
  echo 1.2.2-1 > "$T/installed"
  run trpm 'cmd_update auto'
  [ "$status" -eq 0 ]; [[ $(calls) == "dnf install termius-1.2.3"$'\n'"notify"*"1.2.3"* ]]
}
@test "a timer run waits for the network, then reports the failure" {
  echo 1.2.2-1 > "$T/installed"; rm "$T/repo/dists/squeeze/InRelease"
  run trpm 'cmd_update auto'
  [ "$status" -ne 0 ]; [ "$(calls | grep -c '^sleep')" -eq 2 ]; [[ $(calls) == *"notify"*"failed"* ]]
}
@test "a bad signature fails at once instead of retrying, and the user is told" {
  echo 1.2.2-1 > "$T/installed"; sign_repo stranger
  run trpm 'cmd_update auto'
  [ "$status" -ne 0 ]; [[ $(calls) != *sleep* ]]; [[ $(calls) == *"notify"*"failed"* ]]
}
@test "a manual update refuses while Termius is open" {
  echo 1.2.2-1 > "$T/installed"; echo 9 > "$T/app-running"
  run trpm 'cmd_update'
  [ "$status" -ne 0 ]; [[ $output == *"running"* ]]; [[ $(calls) != *dnf* ]]
}
@test "a timer run waits until Termius is closed" {
  echo 1.2.2-1 > "$T/installed"; echo 3 > "$T/app-running"
  run trpm 'cmd_update auto'
  [ "$status" -eq 0 ]
  [ "$(calls | cut -d' ' -f1 | xargs)" = "notify sleep sleep dnf notify" ]
}
@test "if Termius stays open, the built package is kept and reused" {
  echo 1.2.2-1 > "$T/installed"; echo 9 > "$T/app-running"
  run trpm 'WAIT_FOR_QUIT_HOURS=0; cmd_update auto'
  [ "$status" -eq 0 ]; [[ $(calls) != *dnf* ]]
  rm "$T/app-running" "$T"/repo/pool/*.deb "$T/site/Termius.deb"
  run trpm 'cmd_update auto'; echo "$output"
  [ "$status" -eq 0 ]; [[ $(calls) == *"dnf install termius-1.2.3"* ]]
}
@test "leaves nothing behind in the cache after installing" {
  echo 1.2.2-1 > "$T/installed"
  trpm 'cmd_update'
  [ -z "$(find "$T/cache" -type f)" ]
}
@test "a timer run steps aside when another run is in progress" {
  echo 1.2.2-1 > "$T/installed"
  run flock "$T/lock" bash -c "$(declare -f trpm); SCRIPT='$SCRIPT' ROOT='$ROOT'; trpm 'cmd_update auto'"
  [ "$status" -eq 0 ]; [[ $output == *"in progress"* ]]; [ -z "$(calls)" ]
}
@test "check exits 100 when an update is available and 0 when not" {
  echo 1.2.2-1 > "$T/installed"; run trpm 'cmd_check'; [ "$status" -eq 100 ]
  echo "1.2.3-$(script_version)" > "$T/installed"; run trpm 'cmd_check'; [ "$status" -eq 0 ]
}
