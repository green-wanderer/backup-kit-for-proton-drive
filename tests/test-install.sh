# install.sh copies the kit somewhere permanent, upgrades it, and uninstalls it.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
rm "$STUB/proton-drive"    # not installed yet
DEST="$H/.local/share/bpd-kit" BIN="$H/.local/bin" DL="$H/Downloads/kit"
mkdir -p "$H/Downloads" "$BIN"; mv "$KIT" "$DL"
in_kit() { in_home "PATH=\$HOME/.local/bin:\$PATH; $1"; }

# An older install: links into the unzipped folder, the old startup line, a Dolphin menu.
for f in "$DL"/bin/bpd-*; do ln -s "$f" "$BIN/"; done
printf '\ncommand -v bpd-check >/dev/null && bpd-check\n' >"$H/.bashrc"
mkdir -p "$H/.cache/bpd-backup" "$H/.local/share/kio/servicemenus"
printf 'R\t/my-files\nX\t%s\n' "$DL/bin/bpd-send" >"$H/.cache/bpd-backup/menu.tsv"
printf 'Exec="%s" --pick %%F\n' "$DL/bin/bpd-send" >"$H/.local/share/kio/servicemenus/bpd-send.desktop"
echo mine >"$BIN/bpd-mirror.mine"

out=$(at_prompt 'n\ny\n' "bash $DL/install.sh")
check "asks before touching the PATH line" has "$out" "Add ~/.local/bin to your PATH"
refute "and does not when told no" grep -q 'export PATH' "$H/.bashrc"
check "commands point at the permanent copy" test "$(readlink -f "$BIN/bpd-check")" = "$DEST/bin/bpd-check"
rm -rf -- "${DL:?}.gone"; mv "$DL" "$DL.gone"
check "deleting the unzipped folder breaks nothing" in_kit "bpd-check"
check "the Dolphin menu points at the permanent copy" grep -qF "$DEST/bin/bpd-send" "$H/.cache/bpd-backup/menu.tsv"
check "and so does the flat menu" grep -qF "$DEST/bin/bpd-send" "$H/.local/share/kio/servicemenus/bpd-send.desktop"
mv "$BIN/bpd-check" "$ROOT/aside"
check "a new terminal says when the kit is gone" has "$(in_home '. ~/.bashrc')" "bpd-check is missing"
mv "$ROOT/aside" "$BIN/bpd-check"

# Upgrade: files the new version dropped go too
mv "$DL.gone" "$DL"; echo 9.9.9 >"$DL/VERSION"; rm "$DL/bin/bpd-send-menu"
at_prompt 'n\n' "bash $DL/install.sh" >/dev/null
check "an upgrade replaces the old copy" grep -qx 9.9.9 "$DEST/VERSION"
refute "a dropped command loses its link" test -L "$BIN/bpd-send-menu"
check "running the permanent copy's installer works" has "$(at_prompt 'n\n' "bash $DEST/install.sh")" "Tools:"
check "and leaves the kit in place" test -x "$DEST/bin/bpd-backup"

# Someone else's folder is never replaced
mv "$DEST" "$ROOT/kitcopy"; mkdir "$DEST"; echo precious >"$DEST/file"
refute "a folder that is not the kit stops the install" in_home "bash $DL/install.sh </dev/null"
check "and is left alone" grep -q precious "$DEST/file"
rm -r "$DEST"; mv "$ROOT/kitcopy" "$DEST"

# The last line must be something that works in this very terminal
printf '#!/bin/sh\nexit 0\n' >"$STUB/proton-drive"; chmod +x "$STUB/proton-drive"
check "not on the PATH: the next step is a full path" has "$(at_prompt 'n\n' "bash $DEST/install.sh")" "Next: $BIN/bpd-init"
check "added to it: the next step is a new terminal" has "$(at_prompt 'y\n' "bash $DEST/install.sh")" "Next: open a new terminal"

U="$H/.config/systemd/user"; mkdir -p "$U/timers.target.wants"
: >"$U/bpd-check.timer"; ln -s ../bpd-check.timer "$U/timers.target.wants/"; ln -s x "$U/timers.target.wants/bpd-backup@home.timer"
printf '#!/bin/sh\necho "$@" >>"%s"\n' "$ROOT/systemctl" >"$STUB/systemctl"
printf 'alias mine=1\n# bpd-kit: backup warnings, silent when all is well\n%s\n' "$(cat "$DL/lib/startup-line")" >"$H/.bashrc"
cp -r "$DEST" "$ROOT/again"
out=$(in_home "bash $DL/install.sh --uninstall </dev/null")
refute "uninstall, not answered, turns nothing off" grep -q disable "$ROOT/systemctl"
check "but names each timer" has "$out" "disable --now bpd-backup@home.timer bpd-check.timer"
cp -r "$ROOT/again" "$DEST"
at_prompt 'y\ny\n' "bash $DEST/install.sh --uninstall" >/dev/null
check "told yes, it turns them off" grep -q "disable --now bpd-backup@home.timer bpd-check.timer" "$ROOT/systemctl"
check "and takes only its own lines out of .bashrc" test "$(cat "$H/.bashrc")" = "alias mine=1"
refute "uninstall removes the commands, run from either folder" compgen -G "$BIN/bpd-*[a-z]" -X '*.mine'
check "it keeps files that are not ours" test -f "$BIN/bpd-mirror.mine"
refute "it removes the permanent copy" test -e "$DEST"
refute "it removes the Dolphin menu" test -e "$H/.local/share/kio/servicemenus/bpd-send.desktop"
check "it keeps the config" test -d "$CONF"
