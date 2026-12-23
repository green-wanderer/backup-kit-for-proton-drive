# backup-kit-for-proton-drive

[![shellcheck](https://github.com/green-wanderer/backup-kit-for-proton-drive/actions/workflows/shellcheck.yml/badge.svg)](https://github.com/green-wanderer/backup-kit-for-proton-drive/actions/workflows/shellcheck.yml)

Automatic, encrypted backups of a Linux folder to Proton Drive. It backs up every day,
keeps older copies, warns you when something is wrong, and lets you test that the backups restore.

## Is this for you?

For Linux users with a Proton Drive account who are OK typing a few commands.

- **Best for folders up to about 10 GB.** Every backup uploads a full copy. Proton asks people not to
  re-upload unchanged files, and may slow down accounts with heavy traffic.
- **It needs several times the folder's size on Drive**, because it keeps older copies.
- **Do not make it your only backup.** This is a young project, so keep another copy somewhere else.

**Unofficial.** Not made, endorsed or supported by Proton AG, who own the names
"Proton" and "Proton Drive".

**Written by AI.** An LLM coding agent wrote this code at my direction. I reviewed it and
run it every day on Kubuntu 26.04. Read it before you trust it with your data.

## Install

1. Download [the latest release](https://github.com/green-wanderer/backup-kit-for-proton-drive/releases/latest)
   (*Source code (zip)*) and unzip it.
2. Download the [Proton Drive CLI](https://proton.me/download/drive/cli/index.html)
   for Linux (`linux-x64` on most computers) and save it anywhere in your home folder.
3. Open a terminal in the unzipped folder, the one that holds `install.sh` (in most file managers:
   right-click inside it, *Open Terminal Here*), and run:

```sh
bash install.sh
```

4. Do what it says until it ends with `Next:`. Then run this, in a new terminal if it asks for one:

```sh
bpd-init
```

`bpd-init` asks a few questions, makes your first backup, tests a restore and turns on the
daily timer. If it is interrupted, run it again and it carries on.

**Keep a copy of your encryption key off this computer**, on a USB stick or in a password
manager. Without it, nobody can open an encrypted backup, including you.

## What you still need to do

- **Test a restore every 30 days:** run `bpd-drill SET`. You'll be reminded.
- **Empty the Drive trash now and then.** Old backups go there and still use your storage.
  `proton-drive filesystem empty-trash` empties it for your whole account.

## Everyday commands

`SET` is the name you gave the backup in `bpd-init`, such as `home`.

| Command | What it does |
|---|---|
| `bpd-check` | lists what needs attention; silent when all is well |
| `bpd-backup SET` | backs up now |
| `bpd-restore SET` | restores the newest backup into a new folder |
| `bpd-doctor` | checks the whole setup when something seems wrong |

Add `-h` to any command to see its help.

## Getting files back

`bpd-restore` writes into a new folder and never overwrites anything. Copy back
what you need afterwards.

```sh
bpd-restore home --list                       # see your backups
bpd-restore home                              # newest backup, into ./home-restore-DATE
bpd-restore home --only Documents/taxes       # one folder or file
bpd-restore home 2026-10-01 --into ~/old      # the backup from that day
```

### If this computer is lost, broken or wiped

On any Linux computer:

1. Install the CLI and the kit, as above, but do not run `bpd-init` yet.
2. Run `bpd-session` to log in.
3. Restore with the copy of your key. If you forgot the backup's name, `bpd-restore` on its own lists them.

   ```sh
   bpd-restore home --key /path/to/home.key --into ~/restored
   ```

4. Copy your folders from there to where they belong.
5. Run `bpd-init` to start backing up again. Give the same name, say yes to "a reinstall",
   and give it the same key.

## Good to know

- **To change what is left out** of a backup, edit the `exclude =` lines in
  `~/.config/bpd-backup/sets/SET.conf`. `bpd-doctor` lists them.
- **If a box asks for your "wallet" or "keyring" password** after a restart, type it. Your
  Proton login is saved there, and backups cannot upload without it.
- **If your Proton login expires,** run `bpd-session`. Until then, backups are kept on this
  computer only.

## More

The [manual](docs/manual.md) has every setting, and how to:

- change the schedule or how many backups are kept
- back up a phone, a server or a database ([examples](examples/sets))
- keep a second copy on another disk
- add a right-click menu to Dolphin on KDE
- upgrade or remove the kit

**Support:** I fix what affects me. Issues are welcome, but replies may be slow or never
come. Problems with the CLI itself go to Proton.

Changes: [CHANGELOG.md](CHANGELOG.md). License: public domain ([The Unlicense](https://unlicense.org/)).
