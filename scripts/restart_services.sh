#!/bin/bash
# Restart the Smarty services and report whether they came up.
#
# Usage: restart_services.sh [-f] [-d] [all|hardware|obstacle|lane|sm ...]
#   all        restart everything (default)
#   hardware   uart + querregelung (systemd also restarts everything that requires it)
#   obstacle   camera, object detection, tracking, path planning
#   lane       lane detection
#   sm         state machine
#   -f         follow the state machine log afterwards
#   -d         start all services with debug:=true (without -d the units run unchanged)
#
# Examples: restart_services.sh          restart_services.sh sm -f          restart_services.sh -d

set -u
source "$(dirname "$0")/services_common.sh"

parse_args "-f --follow -d --debug" "$@"

run_start restart
