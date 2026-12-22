# bpd-init survives a closed window, a typing mistake, and a reinstalled computer.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/Documents"; echo a >"$H/Documents/a"
# shellcheck disable=SC2088  # typed at the prompt as it is
out=$(at_prompt '~/Docments\n~/Documents\n' "bpd-init papers")
check "a mistyped folder is asked for again" has "$out" "no folder $H/Docments"
check "and the setup goes on" has "$out" "All set"

# Cut off after the config was written: no backup, no timer
rm -rf -- "${H:?}/backups" "$H/.local/state" "$H/.config/systemd" "${DRIVE:?}/my-files/backups"
key=$(cat "$CONF/papers.key")
out=$(at_prompt '' "bpd-init papers")
check "run again, it carries on" has "$out" "All set"
check "with the backup" test -n "$(newest_archive papers)"
check "and the timer" test -f "$H/.config/systemd/user/bpd-backup@.timer"
check "and the same key" test "$key" = "$(cat "$CONF/papers.key")"

# A reinstall: the old backups on Drive need the old key
cp "$CONF/papers.key" "$H/usb.key"; cp "$CONF/papers.pub" "$H/usb.pub"
rm -rf -- "${H:?}/backups" "$H/.local/state" "$CONF"; mkdir -p "$CONF/sets"; sleep 1
out=$(at_prompt 'y\n~/Documents\n\n~/usb.pub\n~/usb.key\n' "bpd-init papers")
check "reinstall: a public key is refused" has "$out" "not a private key"
check "reinstall: the saved key is used" test "$key" = "$(cat "$CONF/papers.key")"
check "reinstall: the oldest backup passes a test restore" has "$out" "PASS"
rm -rf -- "${H:?}/backups" "$H/.local/state" "$CONF"; mkdir -p "$CONF/sets"; sleep 1
out=$(at_prompt 'y\n~/Documents\n\n\n' "bpd-init papers")
check "reinstall: with a new key, a newer backup is tested" has "$out" "PASS"
rm -rf -- "${H:?}/backups" "$H/.local/state" "$CONF"; mkdir -p "$CONF/sets"; sleep 1
# One from another day, so that it is not pruned before the test restore
D="$DRIVE/my-files/backups/papers"; cp "$(find "$D" -name '*.age' | head -1)" "$D/papers_2020-01-01_000000.tar.zst.age"
out=$(at_prompt 'y\n~/Documents\nn\n' "bpd-init papers")
check "reinstall: with no key at all, too" has "$out" "PASS"

# HOME reached through a link, as on Fedora Atomic
mkdir "$ROOT/link"; ln -s "$H" "$ROOT/link/me"; real=$H; H="$ROOT/link/me"
at_prompt '~\n' "bpd-init all" >/dev/null
check "a linked home folder still leaves out the CLI's login" grep -q proton-drive-cli "$real/.config/bpd-backup/sets/all.conf"
