#!/bin/bash
# Start all Smarty services automatically at boot.
# Does not start anything now, use start_services.sh for that.
# Undo with disable_autostart.sh.

set -u
source "$(dirname "$0")/services_common.sh"

parse_args "" "$@"

sudo systemctl enable "${ALL_UNITS[@]}" || exit 1
systemctl is-enabled "${ALL_UNITS[@]}" | paste <(printf '  %s\n' "${ALL_UNITS[@]}") -
echo "Autostart on: the services start at the next boot."
