# A run that was killed leaves its unfinished file; the next run of that set removes it.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/books"; echo b >"$H/books/b"
printf 'source = ~/books\n' >"$CONF/sets/library.conf"
L="$H/backups/library"
real=$(PATH=/usr/bin:/bin command -v zstd)
printf '#!/bin/sh\nsleep 2\nexec %s "$@"\n' "$real" >"$STUB/zstd"; chmod +x "$STUB/zstd"
in_home "timeout -s KILL 1 bpd-backup library" >/dev/null 2>&1
check "(a killed run does leave one)" compgen -G "$L/.partial-library_*"
rm "$STUB/zstd"; sleep 2
others=("$L/.partial-library-2_2020-01-01_000000.tar.zst" "$L/.partial-library_notes" "$L/.partial-x")
touch "${others[@]}"
in_home "bpd-backup library" >/dev/null
refute "the next run removes it" compgen -G "$L/.partial-library_2*"
check "and nothing with another name" ls "${others[@]}"

# bpd-mirror: the same, unless another bpd-mirror is copying right now.
M="$ROOT/disk"; mkdir -p "$M/lib"; in_home "bpd-mirror --init $M" >/dev/null
echo "mirror = $M/lib" >>"$CONF/sets/library.conf"
P="$M/lib/.partial-library_2020-01-01_000000.tar.zst"
touch "$P" "$M/lib/.partial-library-2_2020-01-01_000000.tar.zst"
mkdir -p "$H/.local/state/bpd-backup"
flock "$H/.local/state/bpd-backup/library.mirror-lock" sleep 2 &
sleep 0.5
out=$(in_home "bpd-mirror library")
check "mirror: leaves a copy in progress alone" test -e "$P"
check "mirror: and says so" has "$out" "another bpd-mirror"
wait
in_home "bpd-mirror --dry-run library" >/dev/null
check "mirror: a dry run removes nothing" test -e "$P"
in_home "bpd-mirror library" >/dev/null
refute "mirror: removes a leftover" test -e "$P"
check "mirror: only its own set's" test -e "$M/lib/.partial-library-2_2020-01-01_000000.tar.zst"
check "mirror: and still copies" compgen -G "$M/lib/library_*"

# bpd-drill: a killed test restore leaves its download, a restored copy of private files.
D="$H/.cache/bpd-backup/drill"
sed -i 's|^    download) |    download) sleep 2; |' "$STUB/proton-drive"
in_home "timeout -s KILL 1 bpd-drill library" >/dev/null 2>&1
check "(a killed drill does leave one)" test -n "$(ls -A "$D")"
out=$(in_home "bpd-drill library")
check "drill: leaves a drill in progress alone" has "$out" "another bpd-drill"
sleep 2; sed -i 's|sleep 2; ||' "$STUB/proton-drive"
check "drill: --keep runs" in_home "bpd-drill --keep library"
kept=$(ls "$D")
mkdir -p "$D/.partial-library-2.abcdef" "$D/library.oldone"
check "drill: the next one passes" in_home "bpd-drill library"
refute "drill: and removes the leftover" compgen -G "$D/.partial-library.*"
check "drill: but nothing kept with --keep" test -n "$kept" -a -d "$D/$kept" -a -d "$D/library.oldone"
check "drill: and no other set's" test -d "$D/.partial-library-2.abcdef"
