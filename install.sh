#!/usr/bin/env bash
# NeuroTop portable installer — user-local install, no root required.
# Works from a USB stick or a checkout. Bundles the psutil wheel for offline hosts.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
	cat <<'EOF'
NeuroTop portable installer

Usage: install.sh [OPTIONS]

Options:
  --prefix DIR      Install directory
                    (default: $XDG_DATA_HOME/neurotop or ~/.local/share/neurotop)
  --bin-dir DIR     Where to put the `neurotop` launcher (default: ~/.local/bin)
  --python PATH     Python 3 interpreter to use (default: python3)
  --system-python   Do not create a venv; install psutil with `pip --user`
  --offline         Never use the network; install only from the bundled wheel
  --desktop         Also install a .desktop entry
  --uninstall        Remove the install, launcher and desktop entry
  -h, --help        Show this help

Examples:
  ./install.sh                      # normal user-local install
  ./install.sh --prefix /opt/neurotop --system-python
  ./install.sh --offline            # host without network access
EOF
}

PREFIX=""
BIN_DIR=""
PYTHON_BIN="python3"
SYSTEM_PYTHON=0
OFFLINE=0
UNINSTALL=0
DESKTOP=0

while [ $# -gt 0 ]; do
	case "$1" in
		--prefix)     PREFIX="${2:?--prefix needs a value}"; shift 2 ;;
		--bin-dir)    BIN_DIR="${2:?--bin-dir needs a value}"; shift 2 ;;
		--python)     PYTHON_BIN="${2:?--python needs a value}"; shift 2 ;;
		--system-python) SYSTEM_PYTHON=1; shift ;;
		--offline)    OFFLINE=1; shift ;;
		--desktop)    DESKTOP=1; shift ;;
		--uninstall)  UNINSTALL=1; shift ;;
		-h|--help)    usage; exit 0 ;;
		*)            echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
	esac
done

PREFIX="${PREFIX:-${XDG_DATA_HOME:-$HOME/.local/share}/neurotop}"
BIN_DIR="${BIN_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}"
DESKTOP_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/applications/neurotop.desktop"

if [ "$UNINSTALL" -eq 1 ]; then
	if [ -e "$PREFIX" ] && [ ! -f "$PREFIX/neurotop.py" ]; then
		echo "Refusing to remove $PREFIX: no neurotop.py found there." >&2
		exit 1
	fi
	rm -rf "$PREFIX"
	rm -f "$BIN_DIR/neurotop" "$DESKTOP_FILE"
	rmdir "$BIN_DIR" 2>/dev/null || true
	echo "NeuroTop removed (prefix: $PREFIX, launcher: $BIN_DIR/neurotop)."
	echo "Your settings were left in ~/.config/bpytop/ — delete that folder if you want a clean slate."
	exit 0
fi

if [ ! -f "$SRC/neurotop.py" ]; then
	echo "ERROR: neurotop.py not found next to install.sh ($SRC)." >&2
	exit 1
fi

echo "==> NeuroTop installer"
echo "    source: $SRC"
echo "    prefix: $PREFIX"
echo "    bin:    $BIN_DIR"

# --- python check -------------------------------------------------------------
if ! command -v "$PYTHON_BIN" >/dev/null 2>&1; then
	echo "ERROR: '$PYTHON_BIN' not found. Install Python 3.7+ first." >&2
	exit 1
fi
if ! "$PYTHON_BIN" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 7) else 1)'; then
	echo "ERROR: Python 3.7 or newer is required ($("$PYTHON_BIN" --version 2>&1))." >&2
	exit 1
fi

mkdir -p "$PREFIX" "$BIN_DIR"

# --- interpreter + psutil -----------------------------------------------------
PY="$PYTHON_BIN"
PIP_CMD=()

if [ "$SYSTEM_PYTHON" -eq 0 ]; then
	if "$PYTHON_BIN" -m venv "$PREFIX/venv" >/dev/null 2>&1; then
		PY="$PREFIX/venv/bin/python"
		PIP_CMD=("$PREFIX/venv/bin/pip")
		echo "==> Created venv at $PREFIX/venv"
	else
		echo "==> venv unavailable; falling back to $PYTHON_BIN with pip --user"
	fi
fi

if [ "${#PIP_CMD[@]}" -eq 0 ]; then
	if ! "$PYTHON_BIN" -m pip --version >/dev/null 2>&1; then
		echo "ERROR: no usable pip for $PYTHON_BIN." >&2
		echo "       Install python3-venv (recommended) or python3-pip, then re-run." >&2
		exit 1
	fi
	PIP_CMD=("$PYTHON_BIN" -m pip)
fi

install_psutil() {
	if [ "${#PIP_CMD[@]}" -eq 0 ]; then return 1; fi
	# Bundled wheel first (works offline); PyPI as fallback when allowed.
	if [ -d "$SRC/wheels" ]; then
		if "${PIP_CMD[@]}" install --no-index --find-links "$SRC/wheels" psutil >/dev/null 2>&1; then
			return 0
		fi
	fi
	if [ "$OFFLINE" -eq 1 ]; then return 1; fi
	"${PIP_CMD[@]}" install psutil
}

echo "==> Installing psutil (GPU/CPU stats dependency)"
if [ "$SYSTEM_PYTHON" -eq 1 ] || [ "$PY" = "$PYTHON_BIN" ]; then
	# system interpreter: keep it user-local
	if [ -d "$SRC/wheels" ] && "$PYTHON_BIN" -m pip install --user --no-index --find-links "$SRC/wheels" psutil >/dev/null 2>&1; then
		:
	elif [ "$OFFLINE" -eq 0 ]; then
		"$PYTHON_BIN" -m pip install --user psutil
	else
		echo "ERROR: could not install psutil from the bundled wheel (wrong arch?) and --offline is set." >&2
		exit 1
	fi
else
	if ! install_psutil; then
		echo "ERROR: could not install psutil (bundled wheel and PyPI both failed)." >&2
		exit 1
	fi
fi

"$PY" -c 'import psutil; print(f"    psutil {psutil.__version__}")'

# --- install program ----------------------------------------------------------
cp "$SRC/neurotop.py" "$PREFIX/neurotop.py"
chmod 0755 "$PREFIX/neurotop.py"
"$PY" -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$PREFIX/neurotop.py"
echo "==> Installed $PREFIX/neurotop.py"

# --- launcher -----------------------------------------------------------------
cat > "$BIN_DIR/neurotop" <<EOF
#!/bin/sh
# NeuroTop launcher (generated by install.sh)
PREFIX="$PREFIX"
if [ -x "\$PREFIX/venv/bin/python" ]; then
	exec "\$PREFIX/venv/bin/python" "\$PREFIX/neurotop.py" "\$@"
fi
exec "$PYTHON_BIN" "\$PREFIX/neurotop.py" "\$@"
EOF
chmod 0755 "$BIN_DIR/neurotop"
echo "==> Launcher: $BIN_DIR/neurotop"

# --- optional desktop entry ---------------------------------------------------
if [ "$DESKTOP" -eq 1 ]; then
	mkdir -p "$(dirname "$DESKTOP_FILE")"
	cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=NeuroTop
Comment=GPU-aware system monitor (bpytop fork)
Exec=$BIN_DIR/neurotop
Terminal=true
Icon=utilities-terminal
Categories=System;Monitor;
Keywords=gpu;monitor;system;bpytop;
EOF
	echo "==> Desktop entry: $DESKTOP_FILE"
fi

# --- environment checks -------------------------------------------------------
echo "==> Checks"
if command -v nvtop >/dev/null 2>&1; then
	echo "    nvtop: $(command -v nvtop)"
else
	echo "    nvtop: not found (GPU stats fall back to nvidia-smi)"
fi
if command -v nvidia-smi >/dev/null 2>&1; then
	echo "    nvidia-smi: $(command -v nvidia-smi)"
else
	echo "    nvidia-smi: not found (install NVIDIA drivers for GPU stats)"
fi

case ":$PATH:" in
	*":$BIN_DIR:"*) ;;
	*) echo "    NOTE: $BIN_DIR is not in PATH. Run \"$BIN_DIR/neurotop\" or add it to PATH." ;;
esac

cat <<EOF

Done. Run:

    neurotop

Configuration lives in ~/.config/bpytop/bpytop.conf (shown_boxes, themes, ...).
Uninstall with: $SRC/install.sh --uninstall
EOF
