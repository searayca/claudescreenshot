#!/usr/bin/env bash
# Copyright (c) 2025-2026 Greg Ames/Ames & Associates. Licensed under the Coffee Right License — see LICENSE.
# Project: ClaudeScreenShot | Filename: install.sh
#
# One-line installer (Intel + Apple Silicon):
#   curl -fsSL https://raw.githubusercontent.com/searayca/claudescreenshot/main/install.sh | bash
# Uninstall:
#   curl -fsSL https://raw.githubusercontent.com/searayca/claudescreenshot/main/install.sh | bash -s -- --uninstall
set -euo pipefail

REPO="searayca/claudescreenshot"
RELEASES_PAGE="https://github.com/${REPO}/releases"
APP_NAME="ClaudeScreenShot.app"
DEFAULTS_DOMAIN="com.ames.claudescreenshot"

uninstall() {
  echo "ClaudeScreenShot uninstaller"
  REMOVED=0

  # CSS_NO_KILL=1 skips stopping the live process (used for automated tests).
  if [ -z "${CSS_NO_KILL:-}" ] && pkill -x ClaudeScreenShot 2>/dev/null; then
    echo "Stopped the running ClaudeScreenShot process."
    REMOVED=1
  fi

  for dir in "/Applications" "${HOME}/Applications"; do
    if [ -e "${dir}/${APP_NAME}" ]; then
      rm -rf "${dir}/${APP_NAME}"
      echo "Removed ${dir}/${APP_NAME}"
      REMOVED=1
    fi
  done

  if defaults read "${DEFAULTS_DOMAIN}" >/dev/null 2>&1; then
    defaults delete "${DEFAULTS_DOMAIN}" 2>/dev/null || true
    echo "Removed saved settings (${DEFAULTS_DOMAIN})."
    REMOVED=1
  fi

  if [ "${REMOVED}" -eq 0 ]; then
    echo "Nothing to remove — ClaudeScreenShot was not found on this Mac."
  else
    echo ""
    echo "ClaudeScreenShot has been uninstalled. Thanks for trying it!"
    echo "Feedback is always welcome: claudescreenshot@ac44.com"
  fi
  exit 0
}

if [ "${1:-}" = "--uninstall" ]; then
  uninstall
fi

echo "ClaudeScreenShot installer — looking up the latest release..."
# Release asset name pattern: ClaudeScreenShot-<version>.zip (e.g. ClaudeScreenShot-1.0.0.zip)
ASSET_URL=$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
  | grep -o '"browser_download_url"[^"]*"[^"]*ClaudeScreenShot-[^"]*\.zip"' \
  | sed 's/.*"\(https[^"]*\)"/\1/' | head -n1)

if [ -z "${ASSET_URL}" ]; then
  echo "ERROR: could not find the ClaudeScreenShot .zip in the latest release." >&2
  echo "Download it manually from: ${RELEASES_PAGE}" >&2
  exit 1
fi

TMPDIR_CSS=$(mktemp -d)
trap 'rm -rf "$TMPDIR_CSS"' EXIT

echo "Downloading ${ASSET_URL} ..."
if ! curl -fL --progress-bar -o "${TMPDIR_CSS}/css.zip" "${ASSET_URL}"; then
  echo "ERROR: download failed. Grab the zip yourself from: ${RELEASES_PAGE}" >&2
  exit 1
fi
ditto -x -k "${TMPDIR_CSS}/css.zip" "${TMPDIR_CSS}/extracted"

# Install dir: INSTALL_DIR override > replace an EXISTING install in place
# (so upgrades never leave a stale duplicate copy behind) > /Applications >
# ~/Applications fallback.
if [ -z "${INSTALL_DIR:-}" ]; then
  if [ -e "/Applications/${APP_NAME}" ]; then
    INSTALL_DIR="/Applications"
  elif [ -e "${HOME}/Applications/${APP_NAME}" ]; then
    INSTALL_DIR="${HOME}/Applications"
  elif [ -w /Applications ]; then
    INSTALL_DIR="/Applications"
  else
    INSTALL_DIR="${HOME}/Applications"
  fi
fi
mkdir -p "${INSTALL_DIR}"
DEST="${INSTALL_DIR}/${APP_NAME}"

UPGRADING=0
if [ -e "${DEST}" ]; then
  UPGRADING=1
  # Only on a real upgrade: stop the running copy before replacing it.
  # CSS_NO_KILL=1 skips the kill (used for automated tests).
  if [ -z "${CSS_NO_KILL:-}" ]; then
    pkill -x ClaudeScreenShot 2>/dev/null || true
  fi
  rm -rf "${DEST}"
fi

cp -R "${TMPDIR_CSS}/extracted/${APP_NAME}" "${DEST}"
xattr -dr com.apple.quarantine "${DEST}" 2>/dev/null || true

# CSS_NO_LAUNCH=1 skips launching (used for automated install tests).
if [ -z "${CSS_NO_LAUNCH:-}" ]; then
  open "${DEST}"
fi

echo ""
echo "ClaudeScreenShot installed to: ${DEST}"
[ "${UPGRADING}" -eq 1 ] && echo "(Upgraded existing copy and relaunched.)"
echo "First run: a welcome dialog asks which folder to watch (your Mac's screenshot folder is the default)."
echo "When the first screenshot lands, macOS will ask for permission to access that folder — click Allow."
echo "Re-enable later via System Settings > Privacy & Security > Files and Folders."
echo "Questions or problems: claudescreenshot@ac44.com"
echo "Like it? Buy me a coffee → https://buymeacoffee.com/claudescreenshot"
