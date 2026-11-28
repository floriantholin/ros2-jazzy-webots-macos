#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Uninstall ROS 2 Jazzy and optionally Python 3.11 (python.org) on macOS
# Usage: ./uninstall_ros2_jazzy.sh [ros2_workspace_path] [--delete-ws] [--keep-python]
# ==============================================================================

ROS2_WS="$HOME/ros2_ws"
DELETE_WS=false
KEEP_PYTHON=false

for arg in "$@"; do
  case "$arg" in
    --delete-ws) DELETE_WS=true ;;
    --keep-python) KEEP_PYTHON=true ;;
    *) ROS2_WS="$arg" ;;
  esac
done

echo "=== 1. Uninstall ROS 2 Jazzy and its Homebrew tap ==="
if command -v brew &>/dev/null; then
  if brew list ros2-jazzy &>/dev/null; then
    brew uninstall ros2-jazzy
    echo "✅ Uninstalled ros2-jazzy."
  fi
  brew untap idesign0/ros2 2>/dev/null || true

  for pkg in graphicsmagick ninja pkgconf cmake; do
    if brew list "$pkg" &>/dev/null && [[ -z "$(brew uses --installed "$pkg")" ]]; then
      brew uninstall "$pkg"
    fi
  done
  brew autoremove 2>/dev/null || true
fi

echo "=== 2. Python 3.11 (python.org) and its pip packages ==="
if [[ "$KEEP_PYTHON" == true ]]; then
  echo "ℹ️  Kept Python 3.11 and its pip packages."
elif [[ -d "/Library/Frameworks/Python.framework/Versions/3.11" || -d "/Applications/Python 3.11" ]]; then
  echo "🔑 An administrator password is required to remove the Python 3.11 framework."
  sudo rm -rf "/Library/Frameworks/Python.framework/Versions/3.11"
  sudo rm -rf "/Applications/Python 3.11"
  sudo find /usr/local/bin -lname '/Library/Frameworks/Python.framework/Versions/3.11/*' -delete 2>/dev/null || true

  # Remove the Current symlink if it is now broken
  if [[ -L "/Library/Frameworks/Python.framework/Versions/Current" && ! -e "/Library/Frameworks/Python.framework/Versions/Current" ]]; then
    sudo rm -f "/Library/Frameworks/Python.framework/Versions/Current"
  fi

  # Remove the Python.framework directory if it is now empty
  if [[ -d "/Library/Frameworks/Python.framework/Versions" ]] && [[ -z "$(ls -A /Library/Frameworks/Python.framework/Versions)" ]]; then
    sudo rm -rf "/Library/Frameworks/Python.framework"
  fi

  # Remove the macOS package receipts
  for receipt in $(pkgutil --pkgs | grep -i 'org\.python\.Python.*3\.11' || true); do
    sudo pkgutil --forget "$receipt" >/dev/null
  done
  rm -rf "$HOME/Library/Python/3.11"
  echo "✅ Removed Python 3.11 and its pip packages."
fi

echo "=== 3. Remove configuration blocks from ~/.zshrc and ~/.zprofile ==="
if [[ -f "$HOME/.zshrc" ]] && grep -q "ROS 2 JAZZY" "$HOME/.zshrc" && grep -q "END ROS2" "$HOME/.zshrc"; then
  cp "$HOME/.zshrc" "$HOME/.zshrc.bak.ros2"
  awk '
    /^# =+$/ {
      if (has_prev) { print prev }
      prev = $0; has_prev = 1; next
    }
    has_prev && /ROS 2 JAZZY/ {
      has_prev = 0; skip = 1; next
    }
    has_prev {
      print prev; has_prev = 0
    }
    skip && /END ROS2/ { skip = 0; next }
    !skip { print }
    END { if (has_prev) print prev }
  ' "$HOME/.zshrc.bak.ros2" > "$HOME/.zshrc"
  rm -f "$HOME/.zshrc.bak.ros2"
  echo "✅ Removed the ROS 2 block from ~/.zshrc."
elif [[ -f "$HOME/.zshrc" ]] && grep -q "ROS 2 JAZZY" "$HOME/.zshrc"; then
  echo "⚠️  The END ROS2 marker was not found. Remove the ROS 2 block from ~/.zshrc manually."
fi

if [[ "$KEEP_PYTHON" == false && -f "$HOME/.zprofile" ]]; then
  cp "$HOME/.zprofile" "$HOME/.zprofile.bak.ros2"
  awk '
    /# Setting PATH for Python 3\.11/ { n=4 }
    n > 0 { n--; next }
    { print }
  ' "$HOME/.zprofile.bak.ros2" > "$HOME/.zprofile"
  rm -f "$HOME/.zprofile.bak.ros2"
  echo "✅ Removed the Python 3.11 block from ~/.zprofile."
fi

echo "=== 4. Remove user caches and logs ==="
pkill -f '_ros2_daemon' 2>/dev/null || true
rm -rf "$HOME/.ros" "$HOME/.gz" "$HOME/.sdformat"
if [[ "$KEEP_PYTHON" == false ]]; then
  rm -rf "$HOME/Library/Caches/pip"
fi
rm -f "$HOME/.ros2_enabled"

if [[ "$DELETE_WS" == true && -d "$ROS2_WS" ]]; then
  rm -rf "$ROS2_WS"
  echo "✅ Removed workspace $ROS2_WS."
else
  echo "ℹ️  Kept workspace $ROS2_WS. Use --delete-ws to remove it as well."
fi

echo ""
echo "=============================================================================="
echo "✅ Uninstallation complete. Open a new terminal."
echo "=============================================================================="
