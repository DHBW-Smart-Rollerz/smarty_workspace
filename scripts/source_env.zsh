# ROS 2 environment for the Smarty workspace (zsh, sourced, not run directly).
# Sourced by the systemd units; in a terminal: source scripts/source_env.zsh

### Python
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"
eval "$(pyenv virtualenv-init -)"
pyenv activate default
export PYTHON_EXECUTABLE="$PYENV_ROOT/versions/default/bin/python3"

### ROS
source /opt/ros/jazzy/setup.zsh
export ROS2_SMARTY_WORKSPACE_DIR="${${(%):-%x}:A:h:h}"
source "$ROS2_SMARTY_WORKSPACE_DIR/install/setup.sh"

### Camera
export GENICAM_GENTL64_PATH="$GENICAM_GENTL64_PATH:$HOME/Documents/VimbaX_2026-1/cti"
