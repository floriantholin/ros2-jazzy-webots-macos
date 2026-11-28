#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Uninstall Webots and webots_ros2_driver on macOS
# Usage: ./uninstall_webots_ros2.sh [ros2_workspace_path]
# ==============================================================================

ROS2_WS="${1:-$HOME/ros2_ws}"
WEBOTS_DIR="$HOME/webots"

echo "=== 1. Stop Webots and remove temporary directories ==="
pkill -9 -f '/Contents/MacOS/webots' 2>/dev/null || true
rm -rf "/tmp/webots/$USER"
rmdir "/tmp/webots" 2>/dev/null || true
rm -f "$HOME/.wget-hsts"
rm -rf "$HOME/Library/Application Support/Cyberbotics" "$HOME/Library/Caches/Cyberbotics"
rm -f "$HOME/Library/Preferences"/com.cyberbotics.Webots*.plist

echo "=== 2. Remove Webots ($WEBOTS_DIR) ==="
if [[ -d "$WEBOTS_DIR" ]]; then
  rm -rf "$WEBOTS_DIR"
  echo "✅ Removed $WEBOTS_DIR."
fi

echo "=== 3. Remove webots_ros2 from the workspace ($ROS2_WS) ==="
rm -rf "$ROS2_WS/src/webots_ros2"
rm -rf "$ROS2_WS/build"/webots_ros2* "$ROS2_WS/install"/webots_ros2*

if command -v brew &>/dev/null && brew list ros2-jazzy &>/dev/null; then
  ROS2_PREFIX="$(brew --prefix ros2-jazzy)"
  rm -f "$ROS2_PREFIX/lib/Contents"
  echo "✅ Removed the $ROS2_PREFIX/lib/Contents symlink."
fi

echo "=== 4. Remove the Webots configuration from ~/.zshrc ==="
if [[ -f "$HOME/.zshrc" ]]; then
  cp "$HOME/.zshrc" "$HOME/.zshrc.bak.webots"
  grep -v -E 'WEBOTS_HOME|WEBOTS_TMPDIR|/tmp/webots|Charge Webots|Configure native Webots and its IPC directory for ros2_supervisor' "$HOME/.zshrc.bak.webots" > "$HOME/.zshrc" || true
  rm -f "$HOME/.zshrc.bak.webots"
  echo "✅ Removed Webots variables from ~/.zshrc."
fi

echo "=== 5. Remove unused build dependencies ==="
if command -v brew &>/dev/null; then
  for pkg in swig wget protobuf; do
    if brew list "$pkg" &>/dev/null && [[ -z "$(brew uses --installed "$pkg")" ]]; then
      brew uninstall "$pkg"
    fi
  done
  brew autoremove 2>/dev/null || true
fi

echo "✅ Uninstalled Webots and webots_ros2_driver."
