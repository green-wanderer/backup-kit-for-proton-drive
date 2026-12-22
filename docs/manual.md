# Manual

Every setting, and what the [README](../README.md) leaves out. `bpd-init` sets up a normal
backup without any of it.

- [Commands](#commands)
- [Installing and upgrading](#installing-and-upgrading)
- [Sets](#sets)
- [Settings](#settings)
- [Space on Drive](#space-on-drive)
- [Scheduling](#scheduling)
- [The mirror](#the-mirror)
- [Warnings, and what to do](#warnings-and-what-to-do)
- [Details](#details)
- [The Dolphin menu (KDE)](#the-dolphin-menu-kde)
- [For your own scripts](#for-your-own-scripts)

## Commands

These come on top of the README's everyday ones. Each answers `-h` with its full options.

| Command | What it does |
|---|---|
| `bpd-drill SET` | tests a restore; `bpd-check` reminds you when one is due |
| `bpd-session` | logs in to Proton Drive again and lists uploads waiting on it |
| `bpd-backup --push-only SET` | finishes a waiting upload now, without a new backup |
| `bpd-backup --accept SET` | says that a much smaller backup is right ([warnings](#warnings-and-what-to-do)) |
| `bpd-prune SET` | removes old backups on Drive; `--dry-run` shows every decision |
| `bpd-mirror` | copies backups to a second disk ([the mirror](#the-mirror)) |
| `bpd-send`, `bpd-send-menu` | send files to a Drive folder; used by the [Dolphin menu](#the-dolphin-menu-kde) |

## Installing and upgrading

The kit needs Linux with systemd, and these, which `install.sh` checks for:

- bash 4+, GNU tar, `zstd`, `jq`, `age`, `flock`
- `proton-drive` (the CLI), tested with 0.9.0
- optional: `notify-send`, for desktop notifications
- optional, KDE only: Dolphin and `kdialog`, for the right-click menu

`install.sh` copies the kit into `~/.local/share/bpd-kit` and links its commands into
`~/.local/bin`. Paths in this manual are relative to that folder.

- **Upgrade the kit:** download the new version and run its `bash install.sh`. With a git clone,
  run it after each `git pull`.
- **Upgrade the CLI:** download the new version and run `bash install.sh /path/to/proton-drive`.
  It shows the file's SHA-512 to compare with Proton's page.
- **Remove the kit:** `bash ~/.local/share/bpd-kit/install.sh --uninstall`. Your config and
  backups stay.

## Sets

A set is one folder backed up on its own schedule, described by one file:
`~/.config/bpd-backup/sets/SET.conf`. `bpd-init` writes it; edit it to change anything.
These examples cover the other kinds of set:

| Example | Shows |
|---|---|
| [`home.conf`](../examples/sets/home.conf) | a folder, encrypted, with `exclude =`, `forbid =` and `require =` |
| [`phone.conf`](../examples/sets/phone.conf) | `before =` filling the source over adb, exiting 3 when no phone is attached |
| [`server.conf`](../examples/sets/server.conf) | `mode = file`: takes an archive a server already made, as is |
| [`postgres.conf`](../examples/sets/postgres.conf) | a database dumped into a folder first |
| [`library.conf`](../examples/sets/library.conf) | a big folder that rarely changes: `only_on_change`, `mirror =` to a second disk |

| Key | Meaning |
|---|---|
| `source` | the folder to archive, or (with `mode = file`) where the finished archive appears. The only required key |
| `exclude` | a folder, file or tar `--exclude` pattern to leave out; repeatable. `./Videos` or `~/Videos` is that one folder, `Videos` every one of that name |
| `drive` | the Drive folder; default `drive_root/backups/SET` |
| `local` | where local archives are kept; default `local_root/SET` |
| `recipients`, `identity` | the age public key to encrypt with, and the private key that drills and restores decrypt with. Leave both out for no encryption of your own |
| `keep` | retention on Drive: copies per day, week, month, year (default `7 4 6 1`) |
| `keep_local` | local copies to keep (default 3) |
| `keep_mirror` | copies to keep on the mirror, newest first; 0 = use `keep` there too (default: `default_keep_mirror`, 0) |
| `stale_days` | `bpd-check` warns after this many days without a run; 0 = never (for sets you run by hand) |
| `drill_days` | days between test restores; 0 = never remind (default: the setting) |
| `drill_pick` | which archive a test restore takes: `oldest` or `newest` (default: the setting) |
| `require`, `forbid` | text that must, or must not, appear in a path inside the archive; repeatable. A `forbid` match stops the upload |
| `before` | a command run first, with `BPD_SET`, `BPD_SOURCE`, `BPD_LOCAL`, `BPD_STATE`, `BPD_PID` set. Exit 3: nothing to do, nothing recorded, though an upload still owed is retried. Exit 4: incomplete, archived as `PARTIAL`, and no old copies are removed from Drive |
| `scratch` | `yes` when `source` is only a staging folder for `before =`; emptied after every run. Refused if your home folder, the local backups or a key is inside it |
| `check` | a command `bpd-drill` runs inside the fully restored archive; exit 0 passes |
| `mode`, `match` | `mode = file` takes the newest file matching `match =` as the archive |
| `only_on_change` | `yes` skips runs where nothing changed. Always on for `mode = file` |
| `may_shrink` | `yes` for a folder you empty on purpose: a much smaller backup is normal, with no warning |
| `push` | `no` keeps the set off Drive (local and mirror only) |
| `mirror` | a folder on a second disk for `bpd-mirror` |

To encrypt a set you write by hand, make a key and name both files in it. Keep a copy of the
`.key` file off this computer. Sets can share one key.

```sh
cd ~/.config/bpd-backup
(umask 077; age-keygen -o SET.key) && age-keygen -y SET.key > SET.pub
```

```ini
recipients = ~/.config/bpd-backup/SET.pub
identity   = ~/.config/bpd-backup/SET.key
```

Backups already made stay as they are. A set with `only_on_change` makes no new one until something
changes, so run `bpd-backup --force SET` once.

Some things are always left out: every set's own archives, and any set's `identity =` key that is
inside the source.

## Settings

`~/.config/bpd-backup/settings.conf` is optional, and so is every line in it.
[`examples/settings.conf`](../examples/settings.conf) lists
them all with their defaults. The ones you are most likely to change:

- `notifications = no` turns off desktop notifications. `bpd-check` still prints in the terminal.
- `drill_days = 30`: how often `bpd-check` asks for a test restore; 0 never asks.
- `drill_pick = oldest`: which archive a test restore takes, `oldest` or `newest`.
- `drive_root` if your Drive files are not under `/my-files`.
- `push_timeout = 24h`: how long one upload may take, about 100 GB at 10 Mbit/s. After raising
  it, run `bpd-doctor`: it tells you if the timer's own limit (36 hours) is now too short.
  `download_timeout` is the same for restores and test restores.

A set's own `drill_days` or `drill_pick` line overrides the setting for that set.

## Space on Drive

Each archive is a full copy. With the default `keep = 7 4 6 1`, a set can hold up
to 18 copies. `bpd-init` shows the estimate and offers a lighter `3 2 1 0` (up to 6).

Removed archives go to the Drive trash and count against your quota until you empty it
with `proton-drive filesystem empty-trash`, which empties it for your whole account.

## Scheduling

`bpd-init` sets each backup to run daily. To change that, for example to weekly, run
`systemctl --user edit bpd-backup@home.timer` and add:

```ini
[Timer]
OnCalendar=
OnCalendar=weekly
```

The empty line clears the daily schedule. Then set `stale_days` in that set's config to
a little longer than the gap (8 for weekly), or `bpd-check` warns after 2 days.

To turn on the timers by hand:

```sh
cp examples/systemd/* ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now bpd-backup@home.timer   # one per set
systemctl --user enable --now bpd-check.timer         # daily notification
systemctl --user enable --now bpd-mirror.timer        # only if you use mirror =
```

## The mirror

`bpd-mirror` copies the archives of every set with a `mirror =` line to a second disk and checks
each copy. The set's `keep` applies there too, or `keep_mirror = N` keeps only the newest N.

Mark the disk once, while it is mounted. Without the mark, nothing is written to it:

```sh
bpd-mirror --init /mnt/backup-disk
```

When the disk is not mounted, its sets are skipped. Archives removed by the last prune stay in
`.trash` in the mirror folder until the next one. `bpd-drill --mirror SET` and
`bpd-restore SET --mirror` use the mirror copy.

## Warnings, and what to do

- **Much smaller than before.** The backup is less than half its normal size. It is kept and
  uploaded, but no old copies are removed anywhere. If files are missing, restore them from an
  older copy. If it is right, run `bpd-backup --accept SET`, or set `may_shrink = yes` if it
  happens often. Backups that were under 1 MB are not checked.
- **`PARTIAL`.** Some files could not be read, often ones left by a program run with `sudo`.
  Everything else is backed up. Make them readable, or leave them out with the `exclude =` line
  the warning gives. Until then, no old copies are removed from Drive, so it fills up.
- **The source is empty.** Nothing is backed up. Check that the drive is mounted.
- **Over the cap.** `bpd-prune` stops if one run would remove more than `prune_max` backups
  (30). The warning gives the command to check them, and the one to go ahead.
- **Not on Drive.** The backup is on this computer only. Usually the login expired: run
  `bpd-session`. Only the newest backup is uploaded afterwards.
- **A box asks for a wallet or keyring password.** Your Proton login is stored there. If you log in
  to the computer automatically, the box comes back after every restart, and uploads wait for it.

## Details

- **Several backups in one day.** Drive keeps only the newest of each day.
- **Two computers?** Give each its own set names. Two that share a Drive folder remove each
  other's backups.
- **What a test restore does.** It downloads one archive, reads it whole with your key, checks
  `require =` and `forbid =`, and restores a few random files. `--oldest` or `--newest` picks the
  archive for one run; `--local` or `--mirror` tests that copy instead of Drive.
- **Databases.** Dump into a folder first, with `before =` or an `ExecStartPre=` drop-in
  (see `examples/systemd/bpd-backup@.service` and `examples/sets/postgres.conf`).
- **What is not kept.** File permissions and times are; access control lists (ACLs) and
  extended attributes are not.

## The Dolphin menu (KDE)

Right-clicking files in Dolphin gives you "Send to Proton Drive", with your Drive folders
as nested menus, plus "Get from Proton Drive…". A file that is already on Drive is not replaced
unless you set `send_conflict = replace`. "Get" never overwrites a local file.

```sh
cd kde/bpd-send-kio
cmake -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build
sudo cmake --install build
kbuildsycoca6
bpd-send-menu
```

Build dependencies (Debian/Ubuntu): `cmake extra-cmake-modules qt6-base-dev
libkf6kio-dev libkf6coreaddons-dev`. Restart Dolphin afterwards. Rebuild after a major
KDE Frameworks upgrade. Without the plugin, `bpd-send-menu` writes a plain service
menu: the same actions, with the folders as one flat list.

`bpd-send-menu` caches your folder list. Run it again when your folders change, or use
"Refresh folder list" in the menu.

## For your own scripts

- `bpd-session --check` exits 0 when Drive answers, 1 when not.
- `BPD_CONF_DIR` moves the config away from `~/.config/bpd-backup`.
- `~/.local/state/bpd-backup/SET.status` holds the last run, as `key=value` lines:

  ```
  local=OK          # OK, PARTIAL or FAIL
  push=OK           # OK, PENDING (not on Drive), UNKNOWN (Drive didn't answer) or OFF
  time=1761364800
  archive=home_2026-10-25_030000.tar.zst.age
  message=pushed and verified
  ```
