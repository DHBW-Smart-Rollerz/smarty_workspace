#!/bin/bash
# Stop the Smarty services and report whether everything is down.
#
# Usage: stop_services.sh [all|hardware|obstacle|lane|sm ...]
#   all        stop everything (default)
#   hardware   uart + querregelung (systemd also stops everything that requires it)
#   obstacle   camera, object detection, tracking, path planning
#   lane       lane detection
#   sm         state machine
#
# Examples: stop_services.sh          stop_services.sh sm

set -u
source "$(dirname "$0")/services_common.sh"

parse_args "" "$@"

sudo -v || exit 1

echo "Stopping: ${targets[*]}"
sudo systemctl stop --no-block "${targets[@]}"
wait_for_jobs

# A service killed on shutdown counts as failed; clear that so the next start isn't blocked
sudo systemctl reset-failed "${targets[@]}" 2>/dev/null

all_stopped=true
for unit in "${ALL_UNITS[@]}"; do
  state=$(systemctl is-active "$unit")
  printf '  %-32s %s\n' "$unit" "$state"
  if [[ " ${targets[*]} " == *" $unit "* ]] && [ "$state" != "inactive" ]; then
    all_stopped=false
  fi
done

manual=$(manual_nodes)
if [ -n "$manual" ]; then
  echo "Still running outside the services (started by hand):"
  echo "$manual" | sed 's/^/  /'
fi

if $all_stopped; then
  echo "Stopped."
else
  echo "Not everything stopped, see: systemctl status <service>"
fi

$all_stopped
