# install.sh never runs a downloaded file before the user has said yes to it.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
rm "$STUB/proton-drive"; mkdir -p "$H/Downloads"
echo '# ~/.local/bin' >"$H/.bashrc"    # so there is no PATH question

# shellcheck disable=SC2016  # $HOME is for the planted file to expand
echo 'touch "$HOME/RAN"' >"$H/Downloads/proton-drive-notes.txt"
at_prompt "" "bash $KIT/install.sh" >/dev/null
refute "a text file is never run" test -e "$H/RAN"

# jq stands in for a working CLI: a real program that answers --version
cp "$(readlink -f "$(command -v jq)")" "$H/Downloads/proton-drive"; touch -d '1 hour ago' "$H/Downloads/proton-drive"
sum=$(sha512sum <"$H/Downloads/proton-drive" | cut -d' ' -f1)
{ printf '\177ELF'; head -c 200 /dev/zero; } >"$H/Downloads/proton-drive-other-cpu"

out=$(at_prompt 'n\nn\n' "bash $KIT/install.sh")
check "shows where the file is" has "$out" "$H/Downloads/proton-drive"
check "shows its SHA-512" has "$out" "$sum"
refute "has not run the first file before asking" has "$out" "does not run"
refute "no means no" test -e "$H/.local/bin/proton-drive"
in_home "bash $KIT/install.sh </dev/null" >/dev/null
refute "no answer at all means no" test -e "$H/.local/bin/proton-drive"
out=$(at_prompt 'y\ny\n' "bash $KIT/install.sh")
check "says when a file does not run here" has "$out" "does not run"
check "then offers the next, and installs it" cmp "$H/Downloads/proton-drive" "$H/.local/bin/proton-drive"
