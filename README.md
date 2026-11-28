# Install ROS 2 Jazzy and Webots Natively on Apple Silicon

Install ROS 2 Jazzy via Homebrew and build Webots and its ROS 2 driver locally for `arm64`. Everything runs directly on macOS without Docker, a virtual machine, or Rosetta. Tested on an M4 running macOS 27.2.

## Quick start

### 1. Install the prerequisites

- Install the Xcode Command Line Tools with `xcode-select --install`.
- Install [Homebrew](https://brew.sh/) under `/opt/homebrew`.
- Install [Python 3.11.9](https://www.python.org/downloads/release/python-3119/) using the macOS universal2 installer. In Finder, open `/Applications/Python 3.11/` and double-click `Install Certificates.command`. The ROS 2 package expects the **python.org framework**.

### 2. Install ROS 2 Jazzy

Clone this repository, open its directory in Zsh, and run:

```zsh
./install_ros2_jazzy.sh ~/ros2_ws
```

Jazzy includes RViz2, Nav2, MoveIt 2, and Gazebo Harmonic. If that covers your setup, you can stop here.

### 3. Install Webots and its ROS 2 driver

```zsh
./install_webots_ros2.sh ~/ros2_ws --clean
```

The Webots build typically takes 10–20 minutes. See the [Webots guide](./INSTALL_WEBOTS_MACOS.md#1-build-webots-and-the-driver) for what `--clean` removes.

### Verify the installation

Open a new terminal and check Jazzy. If you installed Webots, also check the driver.

```zsh
ros2 --help
ros2 pkg prefix webots_ros2_driver
```

The second command should return `~/ros2_ws/install/webots_ros2_driver` with your home directory expanded.

For a full check, follow the [verification demos in the Jazzy guide](./INSTALL_ROS2_JAZZY.md#4-verify-the-installation). They cover ROS 2 messaging with talker and listener, and TurtleBot3 navigation with Nav2, RViz2, and Gazebo.

## macOS fixes included

- **Webots startup** — Builds Webots from source with the upstream TCP port check fix for macOS 27. The tested simulator revision includes this fix.
- **Native controllers** — Builds the simulator and controller in `arm64` and creates the wrappers expected by the ROS 2 driver.
- **Bridge compatibility** — Uses Python 3.11 for the driver build and guards the Linux-specific `/proc/<pid>/cmdline` lookup on macOS.
- **Library loading** — Creates the Webots symlink used by Homebrew ROS 2, sets library search paths, and applies ad-hoc signatures so controllers can load their libraries under macOS System Integrity Protection.
- **Simulator connection** — Sets a shared IPC directory for Webots and the ROS 2 supervisor.
- **ROS 2 setup** — Installs additional Python dependencies used by some ROS 2 simulation and robotics packages, configures GraphicsMagick for Nav2 maps, and uses Cyclone DDS over the loopback interface for local simulations.

## Installation guides

- [ROS 2 Jazzy on macOS](./INSTALL_ROS2_JAZZY.md) covers the manual installation, shell setup, and CLI checks.
- [Webots on macOS](./INSTALL_WEBOTS_MACOS.md) covers build options, the macOS patches, and how to verify the bridge with a simulation.
- [ROS 2 networking](./RMW_NETWORKING.md) covers communication with other machines. The default Cyclone DDS configuration uses the local loopback interface.

## Optional Zsh setup

By default, the installer loads ROS 2 every time you open a terminal. This can add about a second to Zsh startup. For on-demand loading, replace the existing `# ROS 2 JAZZY` block in `~/.zshrc` with the [Zsh template](./ros2_zshrc_template.zsh) or its [French version](./ros2_zshrc_template.fr.zsh), then open a new terminal.

The template targets `~/ros2_ws` by default. The build shortcuts always run from the workspace root, even when called from another directory. Set `ROS2_WS` before enabling ROS 2 if you use a different workspace.

| Command | What it does |
| --- | --- |
| `ros2-on`, `ros2-off`, `ros2-toggle` | Enable, disable, or toggle ROS 2. Enabling also loads the built workspace and sets the Webots variables when Webots is installed. |
| `src-workspace` | Reloads the workspace in the current terminal. |
| `colcon-build` | Builds the entire workspace with `--symlink-install`, then reloads it. |
| `colcon-build-packages package_a package_b` | Builds the selected packages with `--symlink-install`, then reloads the workspace. |

The template also sets up Python 3.11, Cyclone DDS, the GraphicsMagick library path, and colcon completion. The enabled state persists across new terminals in `~/.ros2_enabled`. If you use the Powerlevel10k theme, a **🤖 ROS2 (jazzy)** badge appears on the right when ROS 2 is active.

## Maintenance

### Repair the bridge after upgrading ROS 2

A Homebrew upgrade can replace the libraries and the `lib/Contents` symlink used by the bridge. From this repository, run:

```zsh
./fix_webots_ros2_bridge.sh ~/ros2_ws
```

The script restores the symlink to the Webots simulator and reapplies library search paths and code signatures. If the bridge still fails to load, run the repair again with `--rebuild` to also recompile `webots_ros2_driver`.

```zsh
./fix_webots_ros2_bridge.sh ~/ros2_ws --rebuild
```

### Rebuild the driver after deleting `build` and `install`

If the patched sources are still in `~/ros2_ws/src/webots_ros2` and the Homebrew libraries are intact, you can just rebuild the driver. The repair script with `--rebuild` can do this too.

```zsh
export PATH="/Library/Frameworks/Python.framework/Versions/3.11/bin:$PATH"
source "$(brew --prefix ros2-jazzy)/setup.zsh"
cd ~/ros2_ws
export WEBOTS_HOME="$HOME/webots/Contents"
colcon build --packages-select webots_ros2_driver
source install/local_setup.zsh
```

### Fall back to the tested revisions

A fresh checkout uses the latest commit on each upstream default branch. If an update introduces a regression, use the fallback option for the affected component, or combine both:

```zsh
./install_webots_ros2.sh ~/ros2_ws --tested-webots --tested-webots-ros2
```

| Component | Tested revision | Option |
| --- | --- | --- |
| Webots simulator | [`4a5aa0666d8caf0ce08f6886ffed8e30fbee6034`](https://github.com/cyberbotics/webots/commit/4a5aa0666d8caf0ce08f6886ffed8e30fbee6034) | `--tested-webots` |
| Webots ROS 2 bridge | [`296540e166eddc72c55e81b85801b7cebb72bde7`](https://github.com/cyberbotics/webots_ros2/commit/296540e166eddc72c55e81b85801b7cebb72bde7) | `--tested-webots-ros2` |

These revisions correspond to the setup tested in November 2026 on macOS 27.2 with Homebrew `ros2-jazzy 26.11.23.13` and Python 3.11. The Webots revision includes the macOS TCP fix.

The fallback options verify existing checkouts before proceeding. If the commit differs or `--clean` removed `~/webots/.git`, move the affected checkout aside before retrying. Keep the backup outside your workspace’s `src` directory to avoid duplicate packages.

## Uninstall

If you installed both components, remove Webots first. Run these commands from this repository:

```zsh
./uninstall_webots_ros2.sh ~/ros2_ws
./uninstall_ros2_jazzy.sh ~/ros2_ws
```

By default, the ROS 2 uninstaller also removes the python.org Python 3.11 installation and its pip packages. To keep Python 3.11, its pip packages and cache, and its PATH entry in `~/.zprofile`, run:

```zsh
./uninstall_ros2_jazzy.sh ~/ros2_ws --keep-python
```

Add `--delete-ws` only if you also want to delete `~/ros2_ws`, including its sources. It can be combined with `--keep-python`.

## Credits

- Native ROS 2 Homebrew packages and macOS configuration. [idesign0/homebrew-ros2](https://github.com/idesign0/homebrew-ros2) · [idesign0/ros2_macOS](https://github.com/idesign0/ros2_macOS)
- Webots, the macOS TCP fix, and the ROS 2 driver. [Cyberbotics Webots](https://github.com/cyberbotics/webots) · [webots_ros2](https://github.com/cyberbotics/webots_ros2)
- ROS 2 spatial transformations. [David V. Lu!! and contributors](https://github.com/DLu/tf_transformations)
- Package management and Python distribution. [Homebrew](https://brew.sh/) · [Python Software Foundation](https://www.python.org/psf/)
- Assistance with macOS diagnosis, scripts, and documentation. [Google Gemini](https://gemini.google.com/)
