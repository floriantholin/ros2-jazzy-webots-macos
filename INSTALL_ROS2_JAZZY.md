# Install ROS 2 Jazzy on Apple Silicon

For the scripted install, follow the [quick start](./README.md#quick-start). Use this guide if you want to install Jazzy manually or inspect what the installer configures.

## 1. Install the prerequisites

Use an Apple Silicon Mac with Homebrew under `/opt/homebrew` and the Xcode Command Line Tools (`xcode-select --install`). Run the [Python 3.11.9 macOS universal2 installer](https://www.python.org/downloads/release/python-3119/). In Finder, open `/Applications/Python 3.11/` and double-click `Install Certificates.command`.

The Jazzy binaries expect the Python framework at `/Library/Frameworks/Python.framework/Versions/3.11`. Use the python.org interpreter for ROS 2 packages and colcon even if you use a different Python for other projects.

## 2. Install dependencies and Jazzy

```zsh
brew update
brew install cmake ninja pkgconf graphicsmagick git

PYTHON_BIN="/Library/Frameworks/Python.framework/Versions/3.11/bin/python3.11"
"$PYTHON_BIN" -m pip install --upgrade pip
"$PYTHON_BIN" -m pip install \
  empy==3.3.4 lark==1.1.1 catkin_pkg netifaces osrf-pycommon \
  PyYAML packaging psutil typeguard jinja2 lxml numpy argcomplete \
  typing_extensions colcon-common-extensions transforms3d scipy \
  "git+https://github.com/DLu/tf_transformations.git"

brew tap idesign0/ros2
brew trust idesign0/ros2 2>/dev/null || true
brew trust osrf/simulation 2>/dev/null || true
brew install ros2-jazzy

mkdir -p "$HOME/ros2_ws/src"
```

The Homebrew formula is keg-only. Use its setup script to make ROS 2 available in your shell.

## 3. Set up Zsh

Add the following block to `~/.zshrc` for automatic loading. For on-demand loading, use the [Zsh template](./ros2_zshrc_template.zsh) instead.

```zsh
# ROS 2 JAZZY (macOS Apple Silicon)
export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"
source "/opt/homebrew/opt/ros2-jazzy/setup.zsh"

# GraphicsMagick library path for Nav2 map loading
export DYLD_LIBRARY_PATH="/opt/homebrew/opt/graphicsmagick/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"

autoload -U bashcompinit && bashcompinit
eval "$(register-python-argcomplete colcon)"

# Keep DDS discovery on this Mac
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
export CYCLONEDDS_URI='<CycloneDDS><Domain><General><Interfaces><NetworkInterface name="lo0" multicast="true"/></Interfaces></General><Discovery><ParticipantIndex>none</ParticipantIndex></Discovery></Domain></CycloneDDS>'

[[ -f "$HOME/ros2_ws/install/local_setup.zsh" ]] && source "$HOME/ros2_ws/install/local_setup.zsh"
# ==================== END ROS2 ======================
```

For a workspace at a different path, update the two paths on the last command. For discovery across Macs or robots, see the [networking guide](./RMW_NETWORKING.md).

## 4. Verify the installation

```zsh
source ~/.zshrc
command -v python3
ros2 --help
rviz2
```

If you chose the on-demand template, run `ros2-on` after sourcing `~/.zshrc`. The Python command should resolve to the python.org 3.11 framework. RViz2 should open after the CLI check.

Next, follow the [Webots installation guide](./INSTALL_WEBOTS_MACOS.md), or see the [uninstall instructions](./README.md#uninstall) to remove Jazzy. [Homebrew tap](https://github.com/idesign0/homebrew-ros2)
