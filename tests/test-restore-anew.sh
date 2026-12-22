# Restoring on another computer, and drills of awkward names.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/src"; echo q >"$H/src/one"$'\n'"two"; echo r >"$H/src/run"; chmod 775 "$H/src/run"
age-keygen -o "$CONF/s.key" 2>/dev/null; age-keygen -y "$CONF/s.key" >"$CONF/s.pub"
printf 'source = ~/src\nrecipients = ~/.config/bpd-backup/s.pub\nidentity = ~/.config/bpd-backup/s.key\n' >"$CONF/sets/s.conf"
in_home "bpd-backup s" >/dev/null
check "a file name with a line break does not fail a drill" in_home "bpd-drill s"

mkdir -p "$H/src/Papers/Taxes"; echo t >"$H/src/Papers/Taxes/t"; in_home "sleep 1; bpd-backup s" >/dev/null
out=$(in_home "bpd-restore s --only taxes --into ~/w" 2>&1)
check "--only with a wrong path: suggests the right one" has "$out" '--only "Papers/Taxes"'
refute "and does not blame the key" has "$out" "wrong key"
check "says the backup is on this computer too" has "$out" "add --local"
check "--only takes the full path it had" in_home "bpd-restore s --local --only ~/src/Papers/Taxes --into ~/w && test -f ~/w/Papers/Taxes/t"
age-keygen -o "$ROOT/k2" 2>/dev/null
check "a wrong key is still called that" has "$(in_home "bpd-restore s --local --only Papers --key $ROOT/k2 --into ~/w2" 2>&1)" "wrong key"

mv "$CONF/s.key" "$CONF/s.pub" "$H/"; rm -rf -- "${H:?}/backups" "$CONF" "$H/.local/state"
check "no set named: says what is on Drive" has "$(in_home bpd-restore 2>&1)" "on Drive: s "
check "the wrong name: so too" has "$(in_home 'bpd-restore t' 2>&1)" "on Drive: s "
out=$(in_home "bpd-restore s --key ~/s.pub --into ~/back" 2>&1)
check "the public key is refused" has "$out" "is the public key"
refute "before anything is downloaded" has "$out" "downloading"
check "the private key restores" in_home "umask 077; bpd-restore s --key ~/s.key --into ~/back"
check "with the permissions the files had" test "$(stat -c %a "$H/back/run")" = 775
