# WindDesk
WindDesk — an ultra-lightweight graphical operating system for OpenComputers, featuring a Windows 11-inspired interface, multitasking, a custom GUI SDK, the WindGX graphics engine, user accounts, and a system registry — all in under 300 KiB.

## Installation

Installing WindDesk is pretty simple. You don't need to download the entire repository manually — WindDesk Setup will do everything for you.

### Requirements

- A computer running OpenOS.
- An Internet Card with HTTP requests enabled.
- A writable boot drive with enough free space.
- A GPU and a connected screen for the graphical installer.

### Quick installation

Open the OpenOS terminal and run:

```sh
wget -f https://raw.githubusercontent.com/XenonOC/WindDesk/main/setup.lua /tmp/setup.lua && /tmp/setup.lua
```

Press **Enter** to confirm the installation or **Esc** to cancel.

WindDesk Setup will download the required system files, verify their integrity, replace the existing bootloader and automatically restart your computer into WindDesk.

By default, your previous operating system is backed up to `/WindDesk.recovery`.

### Clean installation

If you want to completely replace OpenOS without keeping a recovery copy, use:

```sh
wget -f https://raw.githubusercontent.com/XenonOC/WindDesk/main/setup.lua /tmp/setup.lua && /tmp/setup.lua --purge-openos
```

**Warning:** This permanently removes the backed-up OpenOS system files. Make sure you have saved any important files before proceeding.

### Installation parameters

WindDesk Setup supports several optional arguments:

| Parameter | Description |
|---|---|
| `--help` | Display available installation options. |
| `--yes` | Skip the installation confirmation screen. |
| `--purge-openos` | Permanently remove the previous system backup after installation. |
| `OWNER/REPO` | Download WindDesk from a different GitHub repository. |
| `REF` | Specify a branch, tag or commit SHA. |

The default repository is `XenonOC/WindDesk`, and the default branch is `main`.

### Unattended installation

To install WindDesk without any manual confirmation:

```sh
wget -f https://raw.githubusercontent.com/XenonOC/WindDesk/main/setup.lua /tmp/setup.lua && /tmp/setup.lua --yes
```

For an unattended clean installation:

```sh
wget -f https://raw.githubusercontent.com/XenonOC/WindDesk/main/setup.lua /tmp/setup.lua && /tmp/setup.lua --yes --purge-openos
```

### Installing from another branch or fork

You can also download the system from a custom repository:

```sh
/tmp/setup.lua OWNER/REPO BRANCH
```

The specified repository must contain a compatible WindDesk installation manifest and system files.

### What happens during installation?

WindDesk Setup handles the entire installation process automatically:

1. Downloads the installation manifest.
2. Checks available disk space.
3. Downloads all required system files.
4. Verifies file sizes and checksums.
5. Backs up the previous operating system.
6. Installs WindDesk and replaces the bootloader.
7. Removes the previous system backup if requested.
8. Automatically restarts the computer.

Once the installation is complete, OpenOS is no longer required. WindDesk runs as a standalone operating system.

### Troubleshooting

If the installation fails, check the following:

- Your Internet Card is installed and HTTP requests are enabled.
- GitHub is accessible from your Minecraft server.
- Your boot drive has enough free space and is not read-only.
- There are no leftover installation or recovery directories from a previous attempt.

If any of these directories exist, inspect their contents before moving or removing them:

- `/WindDesk.install-stage`
- `/WindDesk.install-backup`
- `/WindDesk.recovery`

Do not turn off your computer during installation.

For the first installation, using a separate test drive is recommended.

---

Enjoy WindDesk. Less space, more possibilities.
