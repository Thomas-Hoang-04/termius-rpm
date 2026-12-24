#!/usr/bin/env bats
load helpers

@test "version prints the script's VERSION" {
  run bash "$SCRIPT" version
  [ "$status" -eq 0 ]; [ "$output" = "termius-rpm $(script_version)" ]
  run bash "$SCRIPT" --version
  [ "$output" = "termius-rpm $(script_version)" ]
}
@test "root commands ask for root when run without a terminal" {
  [ "$(id -u)" -ne 0 ] || skip "running as root"
  for cmd in "update" "auto-update on" "auto-update off"; do
    # shellcheck disable=SC2086 # split "auto-update on" into two arguments
    run bash "$SCRIPT" $cmd </dev/null
    [ "$status" -eq 1 ]; [[ $output == *"needs root"* ]]
  done
}
@test "no command shows the usage and fails" { run bash "$SCRIPT"; [ "$status" -eq 1 ]; [[ $output == *"termius-rpm update"* ]]; }
@test "unknown options are refused" {
  run bash "$SCRIPT" build --nope; [ "$status" -eq 1 ]; [[ $output == *"unknown option"* ]]
  run bash "$SCRIPT" update --nope; [ "$status" -eq 1 ]; [[ $output == *"unknown option"* ]]
}
@test "passes shellcheck" { command -v shellcheck || skip; shellcheck "$SCRIPT" "$ROOT"/tests/*.bash "$ROOT"/tests/*.sh "$ROOT"/scripts/*; }
