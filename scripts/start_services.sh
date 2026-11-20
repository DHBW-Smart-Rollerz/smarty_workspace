#!/bin/bash
# Start the Smarty services and report whether they came up.
# Services that are already running are left alone (use restart_services.sh for that).
#
# Usage: start_services.sh [-f] [-d] [all|hardware|obstacle|lane|sm ...]
#   all        start everything (default)
#   hardware   uart + querregelung
#   obstacle   camera, object detection, tracking, path planning (+ hardware)
#   lane       lane detection (+ obstacle, hardware)
#   sm         state machine (+ everything it requires)
#   -f         follow the state machine log afterwards
#   -d         start services with debug:=true (already running ones keep their mode, use restart_services.sh -d)
#
# Examples: start_services.sh          start_services.sh sm -f          start_services.sh -d

set -u
source "$(dirname "$0")/services_common.sh"

parse_args "-f --follow -d --debug" "$@"

run_start start
