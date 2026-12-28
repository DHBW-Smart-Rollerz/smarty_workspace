#!/bin/bash
# Installs the system dependencies of all packages in src/ with rosdep.
# sudo is only used when something has to be installed, so the script also
# works for users without sudo on a machine where an admin installed everything
# (e.g. the Bulli workstation).
set -e

WORKSPACE_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
ROSDEP_ARGS=(--from-paths "$WORKSPACE_DIR/src" --ignore-src --rosdistro="$ROS_DISTRO")

can_sudo() {
    id -nG | grep -qwE 'sudo|admin|wheel'
}

# rosdep init writes to /etc, it is needed only once per machine
if [ ! -f /etc/ros/rosdep/sources.list.d/20-default.list ]; then
    if can_sudo; then
        sudo rosdep init
    else
        echo "rosdep is not initialized on this machine and you have no sudo rights."
        echo "Ask an admin to run 'sudo rosdep init', then run 'make rosdep' again."
        exit 1
    fi
fi
rosdep update --rosdistro="$ROS_DISTRO"

if rosdep check "${ROSDEP_ARGS[@]}" >/dev/null 2>&1; then
    echo "All system dependencies are installed."
    exit 0
fi

if can_sudo; then
    sudo apt update
    rosdep install "${ROSDEP_ARGS[@]}" -y
else
    echo "Some system dependencies are missing and you have no sudo rights:"
    rosdep check "${ROSDEP_ARGS[@]}" || true
    echo "Ask an admin to install them, then run 'make rosdep' again."
    exit 1
fi
