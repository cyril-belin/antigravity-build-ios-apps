#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:${PATH:-/usr/bin:/bin:/usr/sbin:/sbin}"

echo "=== Antigravity build-ios-apps Plugin Doctor ==="

check_cmd() {
  local label="$1"
  local cmd="$2"
  local required="$3"
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "  [OK] %-20s -> %s\n" "$label" "$(command -v "$cmd")"
  elif [[ "$required" == "required" ]]; then
    printf "  [MISSING] %-15s -> required command '%s' not found\n" "$label" "$cmd"
    return 1
  else
    printf "  [WARN] %-18s -> optional command '%s' not found\n" "$label" "$cmd"
  fi
}

status=0
check_cmd "xcodebuild" "xcodebuild" required || status=1
check_cmd "xcrun" "xcrun" required || status=1
check_cmd "swift" "swift" required || status=1
check_cmd "node" "node" required || status=1
check_cmd "npx" "npx" required || status=1
check_cmd "xcodebuildmcp" "xcodebuildmcp" required || status=1
check_cmd "serve-sim" "serve-sim" optional || true
check_cmd "ettrace" "ettrace" optional || true
check_cmd "xcbeautify" "xcbeautify" optional || true
check_cmd "leaks" "leaks" required || status=1
check_cmd "dwarfdump" "dwarfdump" required || status=1
check_cmd "python3" "python3" required || status=1

echo ""
echo "Xcode version:"
xcodebuild -version | sed 's/^/  /'

echo ""
echo "XcodeBuildMCP version:"
echo "  $(xcodebuildmcp --version 2>/dev/null || echo 'unknown')"

echo ""
echo "Available iOS Simulators (first 10):"
if xcrun simctl list devices available >/tmp/agy_sim_check.$$ 2>&1; then
  grep -E 'iPhone|iPad|-- iOS' /tmp/agy_sim_check.$$ | head -n 10 | sed 's/^/  /'
else
  echo "  [NOTE] CoreSimulator XPC unavailable in sandboxed shell; run with BypassSandbox: true in Antigravity."
fi
rm -f /tmp/agy_sim_check.$$

exit "$status"
