# random-linux-scripts

Collection of random bash scripts for setting up things on Linux Mint and other distros.

> **Note:** Scripts are not marked executable in the repo (GitHub API limitation).  
> After cloning, either:
> ```bash
> chmod +x *.sh
> ```
> or run them with `bash script.sh` (no chmod needed).

## Scripts

### install-kodi.sh
Installs **Kodi** (commonly referred to as Cody) on Linux Mint using the recommended Flatpak method (user-level install).

**Usage:**
```bash
bash install-kodi.sh
```

### launch-kodi.sh
Launches Kodi. Prefers the user Flatpak install.

**Usage:**
```bash
bash launch-kodi.sh
```

### setup-kodi-autostart.sh
Sets Kodi to autostart on login in **windowed** mode.

Creates `~/.config/autostart/kodi.desktop` and tries to force windowed mode via Kodi's settings files.

**Usage:**
```bash
bash setup-kodi-autostart.sh
```

True minimized start is not practical with Kodi; windowed is the closest option. You can minimize the window after it starts.

### install-grok-bot.sh
Installs **Grok Bot** (the desktop Electron app) on Linux Mint / Ubuntu via the official Cursor apt repository.

**Usage:**
```bash
bash install-grok-bot.sh
```

### setup-grok-bot-autostart.sh
Makes Grok Bot start automatically on login.

**Usage:**
```bash
bash setup-grok-bot-autostart.sh
bash setup-grok-bot-autostart.sh --remove   # undo
```

### install-proton-drive.sh
Installs the unofficial community Proton Drive Linux client (narrrl/proton-drive-linux) and lets you choose the mount folder. On older Ubuntu/Mint (pre-24.04) it uses the home-directory tarball installer.

**Usage:**
```bash
bash install-proton-drive.sh
```

### pull-all-repos.sh + setup-git-pull-all.sh
Finds all Git repos under `$HOME` (or given paths) and pulls them safely (`--ff-only`, skips dirty trees and parents that contain other repos).
`setup-git-pull-all.sh` installs the script into `~/bin` and enables a user systemd service that runs it on login.

**Usage:**
```bash
bash pull-all-repos.sh          # one-off run
bash setup-git-pull-all.sh      # install + enable service
```

Log is written to `~/.local/state/pull-all-repos.log`.

### setup-disable-dpms.sh
Disables screen power management so TigerVNC keeps accepting mouse clicks when the physical TV/monitor is off.

**Usage:**
```bash
bash setup-disable-dpms.sh
bash setup-disable-dpms.sh --remove
```

### disable-spotify-autostart.sh
Disables any existing Spotify autostart `.desktop` files so the built-in "start minimized" setting can take effect.

**Usage:**
```bash
bash disable-spotify-autostart.sh
```


### check-hdds.sh
Runs SMART health checks on every spinning hard drive (skips SSDs). Useful when you hear strange noises.

**Usage:**
```bash
bash check-hdds.sh              # quick health summary
bash check-hdds.sh --full       # start short SMART self-test
bash check-hdds.sh --long       # start long SMART self-test (hours)
bash check-hdds.sh --badblocks  # non-destructive surface scan (very slow)
```

Requires `smartmontools` (`sudo apt install smartmontools`).

### takeout-mover.sh
Watches a download folder and moves each finished Google Takeout zip to another drive as soon as it completes, so big exports don't fill up a small main drive. It waits for browser partial files (`.part`, `.crdownload`) to clear and stops by itself after 30 idle minutes.

**Usage:**
```bash
nohup bash takeout-mover.sh "/mnt/bigdrive/takeout-zips" >/dev/null 2>&1 &
bash takeout-mover.sh <dest> [source, default ~/Downloads] [pattern, default "takeout-*.zip"]
```

Log is written to `~/.takeout-mover.log`.

### download-qwen4-uncensored.sh
Downloads the AtomicChat Qwen4-35B-A3B Uncensored GGUF (default quant `AD-IQ4_XS`, plus the `mmproj-*` vision files) from Hugging Face into `/mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/scripts`. Needs the `hf` CLI (`pipx install huggingface_hub`).

**Usage:**
```bash
bash download-qwen4-uncensored.sh
```

### download-uncensored-models.sh
Downloads 8 GB VRAM-friendly GGUF quants of the uncensored models from the 0x0SojalSec list, targeted at an RX 5700 XT running llama.cpp with Vulkan. Skips full weights and huge MoEs.

**Usage:**
```bash
bash download-uncensored-models.sh
bash download-uncensored-models.sh --list
bash download-uncensored-models.sh --model Inkling-2-Mini-Uncensored-Q4
```

Needs the Hugging Face CLI (`pip install -U huggingface_hub`). Files go into `/mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/models`.

---

More scripts coming soon for various Linux Mint setups.
