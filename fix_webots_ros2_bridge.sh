#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Repair the Webots ROS 2 bridge on macOS after a Homebrew upgrade
# Usage: ./fix_webots_ros2_bridge.sh [ros2_workspace_path] [--rebuild]
# ==============================================================================

ROS2_WS="$HOME/ros2_ws"
WEBOTS_DIR="$HOME/webots"
REBUILD_DRIVER=false
PYTHON_BIN="/Library/Frameworks/Python.framework/Versions/3.11/bin/python3.11"

for arg in "$@"; do
  case "$arg" in
    --rebuild) REBUILD_DRIVER=true ;;
    *) ROS2_WS="$arg" ;;
  esac
done

if ! command -v brew &>/dev/null || ! brew list ros2-jazzy &>/dev/null; then
  echo "❌ Homebrew or ros2-jazzy was not found."
  exit 1
fi

ROS2_PREFIX="$(brew --prefix ros2-jazzy)"

echo "=== 1. Stop leftover Webots processes and prepare the IPC directory ==="
pkill -9 -f '/Contents/MacOS/webots' 2>/dev/null || true
mkdir -p "/tmp/webots/$USER"

echo "=== 2. Restore the Webots symlink in ROS 2 ==="
if [[ -d "$WEBOTS_DIR/Contents" ]]; then
  ln -sfn "$WEBOTS_DIR/Contents" "$ROS2_PREFIX/lib/Contents"
  echo "✅ Restored $ROS2_PREFIX/lib/Contents -> $WEBOTS_DIR/Contents."
else
  echo "⚠️  $WEBOTS_DIR/Contents was not found. Skipping the symlink."
fi

echo "=== 3. Reapply rpaths and code signatures to Homebrew ROS 2 libraries ==="
find -L "$ROS2_PREFIX/lib" -type f \( -name "*.dylib" -o -name "*.so" \) | while read -r f; do
  chmod u+w "$f" 2>/dev/null || true
  install_name_tool -add_rpath "$ROS2_PREFIX/lib" "$f" 2>/dev/null || true
  codesign --force -s - "$f" 2>/dev/null || true
done
echo "✅ Patched and re-signed the ROS 2 libraries."

if [[ "$REBUILD_DRIVER" == true ]]; then
  echo "=== 4. Rebuild webots_ros2_driver ==="
  if [[ ! -x "$PYTHON_BIN" ]]; then
    echo "❌ Python 3.11 from python.org was not found at $PYTHON_BIN"
    exit 1
  fi
  export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"
  export WEBOTS_HOME="$WEBOTS_DIR/Contents"
  set +u
  # shellcheck disable=SC1091
  source "$ROS2_PREFIX/setup.sh"
  set -u
  cd "$ROS2_WS"
  colcon build --packages-select webots_ros2_driver --cmake-clean-cache \
    --cmake-args -DPython_EXECUTABLE="$PYTHON_BIN" -DPython3_EXECUTABLE="$PYTHON_BIN"
fi

echo "=== 5. Verify without DYLD_LIBRARY_PATH (macOS SIP check) ==="
export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"
set +u
# shellcheck disable=SC1091
source "$ROS2_PREFIX/setup.sh"
set -u

if [[ -f "$ROS2_WS/install/local_setup.sh" ]]; then
  set +u
  # shellcheck disable=SC1091
  source "$ROS2_WS/install/local_setup.sh"
  set -u
fi

if env -u DYLD_LIBRARY_PATH -u DYLD_FALLBACK_LIBRARY_PATH "$ROS2_PREFIX/bin/ros2" --help >/dev/null 2>&1; then
  echo "✅ ROS 2 CLI check passed."
else
  echo "❌ The rclpy loading check failed. Check your Python 3.11 installation."
  exit 1
fi
