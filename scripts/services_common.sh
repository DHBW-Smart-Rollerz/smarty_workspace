# Shared helpers for restart_services.sh and stop_services.sh (sourced, not run directly).

STOP_TIMEOUT=15 # seconds before a service stuck in shutdown is killed
JOB_TIMEOUT=60  # seconds to wait for all systemd jobs at most
CHECK_DELAY=8   # seconds to wait after starting before checking for crashed nodes

ALL_UNITS=(
  smarty_hardware.service
  smarty_obstacle.service
  smarty_lane_detection.service
  smarty_state_machine.service
)
declare -A UNIT_BY_NAME=(
  [hardware]=smarty_hardware.service
  [obstacle]=smarty_obstacle.service
  [lane]=smarty_lane_detection.service
  [sm]=smarty_state_machine.service
)

# Parse the service names into $targets (all services if none are given).
# Options listed in $1 (e.g. "-f") are accepted and set in $options.
parse_args() {
  local allowed="$1"
  shift
  targets=()
  declare -gA options=()
  local arg
  for arg in "$@"; do
    case "$arg" in
      all) targets=("${ALL_UNITS[@]}") ;;
      hardware | obstacle | lane | sm) targets+=("${UNIT_BY_NAME[$arg]}") ;;
      -h | --help)
        # Print the comment block at the top of the calling script
        sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
      *)
        if [[ " $allowed " == *" $arg "* ]]; then
          options[$arg]=1
        else
          echo "Unknown argument: $arg (see --help)"
          exit 1
        fi
        ;;
    esac
  done
  if [ ${#targets[@]} -eq 0 ]; then
    targets=("${ALL_UNITS[@]}")
  fi
}

# Enable (1) or disable (0) debug:=true for all services via systemd drop-ins.
# The drop-in repeats the unit's own ExecStart with debug:=true set; removing it restores the unit as is.
# All units are handled because restarting one also restarts the units that require it.
set_debug() {
  local enable="$1" unit dir exec_line
  for unit in "${ALL_UNITS[@]}"; do
    dir="/etc/systemd/system/$unit.d"
    if [ "$enable" = 1 ]; then
      exec_line=$(systemctl cat "$unit" | grep -m1 '^ExecStart=' | sed -E 's/ debug:=[^ "]*//; s/"$/ debug:=true"/')
      if [ -z "$exec_line" ]; then
        echo "Could not read ExecStart of $unit"
        return 1
      fi
      sudo mkdir -p "$dir"
      printf '[Service]\nExecStart=\n%s\n' "$exec_line" | sudo tee "$dir/debug.conf" >/dev/null
    else
      sudo rm -f "$dir/debug.conf"
      sudo rmdir "$dir" 2>/dev/null
    fi
  done
  sudo systemctl daemon-reload
}

# Print ROS nodes that run outside the services (started by hand).
manual_nodes() {
  local pid
  for pid in $(pgrep -f "ros2 (run|launch)|install/.*/lib/"); do
    [ "$pid" = "$$" ] && continue
    grep -q "smarty_.*\.service" "/proc/$pid/cgroup" 2>/dev/null && continue
    ps -o pid=,args= -p "$pid" 2>/dev/null | cut -c1-120
  done
}

# Warn about nodes started by hand, they would run twice next to the services.
# A second uart_publisher is the worst case: both readers split the bytes of /dev/ttyUSB0.
warn_manual_nodes() {
  local manual
  manual=$(manual_nodes)
  if [ -n "$manual" ]; then
    echo "WARNING: nodes running outside the services (will run twice):"
    echo "$manual" | sed 's/^/  /'
    echo "Stop them with Ctrl+C in their terminal (or kill <pid>) if they duplicate a service."
    echo
  fi
}

# Wait for the nodes to come up and print one line per service.
# $1: time the start began (journal --since format). Returns 1 if anything is down or died.
report_started() {
  local since="$1" unit state died all_ok=true
  echo "Waiting ${CHECK_DELAY}s for the nodes to start..."
  sleep "$CHECK_DELAY"
  for unit in "${ALL_UNITS[@]}"; do
    state=$(systemctl is-active "$unit")
    died=$(journalctl -u "$unit" --since "$since" --no-pager -q |
      grep -oE "\[[A-Za-z0-9_]+-[0-9]+\]: process has died" | sort -u | cut -d']' -f1 | tr -d '[')
    if [ "$state" = "active" ] && [ -z "$died" ]; then
      printf '  %-32s OK\n' "$unit"
    else
      all_ok=false
      printf '  %-32s %s%s\n' "$unit" "$state" "${died:+, died: $(echo $died)}"
    fi
  done
  if $all_ok; then
    echo "All services are up."
  else
    echo "Problems found, see: journalctl -u <service> --since \"$since\""
  fi
  $all_ok
}

follow_state_machine_log() {
  echo "Following state machine log (Ctrl+C to stop)..."
  journalctl -u smarty_state_machine.service -f -n 0 -o cat
}

# Wait until no systemd jobs are pending for the services. systemd stops
# dependents first, so one hanging node blocks the others; only a service
# stuck in shutdown is killed, never one that is already starting again.
wait_for_jobs() {
  local unit elapsed start_time=$SECONDS
  local -A killed=()
  while [ -n "$(systemctl list-jobs --no-legend "${ALL_UNITS[@]}" 2>/dev/null)" ]; do
    elapsed=$((SECONDS - start_time))
    if ((elapsed >= JOB_TIMEOUT)); then
      echo "Jobs still pending after ${JOB_TIMEOUT}s:"
      systemctl list-jobs --no-legend "${ALL_UNITS[@]}" | sed 's/^/  /'
      return 1
    fi
    if ((elapsed >= STOP_TIMEOUT)); then
      for unit in "${ALL_UNITS[@]}"; do
        if [ -z "${killed[$unit]:-}" ] &&
          [ "$(systemctl show -p ActiveState --value "$unit")" = "deactivating" ]; then
          echo "$unit hangs on shutdown for ${elapsed}s, killing it..."
          sudo systemctl kill --signal=SIGKILL "$unit"
          killed[$unit]=1
        fi
      done
    fi
    sleep 0.5
  done
}

# Shared body of start_services.sh and restart_services.sh.
# $1: systemctl verb (start|restart). Uses $targets and $options from parse_args.
# Returns 1 if anything is down or died.
run_start() {
  local verb="$1" since status
  warn_manual_nodes

  sudo -v || return 1
  since=$(date '+%Y-%m-%d %H:%M:%S')

  # Clear failures from earlier attempts, otherwise systemd's start limit blocks the start
  sudo systemctl reset-failed "${ALL_UNITS[@]}" 2>/dev/null

  if [ -n "${options[-d]:-}${options[--debug]:-}" ]; then
    echo "Debug mode: on"
    set_debug 1 || return 1
  else
    set_debug 0
  fi

  echo "${verb^}ing: ${targets[*]}"
  sudo systemctl "$verb" --no-block "${targets[@]}"
  wait_for_jobs

  report_started "$since"
  status=$?

  if [ -n "${options[-f]:-}${options[--follow]:-}" ]; then
    follow_state_machine_log
  fi

  return $status
}
