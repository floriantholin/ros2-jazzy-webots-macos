# Install Webots for ROS 2 Jazzy on Apple Silicon

Install [ROS 2 Jazzy](./INSTALL_ROS2_JAZZY.md) first. This guide uses the repository’s installer to build Webots and patch its ROS 2 driver.

## 1. Build Webots and the driver

From this repository, run:

```zsh
./install_webots_ros2.sh ~/ros2_ws --clean
source ~/.zshrc
```

Use the same workspace path you supplied to the ROS 2 installer. Webots builds under `~/webots`, and the driver sources live under `~/ros2_ws/src/webots_ros2`. A typical build takes 10–20 minutes.

The `--clean` flag removes the simulator’s `.git` directory, downloaded dependency archives, selected build files, and `~/Qt`. Omit the flag to keep those files.

The installer adds `WEBOTS_HOME` and `WEBOTS_TMPDIR` to `~/.zshrc` when it finds no existing `WEBOTS_HOME` entry. If you manage those variables yourself, make sure they point to the native build and its IPC directory:

```zsh
export WEBOTS_HOME="$HOME/webots/Contents"
export WEBOTS_TMPDIR="/tmp/webots/$USER"
mkdir -p "$WEBOTS_TMPDIR"
```

If you use the [on-demand Zsh template](./ros2_zshrc_template.zsh), run `ros2-on` in a new terminal. The template sets both variables when it finds the native Webots build.

## 2. Verify the build

In a ROS 2-enabled terminal, check the binaries and the package prefix:

```zsh
file "$WEBOTS_HOME/MacOS/webots" "$WEBOTS_HOME/MacOS/webots-controller"
ros2 pkg prefix webots_ros2_driver
```

The binaries should report `arm64`, and the package prefix should be under the workspace you installed into, normally `~/ros2_ws/install/webots_ros2_driver`.

To verify the connection, launch one of your ROS 2 simulations that uses Webots. Look for `Controller successfully connected to robot in Webots simulation.` in the logs. In a second ROS 2-enabled terminal with the same DDS settings, run `ros2 node list`. If the simulation publishes `/clock`, use `ros2 topic hz /clock` to check that it is ticking.

## What the installer configures

- Builds native `arm64` simulator and controller binaries and creates the wrappers expected by `webots_ros2_driver`. The [tested simulator revision](./README.md#fall-back-to-the-tested-revisions) includes the TCP port detection fix used on macOS 27.2.
- Adjusts the driver’s CMake Python requirement to 3.11 when needed and guards its Linux-specific `/proc/<pid>/cmdline` lookup on macOS.
- Adds the Homebrew `lib/Contents` symlink to the simulator. It also adjusts library search paths and applies ad-hoc signatures. The driver’s CMake post-install hook reapplies those changes to its generated libraries when it is rebuilt.
- Uses `/tmp/webots/$USER` for IPC so Webots and the ROS 2 supervisor agree on the directory.

The exact build and patch steps are in [`install_webots_ros2.sh`](./install_webots_ros2.sh).

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Webots reports that its TCP ports are in use | Close other Webots instances and confirm that the running simulator is the build under `~/webots`. If the problem appeared after an upstream change, try the tested simulator revision. |
| A controller reports `Library not loaded` after a Homebrew upgrade | Run the [bridge repair](./README.md#repair-the-bridge-after-upgrading-ros-2). |
| ROS 2 cannot find `webots_ros2_driver` | Check `ros2 pkg prefix webots_ros2_driver` after sourcing your workspace. If you deleted its build files, [rebuild the driver](./README.md#rebuild-the-driver-after-deleting-build-and-install). |
| The supervisor cannot find the IPC directory | Check that the launch terminal has `WEBOTS_TMPDIR=/tmp/webots/$USER` and that the directory exists. |

See [Maintenance](./README.md#maintenance) for repair, targeted rebuilds, and both tested fallback options.
