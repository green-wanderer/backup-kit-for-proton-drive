# What a run does when files cannot be read, nothing changed, or Drive was away.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
S="$H/.local/state/bpd-backup"
conf() { printf '%b' "$1" >"$CONF/sets/s.conf"; }
count() { find "$H/backups/s" "$H/src/out" -name 's_*' 2>/dev/null | wc -l; }

mkdir -p "$H/src/out"; echo a >"$H/src/a"; echo x >"$H/src/locked"; chmod 000 "$H/src/locked"
conf 'source = ~/src\n'
if [[ -r $H/src/locked ]]; then ok "(root reads everything; skipped)"; else
    mkdir -p "$DRIVE/my-files/backups/s"; : >"$DRIVE/my-files/backups/s/s_2020-01-01_000000.tar.zst"
    printf 'source = ~/src\nkeep = 1 0 0 0\n' >"$CONF/sets/s.conf"
    check "a file it cannot read does not stop the backup" in_home "bpd-backup s"
    p=$(newest_archive s)
    check "the rest is on Drive" cmp "$p" "$DRIVE/my-files/backups/s/${p##*/}"
    check "and in the archive" has "$(tar --zstd -tf "$p")" "./a"
    check "nothing old was pruned" test -f "$DRIVE/my-files/backups/s/s_2020-01-01_000000.tar.zst"
    check "the warning names the file" has "$(in_home bpd-check)" "cannot read ./locked"
    check "and the line that leaves it out" has "$(in_home bpd-check)" "exclude = ./locked"
    check "a restore warns too" has "$(in_home 'bpd-restore s --into ~/r1')" "incomplete"
    printf 'source = ~/src\nonly_on_change = yes\n' >"$CONF/sets/s.conf"
    in_home "sleep 1; bpd-backup s" >/dev/null
    mv "$H/src" "$H/src.off"; in_home "bpd-backup s" >/dev/null; mv "$H/src.off" "$H/src"
    in_home "bpd-backup s" >/dev/null
    check "a failed run in between does not hide it" has "$(in_home bpd-check)" "cannot read ./locked"
    chmod 600 "$H/src/locked"; in_home "sleep 1; bpd-backup s" >/dev/null
    refute "made readable, it is backed up and settled" has "$(in_home bpd-check)" "PARTIAL"
    check "(the file is in there)" has "$(tar --zstd -tf "$(newest_archive s)")" "./locked"
    echo x >"$H/src/b[1] c"; chmod 000 "$H/src/b[1] c"; in_home "sleep 1; bpd-backup s" >/dev/null
    in_home bpd-check | sed -n 's/.*\(exclude = .*\)\. Then:.*/\1/p' >>"$CONF/sets/s.conf"
    in_home "sleep 1; bpd-backup s" >/dev/null
    refute "the exclude line it gives works for a name with brackets" has "$(in_home bpd-check)" "PARTIAL"
    rm -f "$H/src/b[1] c"
    chmod 000 "$H/src"
    refute "a source it cannot open at all still fails" in_home "bpd-backup --force s"
    chmod 755 "$H/src"; printf 'source = ~/src\n' >"$CONF/sets/s.conf"
fi
rm -f "$H/src/locked"
printf '#!/bin/sh\necho "zstd: No space left on device" >&2\nexit 1\n' >"$STUB/zstd"; chmod +x "$STUB/zstd"
in_home "bpd-backup s" >/dev/null
check "a full disk is named too" has "$(in_home bpd-check)" "No space left"
in_home "trap '' PIPE; bpd-backup s" >/dev/null    # as systemd runs it
check "from a timer as well" has "$(in_home bpd-check)" "No space left"
rm "$STUB/zstd"

in_home "umask 022; bpd-backup s" >/dev/null
check "only the owner may read an archive" test "$(stat -c %a "$(newest_archive s)")" = 600
conf 'source = ~/src\nbefore = touch ~/src/made\n'
in_home "umask 022; bpd-backup s" >/dev/null
check "a before = command keeps its own umask" test "$(stat -c %a "$H/src/made")" = 644

# only_on_change: what is left out is not a change
rm -rf -- "${H:?}/backups" "$S"
conf 'source = ~/src\nlocal = ~/src/out\nonly_on_change = yes\nexclude = ./junk\n'
in_home "bpd-backup s; sleep 1; echo j >~/src/junk; bpd-backup s" >/dev/null
check "its own archives and excluded files are not a change" test "$(count)" = 1
in_home "sleep 1; echo more >>~/src/a; bpd-backup s; sleep 1; rm ~/src/made; bpd-backup s" >/dev/null
check "an edit and a deletion are" test "$(count)" = 3

# An upload that could not be confirmed, but did arrive
a=$(newest_archive ../src/out 2>/dev/null); a=$(find "$H/src/out" -name 's_*' | sort | tail -1)
printf 'local=OK\npush=UNKNOWN\narchive=%s\n' "${a##*/}" >"$S/s.status"
out=$(in_home "bpd-backup --push-only s")
check "an upload that did arrive is not sent again" has "$out" "already on Drive"
refute "(nothing was uploaded)" has "$out" "uploading"
check "and is settled" grep -qx 'push=OK' "$S/s.status"

# before = finds nothing to do, while an upload is still owed
rm -f -- "$DRIVE/my-files/backups/s/${a##*/}"
printf 'local=OK\npush=PENDING\narchive=%s\n' "${a##*/}" >"$S/s.status"
echo 'before = exit 3' >>"$CONF/sets/s.conf"
touch "$ROOT/logged-out"; : >"$ROOT/notices"
in_home "bpd-backup s" >/dev/null
check "nothing to do and logged out: no new warning" test ! -s "$ROOT/notices"
rm "$ROOT/logged-out"
in_home "bpd-backup s" >/dev/null
check "nothing to do: the owed upload is finished" test -f "$DRIVE/my-files/backups/s/${a##*/}"

# While it uploads, bpd-check does not call that a problem
printf 'local=OK\npush=PENDING\narchive=%s\nmessage=pushing\n' "${a##*/}" >"$S/s.status"
flock "$S/s.lock" sleep 3 &
sleep 0.5
refute "check: an upload in progress is not a warning" has "$(in_home bpd-check)" "not on Proton Drive"
check "check: --all shows it" has "$(in_home 'bpd-check --all')" "uploading"
echo 'drill_days = 0' >>"$CONF/sets/s.conf"
check "check: and nothing else for a healthy set" test "$(in_home 'bpd-check --all' | grep -c '^  s: ')" = 1
wait
check "check: one that was cut off is" has "$(in_home bpd-check)" "not on Proton Drive"

# mode = file: a forbid = it cannot check is not a pass
mkdir -p "$H/pull"; echo "not a tar" >"$H/pull/x.tar.gz"
printf 'source = ~/pull\nmode = file\nmatch = *.tar.gz\nforbid = secret\n' >"$CONF/sets/f.conf"
refute "forbid: an unreadable file is refused" in_home "bpd-backup f"
echo s >"$H/secret"; tar -czf "$H/pull/x.tar.gz" -C "$H" secret
refute "forbid: so is one with a forbidden path" in_home "bpd-backup f"
refute "forbid: and neither was kept" compgen -G "$H/backups/f/f_*"

# The wait for a network: only from a timer, and it gives up
rm -f -- "$DRIVE/my-files/backups/s/${a##*/}"; touch "$ROOT/logged-out"
# shellcheck disable=SC2016  # $1 is for the stub to expand
printf '#!/bin/sh\n[ "$1" = 20 ] && rm -f "%s"\nexit 0\n' "$ROOT/logged-out" >"$STUB/sleep"
in_home "bpd-backup --push-only s" >/dev/null
check "a network that comes up late is waited for" test -f "$DRIVE/my-files/backups/s/${a##*/}"
check "mirror: a set without one says so" has "$(in_home 'bpd-mirror s' 2>&1)" "no mirror ="
