<div align="center">

# Kali Linux WSL2 Smart Setup & Win-KeX Auto-Repair

**One-click, self-healing Kali Linux + XFCE + Win-KeX GUI installer & repair engine for Windows 10 (19041+) and Windows 11.**

[![Windows 10 & 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/saksham-kumar1621/kali-wsl2-smart-setup)
[![WSL 2](https://img.shields.io/badge/WSL-2-4E9A06?style=for-the-badge&logo=linux&logoColor=white)](https://learn.microsoft.com/en-us/windows/wsl/)
[![Kali Linux](https://img.shields.io/badge/Kali%20Linux-Win--KeX%203.1.5-557C94?style=for-the-badge&logo=kalilinux&logoColor=white)](https://www.kali.org/docs/wsl/win-kex/)
[![Validate Script](https://github.com/saksham-kumar1621/kali-wsl2-smart-setup/actions/workflows/ci.yml/badge.svg)](https://github.com/saksham-kumar1621/kali-wsl2-smart-setup/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow?style=for-the-badge)](LICENSE)

Built by **[@one_saksham_](https://github.com/saksham-kumar1621)**

</div>

---

## Quick Start (30 Seconds)

1. Download **[`Kali_Smart_Setup.cmd`](https://raw.githubusercontent.com/saksham-kumar1621/kali-wsl2-smart-setup/main/Kali_Smart_Setup.cmd)** (or clone/download ZIP).
2. Double-click **`Kali_Smart_Setup.cmd`**.
   - Approve UAC only if Windows needs to enable WSL2 / VirtualMachinePlatform.
   - If this is a brand-new install, create your Kali Linux username/password and VNC password when prompted.
3. Once complete, double-click **`Kali Linux GUI`** on your Desktop anytime to launch or focus your Kali XFCE desktop!

> **Note:** On a brand-new Windows PC where WSL2 is enabled for the first time, Windows may ask for a reboot. Restart your PC and double-click `Kali_Smart_Setup.cmd` again to resume automatically.

---

## Why Standard `kali-win-kex` Fails (And How This Fixes All of It)

Even when the Kali WSL2 terminal works, launching `kex --win` on modern Kali Rolling / Windows 10 & 11 frequently crashes or silently exits. `Kali_Smart_Setup.cmd` automatically detects and repairs every known root cause **without deleting your existing Kali installation or personal files**:

| Symptom / Error You See | Root Cause | Automatic Fix Applied |
|---|---|---|
| `Connection actively refused (10061)` / `Win-KeX server (Win) is stopped` | `kali-win-kex` only *Recommends* `kali-desktop-xfce`, so `startxfce4` may be missing (`/usr/lib/win-kex/xstartup: startxfce4: not found`) | Detects missing `kali-desktop-xfce` / `startxfce4`, recovers `dpkg`/`apt`, and installs the complete XFCE + Win-KeX stack |
| `Fatal server error: Unrecognized option: -SecurityTypes` / `Invalid value 'VeNCrypt'` | `tigervnc-standalone-server` 1.16+ rejects `VeNCrypt` in `-SecurityTypes=VeNCrypt,TLSVnc` from `kali-win-kex` 3.1.5 | Patches `/usr/bin/kex` to `-SecurityTypes=TLSVnc` (preserves TLS encryption + VNC password auth) |
| `route.exe: command not found` | Running `kex` via `sudo` resets `PATH` to `secure_path`, stripping `/mnt/c/Windows/System32` | Patches `/usr/bin/kex` with explicit `/mnt/c/Windows/System32/route.exe` + `ip route` fallback |
| Desktop shortcut hangs silently at launch | WSLg mounts `/tmp/.X11-unix` as read-only `tmpfs`; `kex` blocks waiting on a `sudo mount` password prompt | Installs passwordless `/usr/local/sbin/kex-x11-rw` + `visudo`-validated `/etc/sudoers.d/kali-win-kex-x11` |
| Terminal (`qterminal`) opens outside Win-KeX on Windows | WSLg exports `WAYLAND_DISPLAY=wayland-0`, pulling Qt6 apps out of Win-KeX `:1` | Adds `unset WAYLAND_DISPLAY` and `export QT_QPA_PLATFORM=xcb` to `/usr/lib/win-kex/xstartup` |
| Clicking shortcut opens "Open With" or duplicate windows, or WSL2 closes after ~60s | `win-kex-win-x64` has no `.exe` extension, and short-lived `wsl.exe` exits let WSL2 idle-terminate the distro | Deploys a smart Windows launcher using `CreateProcessW`, single-instance window focus, readiness polling & viewer-bound WSL keep-alive |
| Windows 10 (`\\wsl$\...`) vs Windows 11 (`\\wsl.localhost\...`) mismatch | Windows 10 builds use `\\wsl$\kali-linux` and older `wsl.exe` flags | Detects `wsl --help` capabilities, uses DISM fallback on builds `19041-19043`, auto-updates kernel, and probes both UNC paths |

---

## Self-Healing Pipeline

```mermaid
flowchart TD
    A["Launch Kali_Smart_Setup.cmd (Windows 10 19041+ / Windows 11)"] --> B["Step 1: Hardware Virtualization & WSL2 Engine Preflight"]
    B -->|WSL Missing| B1["Enable WSL2 + DISM Fallback (UAC) -> Reboot Prompt"]
    B -->|WSL2 Ready| C["Step 2: Non-Destructive Distro & VHDX Inspection"]
    C -->|Missing| C1["Install kali-linux (Official Feed + Kernel Auto-Update)"]
    C -->|WSL1| C2["Convert to WSL2 Safely"]
    C -->|Healthy| D["Step 3: Dynamic Linux User & Sudo Setup"]
    C1 --> D
    C2 --> D
    D --> E["Step 4: APT/DNS Recovery & Install kali-win-kex + kali-desktop-xfce"]
    E --> F["Step 5: 5-Layer Win-KeX, TigerVNC 1.16+, WSLg & Qt X11 Repair"]
    F --> G["Step 6: Verify VNC Auth & Clean Stale Locks"]
    G --> H["Step 7: Deploy Smart Launcher & Desktop Shortcut (Kali Linux GUI)"]
    H --> I["Step 8: Poll Readiness (TCP 5901 + XFCE) & Focus/Launch GUI"]
```

---

## Key Features & Engineering Highlights

- **Universal Windows 10 & Windows 11 Support:** Handles 32-bit/64-bit `Sysnative\wsl.exe`, Windows 10 DISM fallback (`Microsoft-Windows-Subsystem-Linux` + `VirtualMachinePlatform`), `wsl --update` kernel recovery, and both `\\wsl.localhost\` and `\\wsl$\` paths.
- **Data-Safe by Design:** Never unregisters or deletes an existing `kali-linux` installation without explicit `REINSTALL` confirmation.
- **Secure by Default:**
  - Enforces encrypted + password-authenticated VNC (`-SecurityTypes=TLSVnc`).
  - Binds `Xtigervnc` strictly to loopback (`-localhost=yes`) unless `--ip` is explicitly passed.
  - Works even on systems with restrictive PowerShell ExecutionPolicy.
- **Zero-Duplicate Smart Desktop Launcher (`Launch-Kali-GUI.ps1`):**
  - Checks if `win-kex-win-x64` is already running and connected — brings the existing window to foreground instead of opening duplicates.
  - Cleans disconnected zombie viewers and orphaned `/tmp/.X1-lock` files safely.
  - Polls loopback port `5901` + `Xtigervnc` + `xfce4-session` before opening the viewer (shows TigerVNC logs on failure).
  - Keeps WSL2 alive via a hidden keep-alive tied strictly to the viewer PID.
- **Clean Terminal UI & Logging:** UTF-8 + Win32 VT ANSI box-drawing UI with step progress bar and full milestone log at `%LOCALAPPDATA%\Kali-WinKeX\KaliSmartSetup.log`.

---

## CLI Options & Hotkeys

| Action / Command | Purpose |
|---|---|
| Double-click **`Kali_Smart_Setup.cmd`** | Full preflight, self-healing repair, and GUI launch |
| `Kali_Smart_Setup.cmd --no-pause` | Run unattended / CI without final `pause` prompt |
| Double-click **`Kali Linux GUI`** (Desktop) | Instant smart launch or focus existing GUI session |
| **`F8`** inside Win-KeX | Open TigerVNC menu / toggle fullscreen |
| `kex --win --status` | Check Win-KeX server status inside Kali |
| `kex --win --stop` | Stop Win-KeX server |

---

## Rollback & Backups

Every modified Linux system file preserves an untouched `.orig` backup:
- `/usr/bin/kex.orig`
- `/usr/lib/win-kex/xstartup.orig`

To revert the X11 remount helper and sudoers rule:
```bash
sudo rm -f /etc/sudoers.d/kali-win-kex-x11 /usr/local/sbin/kex-x11-rw
sudo mv /usr/bin/kex.orig /usr/bin/kex
sudo mv /usr/lib/win-kex/xstartup.orig /usr/lib/win-kex/xstartup
```

---

## Author

- **Handle:** `@one_saksham_`
- **GitHub:** [https://github.com/saksham-kumar1621](https://github.com/saksham-kumar1621)
- **License:** [MIT](LICENSE)
