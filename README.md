# NeuroTop — QuadCard variant (P2P / NVLink link rate)

NeuroTop is a fork of [bpytop](https://github.com/aristocratos/bpytop) 1.0.68
that replaces the process list with a live GPU panel (per-GPU utilization and
VRAM history graphs, temperature, power draw, fan speed). It is a single Python
program with one runtime dependency (`psutil`), and it installs per-user — no
root, no system packages.

## Layout

```
neurotop.py          the program (single file, Python 3.7+)
install.sh           portable installer / uninstaller
build-dist.sh        regenerates MANIFEST.md5 and dist/neurotop-portable-*.tar.gz
wheels/              bundled psutil wheel for offline installs
LICENSE              Apache-2.0 (the upstream bpytop license)
```

The pristine upstream `bpytop.orig` is kept in the development tree for diffs but
is not shipped; the same version is available from the
[bpytop](https://github.com/aristocratos/bpytop) repository.

## Requirements

- Linux, Python 3.7 or newer
- `psutil` (installed automatically; bundled wheel covers x86_64 Linux)
- `nvtop` or `nvidia-smi` for GPU stats. Without either, CPU/Mem/Net still work
  and the GPU panel shows "No GPU data available".
- A terminal at least 80x24 (the app enforces this)

## Install

From this directory (a checkout or a copied stick — both work):

```sh
./install.sh
```

That creates:

- `~/.local/share/neurotop/` — the program plus its own virtualenv
  (`--prefix DIR` to change)
- `~/.local/bin/neurotop` — launcher (`--bin-dir DIR` to change)

Options:

```sh
./install.sh --offline          # no network: use the bundled psutil wheel
./install.sh --system-python    # skip the venv; pip install --user instead
./install.sh --desktop          # also add a .desktop entry
./install.sh --prefix /opt/neurotop --bin-dir /opt/neurotop/bin
```

Re-running `./install.sh` updates the installed program in place.

## Run

```sh
neurotop
```

If `~/.local/bin` is not on `PATH`, run `~/.local/bin/neurotop` directly.
Configuration is written to `~/.config/bpytop/bpytop.conf` on first exit
(`shown_boxes`, `color_theme`, `update_ms`, ...). Keys: `1-4` toggle boxes,
`m` cycles presets, `o` options, `H` help, `q` quit.

## Uninstall

```sh
./install.sh --uninstall
```

Removes the prefix and launcher. Your settings in `~/.config/bpytop/` are left
behind — delete that folder too if you want a clean slate.

## Offline / air-gapped hosts

`--offline` never touches the network. It needs a bundled wheel matching the
target architecture (the shipped wheel is
`psutil-7.2.2-cp36-abi3-manylinux2010_x86_64...whl`, i.e. x86_64 Linux,
CPython 3.6+ via abi3). On another architecture, drop the right
`psutil-*.whl` into `wheels/` before travelling, or install without
`--offline` on a connected machine.

## Windows

The same `neurotop.py` runs on Windows 10/11 (and Windows Server 2019+) — it
detects `win32` and swaps in a console shim: `msvcrt`/`ReadConsoleInput` for
keyboard input, `GetConsoleScreenBufferInfo` for terminal size, `SetConsoleMode`
for ANSI/VT and UTF-8, and registry/`%APPDATA%` paths instead of `/proc` and
`~/.config`.

```sh
# from the unpacked neurotop-windows-<version>.zip, in PowerShell
powershell -ExecutionPolicy Bypass -File install.ps1
neurotop
```

That installs per-user (`%LOCALAPPDATA%\neurotop`, no admin rights), bootstraps
`psutil` from `wheels-win\` when `-Offline` is passed, and adds a Start Menu
shortcut. Uninstall with `-Uninstall`.

What differs from Linux:

- **No mouse.** Windows consoles have no mouse-reporting protocol reachable from
  a character-mode reader, so the mouse buttons are inert; every action has a
  key equivalent.
- **No CPU temperature.** `psutil.sensors_temperatures()` does not exist on
  Windows, so the CPU box shows usage/frequency but no temp column.
- **No real load average.** `psutil.getloadavg()` is POSIX-only; the `LAV:` field
  shows a memory-pressure-derived stand-in, clearly labelled in the help text.
- **Disks** are `C:`, `D:`… and their IO counters map by drive letter. Page file
  stats come from `psutil.swap_memory()`, which needs the Windows performance
  counters enabled (they are by default).
- **GPU** works through `nvidia-smi.exe` exactly as on Linux (`nvtop` does not
  exist on Windows, so the smi path is the one used).
- **Ctrl+Z / SIGWINCH** do not exist; Ctrl+C quits cleanly.

Verified under Wine 10 with a real Windows CPython 3.13.5 and a stubbed
`nvidia-smi.exe`: all four boxes render, `q`/digits/`m`/`H`/`o`/arrows/F-keys
work, and the config is written to `%APPDATA%\bpytop\bpytop.conf`.

## exFAT / USB stick notes

- Copy files without `-p`; exFAT ignores ownership/modes and `cp -p` exits
  non-zero even though the data landed.
- exFAT cannot store symlinks; this tree ships none.
- Unmount/eject before pulling the stick — a truncated file is usually the
  most recent write.
- After copying, verify with `md5sum -c MANIFEST.md5` (see below).

## Verifying a copy

`build-dist.sh` writes `MANIFEST.md5` covering every shipped file except the
manifest itself. After any copy:

```sh
md5sum -c MANIFEST.md5
```

Then prove it runs, not just that bytes match:

```sh
./install.sh --offline && neurotop
```

## Building the distributable tarball

```sh
./build-dist.sh
```

Produces `dist/neurotop-portable-<version>.tar.gz` containing `neurotop.py`,
`install.sh`, `README.md`, `build-dist.sh`, `wheels/` and `MANIFEST.md5`. Copy
that one file to the target and unpack it there:

```sh
mkdir neurotop-portable && tar -xzf neurotop-portable-*.tar.gz -C neurotop-portable
cd neurotop-portable
md5sum -c MANIFEST.md5
./install.sh
```

## Troubleshooting

- **"terminal too small" warning** — resize the window; minimum is 80x24.
- **No GPU data** — install NVIDIA drivers (`nvidia-smi`) or `nvtop`; check
  `~/.config/bpytop/error.log` if the whole app misbehaves.
- **Launcher not found** — `~/.local/bin` is not on `PATH`; either add it or run
  the launcher by full path.

## QuadCard variant — card-to-card link rate

This is a derived variant of [GodGuyDEO/neurotop](https://github.com/GodGuyDEO/neurotop),
which is itself a fork of bpytop 1.0.68. GitHub does not allow forking a repo you
own, so this is published as a separate derived repository with full upstream
credit and the same Apache-2.0 license.

### What changed

The last row of the GPU window now shows live card-to-card communication rate:

```
Link PCIe P2P:  6.33 GB/s  peak  6.77
```

- If `nvidia-smi topo -m` reports `NV#` bonds, the label is `NVLink`; otherwise
  `PCIe P2P` is used. On a Pascal board with only a graphics SLI HB bridge there
  is no NVLink fabric, so the number is the real PCIe peer-copy rate.
- The rate is measured with a 4 MiB `cuMemcpyPeer` between GPU0 and GPU1 using
  `libcuda.so.1` directly through a consistent driver-API v2 context. No CUDA
  toolkit, no root, no driver reload. One transfer per fifth collector tick.
- `peak` is the highest rate seen this session. `NEUROTOP_LINK_PROBE=0` disables it.
- `neurotop --link-probe` prints a single measurement and exits, which is useful
  for scripting and for checking a host before trusting the display.

### Verified

- 4x TITAN X Pascal: `PCIe P2P: 6.33 GB/s (peer copy)`.
- 2x RTX 2080 Ti: `PCIe P2P: 3.26 GB/s (peer copy)`.
- GPU panel draw buffer contains the link row at the bottom of the box.

## Animated link rate and connection type (2026-11-26)

The bottom GPU row now uses NeuroTop's own `Graph` renderer, the same animated
braille/gradient style as the CPU graph:

```
PCIe P2P            6.33GB/s⢠⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤pk  6.77
```

- The graph scrolls once per collector tick, scaled to 16 GB/s full scale.
- The label is the detected interconnect, not a guess:
  - `NVLink` when `nvidia-smi topo -m` reports `NV#` bonds.
  - `SLI HB` / `SLI` when `nvidia-smi -q` reports a Bridge Chip type.
  - `PCIe P2P` with detail `SLI bridge: not reported` when the driver reports
    `Bridge Chip Type: N/A` (the case on the 4x GP102 testbed, even with a
    physical HB bridge fitted — the driver does not expose it).
  - `CrossFire / XConnect` for 2+ AMD GPUs, `Intel PCIe P2P` for Intel GPUs
    (Intel has no branded consumer bridge; multi-GPU runs over PCIe via
    oneAPI / Level Zero).
- `neurotop --link-probe` prints the detected type and rate, e.g.
  `PCIe P2P: 6.29 GB/s (SLI bridge: not reported)`.
