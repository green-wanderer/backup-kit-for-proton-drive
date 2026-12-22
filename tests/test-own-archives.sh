# The kit never backs up its own archives, whichever set made them.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
names() { tar --zstd -tf "$1"; }

mkdir -p "$H/Documents" "$H/books" "$H/my [stuff]"
echo a >"$H/Documents/a"; echo b >"$H/books/b"; echo c >"$H/my [stuff]/c"
printf 'source = ~\n' >"$CONF/sets/home.conf"
printf 'source = ~/books\n' >"$CONF/sets/library.conf"
# This one keeps its archives in a folder of the user's own, with brackets in its name.
printf 'source = ~/books\nlocal = ~/my [stuff]\n' >"$CONF/sets/odd.conf"
in_home "bpd-backup library; bpd-backup odd" >/dev/null
printf x >"$H/backups/library/.partial-library_2020-01-01_000000.tar.zst"
printf x >"$H/backups/library/note.txt"
out=$(in_home "bpd-backup home; sleep 1; echo z >z; bpd-backup home")
idx=$(names "$(newest_archive home)")
refute "another set's archives stay out" grep -qE '/\.?(partial-)?library_2' <<<"$idx"
refute "wherever that set keeps them" has "$idx" "/odd_2"
refute "and so do this set's own" has "$idx" "/home_2"
check "the user's files beside them are backed up" has "$idx" "./my [stuff]/c"
check "even inside a backup folder" has "$idx" "./backups/library/note.txt"
check "the log says whose archives were left out" grep -q "archives of other sets.*library.*odd" <<<"$out"

# The estimate must not count them either.
head -c 9M /dev/urandom >"$H/backups/library/library_2020-01-02_000000.tar.zst"
head -c 2M /dev/urandom >"$H/Documents/a"
est=$(at_prompt '~\n\nn\n' "bpd-init all" | grep -oE 'About [0-9.]+[KMG]? ' | tr -dc '0-9.KMG')
check "init: the estimate leaves them out (about 2M, got $est)" grep -qE '^2(\.[0-9])?M$' <<<"$est"
