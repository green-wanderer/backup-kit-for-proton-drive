# lib.sh - helpers for tests/test-*.sh. Sourced; tests/run sets TESTS and ROOT.
# shellcheck shell=bash

[[ -n $ROOT && -d $ROOT && -n $TESTS ]] || { echo "run this through tests/run" >&2; exit 1; }
H="$ROOT/home" STUB="$ROOT/stub" DRIVE="$ROOT/drive" KIT="$ROOT/kit"
CONF="$H/.config/bpd-backup"
BAD=0
trap 'exit $BAD' EXIT

mkdir -p "$H" "$STUB" "$DRIVE/my-files" "$CONF/sets" "$KIT"
cp -r "$TESTS/../bin" "$TESTS/../lib" "$TESTS/../examples" "$TESTS/../install.sh" "$TESTS/../VERSION" "$KIT/"

# The fake Drive is a folder; paths like /my-files/x live under it.
cat >"$STUB/proton-drive" <<CLI
#!/usr/bin/env bash
D="$DRIVE" OUT="$ROOT/logged-out"
CLI
cat >>"$STUB/proton-drive" <<'CLI'
[[ $1 == --version ]] && { echo "Proton Drive CLI cli-drive@0.0.0+fake"; exit 0; }
[[ $1 == auth ]] && { rm -f "$OUT"; exit 0; }
[[ $1 == filesystem && ! -e $OUT ]] || exit 1
cmd=$2; shift 2
args=() conflict=replace
while (( $# )); do
    case $1 in -f) conflict=$2; shift ;; -d) shift ;; -*) ;; *) args+=("$1") ;; esac
    shift
done
set -- "${args[@]}"
case $cmd in
    list)
        [[ -d $D$1 ]] || exit 1
        find "$D$1" -mindepth 1 -maxdepth 1 -printf '%y\t%s\t%f\n' | jq -Rn '[inputs | split("\t") |
            if .[0] == "d" then {type: "folder", name: {value: .[2]}}
            else {type: "file", name: {value: .[2]}, activeRevision: {claimedSize: (.[1] | tonumber)}} end]' ;;
    create-folder) mkdir -p "$D$1/$2" ;;
    upload)        how=-f; [[ $conflict == skip ]] && how=--update=none
                   cp -r "$how" -- "${@:1:$#-1}" "$D${!#}/" ;;
    download)      cp -- "$D$1" "$2/" ;;
    trash)         rm -f -- "$D$1" ;;
    size)          printf '{"size": %s}\n' "$(du -sb "$D$1" | cut -f1)" ;;
esac
CLI
printf '#!/bin/sh\nexit 0\n' >"$STUB/systemctl"
printf '#!/bin/sh\necho "$@" >>"%s"\n' "$ROOT/notices" >"$STUB/notify-send"
# The waits for a network that is not there would only slow the tests down.
# shellcheck disable=SC2016  # $1 is for the stub to expand
printf '#!/bin/sh\n[ "$1" = 20 ] && exit 0\nexec /bin/sleep "$@"\n' >"$STUB/sleep"
chmod +x "$STUB"/*

# in_home CMD - run a command line as the test's user: this HOME, nothing inherited.
in_home() {
    env -i HOME="$H" PATH="$KIT/bin:$STUB:/usr/bin:/bin" SHELL=/bin/bash LANG=C.UTF-8 TERM=dumb \
        bash -c "cd && $1"
}
# at_prompt ANSWERS CMD - the same in a terminal, typing ANSWERS (\n between them),
# then Enter for every question after those.
at_prompt() {
    { printf '%b' "$1"; printf '\n%.0s' {1..20}; } | in_home "script -qec '$2' /dev/null" | tr -d '\r'
}

ok()  { printf '  ok    %s\n' "$1"; }
bad() { printf '  FAIL  %s\n' "$1"; BAD=1; }
# check WHAT CMD... - CMD must succeed; refute - it must not.
check()  { local w=$1; shift; if "$@" >/dev/null 2>&1; then ok "$w"; else bad "$w"; fi; }
refute() { local w=$1; shift; if "$@" >/dev/null 2>&1; then bad "$w"; else ok "$w"; fi; }
has()    { grep -qF -- "$2" <<<"$1"; }    # TEXT PIECE

newest_archive() { find "$H/backups/$1" -maxdepth 1 -name "$1_*" | sort | tail -1; }
