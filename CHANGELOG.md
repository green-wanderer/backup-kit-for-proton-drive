# Changelog

## 2.3.2 (2026-12-23)

### When you upgrade

- Run `bash install.sh` from the new version.
- **Upgrading from before 2.3.1, and you back up your home folder?** `~/Downloads` and `~/snap` may be
  missing from your backups. Then run `bpd-doctor` to see what is left out. To back them up, delete their
  `exclude =` lines in `~/.config/bpd-backup/sets/SET.conf`. The 2.3.1 notes below have the other steps.

### New

- `bpd-init` warns you if the folder is over 10 GB, because every backup uploads all of it.
- The README says who the kit is for, and what Proton asks about repeated uploads.

## 2.3.1 (2026-12-22)

2.3.0 was not released; everything in it is here.

### When you upgrade

- Run `bash install.sh` from the new version. The kit now lives in `~/.local/share/bpd-kit`, so you
  can delete the download. With a git clone, run it after every `git pull`.
- **If you back up your home folder, check what is left out:** run `bpd-doctor`. Earlier versions of
  `bpd-init` left out `~/Downloads` and `~/snap` without telling you. `~/snap` holds the settings
  and data of apps installed as snaps. To back them up, delete their `exclude =` lines in
  `~/.config/bpd-backup/sets/SET.conf`.
- Your next backup may be smaller, and you may get the new "much smaller" warning once. This happens
  if an `exclude =` line was ignored before, or if the backup contained the archives of your other
  sets. Those are now left out.
- If other people use this computer, run `chmod -R go= ~/backups`. New backups are readable only
  by you; older ones keep their permissions.
- Interrupted test restores from earlier versions may still take up space. Delete what you do not
  need in `~/.cache/bpd-backup/drill`.

### New

- A backup less than half its normal size warns you, and no old copies are removed until you check.
  If it is right, run `bpd-backup --accept SET`, or set `may_shrink = yes` for that set.
- A file that cannot be read no longer stops the backup. The rest is backed up and marked `PARTIAL`,
  and the warning names the file. No old copies are removed from Drive until you settle it.
- `bpd-init` lists what a home backup can leave out, such as caches and the trash, and asks first.
- `bpd-init` can be run again after an interruption, and asks for your saved key on a reinstalled computer.
- `bpd-doctor` lists what each backup leaves out.
- On a new computer, `bpd-restore` with no name lists your backups on Drive. A wrong `--only` path tells you the right one.
- If you see backup warnings when you open a terminal, you are now also warned if the kit goes missing.
  `install.sh` offers to update the line in `~/.bashrc` or `~/.zshrc`.
- `install.sh --uninstall` offers to turn off the timers, and removes the Dolphin menu (KDE).

### Changed

- Uploads and downloads may take 24 hours, up from 3 and 4. If you edited the timer's service,
  `bpd-doctor` tells you what to change.
- `install.sh` shows the CLI's SHA-512 and asks before running it, and asks before changing your PATH.
- Closing the terminal or pressing Ctrl-C stops the upload.
- When a backup fails because the disk is full, the warning says so.
- A backup started by the timer waits about a minute for the network.
- A set with both `only_on_change = yes` and `exclude =` makes one extra backup after you upgrade.

### Fixed

- `scratch = yes` could delete the backup it had just made if `local` was inside `source`. That is now refused.
- `bpd-restore --only Documents` also restored every other folder called `Documents`.
- `bpd-send` and the Dolphin menu called an edited file "confirmed" when Drive had kept the old version.
  To replace files, set `send_conflict = replace` in `settings.conf`.
- `exclude = ~/Videos` and `exclude = ./Videos/` were ignored.
- `keep = 010` kept 8 copies, not 10.
- Interrupted backups, mirror copies and test restores left large hidden files behind. The next run removes them.
- `only_on_change = yes` made a new backup when only something left out had changed.
- `forbid =` with `mode = file` let through a file it could not read. It now stops the backup.
- An upload that had arrived but was not confirmed was sent again.
- A test restore failed if a file name contained a line break.
- Relative paths for `source`, `local` or a key are now an error, as is an `exclude =` path outside the source.

## 2.2.1 (2026-12-19)

- A "last backup FAILED" warning now clears after the next good run, even if none of your
  files had changed.
- An upload still waiting when a backup fails is no longer forgotten; the next good run
  finishes it.

## 2.2.0 (2026-11-18)

- New `keep_mirror = N` (or `default_keep_mirror` for all sets): keep only the newest N
  archives on the mirror disk. Unset, the mirror follows `keep` as before.
- The mirror's `.trash` no longer grows until the disk is full; it keeps only the last prune's.
- A failed mirror copy now says why, such as "No space left on device".

## 2.1.3 (2026-11-06)

- The README is now a short start page, and the full reference moved to `docs/manual.md`.
  Nothing changes in how the kit works. If your set's config says every key is in the
  README, look in the manual instead.

## 2.1.2 (2026-10-27)

- Nothing changes in how the kit works. The automatic code check (the README badge) now
  runs on every update.

## 2.1.1 (2026-10-27)

- Nothing changes in how the kit works. The code is now checked automatically for common
  scripting mistakes on every update (the badge at the top of the README).

## 2.1.0 (2026-10-26)

- `flock` is required: `bpd-backup` refuses to run without it (a failed status and a
  notification), and `bpd-doctor` and `install.sh` report it as a FIX. It was optional, and
  missing it silently dropped the lock that stops two runs of one set overlapping.
- CHANGELOG: 2.0.0's upgrade note now includes the mirror marker step, as its release notes did.

## 2.0.0 (2026-10-26)

- Renamed: the repo is now `backup-kit-for-proton-drive` (the old URL redirects), and every
  command `pd-X` is now `bpd-X`. Config, state and cache move from `pd-backup` to `bpd-backup`
  under `~/.config`, `~/.local/state` and `~/.cache`; `BPD_CONF_DIR` replaces `PD_CONF_DIR`.
  Upgrading: `bash install.sh --uninstall` from 1.x, move those three folders, rename a mirror
  drive's `.pd-mirror` marker to `.bpd-mirror`, then install.
- `bpd-init` warns when a new set's Drive folder already has backups (another computer?).
- README: two computers need their own set names.

## 1.0.1 (2026-10-25)

- README: states that this is an unofficial project, not affiliated with Proton, and
  how it was tested; notes that only the newest archive is pushed after a logout.
- `pd-drill` works with older `mawk` (Debian 12 and others), which lacks `{5}` in regexes.
- `pd-init` and the example home set leave out the CLI's saved login.

## 1.0.0 (2026-10-25)

- `install.sh`, `pd-init` (guided setup), `pd-doctor` (what is missing and how to fix it),
  `pd-restore` (files back into a new folder; never overwrites).
- `drive =` defaults to `drive_root/backups/SET`.
- Any set's private key inside a source is left out of the archive automatically.
- A paused push names the actual cause (CLI missing, `jq` missing, logged out);
  a failed upload shows the CLI's last line (a full Drive, say).
- `drill_pick = oldest|newest` (setting and per set); `pd-drill --oldest` beside `--newest`.
- `notifications = no` turns off desktop notifications.
- `install.sh` finds and installs the downloaded CLI (anywhere in home, or a given path).
- `pd-drill`: works with Kubuntu 26.04's stock coreutils; failures name the failing layer.
- `pd-init`: retries the check after login, offers to show the key, stops on a failed drill.
- `pd-doctor` reports the backups' health too (`pd-check`'s warnings).
- Example units for `pd-check --notify` and `pd-mirror`.
