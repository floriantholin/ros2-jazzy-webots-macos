# Install ROS 2 Jazzy on Apple Silicon

For the scripted install, follow the [quick start](./README.md#quick-start). Use this guide if you want to install Jazzy manually or inspect what the installer configures.

If you only want to run the prebuilt Jazzy packages, follow [idesign0's Homebrew installation instructions](https://github.com/idesign0/ros2_macOS#-homebrew-installation-recommended) and the tap's [Python setup](https://github.com/idesign0/homebrew-ros2#prerequisites).

## 1. Install the prerequisites

Use an Apple Silicon Mac with Homebrew under `/opt/homebrew` and the Xcode Command Line Tools (`xcode-select --install`). Run the [Python 3.11.9 macOS universal2 installer](https://www.python.org/downloads/release/python-3119/). In Finder, open `/Applications/Python 3.11/` and double-click `Install Certificates.command`.

The Jazzy binaries expect the Python framework at `/Library/Frameworks/Python.framework/Versions/3.11`. Use the python.org interpreter for ROS 2 packages and colcon even if you use a different Python for other projects.

## 2. Install dependencies and Jazzy

Install CMake, Ninja, pkgconf, Git, and colcon as part of the development environment. The installer sets them up automatically so you can build packages in your workspace, including the Webots driver.

The Python packages `transforms3d`, `scipy`, and `tf_transformations` are used by some simulation and robotics packages shipped with Jazzy.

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

For a workspace at a different path, update the two paths on the last command. The Cyclone DDS profile above keeps discovery on this Mac via `lo0`. Leave `ROS_AUTOMATIC_DISCOVERY_RANGE` and `ROS_LOCALHOST_ONLY` unset when using this profile. For discovery across Macs or robots, see the [networking guide](./RMW_NETWORKING.md).

Jazzy's `setup.zsh` configures the bundled Gazebo Harmonic. If Gazebo opens with a blank 3D view, check for old `GZ_*` or `QML2_IMPORT_PATH` exports in `~/.zshrc` that point to a previous Gazebo installation. Remove those overrides and open a new terminal. [Gazebo setup in the Homebrew tap](https://github.com/idesign0/homebrew-ros2#gazebo)

## 4. Verify the installation

```zsh
source ~/.zshrc
```

If you use the on-demand template, run `ros2-on` before the checks below, else repeat the setup in each new test terminal.

```zsh
command -v python3
ros2 --help
```

The Python command should resolve to the python.org 3.11 framework.

### Check communication between nodes

Run the talker in one terminal and the listener in another. The listener should print the messages sent by the talker.

```zsh
ros2 run demo_nodes_cpp talker
```

```zsh
ros2 run demo_nodes_cpp listener
```

### Navigate a TurtleBot3 in Gazebo from RViz2

This demo uses the TurtleBot3 Waffle, sandbox world, and map bundled with the Jazzy package from idesign0. Load the same Jazzy environment in all three terminals and keep each command running.

**Terminal 1. Start Gazebo’s server and Nav2.** Expand the bundled world with its scene broadcaster enabled so the separate Gazebo window can display it. The launch starts the server, spawns the robot, and brings up Nav2.

```zsh
demo_dir="$(mktemp -d -t jazzy-tb3)" &&
xacro -o "$demo_dir/world.sdf" \
  "$(ros2 pkg prefix --share nav2_minimal_tb3_sim)/worlds/tb3_sandbox.sdf.xacro" \
  headless:=false &&
ros2 launch nav2_bringup tb3_simulation_launch.py \
  world:="$demo_dir/world.sdf" headless:=True use_rviz:=False use_composition:=False
```

**Terminal 2. Open Gazebo’s window.** On macOS, Gazebo Sim requires the server (`-s`) and GUI (`-g`) to run in separate processes. The launch above already starts the server. [Gazebo macOS issue](https://github.com/gazebosim/gz-sim/issues/44)

```zsh
gz sim -g
```

**Terminal 3. Open RViz2 with Nav2’s configuration.**

```zsh
ros2 launch nav2_bringup rviz_launch.py use_sim_time:=true
```

In RViz2, use **2D Pose Estimate** to set the robot’s initial position and heading near its spawn point (`x=-2.0`, `y=-0.5`, facing along positive X). Wait for the laser scan to align with the map, then use **Nav2 Goal** to choose a nearby point in clear space. The robot should follow the planned path in Gazebo.

Next, follow the [Webots installation guide](./INSTALL_WEBOTS_MACOS.md), or see the [uninstall instructions](./README.md#uninstall) to remove Jazzy. [Homebrew tap](https://github.com/idesign0/homebrew-ros2)
