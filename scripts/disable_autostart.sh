#!/bin/bash
# Stop starting the Smarty services at boot.
# Running services keep running, use stop_services.sh for that.
# Undo with enable_autostart.sh.

set -u
source "$(dirname "$0")/services_common.sh"

parse_args "" "$@"

sudo systemctl disable "${ALL_UNITS[@]}" || exit 1
systemctl is-enabled "${ALL_UNITS[@]}" | paste <(printf '  %s\n' "${ALL_UNITS[@]}") -
echo "Autostart off: start the services by hand with start_services.sh."
