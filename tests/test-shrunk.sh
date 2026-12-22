# A backup that suddenly shrinks never costs the good copies.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/src" "$ROOT/disk"; echo a >"$H/src/a"; head -c 4M /dev/urandom >"$H/src/big"
in_home "bpd-mirror --init $ROOT/disk" >/dev/null
printf 'source = ~/src\nkeep = 1 0 0 0\nkeep_local = 1\nkeep_mirror = 1\nmirror = %s/s\n' "$ROOT/disk" >"$CONF/sets/s.conf"
D="$DRIVE/my-files/backups/s"
in_home "bpd-backup s; bpd-mirror s" >/dev/null
good=$(basename "$(newest_archive s)")
mv "$H/src/big" "$ROOT/"; : >"$ROOT/notices"
in_home "sleep 1; bpd-backup s; bpd-mirror s; sleep 1; bpd-backup s; bpd-mirror s" >/dev/null
check "the good copy stays on Drive, two small ones later" test -f "$D/$good"
check "and on this computer" test -f "$H/backups/s/$good"
check "and on the mirror" test -f "$ROOT/disk/s/$good"
check "the small ones are uploaded all the same" test "$(find "$D" -type f | wc -l)" = 3
check "one notification, not one a day" test "$(grep -c 'much smaller' "$ROOT/notices")" = 1
check "bpd-check says so, and what to do" has "$(in_home bpd-check)" "bpd-backup --accept s"
check "bpd-prune by hand holds too" has "$(in_home 'bpd-prune s')" "Nothing removed"
check "a restore of the small one warns" has "$(in_home 'bpd-restore s --local --into ~/r')" "much smaller"

mv "$ROOT/big" "$H/src/"
in_home "sleep 1; bpd-backup s" >/dev/null
refute "back to size: the warning goes" has "$(in_home bpd-check)" "smaller"
check "and pruning resumes" test "$(find "$D" -type f | wc -l)" = 1

rm "$H/src/big"; in_home "sleep 1; bpd-backup s; bpd-backup --accept s; sleep 1; bpd-backup s" >/dev/null
refute "accepted: no warning" has "$(in_home bpd-check)" "smaller"
check "accepted: old copies go as usual" test "$(find "$D" -type f | wc -l)" = 1
refute "nothing to accept is an error" in_home "bpd-backup --accept s"

echo 'may_shrink = yes' >>"$CONF/sets/s.conf"; mv "$H/src/a" "$ROOT/a"; head -c 4M /dev/urandom >"$H/src/big"
in_home "sleep 1; bpd-backup s" >/dev/null; rm "$H/src/big"; mv "$ROOT/a" "$H/src/"; in_home "sleep 1; bpd-backup s" >/dev/null
refute "may_shrink = yes: no warning" has "$(in_home bpd-check)" "smaller"
check "may_shrink = yes: old copies go as usual" test "$(find "$D" -type f | wc -l)" = 1
sed -i '/may_shrink/d' "$CONF/sets/s.conf"

# A reinstalled computer has only Drive to compare with
head -c 4M /dev/urandom >"$D/s_2026-01-01_000000.tar.zst"; rm -f "$D"/s_202[7-9]* "$D/$(basename "$(newest_archive s)")"
rm -rf -- "${H:?}/backups" "$H/.local/state/bpd-backup"
in_home "bpd-backup s" >/dev/null
check "a reinstall compares with Drive" has "$(in_home bpd-check)" "much smaller"
check "and keeps what is there" test -f "$D/s_2026-01-01_000000.tar.zst"
