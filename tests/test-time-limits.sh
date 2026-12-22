# A big upload gets the time it is allowed, and the download of it does too.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
UNITS="$H/.config/systemd/user" SVC="$H/.config/systemd/user/bpd-backup@.service"
SHIPPED="$KIT/examples/systemd/bpd-backup@.service"

# What each limit is by default, in hours, as the scripts and the service see it.
limit() { in_home "PROG=x; . '$KIT/lib/common.sh'; echo \${$1%h}"; }
service=$(sed -n 's/^TimeoutStartSec=\([0-9]*\)h$/\1/p' "$SHIPPED")
check "an upload may take a day" test "$(limit PUSH_TIMEOUT)" -ge 24
check "the service outlasts before = plus the upload" \
    test "$service" -gt $(( $(limit PUSH_TIMEOUT) + $(limit BEFORE_TIMEOUT) ))

cp "$KIT/examples/settings.conf" "$CONF/"
check "the example settings load as they are" in_home "PROG=x; . '$KIT/lib/common.sh'"
rm "$CONF/settings.conf"

# Downloads have their own limit: a short drill_timeout is for check = only.
mkdir -p "$H/Documents"; echo a >"$H/Documents/a"
printf 'source = ~/Documents\n' >"$CONF/sets/docs.conf"
in_home "bpd-backup docs" >/dev/null
sed -i 's|^    download) |    download) sleep 2; |' "$STUB/proton-drive"
echo 'drill_timeout = 1s' >"$CONF/settings.conf"
check "a slow download outlives drill_timeout in a drill" in_home "bpd-drill docs"
check "and in a restore" in_home "bpd-restore docs --into back"
echo 'download_timeout = 1s' >"$CONF/settings.conf"
out=$(in_home "bpd-restore docs --into back2" 2>&1)
check "a download that hits its limit names the setting" has "$out" "longer than download_timeout"
out=$(in_home "bpd-drill docs" 2>&1)
check "in a drill too" has "$out" "longer than download_timeout"
sed -i 's|^    upload)  *how=|    upload) sleep 3; how=|' "$STUB/proton-drive"
echo 'push_timeout = 1s' >"$CONF/settings.conf"; echo b >"$H/Documents/a"
in_home "bpd-backup docs" >/dev/null
check "an upload that hits its limit names the setting" grep -q "longer than push_timeout" "$ROOT/notices"

# bpd-init says when the first estimate looks too big. 10s at 10 Mbit/s is 12.5 MB.
sed -i 's|sleep [0-9]; ||' "$STUB/proton-drive"
echo 'push_timeout = 10s' >"$CONF/settings.conf"
check "init: nothing to say about a small folder" \
    test -z "$(at_prompt '' 'bpd-init small' | grep 'too big to upload')"
head -c 20M /dev/zero >"$H/Documents/big"
check "init: warns about one too big to upload in time" has "$(at_prompt '' 'bpd-init large')" "too big to upload"
rm "$CONF/settings.conf"

# The service bpd-init copied earlier: brought up to date if untouched, never if edited.
old() {    # as shipped from 2.0.0 to 2.2.1
    cat <<'UNIT'
# Runs one set: bpd-backup@home.service backs up sets/home.conf.
# Install: copy to ~/.config/systemd/user/, then
#   systemctl --user daemon-reload
#   systemctl --user enable --now bpd-backup@home.timer
[Unit]
Description=Back up %i to Proton Drive

[Service]
Type=oneshot
# For a database set, dump first. One way, as a drop-in for that set only:
#   systemctl --user edit bpd-backup@postgres.service
#   [Service]
#   ExecStartPre=/bin/sh -c 'pg_dump mydb > %h/dumps/postgres/mydb.sql'
ExecStart=%h/.local/bin/bpd-backup %i
Nice=10
IOSchedulingClass=idle
TimeoutStartSec=4h
UNIT
}
mkdir -p "$UNITS"; old >"$SVC"
out=$(at_prompt 'n\n' "bash $KIT/install.sh")
check "install: updates an unedited service" cmp "$SHIPPED" "$SVC"
check "install: says so" has "$out" "Updated"
old | sed 's/^Nice=10/Nice=5/' >"$SVC"
out=$(at_prompt 'n\n' "bash $KIT/install.sh")
check "install: leaves an edited service alone" grep -qx 'Nice=5' "$SVC"
check "install: but says what to change in it" has "$out" "TimeoutStartSec="
check "doctor: says it too" has "$(in_home bpd-doctor)" "TimeoutStartSec="
mkdir "$SVC.d"; printf '[Service]\nTimeoutStartSec=40h\n' >"$SVC.d/override.conf"
refute "doctor: a drop-in that raises it is enough" has "$(in_home bpd-doctor)" "TimeoutStartSec="
rm -r "$SVC.d"; old >"$SVC"
at_prompt '' 'bpd-init again' >/dev/null
check "init: updates an unedited service too" cmp "$SHIPPED" "$SVC"
