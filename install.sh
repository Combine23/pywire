#!/bin/bash
# install.sh — Unix (macOS/Linux) installer for PyWire Core 2.0.
# Mirrors install.ps1 (Windows). It finds Garry's Mod, copies addon/ into
# <garrysmod>/addons/pywire, and saves the path to bridge/gmod_path.txt.
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- find Garry's Mod -------------------------------------------------------
find_gmod() {
    local requested="$1"
    local saved="$2"

    # 1) explicit argument or saved path
    if [[ -n "$requested" && -d "$requested" ]]; then
        echo "$requested"; return 0
    fi
    if [[ -n "$saved" && -f "$saved" ]]; then
        local p
        p="$(cat "$saved" 2>/dev/null || true)"
        p="${p%$'\n'}"
        if [[ -n "$p" && -d "$p" ]]; then
            echo "$p"; return 0
        fi
    fi

    # 2) common search paths
    local candidates=(
        "$HOME/.steam/steam/steamapps/common/GarrysMod/garrysmod"
        "$HOME/.local/share/Steam/steamapps/common/GarrysMod/garrysmod"
        "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/common/GarrysMod/garrysmod"
        "/usr/local/steam/steamapps/common/GarrysMod/garrysmod"
        "/usr/share/steam/steamapps/common/GarrysMod/garrysmod"
        "/opt/steam/steamapps/common/GarrysMod/garrysmod"
        "/Applications/Steam.app/Contents/Steam/steamapps/common/GarrysMod/garrysmod"
    )

    for candidate in "${candidates[@]}"; do
        if [[ -f "$candidate/gameinfo.txt" && -d "$candidate/addons" ]]; then
            echo "$candidate"; return 0
        fi
        if [[ -f "$candidate/garrysmod/gameinfo.txt" && -d "$candidate/garrysmod/addons" ]]; then
            echo "$candidate/garrysmod"; return 0
        fi
    done

    # 3) prompt
    local manual
    read -r -p "Enter the full GarrysMod or garrysmod folder path: " manual
    manual="${manual//\"/}"
    if [[ -z "$manual" ]]; then
        echo "GarrysMod folder was not found." >&2
        return 1
    fi
    if [[ -f "$manual/gameinfo.txt" && -d "$manual/addons" ]]; then
        echo "$manual"; return 0
    fi
    if [[ -f "$manual/garrysmod/gameinfo.txt" && -d "$manual/garrysmod/addons" ]]; then
        echo "$manual/garrysmod"; return 0
    fi

    echo "Invalid GarrysMod game directory." >&2
    return 1
}

# --- main -------------------------------------------------------------------
source_dir="$SCRIPT_DIR/addon"
saved_path="$SCRIPT_DIR/bridge/gmod_path.txt"

if [[ ! -d "$source_dir" ]]; then
    echo "ERROR: missing addon/ folder at $source_dir" >&2
    exit 1
fi

game_dir="$(find_gmod "$1" "$saved_path")" || {
    echo "Installation failed: GarrysMod not found." >&2
    exit 1
}

destination="$game_dir/addons/pywire"

# --- confirm -----------------------------------------------------------------
if [[ -d "$destination" ]]; then
    read -r -p "PyWire already exists at $destination. Overwrite its files? [y/N] " answer
    if [[ ! "$answer" =~ ^[yY]$ ]]; then
        echo "Cancelled."
        exit 0
    fi
else
    read -r -p "Install PyWire into $destination? [Y/n] " answer
    if [[ "$answer" =~ ^[nN]$ ]]; then
        echo "Cancelled."
        exit 0
    fi
fi

# --- copy --------------------------------------------------------------------
mkdir -p "$destination"
cp -R "$source_dir/." "$destination/"

# save path for future installs
mkdir -p "$SCRIPT_DIR/bridge"
printf '%s' "$game_dir" > "$saved_path"

echo ""
echo "PyWire Core 2.0 installed. Close the old bridge, start the NEW START_BRIDGE.bat (or START_BRIDGE.sh), then launch or restart GMod."
echo "A portable CPython runtime is included. If it cannot start, install Python 3.10+ from https://www.python.org/downloads/"
