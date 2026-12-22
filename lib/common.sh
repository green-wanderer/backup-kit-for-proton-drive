# common.sh - helpers shared by the bpd-* scripts. Sourced, not run.
# shellcheck shell=bash
# shellcheck disable=SC2034  # its settings and parsed fields are read by the scripts that source it

CONF_DIR="${BPD_CONF_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/bpd-backup}"

# Settings and their defaults. Override any of them in $CONF_DIR/settings.conf;
# examples/settings.conf lists every one.
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/bpd-backup"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/bpd-backup"
LOCAL_ROOT="$HOME/backups"
DRIVE_ROOT=/my-files
MENU_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/kio/servicemenus/bpd-send.desktop"
MENU_MODE=auto
MENU_DEPTH=3
MENU_MAX=200
MENU_PER_LEVEL=60
DEFAULT_STALE_DAYS=2
DEFAULT_KEEP="7 4 6 1"
DEFAULT_KEEP_LOCAL=3
DEFAULT_KEEP_MIRROR=0
ZSTD_LEVEL=3
LOG_MAX_KB=1024
PRUNE_MAX=30
DRILL_DAYS=30
DRILL_SAMPLE=5
DRILL_PICK=oldest
DRILL_CONFIRM_MB=1024
DRILL_SPARE_MB=256
SEND_CONFLICT=skip
PROBE_TIMEOUT=30
LIST_TIMEOUT=120
CALL_TIMEOUT=60
PUSH_TIMEOUT=24h
DOWNLOAD_TIMEOUT=24h
SEND_TIMEOUT=1h
DRILL_TIMEOUT=4h
BEFORE_TIMEOUT=4h
MIRROR_STALE_DAYS=7
NOTIFICATIONS=yes

CLI_URL=https://proton.me/download/drive/cli/index.html

# whole VALUE -> it without leading zeros, which bash would read as octal: keep = 010
# kept 8. Returns 1 for anything but a whole number of a sane size.
whole() { [[ $1 =~ ^[0-9]{1,9}$ ]] && printf '%s' "$((10#$1))"; }

# four "D W M Y" -> FOUR, the same through whole; 1 if one of them is not usable.
four() {
    local x v
    FOUR=""
    for x in $1; do v=$(whole "$x") || return 1; FOUR+="${FOUR:+ }$v"; done
}

# load_settings: "key = value" lines from $CONF_DIR/settings.conf, checked by
# type. Nothing is eval'd. Returns 1 with the reason in LOAD_ERR.
load_settings() {
    local file="$CONF_DIR/settings.conf" n=0 line key val var
    LOAD_ERR=""
    [[ -e $file ]] || return 0
    [[ -r $file ]] || { LOAD_ERR="cannot read $file"; return 1; }
    while IFS= read -r line || [[ -n $line ]]; do
        n=$((n + 1))
        line=${line#"${line%%[![:space:]]*}"}
        line=${line%"${line##*[![:space:]]}"}
        [[ -z $line || $line == \#* ]] && continue
        [[ $line == *=* ]] || { LOAD_ERR="$file:$n: expected key = value"; return 1; }
        key=${line%%=*}; key=${key%"${key##*[![:space:]]}"}
        val=${line#*=};  val=${val#"${val%%[![:space:]]*}"}
        # shellcheck disable=SC2088  # a literal ~ typed in the conf, expanded here
        [[ $val == "~" || $val == "~/"* ]] && val="$HOME${val#\~}"
        case $key in
            state_dir|cache_dir|local_root|menu_file)
                [[ $val == /* ]] || { LOAD_ERR="$file:$n: $key must be an absolute path"; return 1; }
                val=${val%/} ;;
            drive_root)
                [[ $val == /* ]] || { LOAD_ERR="$file:$n: drive_root must start with /"; return 1; }
                val=${val%/} ;;
            menu_mode)
                [[ $val =~ ^(auto|plugin|flat)$ ]] || { LOAD_ERR="$file:$n: menu_mode is auto, plugin or flat"; return 1; } ;;
            notifications)
                [[ $val =~ ^(yes|no)$ ]] || { LOAD_ERR="$file:$n: notifications is yes or no"; return 1; } ;;
            drill_pick)
                [[ $val =~ ^(oldest|newest)$ ]] || { LOAD_ERR="$file:$n: $key is oldest or newest"; return 1; } ;;
            send_conflict)
                [[ $val =~ ^(skip|replace)$ ]] || { LOAD_ERR="$file:$n: send_conflict is skip or replace"; return 1; } ;;
            default_keep)
                [[ $val =~ ^[0-9]+[[:space:]]+[0-9]+[[:space:]]+[0-9]+[[:space:]]+[0-9]+$ ]] ||
                    { LOAD_ERR="$file:$n: default_keep needs four whole numbers"; return 1; }
                four "$val" || { LOAD_ERR="$file:$n: default_keep has a number that is too big"; return 1; }
                val=$FOUR ;;
            zstd_level)
                [[ $val =~ ^([1-9]|1[0-9])$ ]] || { LOAD_ERR="$file:$n: zstd_level is 1-19"; return 1; } ;;
            probe_timeout|list_timeout|call_timeout|push_timeout|download_timeout|send_timeout|drill_timeout|before_timeout)
                [[ $val =~ ^[1-9][0-9]*[smhd]?$ ]] || { LOAD_ERR="$file:$n: $key is a duration like 90s, 30m or 2h"; return 1; } ;;
            menu_depth|menu_max|menu_per_level|default_keep_local|prune_max|drill_sample|log_max_kb)
                val=$(whole "$val") || val=0
                (( val > 0 )) || { LOAD_ERR="$file:$n: $key must be a whole number above 0"; return 1; } ;;
            default_stale_days|default_keep_mirror|drill_days|drill_confirm_mb|drill_spare_mb|mirror_stale_days)
                val=$(whole "$val") || { LOAD_ERR="$file:$n: $key must be a whole number"; return 1; } ;;
            *) LOAD_ERR="$file:$n: unknown setting '$key'"; return 1 ;;
        esac
        var=${key^^}
        printf -v "$var" '%s' "$val"
    done <"$file"
    return 0
}

# A desktop (Dolphin, a menu) launches these without a login shell's PATH, so the
# usual home of the CLI, ~/.local/bin, is added when proton-drive is not found.
command -v proton-drive >/dev/null 2>&1 || {
    [[ -x $HOME/.local/bin/proton-drive ]] && PATH="$HOME/.local/bin:$PATH"
}

say()  { printf '%s\n' "$*"; }
warn() { printf '%s: %s\n' "$PROG" "$*" >&2; }
die()  { warn "$*"; exit 2; }

notify() { # <low|normal|critical> <title> <body>; off with notifications = no
    [[ $NOTIFICATIONS == yes ]] || return 0
    command -v notify-send >/dev/null 2>&1 &&
        notify-send -u "$1" -a "$PROG" "$2" "$3" 2>/dev/null
    return 0
}

# limit TIME CMD... - timeout, but closing the terminal or Ctrl-C stops CMD too. Plain
# timeout moves CMD out of their reach: an upload ran on alone, holding the set's lock.
IN_TERMINAL=0; [[ -t 0 || -t 1 || -t 2 ]] && IN_TERMINAL=1
limit() {
    if (( IN_TERMINAL )); then timeout --foreground "$@"; else timeout "$@"; fi
}

# --- Proton Drive ------------------------------------------------------------

# The CLI has no "am I logged in?" command, and `auth login` opens a browser.
# So: list the drive root with stdin closed and a timeout. Fails fast, never prompts,
# safe to call from a timer.
drive_ready() {
    command -v proton-drive >/dev/null 2>&1 || return 1
    limit "$PROBE_TIMEOUT" proton-drive filesystem list "$DRIVE_ROOT" </dev/null >/dev/null 2>&1
}

# drive_ls FOLDER -> one "type<TAB>size<TAB>name" line per entry; size is "-"
# for folders, since read would merge an empty column into the next one.
# Returns 1 if the folder could not be listed (offline, expired, missing).
drive_ls() {
    local out
    out=$(limit "$LIST_TIMEOUT" proton-drive filesystem list -j "$1" </dev/null 2>/dev/null) || return 1
    [[ -n $out ]] || return 1
    jq -r '.[] | [.type,
                  (((.activeRevision // {}) | (.value? // .) | .claimedSize) // "-"),
                  .name.value] | @tsv' <<<"$out"
}

# drive_size FOLDER NAME -> prints the file's size in bytes.
# Returns 1 if the folder listed fine and the file is not in it, 2 if Drive
# could not be asked. Keep those apart: no answer is not proof of absence.
drive_size() {
    local listing type size name
    listing=$(drive_ls "$1") || return 2
    while IFS=$'\t' read -r type size name; do
        [[ $type == file && $name == "$2" ]] || continue
        [[ $size =~ ^[0-9]+$ ]] || return 2
        printf '%s\n' "$size"
        return 0
    done <<<"$listing"
    return 1
}

# drive_problem -> why Drive cannot be used now, as a fix the user can follow.
# Returns 1 (and prints nothing) when Drive is usable.
drive_problem() {
    command -v proton-drive >/dev/null 2>&1 ||
        { say "the Proton Drive CLI is not installed: $CLI_URL"; return 0; }
    command -v jq >/dev/null 2>&1 || { say "jq is not installed"; return 0; }
    drive_ready
    case $? in
        0)   return 1 ;;
        124) say "Proton Drive did not answer. Either you are offline, or a box is asking for the password of your wallet or keyring, where the login is saved. Type it there"; return 0 ;;
    esac
    say "not logged in to Proton Drive, or offline. To log in, run: bpd-session"
}

drive_mkdir_p() { # /my-files/a/b/c - errors ignored; the upload after it will say
    local path=${1#/} parent="" part
    IFS=/ read -ra parts <<<"$path"
    for part in "${parts[@]}"; do
        [[ -n $parent ]] && limit "$CALL_TIMEOUT" proton-drive filesystem create-folder "$parent" "$part" \
            </dev/null >/dev/null 2>&1
        parent="$parent/$part"
    done
    return 0
}

# download FILE DIR -> 1 when it failed, with the reason in WHY.
download() {
    local rc=0
    limit "$DOWNLOAD_TIMEOUT" proton-drive filesystem download "$1" "$2" </dev/null >/dev/null 2>&1 || rc=$?
    (( rc )) || return 0
    WHY="the download of ${1##*/} failed"
    (( rc == 124 )) && WHY="the download of ${1##*/} took longer than download_timeout ($DOWNLOAD_TIMEOUT, in settings.conf), so it was stopped"
    return 1
}

# --- the systemd service -----------------------------------------------------

UNITS="$HOME/.config/systemd/user"
SERVICE="$UNITS/bpd-backup@.service"

seconds() { # a duration from settings.conf, like 90, 30m or 24h
    case $1 in
        *d) echo $(( ${1%d} * 86400 )) ;;
        *h) echo $(( ${1%h} * 3600 )) ;;
        *m) echo $(( ${1%m} * 60 )) ;;
        *)  echo $(( ${1%s} )) ;;
    esac
}

# update_service NEW: replace the installed service with NEW, only when it is still
# word for word one the kit shipped. An edited one, or a link, is the user's own.
# Returns 1 when nothing was changed. Add a sum here whenever the shipped file changes.
OLD_SERVICES=(141b00034f8a1a8c8edc13fda14be4afc58ed24a3ecab90dff745b6361f3fd05)    # 2.0.0 to 2.2.1
update_service() {
    local sum
    [[ -f $SERVICE && ! -L $SERVICE ]] || return 1
    sum=$(sha256sum <"$SERVICE")
    [[ " ${OLD_SERVICES[*]} " == *" ${sum%% *} "* ]] || return 1
    cp -- "$1" "$SERVICE" || return 1
    systemctl --user daemon-reload >/dev/null 2>&1
    return 0
}

# service_problem SET (loaded) -> says so when systemd would stop a run before the
# set's own limits do. Returns 1 when it is fine, or cannot be told.
service_problem() {
    local need=0 stop="" us f
    [[ -n $SET_BEFORE ]] && need=$(seconds "$BEFORE_TIMEOUT")
    [[ $SET_PUSH == yes ]] && need=$(( need + $(seconds "$PUSH_TIMEOUT") ))
    for f in "$SERVICE" "$SERVICE".d/*.conf "$UNITS/bpd-backup@$1.service.d"/*.conf; do
        [[ -r $f ]] || continue
        # The last one wins, drop-ins after the main file, as in systemd.
        us=$(sed -n 's/^Timeout\(Start\)\?Sec[[:space:]]*=[[:space:]]*//p' "$f" | tail -1)
        [[ -n $us ]] && stop=$us
    done
    [[ -n $stop && $stop != infinity ]] || return 1
    us=$(systemd-analyze timespan "$stop" 2>/dev/null | sed -n 's/^ *[^ ]*s: *\([0-9]*\)$/\1/p')
    [[ -n $us ]] && (( us > 0 && us / 1000000 <= need )) || return 1
    say "$1: its timer stops a backup after $stop, but its own limits allow $(( (need + 3599) / 3600 ))h. Run: systemctl --user edit bpd-backup@.service
        and add these two lines:  [Service]  and  TimeoutStartSec=$(( need / 3600 + 8 ))h"
}

# --- set config --------------------------------------------------------------

# load_set NAME reads $CONF_DIR/sets/NAME.conf: "key = value" lines, full-line
# comments with #, ~ expanded. Nothing is eval'd; before = and check = are run
# as commands, by bpd-backup and bpd-drill, and nothing else. Any line it cannot use is an error, never a
# silent default: keep= decides what gets deleted.
# Returns 1 with the reason in LOAD_ERR.
load_set() {
    local file="$CONF_DIR/sets/$1.conf" n=0 line key val
    LOAD_ERR=""
    [[ $1 =~ ^[A-Za-z0-9-]+$ ]] || { LOAD_ERR="bad set name '$1' (letters, digits, -)"; return 1; }
    [[ -r $file ]] || { LOAD_ERR="no set called $1 ($file). Make one with bpd-init"; return 1; }

    SET_NAME=$1 SET_SOURCE="" SET_DRIVE="" SET_RECIPIENTS="" SET_IDENTITY=""
    SET_LOCAL="$LOCAL_ROOT/$1" SET_STALE_DAYS=$DEFAULT_STALE_DAYS SET_KEEP_LOCAL=$DEFAULT_KEEP_LOCAL
    SET_KEEP_MIRROR=$DEFAULT_KEEP_MIRROR
    read -ra SET_KEEP <<<"$DEFAULT_KEEP"; SET_EXCLUDE=()
    SET_BEFORE="" SET_MODE=tar SET_MATCH="" SET_ON_CHANGE=no SET_PUSH=yes SET_MIRROR="" SET_SCRATCH=no SET_MAY_SHRINK=no
    SET_REQUIRE=() SET_FORBID=() SET_CHECK="" SET_DRILL_DAYS=$DRILL_DAYS SET_DRILL_PICK=$DRILL_PICK

    while IFS= read -r line || [[ -n $line ]]; do
        n=$((n + 1))
        line=${line#"${line%%[![:space:]]*}"}
        line=${line%"${line##*[![:space:]]}"}
        [[ -z $line || $line == \#* ]] && continue
        [[ $line == *=* ]] || { LOAD_ERR="$file:$n: expected key = value"; return 1; }
        key=${line%%=*}; key=${key%"${key##*[![:space:]]}"}
        val=${line#*=};  val=${val#"${val%%[![:space:]]*}"}
        # shellcheck disable=SC2088  # a literal ~ typed in the conf, expanded here
        [[ $val == "~" || $val == "~/"* ]] && val="$HOME${val#\~}"
        case $key in
            source|local|recipients|identity)
                # A relative path would mean another folder from a terminal than from the timer.
                [[ $val == /* ]] || { LOAD_ERR="$file:$n: $key must start with / or ~/"; return 1; }
                case $key in
                    source)     SET_SOURCE=${val%/} ;;
                    local)      SET_LOCAL=${val%/} ;;
                    recipients) SET_RECIPIENTS=$val ;;
                    identity)   SET_IDENTITY=$val ;;
                esac ;;
            exclude)
                # tar would match "Videos/" against nothing, and say nothing.
                while [[ $val == */ ]]; do val=${val%/}; done
                [[ -n $val ]] || { LOAD_ERR="$file:$n: exclude is empty"; return 1; }
                SET_EXCLUDE+=("$val") ;;
            drive)      SET_DRIVE=${val%/} ;;
            before)     SET_BEFORE=$val ;;
            match)      SET_MATCH=$val ;;
            require)    SET_REQUIRE+=("$val") ;;
            forbid)     SET_FORBID+=("$val") ;;
            check)      SET_CHECK=$val ;;
            mirror)
                [[ $val == /* ]] || { LOAD_ERR="$file:$n: mirror must be an absolute path"; return 1; }
                SET_MIRROR=${val%/} ;;
            mode)
                [[ $val =~ ^(tar|file)$ ]] || { LOAD_ERR="$file:$n: mode is tar or file"; return 1; }
                SET_MODE=$val ;;
            only_on_change|push|scratch|may_shrink)
                [[ $val =~ ^(yes|no)$ ]] || { LOAD_ERR="$file:$n: $key is yes or no"; return 1; }
                case $key in push) SET_PUSH=$val ;; scratch) SET_SCRATCH=$val ;; may_shrink) SET_MAY_SHRINK=$val ;; *) SET_ON_CHANGE=$val ;; esac ;;
            stale_days)
                val=$(whole "$val") || { LOAD_ERR="$file:$n: stale_days must be a whole number"; return 1; }
                SET_STALE_DAYS=$val ;;
            keep_local)
                val=$(whole "$val") || { LOAD_ERR="$file:$n: keep_local must be a whole number"; return 1; }
                SET_KEEP_LOCAL=$val ;;
            keep_mirror)
                val=$(whole "$val") || { LOAD_ERR="$file:$n: keep_mirror must be a whole number"; return 1; }
                SET_KEEP_MIRROR=$val ;;
            drill_days)
                val=$(whole "$val") || { LOAD_ERR="$file:$n: drill_days must be a whole number"; return 1; }
                SET_DRILL_DAYS=$val ;;
            drill_pick)
                [[ $val =~ ^(oldest|newest)$ ]] || { LOAD_ERR="$file:$n: drill_pick is oldest or newest"; return 1; }
                SET_DRILL_PICK=$val ;;
            keep)
                [[ $val =~ ^[0-9]+[[:space:]]+[0-9]+[[:space:]]+[0-9]+[[:space:]]+[0-9]+$ ]] ||
                    { LOAD_ERR="$file:$n: keep needs four whole numbers: daily weekly monthly yearly"; return 1; }
                four "$val" || { LOAD_ERR="$file:$n: keep has a number that is too big"; return 1; }
                read -ra SET_KEEP <<<"$FOUR" ;;
            *) LOAD_ERR="$file:$n: unknown key '$key'"; return 1 ;;
        esac
    done <"$file"

    [[ -n $SET_SOURCE ]] || { LOAD_ERR="$file: source is not set"; return 1; }
    [[ $SET_PUSH == yes && -z $SET_DRIVE ]] && SET_DRIVE="$DRIVE_ROOT/backups/$1"
    [[ $SET_PUSH == no || $SET_DRIVE == /* ]] ||
        { LOAD_ERR="$file: drive must be a Drive path like $DRIVE_ROOT/backups/$1"; return 1; }
    [[ $SET_MODE == tar || -n $SET_MATCH ]] || { LOAD_ERR="$file: mode = file needs match = (a file pattern)"; return 1; }
    [[ $SET_SCRATCH == no || ( $SET_ON_CHANGE == no && $SET_MODE == tar ) ]] ||
        { LOAD_ERR="$file: scratch = yes empties the source, so it cannot go with only_on_change or mode = file"; return 1; }
    # An exclude written as a full path: tar sees paths from the source down.
    local i x
    for i in "${!SET_EXCLUDE[@]}"; do
        x=${SET_EXCLUDE[i]}
        [[ $x == /* ]] || continue
        [[ $x == "$SET_SOURCE"/* ]] ||
            { LOAD_ERR="$file: exclude = $x is not inside the source, $SET_SOURCE"; return 1; }
        SET_EXCLUDE[i]=./${x#"$SET_SOURCE"/}
    done
    # scratch = yes deletes everything in the source, so nothing worth keeping may be there.
    if [[ $SET_SCRATCH == yes ]]; then
        for x in "$HOME" "$SET_LOCAL" "$CONF_DIR" "$STATE_DIR" "$SET_MIRROR" "$SET_IDENTITY"; do
            [[ -n $x && $(readlink -m -- "$x")/ == "$(readlink -m -- "$SET_SOURCE")"/* ]] || continue
            LOAD_ERR="$file: scratch = yes empties $SET_SOURCE after every run, and $x is in it"
            return 1
        done
    fi
    (( SET_KEEP_LOCAL >= 1 )) || { LOAD_ERR="$file: keep_local must be at least 1"; return 1; }
    return 0
}

# mirror_root DIR -> the nearest folder at or above DIR holding a .bpd-mirror
# marker (made by bpd-mirror --init). An unmounted drive's mount point has none.
mirror_root() {
    local d=$1
    while [[ -n $d ]]; do
        [[ -f $d/.bpd-mirror ]] && { printf '%s\n' "$d"; return 0; }
        d=${d%/*}
    done
    return 1
}

list_sets() {
    local f
    for f in "$CONF_DIR"/sets/*.conf; do
        [[ -e $f ]] && basename "$f" .conf
    done
}

# Archives are SET_YYYY-MM-DD_HHMMSS plus their extensions (.tar.zst, .tar.zst.age,
# or whatever a mode = file set produces).
archive_re() { printf '^%s_([0-9]{4})-([0-9]{2})-([0-9]{2})_[0-9]{6}\\.[A-Za-z0-9.]+$' "$1"; }

local_archives() { # DIR SET -> archive names, oldest first
    find "$1" -maxdepth 1 -type f -printf '%f\n' 2>/dev/null | grep -E "$(archive_re "$2")" | sort
}

# archive_globs SOURCE [SET] -> "SET<TAB>GLOB" for the archives, finished or not, that
# every set (and SET, one not made yet) keeps inside SOURCE. GLOB is relative to it.
# Only the kit's own file names, never the folder: local = may be a folder of the user's.
# It loads every set, so run it in < <(...): the caller's SET_ values would be lost.
archive_globs() {
    local s dir names
    mapfile -t names < <(list_sets; [[ -z $2 || -e $CONF_DIR/sets/$2.conf ]] || printf '%s\n' "$2")
    for s in "${names[@]}"; do
        # A set whose conf is broken still has archives, by default here.
        SET_LOCAL="$LOCAL_ROOT/$s"
        [[ -e $CONF_DIR/sets/$s.conf ]] && load_set "$s"
        dir=$(readlink -m -- "$SET_LOCAL")/
        [[ $dir == "${1%/}"/* ]] || continue
        dir=${dir#"${1%/}"/}
        # shellcheck disable=SC2001  # a set of characters, each kept: beyond ${dir//}
        dir=$(sed 's/[][*?\\]/\\&/g' <<<"$dir")
        printf '%s\t%s\n' "$s" "$dir${s}_????-??-??_??????.*" "$s" "$dir.partial-${s}_????-??-??_??????.*"
    done
}

# running SET -> true while a bpd-backup of SET holds its lock.
running() {
    [[ -e $STATE_DIR/$1.lock ]] && command -v flock >/dev/null || return 1
    ! flock -n "$STATE_DIR/$1.lock" true
}

# clear_partials DIR SET - remove what a killed run of SET left half written in DIR.
# Only with that set's lock held: another run's file in progress looks just the same.
clear_partials() {
    local f
    while IFS= read -r f; do
        [[ ${f#.partial-} =~ $(archive_re "$2") ]] || continue
        rm -f -- "${1:?}/$f" && printf 'removed %s, left by a run that was cut off\n' "$f"
    done < <(find "$1" -maxdepth 1 -type f -name '.partial-*' -printf '%f\n' 2>/dev/null)
}

# --- state files -------------------------------------------------------------

# SET.status holds the last run: local=OK|PARTIAL|FAIL, push=OK|PENDING|UNKNOWN|OFF.
# Two fields because "archived fine, not on Drive" is the state worth catching.
write_status() { # SET LOCAL PUSH ARCHIVE MESSAGE
    mkdir -p "$STATE_DIR"
    printf 'local=%s\npush=%s\ntime=%s\narchive=%s\nmessage=%s\n' \
        "$2" "$3" "$(date +%s)" "$4" "$5" >"$STATE_DIR/$1.status.tmp" &&
        mv -f "$STATE_DIR/$1.status.tmp" "$STATE_DIR/$1.status"
}

# read_kv FILE PREFIX: each key=value line becomes PREFIX_key (no eval).
read_kv() {
    local line key
    [[ -r $1 ]] || return 1
    while IFS= read -r line; do
        key=${line%%=*}
        [[ $key =~ ^[a-z_]+$ ]] && printf -v "$2_$key" '%s' "${line#*=}"
    done <"$1"
}

read_status() { # SET -> ST_local ST_push ST_time ST_archive ST_message
    ST_local="" ST_push="" ST_time="" ST_archive="" ST_message=""
    read_kv "$STATE_DIR/$1.status" ST
}

# SET.partial names the newest archive made from incomplete input, and why. Apart from
# SET.status, since a later failed run rewrites that one.
read_partial() { # SET ARCHIVE -> PT_why; 1 when that archive is not known to be partial
    PT_archive="" PT_why=""
    read_kv "$STATE_DIR/$1.partial" PT
    [[ -n $2 && $PT_archive == "$2" ]]
}

# SET.shrunk is there while the newest archive is less than half the size of the last one
# taken as normal (SET.size). Nothing old is removed anywhere until it is accepted.
read_shrunk() { # SET -> SH_archive SH_size SH_was; 1 when nothing is held
    SH_archive="" SH_size="" SH_was=""
    read_kv "$STATE_DIR/$1.shrunk" SH
}
human() { numfmt --to=iec "$1" 2>/dev/null || printf '%s bytes' "$1"; }

read_drill() { # SET -> DR_result DR_time DR_passed DR_archive DR_message DR_source
    DR_result="" DR_time="" DR_passed="" DR_archive="" DR_message="" DR_source=""
    read_kv "$STATE_DIR/$1.drill" DR
}

read_mirror() { # SET -> MR_result MR_time MR_message
    MR_result="" MR_time="" MR_message=""
    read_kv "$STATE_DIR/$1.mirror" MR
}

days_since() { # EPOCH -> whole days, or empty for an empty input
    [[ $1 =~ ^[0-9]+$ ]] && printf '%s' $(( ($(date +%s) - $1) / 86400 ))
}

if ! load_settings; then
    [[ $PROG == bpd-check ]] && { printf '! %s\n' "$LOAD_ERR"; exit 2; }
    die "$LOAD_ERR"
fi
