# bpd-init says what a home backup leaves out, asks, and counts the rest in its estimate.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mb() { mkdir -p "${1%/*}"; head -c "$2M" /dev/urandom >"$1"; }
mb "$H/Downloads/scan.pdf" 5
mb "$H/snap/firefox/common/.mozilla/firefox/x/places.sqlite" 3
mb "$H/snap/firefox/common/.cache/junk" 20
mb "$H/.cache/junk" 20
mb "$H/.local/share/Steam/game" 20
mb "$H/.steam/debian-installation/game" 20
mb "$H/Documents/a" 1

out=$(at_prompt "" "bpd-init home")
conf="$CONF/sets/home.conf"
check "setup finishes" has "$out" "All set"
check "it says the caches are left out" has "$out" ".cache"
check "it says Steam is left out" has "$out" "Steam"
est=$(grep -oE 'About [0-9.]+[KMG]? ' <<<"$out" | tr -dc '0-9.')
check "the estimate counts Downloads and Firefox, not clutter (about 9M, got ${est}M)" \
    awk -v e="$est" 'BEGIN { exit !(e >= 9 && e < 12) }'
refute "Downloads is not excluded" grep -q Downloads "$conf"
idx=$(in_home "tar --zstd -tf <(age -d -i ~/.config/bpd-backup/home.key '$(newest_archive home)')")
check "Downloads is in the archive" has "$idx" ./Downloads/scan.pdf
check "a snap Firefox profile is in the archive" has "$idx" places.sqlite
refute "no caches or games are in the archive" grep -qE 'junk|game' <<<"$idx"

# Saying no asks about each one; only the ones refused are kept.
rm -rf -- "${H:?}/backups"
at_prompt '\nn\nn\n' "bpd-init all" >/dev/null    # a set not called home suggests ~/Documents
refute "another folder gets no excludes" grep -q '^exclude' "$CONF/sets/all.conf"
at_prompt '~\nn\nn\ny\n' "bpd-init picky" >/dev/null
refute "refusing the first keeps caches" grep -q '\.cache' "$CONF/sets/picky.conf"
check "the rest are still left out" grep -q 'Trash' "$CONF/sets/picky.conf"
check "the CLI login is always left out" grep -q 'proton-drive-cli' "$CONF/sets/picky.conf"
