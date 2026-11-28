# ==============================================================================
# ROS 2 JAZZY (On-demand setup and prompt badge for Powerlevel10k or standard Zsh)
# Usage: Replace the ROS 2 block in ~/.zshrc with the contents of this file.
# Commands: ros2-on | ros2-off | ros2-toggle
# Displays a 🤖 ROS2 (jazzy) badge on the right side of the prompt while enabled.
# ==============================================================================

_load_ros2_env() {
  # Avoid loading the environment twice in the same terminal
  [[ -n "${ROS_DISTRO:-}" ]] && return

  local ws_dir="${ROS2_WS:-$HOME/ros2_ws}"
  local webots_dir="${WEBOTS_DIR:-$HOME/webots}"

  # 1. Use Python 3.11 from python.org for pip3.11, rclpy, and colcon
  export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"

  # 2. Load ROS 2 Jazzy and add the GraphicsMagick library path for Nav2 .pgm maps
  source "/opt/homebrew/opt/ros2-jazzy/setup.zsh" 2>/dev/null
  export DYLD_LIBRARY_PATH="/opt/homebrew/opt/graphicsmagick/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"

  # 3. Enable colcon completion after sourcing setup.zsh
  autoload -U bashcompinit && bashcompinit
  eval "$(register-python-argcomplete colcon)"

  # 4. Cyclone DDS uses the lo0 loopback interface. Use en0 to communicate with other machines.
  #    ⚠️ Do not combine with ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST or ROS_LOCALHOST_ONLY
  export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
  export CYCLONEDDS_URI='<CycloneDDS><Domain><General><Interfaces><NetworkInterface name="lo0" multicast="true"/></Interfaces></General><Discovery><ParticipantIndex>none</ParticipantIndex></Discovery></Domain></CycloneDDS>'

  # 5. Load the workspace and enter it if the terminal starts in the home directory
  [[ "$PWD" == "$HOME" && -d "$ws_dir" ]] && cd "$ws_dir"
  [[ -f "$ws_dir/install/local_setup.zsh" ]] && source "$ws_dir/install/local_setup.zsh"

  # 6. Configure the native Webots build
  if [[ -d "$webots_dir/Contents" ]]; then
    export WEBOTS_HOME="$webots_dir/Contents"
    mkdir -p "/tmp/webots/$USER"
    export WEBOTS_TMPDIR="/tmp/webots/$USER"
  fi

  # 7. Workspace shortcuts
  alias src-workspace="source \"$ws_dir/install/local_setup.zsh\""
  alias colcon-build="(cd \"$ws_dir\" && colcon build --symlink-install) && src-workspace"

  colcon-build-packages() {
    local workspace="${ROS2_WS:-$HOME/ros2_ws}"
    if (( $# == 0 )); then
      echo "Usage: colcon-build-packages <package> [<package> ...]" >&2
      return 2
    fi
    (cd "$workspace" && colcon build --symlink-install --packages-select "$@") &&
      source "$workspace/install/local_setup.zsh"
  }
}

# Load ROS 2 automatically in new terminals when enabled
if [[ -f "$HOME/.ros2_enabled" ]]; then
  _load_ros2_env
fi

# Enable ROS 2 in this terminal and save the setting for future terminals
ros2-on() {
  touch "$HOME/.ros2_enabled"
  _load_ros2_env
  (( $+functions[p10k] )) || echo "🤖 ROS 2 Jazzy enabled"
}

# Disable ROS 2 for future terminals and restart this shell with a clean environment
ros2-off() {
  command -v ros2 &>/dev/null && ros2 daemon stop &>/dev/null
  rm -f "$HOME/.ros2_enabled"
  (( $+functions[p10k] )) || echo "💤 ROS 2 Jazzy disabled"
  exec env -i \
    HOME="$HOME" \
    USER="$USER" \
    LOGNAME="$LOGNAME" \
    SHELL="$SHELL" \
    TERM="$TERM" \
    COLORTERM="${COLORTERM:-}" \
    TMPDIR="$TMPDIR" \
    LANG="${LANG:-fr_FR.UTF-8}" \
    ITERM_SESSION_ID="${ITERM_SESSION_ID:-}" \
    ITERM_PROFILE="${ITERM_PROFILE:-}" \
    zsh -l
}

# Toggle ROS 2 on or off
ros2-toggle() {
  if [[ -f "$HOME/.ros2_enabled" ]]; then
    ros2-off
  else
    ros2-on
  fi
}

# Prompt badge for Powerlevel10k or standard Zsh
if (( $+functions[p10k] )); then
  prompt_ros2() {
    if [[ -n "${ROS_DISTRO:-}" ]]; then
      p10k segment -b blue -f white -i '🤖' -t "ROS2 ($ROS_DISTRO)"
    fi
  }
  typeset -ga POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS
  (( ${POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS[(Ie)ros2]} )) || POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS+=(ros2)
else
  setopt PROMPT_SUBST
  RPROMPT='${ROS_DISTRO:+%F{blue\}[🤖 ROS2 ($ROS_DISTRO)]%f }'"${RPROMPT:-}"
fi
# ==================== END ROS2 ======================
