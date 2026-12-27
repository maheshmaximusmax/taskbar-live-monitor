# Taskbar Live Monitor

![Taskbar Live Monitor Close-up](./preview-closeup.png)

A lightweight, **zero-dependency** floating pill monitor for **Windows 10 & Windows 11** that shows live **CPU %**, **RAM %**, and **Internet Speed (`↓` / `↑`)** right on your taskbar — no extra software, no installers, no Electron bloat.

![Taskbar Live Monitor on Taskbar](./preview.png)

## Features
- **One-click run** — double-click `Start_Live_Monitor.vbs` and it launches silently (no flashing console window).
- **Zero dependencies** — uses only built-in Windows PowerShell & .NET/WPF. Works on any Windows 10/11 PC or laptop.
- **Ultra-lightweight** — ~0% CPU usage, updates every `1.5s`, single-instance lock.
- **Movable & non-intrusive** — drag it anywhere on screen, never steals focus, never appears in `Alt + Tab`.
- **Right-click menu** — **Reset Position** (snaps to the left side of the taskbar) or **Exit Monitor**.

## Included Files
| File | Purpose |
| --- | --- |
| `Start_Live_Monitor.vbs` | One-click silent launcher (no console window) |
| `Live_Monitor.ps1` | Main monitor script (CPU, RAM, ↓/↑ speed) |
| `Enable_AutoStart.bat` | One-click setup to auto-start on Windows boot |
| `Disable_AutoStart.bat` | One-click removal of the Windows auto-start shortcut |

## Quick Start
1. Download or clone this repository to any folder.
2. Double-click **`Start_Live_Monitor.vbs`** to run immediately.
3. *(Optional)* Double-click **`Enable_AutoStart.bat`** so it starts automatically every time you turn on your laptop.
4. *(Optional)* Double-click **`Disable_AutoStart.bat`** anytime to turn off auto-start.

## Controls
- **Move:** Left-click and drag the pill anywhere.
- **Reset Position:** Right-click the pill → **Reset Position**.
- **Close:** Right-click the pill → **Exit Monitor**.

## Requirements
- Windows 10 or Windows 11 (no extra installations required).
