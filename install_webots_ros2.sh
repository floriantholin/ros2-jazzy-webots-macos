#!/usr/bin/env bash
set -euo pipefail

export GIT_TERMINAL_PROMPT=0
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="credential.helper"
export GIT_CONFIG_VALUE_0=""

# ==============================================================================
# Install Webots and webots_ros2_driver natively for ROS 2 Jazzy on macOS
# Usage: ./install_webots_ros2.sh [ros2_workspace_path] [--clean] [--tested-webots] [--tested-webots-ros2]
# ==============================================================================

ROS2_WS="$HOME/ros2_ws"
WEBOTS_DIR="$HOME/webots"
CLEAN_BUILD=false
USE_TESTED_WEBOTS=false
TESTED_WEBOTS_COMMIT="4a5aa0666d8caf0ce08f6886ffed8e30fbee6034"
USE_TESTED_WEBOTS_ROS2=false
TESTED_WEBOTS_ROS2_COMMIT="296540e166eddc72c55e81b85801b7cebb72bde7"
PYTHON_BIN="/Library/Frameworks/Python.framework/Versions/3.11/bin/python3.11"

for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN_BUILD=true ;;
    --tested-webots) USE_TESTED_WEBOTS=true ;;
    --tested-webots-ros2) USE_TESTED_WEBOTS_ROS2=true ;;
    *) ROS2_WS="$arg" ;;
  esac
done
[[ "$ROS2_WS" == /* ]] || ROS2_WS="$PWD/$ROS2_WS"
BRIDGE_DIR="$ROS2_WS/src/webots_ros2"

check_tested_checkout() {
  local directory="$1" commit="$2"
  if [[ -e "$directory" || -L "$directory" ]]; then
    if [[ ! -e "$directory/.git" ]] ||
       [[ "$(git -C "$directory" rev-parse --verify HEAD 2>/dev/null)" != "$commit" ]]; then
      echo "❌ Could not verify tested commit $commit in $directory." >&2
      echo "Move the existing checkout before retrying." >&2
      return 1
    fi
  fi
}

clone_tested_checkout() (
  local repo="$1" directory="$2" commit="$3" clone_dir
  clone_dir="$(mktemp -d "${directory%/*}/.${directory##*/}.XXXXXXXX")"
  trap 'rm -rf "$clone_dir"' EXIT
  git -C "$clone_dir" init --quiet
  git -C "$clone_dir" remote add origin "$repo"
  git -C "$clone_dir" fetch --depth 1 origin "$commit"
  git -C "$clone_dir" checkout --detach FETCH_HEAD
  git -C "$clone_dir" submodule update --init --recursive --depth 1 --jobs 8
  mv "$clone_dir" "$directory"
)

if [[ "$USE_TESTED_WEBOTS" == true ]]; then
  check_tested_checkout "$WEBOTS_DIR" "$TESTED_WEBOTS_COMMIT"
fi
if [[ "$USE_TESTED_WEBOTS_ROS2" == true ]]; then
  check_tested_checkout "$BRIDGE_DIR" "$TESTED_WEBOTS_ROS2_COMMIT"
fi

echo "=== 0. Check prerequisites ==="
if [[ "$(uname -s)" != "Darwin" || "$(uname -m)" != "arm64" ]]; then
  echo "❌ This script requires an Apple Silicon Mac (arm64)."
  exit 1
fi

if ! xcode-select -p &>/dev/null; then
  echo "❌ Xcode Command Line Tools are missing. Run xcode-select --install"
  exit 1
fi

if ! command -v brew &>/dev/null; then
  echo "❌ Homebrew was not found. Download it from https://brew.sh"
  exit 1
fi

if [[ ! -x "$PYTHON_BIN" ]]; then
  echo "❌ Python 3.11 from python.org was not found at $PYTHON_BIN"
  exit 1
fi

if ! brew list ros2-jazzy &>/dev/null; then
  echo "❌ ros2-jazzy is not installed through Homebrew (brew install ros2-jazzy)."
  exit 1
fi

if [[ -d "/Applications/Webots.app" ]]; then
  echo "⚠️  Found /Applications/Webots.app. Set WEBOTS_HOME to $WEBOTS_DIR/Contents to use the locally built simulator."
fi

ROS2_PREFIX="$(brew --prefix ros2-jazzy)"
export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"

echo "=== 1. Install dependencies and clone Webots ==="
brew install cmake swig wget protobuf
"$PYTHON_BIN" -m pip install --upgrade pillow

if [[ ! -d "$WEBOTS_DIR" ]]; then
  REPO_WEBOTS=$(echo "https://github-com/cyberbotics/webots-git" | tr '-' '.')
  if [[ "$USE_TESTED_WEBOTS" == true ]]; then
    clone_tested_checkout "$REPO_WEBOTS" "$WEBOTS_DIR" "$TESTED_WEBOTS_COMMIT"
  else
    git clone --depth 1 --recurse-submodules -j8 "$REPO_WEBOTS" "$WEBOTS_DIR"
  fi
else
  echo "ℹ️  $WEBOTS_DIR already exists. Skipping the clone."
fi

echo "=== 2. Build Webots natively (allow 10 to 20 minutes depending on your Mac) ==="
cd "$WEBOTS_DIR"
export WEBOTS_HOME="$WEBOTS_DIR"
set +u
# shellcheck disable=SC1091
source scripts/install/bash_profile.mac
set -u
make -j"$(sysctl -n hw.ncpu)"

# Create the wrapper scripts expected by webots_ros2_driver
printf '#!/bin/sh\nexec "%s/Contents/MacOS/webots" "$@"\n' "$WEBOTS_DIR" > "$WEBOTS_DIR/Contents/webots"
printf '#!/bin/sh\nexec "%s/Contents/MacOS/webots-controller" "$@"\n' "$WEBOTS_DIR" > "$WEBOTS_DIR/Contents/webots-controller"
chmod +x "$WEBOTS_DIR/Contents/webots" "$WEBOTS_DIR/Contents/webots-controller"

echo "=== 3. Clone webots_ros2_driver and apply macOS patches ==="
mkdir -p "$ROS2_WS/src"
cd "$ROS2_WS/src"

if [[ ! -d "$BRIDGE_DIR" ]]; then
  REPO_ROS2=$(echo "https://github-com/cyberbotics/webots_ros2-git" | tr '-' '.')
  if [[ "$USE_TESTED_WEBOTS_ROS2" == true ]]; then
    clone_tested_checkout "$REPO_ROS2" "$BRIDGE_DIR" "$TESTED_WEBOTS_ROS2_COMMIT"
  else
    git clone --depth 1 --recurse-submodules -j8 "$REPO_ROS2"
  fi
else
  echo "ℹ️  $BRIDGE_DIR already exists. Skipping the clone."
fi

DRIVER_DIR="$ROS2_WS/src/webots_ros2/webots_ros2_driver"

# Skip unused packages during workspace-wide colcon builds
for d in "$ROS2_WS/src/webots_ros2"/*/; do
  [[ "$(basename "$d")" != "webots_ros2_driver" ]] && touch "$d/COLCON_IGNORE"
done

# 1. Adjust the Python version required by CMake (3.12 -> 3.11)
sed -E -i '' 's/find_package\(Python 3\.[0-9]+ EXACT/find_package(Python 3.11 EXACT/g' "$DRIVER_DIR/CMakeLists.txt"

# 2. Disable reading /proc/<pid>/cmdline on macOS in Driver.cpp
"$PYTHON_BIN" - "$DRIVER_DIR/src/Driver.cpp" << 'EOF'
import sys
from pathlib import Path

p = Path(sys.argv[1])
txt = p.read_text()
if '/proc/' in txt and '#ifndef __APPLE__' not in txt:
    start = '  // The parent process must be ros2 run.'
    end = r'                                    "Please use the new WebotsController node instead.\033[0m");'
    if start in txt and end in txt:
        txt = txt.replace(start, '#ifndef __APPLE__\n' + start, 1).replace(end, end + '\n#endif', 1)
        p.write_text(txt)
        print('✅ Patched Driver.cpp.')
    else:
        print('⚠️  Driver.cpp has changed. Check how it reads /proc/ on macOS.')
else:
    print('ℹ️  Driver.cpp is already compatible with macOS. Skipping the patch.')
EOF

# 3. Create the CMake post-install script for rpaths and code signing
cat << 'EOF' > "$DRIVER_DIR/macos_post_install.cmake"
if(APPLE)
  message(STATUS "[macOS] Setting rpaths and signing webots_ros2_driver...")
  execute_process(
    COMMAND brew --prefix ros2-jazzy
    OUTPUT_VARIABLE ROS2_PREFIX
    OUTPUT_STRIP_TRAILING_WHITESPACE
  )
  file(GLOB_RECURSE LIBS
    "${CMAKE_INSTALL_PREFIX}/*.dylib"
    "${CMAKE_INSTALL_PREFIX}/*.so"
  )
  foreach(f ${LIBS})
    execute_process(COMMAND install_name_tool -add_rpath "${ROS2_PREFIX}/lib" "${f}" ERROR_QUIET)
    execute_process(COMMAND install_name_tool -add_rpath "${CMAKE_INSTALL_PREFIX}/lib/controller" "${f}" ERROR_QUIET)
    execute_process(COMMAND install_name_tool -add_rpath "$ENV{HOME}/webots/Contents/lib/controller" "${f}" ERROR_QUIET)
    execute_process(COMMAND codesign --force -s - "${f}" ERROR_QUIET)
  endforeach()
endif()
EOF

# 4. Register the script in CMakeLists.txt
if ! grep -q "macos_post_install.cmake" "$DRIVER_DIR/CMakeLists.txt"; then
  cat << 'EOF' >> "$DRIVER_DIR/CMakeLists.txt"

# --- Automatic macOS post-install processing (rpaths and code signing) ---
if(APPLE)
  install(SCRIPT "${CMAKE_CURRENT_SOURCE_DIR}/macos_post_install.cmake")
endif()
EOF
fi

echo "=== 4. Link Homebrew ROS 2 libraries and build the bridge ==="
ln -sfn "$WEBOTS_DIR/Contents" "$ROS2_PREFIX/lib/Contents"

find -L "$ROS2_PREFIX/lib" -type f \( -name "*.dylib" -o -name "*.so" \) | while read -r f; do
  chmod u+w "$f" 2>/dev/null || true
  install_name_tool -add_rpath "$ROS2_PREFIX/lib" "$f" 2>/dev/null || true
  codesign --force -s - "$f" 2>/dev/null || true
done

# Load the ROS 2 environment from Bash
set +u
# shellcheck disable=SC1091
source "$ROS2_PREFIX/setup.sh"
set -u

cd "$ROS2_WS"
export WEBOTS_HOME="$WEBOTS_DIR/Contents"
colcon build --packages-select webots_ros2_driver \
  --cmake-args -DPython_EXECUTABLE="$PYTHON_BIN" -DPython3_EXECUTABLE="$PYTHON_BIN"

if [[ "$CLEAN_BUILD" == true ]]; then
  echo "=== 5. Clean up build intermediates ==="
  rm -rf "$WEBOTS_DIR/.git"
  find "$WEBOTS_DIR/dependencies" -maxdepth 2 -type f \( -name "*.dmg" -o -name "*.zip" -o -name "*.tar.*" \) -delete 2>/dev/null || true
  find "$WEBOTS_DIR/src" "$WEBOTS_DIR/projects" -type d -name "build" -exec rm -rf {} + 2>/dev/null || true
  rm -rf "$HOME/Qt"
fi

mkdir -p "/tmp/webots/$USER"

ZSHRC="$HOME/.zshrc"
touch "$ZSHRC"
if ! grep -q "WEBOTS_HOME" "$ZSHRC"; then
  cat << EOF >> "$ZSHRC"

# Configure native Webots and its IPC directory for ros2_supervisor
export WEBOTS_HOME="$WEBOTS_DIR/Contents"
mkdir -p "/tmp/webots/\$USER"
export WEBOTS_TMPDIR="/tmp/webots/\$USER"
EOF
  echo "✅ Added Webots variables to $ZSHRC."
else
  echo "ℹ️  Webots variables already exist in $ZSHRC."
fi

echo ""
echo "=============================================================================="
echo "✅ Installation complete."
echo "Reload your terminal with source ~/.zshrc"
echo "=============================================================================="
