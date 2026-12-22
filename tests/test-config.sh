# A config line means what it says, or stops the run: it is never quietly ignored.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
conf() { printf '%b' "$1" >"$CONF/sets/s.conf"; }
names() { tar --zstd -tf "$(newest_archive s)"; }

mkdir -p "$H/src/sub" "$H/src/out" "$H/other"; echo a >"$H/src/a"; echo b >"$H/src/sub/b"
# shellcheck disable=SC2088  # the conf holds a literal ~
for x in '~/src/sub' './sub/' 'sub'; do
    rm -rf -- "${H:?}/backups"; conf "source = ~/src\nexclude = $x\n"
    in_home "bpd-backup --no-push s" >/dev/null
    refute "exclude = $x leaves the folder out" has "$(names)" "sub/b"
    check "and nothing else" has "$(names)" "./a"
done
conf 'source = ~/src\nexclude = ~/other\n'
refute "an exclude outside the source is an error" in_home "bpd-backup --no-push s"
conf 'source = src\n'
refute "so is a source that depends on where you are" in_home "bpd-backup --no-push s"

# scratch = yes empties the source: never with anything of value inside
mkdir -p "$H/src/inner"
for x in 'local = ~/src/out' 'mirror = '"$H"'/src/m' 'identity = ~/src/k'; do
    conf "source = ~/src\nscratch = yes\n$x\n"
    refute "scratch: refused with $x" in_home "bpd-backup --no-push s"
done
conf 'source = ~/..\nscratch = yes\n'
refute "scratch: refused above the home folder" in_home "bpd-backup --no-push s"
check "scratch: and nothing was deleted" test -f "$H/src/a"
conf 'source = ~/src\nscratch = yes\n'
check "scratch: an ordinary staging folder is fine" in_home "bpd-backup --no-push s"
check "scratch: and is emptied" test -z "$(ls -A "$H/src")"

# 010 is ten, not eight
mkdir -p "$DRIVE/my-files/backups/s"; echo a >"$H/src/a"
for d in {10..25}; do : >"$DRIVE/my-files/backups/s/s_2026-01-${d}_000000.tar.zst"; done
conf 'source = ~/src\nkeep = 010 0 0 0\n'
check "keep = 010 keeps ten" has "$(in_home 'bpd-prune --dry-run s')" "keep 10, trash 6"
printf 'prune_max = 2\n' >"$CONF/settings.conf"
check "too many to trash: says how to go ahead" has "$(in_home 'bpd-prune s' 2>&1)" "bpd-prune --max 6 s"
