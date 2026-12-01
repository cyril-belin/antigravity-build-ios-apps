#!/usr/bin/env bash
set -euo pipefail

# Ensure macOS GUI processes (like Antigravity Language Server) find Homebrew,
# local user binaries, and common Node version managers.
EXTRA_PATHS=(
  "/opt/homebrew/bin"
  "/opt/homebrew/sbin"
  "/usr/local/bin"
  "$HOME/.local/bin"
  "$HOME/.volta/bin"
  "$HOME/.fnm/current/bin"
  "$HOME/.asdf/shims"
  "$HOME/.local/share/mise/shims"
)

if [[ -d "$HOME/.nvm/versions/node" ]]; then
  LATEST_NVM_BIN="$(find "$HOME/.nvm/versions/node" -maxdepth 2 -type d -name bin 2>/dev/null | sort -V | tail -n 1 || true)"
  if [[ -n "$LATEST_NVM_BIN" ]]; then
    EXTRA_PATHS+=("$LATEST_NVM_BIN")
  fi
fi

JOINED_PATHS="$(IFS=:; echo "${EXTRA_PATHS[*]}")"
export PATH="${JOINED_PATHS}:${PATH:-/usr/bin:/bin:/usr/sbin:/sbin}"

export XCODEBUILDMCP_ENABLED_WORKFLOWS="${XCODEBUILDMCP_ENABLED_WORKFLOWS:-simulator,simulator-management,ui-automation,debugging,swift-package,project-scaffolding,device,xcode-ide}"

if command -v xcodebuildmcp >/dev/null 2>&1; then
  exec xcodebuildmcp mcp "$@"
fi

if command -v npx >/dev/null 2>&1; then
  exec npx -y xcodebuildmcp@latest mcp "$@"
fi

echo "error: neither 'xcodebuildmcp' nor 'npx' was found in PATH ($PATH). Install Node.js and xcodebuildmcp (e.g. 'brew install node && npm install -g xcodebuildmcp@latest')." >&2
exit 1
