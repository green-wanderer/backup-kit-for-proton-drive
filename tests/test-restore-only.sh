# bpd-restore --only takes the path it was given, not every folder of that name.
# shellcheck shell=bash source=lib.sh
source "$TESTS/lib.sh"
mkdir -p "$H/data/Documents/taxes" "$H/data/old/Documents" "$H/raw/Documents" "$H/raw/old/Documents"
echo a >"$H/data/Documents/taxes/a"; echo b >"$H/data/old/Documents/b"
echo a >"$H/raw/Documents/a"; echo b >"$H/raw/old/Documents/b"
printf 'source = ~/data\npush = no\n' >"$CONF/sets/data.conf"
in_home "bpd-backup data" >/dev/null
check "a folder comes back" in_home "bpd-restore data --only Documents --into r1"
check "with what is inside it" test -f "$H/r1/Documents/taxes/a"
refute "without a same-named folder deeper down" test -e "$H/r1/old"
check "./ and a trailing / are fine" in_home "bpd-restore data --only ./Documents/taxes/ --into r2 && test -f r2/Documents/taxes/a"
check "a missing path is an error that says why" has "$(in_home 'bpd-restore data --only taxes --into r3' 2>&1)" "takes the whole path"
# an archive made elsewhere, without the leading ./
mkdir "$H/in"; tar -C "$H/raw" -czf "$H/in/x.tar.gz" Documents old
printf 'source = ~/in\nmode = file\nmatch = *.tar.gz\npush = no\n' >"$CONF/sets/made.conf"
in_home "bpd-backup made" >/dev/null
check "works on an archive made elsewhere" in_home "bpd-restore made --only Documents --into r4 && test -f r4/Documents/a && test ! -e r4/old"
