#!/usr/bin/env bats
# Where updates come from, and what is refused.
load helpers
packages() { echo "$T/repo/dists/squeeze/main/binary-amd64/Packages"; }

@test "finds the version, URL and checksum in the signed repository" {
  run trpm latest_release
  [ "$status" -eq 0 ]
  sum=$(sha256sum "$T/repo/pool/termius-app_1.2.3_amd64.deb" | cut -d' ' -f1)
  [ "$output" = "1.2.3"$'\t'"file://$T/repo/pool/termius-app_1.2.3_amd64.deb"$'\t'"$sum" ]
}
@test "ignores the beta package and picks the newest version, not the last or the largest string" {
  make_deb 1.2.10
  { entry 1.2.10; entry 1.2.9; entry 9.9.9 termius-beta pool/termius-app_1.2.3_amd64.deb; } > "$(packages)"
  sign_repo
  run trpm latest_release
  [ "$status" -eq 0 ]; [ "${output%%$'\t'*}" = 1.2.10 ]
}
@test "refuses a package list signed by an unknown key" {
  sign_repo stranger
  run trpm latest_release
  [ "$status" -eq 1 ]; [[ $output == *"signature"* ]]
}
@test "refuses a signed file that was altered" {
  sed -i 's/^Codename: squeeze/Codename: squeezy/' "$T/repo/dists/squeeze/InRelease"
  run trpm latest_release
  [ "$status" -eq 1 ]; [[ $output == *"signature"* ]]
}
@test "refuses a package list that does not match the signed checksum" {
  sed -i 's/1.2.3/6.6.6/' "$(packages)"
  run trpm latest_release
  [ "$status" -eq 1 ]; [[ $output == *"package list does not match"* ]]
}
@test "never uses text placed outside the signed part" {
  sed -i 's/1.2.3/6.6.6/' "$(packages)"
  f=$T/repo/dists/squeeze/InRelease
  { printf 'SHA256:\n %s 1 main/binary-amd64/Packages\n\n' "$(sha256sum "$(packages)" | cut -d' ' -f1)"; cat "$f"; } > "$T/x"
  mv "$T/x" "$f"
  run trpm latest_release
  [ "$status" -eq 1 ]; [[ $output != *"6.6.6"* ]]
}
@test "refuses a version that is not plain numbers" {
  entry '1.2.3;id' termius-app pool/termius-app_1.2.3_amd64.deb > "$(packages)"; sign_repo
  run trpm latest_release
  [ "$status" -eq 1 ]; [[ $output == *"no usable"* ]]
}
@test "refuses a download path that leaves the repository's pool" {
  entry 1.2.3 termius-app pool/../../x.deb > "$(packages)"; sign_repo
  run trpm latest_release
  [ "$status" -eq 1 ]; [[ $output == *"no usable"* ]]
}
@test "an unreachable repository is reported as temporary (75), not as a bad signature" {
  rm "$T/repo/dists/squeeze/InRelease"
  run trpm latest_release
  [ "$status" -eq 75 ]; [[ $output == *"could not download"* ]]; [[ $output != *"signature"* ]]
}
@test "the built-in keys are the two Termius signing keys" {
  run bash -c 'source "$1"; trusted_keys | gpg --show-keys --with-colons 2>/dev/null | awk -F: "\$1==\"fpr\"{print \$10}"' _ "$SCRIPT"
  [ "$output" = "305944F0D9EAD4E02CBC37DD0F99AD72A569D319"$'\n'"D732D68448782BB799AAEE5734F089C5090F9978" ]
}
