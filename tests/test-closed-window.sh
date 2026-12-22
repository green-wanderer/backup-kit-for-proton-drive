# Closing the terminal in the middle of an upload stops the upload, and setup carries on.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/Documents"; echo a >"$H/Documents/a"
printf 'source = ~/Documents\n' >"$CONF/sets/papers.conf"
# An upload that takes a while, and notes its process id
sed -i "s|^    upload) |    upload) echo \$\$ >\"$ROOT/uploading\"; exec 3<>\"$ROOT/pipe\"; read -r -t 8 -u 3; |" "$STUB/proton-drive"
mkfifo "$ROOT/pipe"
in_home "script -qec 'bpd-backup papers' /dev/null" </dev/null >/dev/null 2>&1 &
for _ in {1..50}; do [[ -s $ROOT/uploading ]] && break; sleep 0.1; done
up=$(cat "$ROOT/uploading")
check "(an upload is running)" kill -0 "$up"
for p in $(pgrep -x script); do
    [[ $(tr '\0' '\n' <"/proc/$p/environ" 2>/dev/null | grep '^HOME=') == "HOME=$H" ]] && kill -KILL "$p"
done
sleep 0.5
refute "closing the window stops the upload" kill -0 "$up"
check "so the set is free for the next run" flock -n "$H/.local/state/bpd-backup/papers.lock" true

# A backup from the timer is running while the setup reaches its own
sed -i 's|exec 3<>.*-u 3; ||' "$STUB/proton-drive"
flock "$H/.local/state/bpd-backup/papers.lock" sleep 3 &
out=$(at_prompt '' "bpd-init papers")
check "setup waits for a backup in progress" has "$out" "Waiting for it"
check "and then makes its own, and tests it" has "$out" "PASS"
