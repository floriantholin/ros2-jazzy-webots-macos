#!/usr/bin/env bash
set -euo pipefail

export GIT_TERMINAL_PROMPT=0
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="credential.helper"
export GIT_CONFIG_VALUE_0=""

# ==============================================================================
# Install ROS 2 Jazzy natively on Apple Silicon macOS (arm64)
# Usage: ./install_ros2_jazzy.sh [ros2_workspace_path]
# ==============================================================================

ROS2_WS="${1:-$HOME/ros2_ws}"
PYTHON_BIN="/Library/Frameworks/Python.framework/Versions/3.11/bin/python3.11"

echo "=== 1. Check prerequisites ==="
if [[ "$(uname -s)" != "Darwin" || "$(uname -m)" != "arm64" ]]; then
  echo "❌ This script requires an Apple Silicon Mac (arm64)."
  exit 1
fi

if ! xcode-select -p &>/dev/null; then
  echo "❌ Xcode Command Line Tools are missing. Run xcode-select --install"
  exit 1
fi

if ! command -v brew &>/dev/null; then
  echo "❌ Homebrew was not found. Install it before continuing."
  exit 1
fi

if [[ ! -x "$PYTHON_BIN" ]]; then
  echo "❌ Python 3.11 from python.org was not found at $PYTHON_BIN"
  echo "👉 Download Python 3.11.9 (macOS universal2 .pkg) from https://www.python.org/downloads/release/python-3119/ and rerun this script."
  exit 1
fi

echo "=== 2. Homebrew dependencies and Python 3.11 packages ==="
brew update
brew install cmake ninja pkgconf graphicsmagick git

CERT_SCRIPT="/Applications/Python 3.11/Install Certificates.command"
[[ -f "$CERT_SCRIPT" ]] && "$CERT_SCRIPT" >/dev/null 2>&1 || true

export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"
"$PYTHON_BIN" -m pip install --upgrade pip
"$PYTHON_BIN" -m pip install \
  empy==3.3.4 \
  lark==1.1.1 \
  catkin_pkg \
  netifaces \
  osrf-pycommon \
  PyYAML \
  packaging \
  psutil \
  typeguard \
  jinja2 \
  lxml \
  numpy \
  argcomplete \
  typing_extensions \
  colcon-common-extensions \
  transforms3d \
  scipy

TF_REPO=$(echo "https://github-com/DLu/tf_transformations-git" | tr '-' '.')
"$PYTHON_BIN" -m pip install "git+$TF_REPO"

echo "=== 3. Install ROS 2 Jazzy with Homebrew ==="
brew tap idesign0/ros2
brew trust idesign0/ros2 2>/dev/null || true
brew trust osrf/simulation 2>/dev/null || true
brew install ros2-jazzy

ROS2_PREFIX="$(brew --prefix ros2-jazzy)"
GM_PREFIX="$(brew --prefix graphicsmagick)"
mkdir -p "$ROS2_WS/src"

echo "=== 4. Configure ~/.zshrc ==="
ZSHRC="$HOME/.zshrc"
touch "$ZSHRC"

if ! grep -q "ROS 2 JAZZY (macOS Apple Silicon)" "$ZSHRC"; then
  cat << EOF >> "$ZSHRC"

# ==============================================================================
# ROS 2 JAZZY (macOS Apple Silicon)
# ==============================================================================
export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:\$PATH"

# Load ROS 2 Jazzy, including Gazebo Harmonic and RViz2
source "$ROS2_PREFIX/setup.zsh"

# GraphicsMagick library path for reading Nav2 .pgm maps
export DYLD_LIBRARY_PATH="$GM_PREFIX/lib\${DYLD_LIBRARY_PATH:+:\$DYLD_LIBRARY_PATH}"

# Enable colcon completion
autoload -U bashcompinit && bashcompinit
eval "\$(register-python-argcomplete colcon)"

# Cyclone DDS middleware for large launches such as Nav2 and MoveIt
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp

# Mode A runs all nodes locally on this Mac using the lo0 loopback interface
export CYCLONEDDS_URI='<CycloneDDS><Domain><General><Interfaces><NetworkInterface name="lo0" multicast="true"/></Interfaces></General><Discovery><ParticipantIndex>none</ParticipantIndex></Discovery></Domain></CycloneDDS>'

# Mode B communicates with other computers and robots on the local network
# Replace lo0 with your network interface, usually en0. Use route get default | grep interface to check.
# export CYCLONEDDS_URI='<CycloneDDS><Domain><General><Interfaces><NetworkInterface name="en0" multicast="true"/></Interfaces></General><Discovery><ParticipantIndex>none</ParticipantIndex></Discovery></Domain></CycloneDDS>'

# Load the workspace automatically if it has been built
[[ -f "$ROS2_WS/install/local_setup.zsh" ]] && source "$ROS2_WS/install/local_setup.zsh"
# ==================== END ROS2 ======================
EOF
  echo "✅ Added configuration to $ZSHRC."
else
  echo "ℹ️  ROS 2 configuration already exists in $ZSHRC."
fi

echo "=== 5. Verify the installation ==="
set +u
# shellcheck disable=SC1091
source "$ROS2_PREFIX/setup.sh"
set -u

ros2 --help >/dev/null
echo ""
echo "=============================================================================="
echo "✅ ROS 2 Jazzy is installed and ready to use."
echo "Reload your terminal with source ~/.zshrc"
echo "=============================================================================="
