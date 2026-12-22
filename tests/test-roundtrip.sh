# A set is archived, encrypted, pushed, drilled and restored byte for byte.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/Documents/taxes"; echo "forty two" >"$H/Documents/taxes/return.txt"
age-keygen -o "$CONF/docs.key" 2>/dev/null; age-keygen -y "$CONF/docs.key" >"$CONF/docs.pub"
cat >"$CONF/sets/docs.conf" <<C
source = ~/Documents
recipients = ~/.config/bpd-backup/docs.pub
identity = ~/.config/bpd-backup/docs.key
C

check "backup runs" in_home "bpd-backup docs"
a=$(newest_archive docs)
check "archive is encrypted" grep -qa '^age-encryption' "$a"
check "the copy on Drive is identical" cmp "$a" "$DRIVE/my-files/backups/docs/${a##*/}"
check "test restore passes" in_home "bpd-drill docs"
check "nothing left to warn about" test -z "$(in_home bpd-check)"
check "restore runs" in_home "bpd-restore docs --into restored"
check "restored file is identical" cmp "$H/Documents/taxes/return.txt" "$H/restored/taxes/return.txt"

echo "secret" >"$H/Documents/vault.kdbx"; echo "forbid = vault.kdbx" >>"$CONF/sets/docs.conf"
refute "a forbidden file stops the backup" in_home "bpd-backup docs"
check "and nothing new was uploaded" test "$(find "$DRIVE/my-files/backups/docs" -type f | wc -l)" = 1
