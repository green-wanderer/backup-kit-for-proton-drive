# bpd-init warns about daily uploads for a big folder, and only for a big one.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"

mkdir -p "$H/small" "$H/big"; echo a >"$H/small/a"
truncate -s 11G "$H/big/disk.img"    # sparse: the size without the space

# Answers: folder, encrypt, copies, show the key, saved it, back up now (no).
# shellcheck disable=SC2088  # typed at the prompt as it is
out=$(at_prompt '~/big\n\n\n\n\nn\n' "bpd-init big")
check "a folder over 10 GB: the daily upload is said" has "$out" "upload up to about 11G every day"
check "and where to read about weekly backups" has "$out" "docs/manual.md"
check "the manual it names is there" test -f "$TESTS/../docs/manual.md"
check "and the setup goes on" has "$out" "All set"
check "with no backup made" test -z "$(find "$H/backups" -name 'big_*' 2>/dev/null)"

# shellcheck disable=SC2088  # typed at the prompt as it is
out=$(at_prompt '~/small\n\n\n\n\nn\n' "bpd-init small")
check "a small folder: the setup finishes" has "$out" "All set"
refute "and nothing is said about it" has "$out" "every day. Proton"
