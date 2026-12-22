# Every choice the kit makes for the user is said where the user will see it.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/Documents" "$H/Documents/nas"; echo a >"$H/Documents/a"

# bpd-init: where copies go, what they cost, when it runs, other disks
printf '#!/bin/sh\necho "%s"\necho /\n' "$H/Documents/nas" >"$STUB/findmnt"; chmod +x "$STUB/findmnt"
echo big >"$H/Documents/nas/big"
out=$(at_prompt '\ny\n' "bpd-init papers")
check "init: names the Drive folder" has "$out" "/my-files/backups/papers on Drive"
check "init: says copies stay on this computer" has "$out" "$H/backups/papers"
check "init: old copies use storage until the trash is emptied" has "$out" "until you empty"
check "init: runs only while logged in" has "$out" "while you are logged in"
check "init: a test restore is due every 30 days" has "$out" "every 30 days"
check "init: points out a mounted disk" has "$out" "$H/Documents/nas"
check "init: and leaves it out when told to" grep -qxF 'exclude = ./nas' "$CONF/sets/papers.conf"

# bpd-backup and bpd-doctor
printf 'source = ~/Documents\nexclude = ./nas\nkeep = 1 0 0 0\nidentity = ~/Documents/plain.key\n' >"$CONF/sets/plain.conf"
age-keygen -o "$H/Documents/plain.key" 2>/dev/null
mkdir -p "$DRIVE/my-files/backups/plain"; : >"$DRIVE/my-files/backups/plain/plain_2020-01-01_000000.tar.zst"
out=$(in_home "bpd-backup plain")
check "backup: says it has no key of your own" has "$out" "not encrypted with your own key"
check "backup: says something is left out" has "$out" "leaving out 1 exclude"
check "backup: says a private key is left out" has "$out" "private key plain.key"
check "backup: says old copies went to the trash" has "$out" "until you empty the Drive trash"
refute "backup: stays quiet about keys when encrypted" has "$(in_home 'bpd-backup papers')" "not encrypted"
check "doctor: lists what a set leaves out" has "$(in_home bpd-doctor)" "plain leaves out: ./nas"

# Logged out for two backups: only the newest will ever reach Drive
touch "$ROOT/logged-out"; sleep 1
in_home "bpd-backup plain" >/dev/null
check "paused push: the notice says only the newest is uploaded" grep -q "only the newest" "$ROOT/notices"
rm "$ROOT/logged-out"
touch "$ROOT/logged-out"; in_home "sleep 1; bpd-backup plain" >/dev/null; rm "$ROOT/logged-out"
check "session: uploads what is waiting, when told to" has "$(at_prompt 'y\n' bpd-session)" "matches local"
check "session: explains the wallet before it can appear" has "$(in_home bpd-session)" "KDE calls a wallet"
printf 'probe_timeout = 1\n' >"$CONF/settings.conf"
cp "$STUB/proton-drive" "$ROOT/cli"; printf '#!/bin/sh\nexec /bin/sleep 5\n' >"$STUB/proton-drive"
in_home "bpd-backup plain" >/dev/null
check "paused push: a locked wallet is named as a cause" has "$(in_home bpd-check)" "wallet or keyring"
cp "$ROOT/cli" "$STUB/proton-drive"; rm "$CONF/settings.conf"
check "session: says only the newest is uploaded" has "$(in_home 'bpd-session --status')" "only the newest"

# Restoring an archive that was made from incomplete input
a=$(newest_archive plain)
printf 'local=PARTIAL\npush=OK\narchive=%s\n' "${a##*/}" >"$H/.local/state/bpd-backup/plain.status"
check "restore: warns when the archive is partial" has "$(in_home 'bpd-restore plain --local')" "incomplete"

# bpd-send: a file kept on Drive must not be reported as the new one sent
mkdir -p "$H/trip"; echo old >"$H/trip/notes"; echo old >"$H/list"; echo new >"$H/fresh"
in_home "bpd-send --to /my-files trip list" >/dev/null
echo new >"$H/trip/notes"; echo new >"$H/list"
out=$(in_home "bpd-send --to /my-files trip list fresh")
check "send: says a folder's existing files were not replaced" grep -q 'trip: .*not replaced' <<<"$out"
check "send: says an existing file was not replaced" grep -q 'list: .*not replaced' <<<"$out"
refute "send: says nothing of the kind about a new file" grep -q 'fresh: ' <<<"$out"
check "send: the notification says so too" grep -q "not replaced" "$ROOT/notices"
