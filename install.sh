#!/usr/bin/env bash
# install.sh - copy bpd-kit into your home folder, put its commands on your PATH,
# then check what else is needed. Run it again from a newer download to upgrade.
#
# Usage: bash install.sh [CLI]         install into ~/.local/share/bpd-kit
#        bash install.sh --uninstall   remove the kit (config and backups stay)
#
# CLI is the downloaded proton-drive file; without it, your home folder is searched.
# Nothing found is run or installed until you say yes to it.
#
# Next step after this: bpd-init

[[ $1 == -h || $1 == --help ]] && { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0; }
KIT=$(dirname "$(readlink -f "$0")")
BIN="$HOME/.local/bin"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/bpd-kit"
CLI_PAGE=https://proton.me/download/drive/cli/index.html

die() { echo "install.sh: $*" >&2; exit 2; }
yes_no() { # PROMPT -> 0 for yes, which is Enter too; no answer at all (no terminal) is a no
    local r
    read -rp "$1 [Y/n] " r || { echo; return 1; }
    [[ ${r:-y} == [yY]* ]]
}
is_kit() { [[ -x $1/bin/bpd-backup || -f $1/bin/bpd-backup ]] && [[ -f $1/lib/common.sh && -f $1/VERSION ]]; }

# What bpd-init adds to ~/.bashrc or ~/.zshrc; before 2.3.0 it said nothing when the kit had gone.
quiet='command -v bpd-check >/dev/null && bpd-check'
loud=$(<"$KIT/lib/startup-line")

if [[ $1 == --uninstall ]]; then
    # A link is the kit's if it leads into either copy, or into a folder that is gone.
    for l in "$BIN"/bpd-*; do
        [[ -L $l ]] || continue
        to=$(readlink -m "$l")
        [[ $to == "$DEST"/bin/* || $to == "$KIT"/bin/* || ( $to == */bin/"${l##*/}" && ! -e $to ) ]] &&
            rm -f -- "$l" && echo "removed $l"
    done
    # The Dolphin menu would point at nothing. Its paths are in the settings, as below.
    # shellcheck disable=SC2034  # PROG is read by common.sh
    { read -r cache; read -r menu; } < <(PROG=install.sh; source "$KIT/lib/common.sh" 2>/dev/null; printf '%s\n' "$CACHE_DIR" "$MENU_FILE")
    for f in "$cache/menu.tsv" "$menu"; do
        [[ -f $f ]] && rm -f -- "$f" && echo "removed $f"
    done
    is_kit "$DEST" && rm -rf -- "${DEST:?}" && echo "removed $DEST"
    units="$HOME/.config/systemd/user"
    # Named one by one: systemctl disable takes no wildcards.
    mapfile -t timers < <(cd "$units/timers.target.wants" 2>/dev/null && compgen -G 'bpd-*.timer' | sort)
    if (( ${#timers[@]} )); then
        if yes_no "Turn off the backup timers too? They fail without the kit."; then
            systemctl --user disable --now "${timers[@]}" 2>/dev/null
        else
            echo "The timers are still on. To turn them off: systemctl --user disable --now ${timers[*]}"
        fi
    fi
    compgen -G "$units/bpd-*" >/dev/null &&
        echo "The timer files are still in $units. To delete them: rm -r $units/bpd-*"
    for rc in ~/.bashrc ~/.zshrc; do
        grep -qs 'bpd-check' "$rc" || continue
        if yes_no "Remove the bpd-check line from $rc?"; then
            # Through a copy, not sed -i: that would replace a link with a file.
            text=$(grep -vxF -e '# bpd-kit: backup warnings, silent when all is well' \
                -e "$quiet" -e "$loud" "$rc") && printf '%s\n' "$text" >"$rc"
        fi
        grep -q 'bpd-check' "$rc" && echo "$rc still mentions bpd-check; delete those lines."
    done
    echo "Config (~/.config/bpd-backup) and backups (~/backups, Proton Drive) are untouched."
    exit 0
fi
CLI_FILE=""
if [[ -n $1 ]]; then
    [[ -f $1 ]] || { echo "no such file: $1 (try -h)" >&2; exit 2; }
    CLI_FILE=$(readlink -f -- "$1")
fi

# Copy the kit somewhere it can stay, so deleting the download breaks nothing.
# The new copy is made beside the old one and swapped in whole.
if [[ $KIT != "$(readlink -m "$DEST")" ]]; then
    [[ ! -e $DEST ]] || is_kit "$DEST" || die "$DEST is there but is not the kit; move it away first"
    mkdir -p "${DEST%/*}" || die "cannot create ${DEST%/*}"
    new=$(mktemp -d "$DEST.new.XXXXXX") || die "cannot write to ${DEST%/*}"
    trap 'rm -rf -- "${new:?}"' EXIT
    for p in bin lib examples docs kde install.sh VERSION README.md CHANGELOG.md LICENSE; do
        [[ -e $KIT/$p ]] || continue
        cp -r -- "$KIT/$p" "$new/" || die "cannot copy the kit to $DEST"
    done
    is_kit "$new" || die "$KIT is not a complete copy of the kit; download it again"
    chmod 755 "$new"
    if [[ -e $DEST ]]; then
        rm -rf -- "${DEST:?}.old"
        mv -- "$DEST" "$DEST.old" || die "cannot replace $DEST"
    fi
    mv -T -- "$new" "$DEST" || { mv -- "$DEST.old" "$DEST"; die "cannot put the kit in $DEST"; }
    rm -rf -- "${DEST:?}.old"
    echo "Copied the kit to $DEST. You can delete $KIT."
fi

chmod +x "$DEST"/bin/bpd-*    # an unzip can drop the execute bit
mkdir -p "$BIN"
for f in "$DEST"/bin/bpd-*; do
    l="$BIN/${f##*/}"
    if [[ -e $l && ! -L $l ]]; then
        echo "skipped $l: a file that is not a link is already there" >&2
        continue
    fi
    ln -sfn "$f" "$l"
done
for l in "$BIN"/bpd-*; do    # commands this version no longer has
    [[ -L $l && ! -e $l && $(readlink "$l") == "$DEST"/bin/* ]] && rm -f -- "$l"
done
echo "Linked the bpd-* commands into $BIN"

# The Dolphin menu remembers where bpd-send was. Read its paths from the settings,
# in a subshell: a broken settings file must not stop an install.
# shellcheck disable=SC2034  # PROG is read by common.sh
{ read -r cache; read -r menu; } < <(PROG=install.sh; source "$DEST/lib/common.sh" 2>/dev/null; printf '%s\n' "$CACHE_DIR" "$MENU_FILE")
old=$(sed -n 's/^X\t//p' "$cache/menu.tsv" 2>/dev/null)
if [[ -n $old && $old != "$DEST/bin/bpd-send" ]]; then
    for f in "$cache/menu.tsv" "$menu"; do
        [[ -f $f ]] || continue
        text=$(<"$f"); printf '%s\n' "${text//"$old"/"$DEST/bin/bpd-send"}" >"$f"
    done
    echo "Pointed the Dolphin menu at the new copy"
fi

rc="" NEW_TERMINAL=0 BY_PATH=""
case ${SHELL##*/} in zsh) rc=~/.zshrc ;; bash) rc=~/.bashrc ;; esac
case ":$PATH:" in
    *":$BIN:"*) ;;
    *)  NEW_TERMINAL=1
        # shellcheck disable=SC2016  # $HOME and $PATH must reach the rc file unexpanded
        line='export PATH="$HOME/.local/bin:$PATH"'
        if [[ -n $rc ]] && grep -qsiE 'path.*\.local/bin' "$rc"; then
            echo "Open a new terminal for the bpd-* commands to be found."
        elif [[ -n $rc ]] && yes_no "Add ~/.local/bin to your PATH in $rc, so the commands are found?"; then
            printf '\n# bpd-kit: commands in ~/.local/bin\n%s\n' "$line" >>"$rc"
            echo "Added. Open a new terminal for the bpd-* commands to be found."
        else
            NEW_TERMINAL=0 BY_PATH=1
            echo "$BIN is not on your PATH. Until it is, type $BIN/bpd-init and so on, or add:"
            echo "  $line"
        fi
        export PATH="$BIN:$PATH" ;;
esac

if [[ -n $rc ]] && grep -qsxF "$quiet" "$rc" &&
   yes_no "Update the bpd-check line in $rc, so it warns you if the kit goes missing?"; then
    text=$(<"$rc"); printf '%s\n' "${text//"$quiet"/"$loud"}" >"$rc"
fi

# The service bpd-init copied for the timers does not follow the kit by itself.
# shellcheck disable=SC2034  # PROG is read by common.sh
(
    PROG=install.sh; source "$DEST/lib/common.sh" 2>/dev/null
    update_service "$DEST/examples/systemd/bpd-backup@.service" &&
        echo "Updated $SERVICE: a backup may now take up to 36 hours"
    for s in $(list_sets); do load_set "$s" && service_problem "$s"; done
)

# The Proton Drive CLI is one file, downloaded from Proton's page. Find it and install it.
case $(uname -m) in
    x86_64)  ARCH=linux-x64 ;;
    aarch64) ARCH=linux-arm64 ;;
    *)       ARCH="linux for $(uname -m)" ;;
esac
if [[ -n $CLI_FILE ]] || ! command -v proton-drive >/dev/null; then
    # The given file, or any match in home a few folders deep (Downloads, Documents,
    # Desktop...), hidden folders skipped, newest first.
    if [[ -n $CLI_FILE ]]; then
        cands=("$CLI_FILE")
    else
        mapfile -t cands < <(find "$HOME" "$KIT" -maxdepth 3 -name '.*' -prune -o -type f \
            -name 'proton-drive*' ! -name '*.zip' ! -name '*.exe' -printf '%T@\t%p\n' 2>/dev/null |
            sort -rn | cut -f2- | awk '!seen[$0]++')
    fi
    # Nothing is run before the yes, not even --version: this is a file found by its
    # name. The copy that was hashed is the copy that gets installed.
    tmp="$BIN/.proton-drive.new" offered=0 installed=0
    for c in "${cands[@]}"; do
        # Only a real Linux program: bash would run a text file as a script.
        [[ $(head -c 4 -- "$c" 2>/dev/null | od -An -tx1 | tr -d ' ') == 7f454c46 ]] || continue
        install -m 600 -- "$c" "$tmp" || continue
        offered=1
        echo
        echo "Found what looks like the Proton Drive CLI:"
        echo "  file:    $c"
        echo "  SHA-512: $(sha512sum <"$tmp" | cut -d' ' -f1)"
        echo "Compare that with the $ARCH line on $CLI_PAGE"
        yes_no "Is it the same, and shall I install it?" || continue
        chmod 755 "$tmp"
        if "$tmp" --version >/dev/null 2>&1; then
            mv -f -- "$tmp" "$BIN/proton-drive" && echo "Installed it as $BIN/proton-drive" && installed=1
            break
        fi
        echo "That file does not run on this computer; it needs the $ARCH version."
    done
    rm -f -- "$tmp"
    if (( ! installed && ! offered )) && [[ -n $CLI_FILE ]]; then
        echo; echo "$CLI_FILE is not a Linux program. Download the $ARCH version from $CLI_PAGE"
    elif (( ! installed )); then
        echo
        echo "The Proton Drive CLI was not installed. Download the $ARCH version from"
        echo "  $CLI_PAGE"
        echo "then run bash install.sh again. It finds the file anywhere in your home folder,"
        echo "or give it the path: bash install.sh /path/to/proton-drive"
    fi
fi

echo
"$DEST/bin/bpd-doctor" --tools || { echo; echo "Fix what is marked FIX, then run bash $DEST/install.sh again."; exit 1; }
echo
if (( NEW_TERMINAL )); then echo "Next: open a new terminal, and type: bpd-init"
elif [[ -n $BY_PATH ]]; then echo "Next: $BIN/bpd-init"
else echo "Next: bpd-init"; fi
