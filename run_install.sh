#!/bin/bash
# run_install.sh — Unix wrapper for PyWire Core 2.0 (macOS/Linux).
# Mirrors INSTALL.bat (Windows). Calls install.sh to find Garry's Mod and copy the addon.
# NOTE: uses a distinct filename from "install.sh" because Windows is case-insensitive.
set -e
cd "$(dirname "$0")"
chmod +x install.sh 2>/dev/null || true
bash install.sh "$@"
