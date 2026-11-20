#!/bin/bash
# Install the systemd units from systemd/ into /etc/systemd/system.
# @USER@ and @WORKSPACE@ in the units are replaced with the current user and this workspace.
# Shows a diff for every unit that changes. Enabled/disabled state is not touched,
# use enable_autostart.sh for that.
#
# Usage: install_services.sh [-n]
#   -n   dry run, only show what would change

set -u
ws=$(cd "$(dirname "$0")/.." && pwd)

dry=false
case "${1:-}" in
  -n | --dry-run) dry=true ;;
  -h | --help) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  "") ;;
  *) echo "Unknown argument: $1 (see --help)"; exit 1 ;;
esac

$dry || sudo -v || exit 1

changed=0
for src in "$ws"/systemd/*.service; do
  name=$(basename "$src")
  dst="/etc/systemd/system/$name"
  rendered=$(sed -e "s|@USER@|$USER|g" -e "s|@WORKSPACE@|$ws|g" "$src")

  if [ -f "$dst" ] && [ "$rendered" = "$(cat "$dst")" ]; then
    printf '  %-32s unchanged\n' "$name"
    continue
  fi

  changed=$((changed + 1))
  if [ -f "$dst" ]; then
    printf '  %-32s changed:\n' "$name"
    diff -u "$dst" <(printf '%s\n' "$rendered") | tail -n +3 | sed 's/^/      /'
  else
    printf '  %-32s new\n' "$name"
  fi
  $dry || printf '%s\n' "$rendered" | sudo tee "$dst" >/dev/null
done

if [ "$changed" -eq 0 ]; then
  echo "All units are up to date."
elif $dry; then
  echo "Dry run, nothing written. Run without -n to install."
else
  sudo systemctl daemon-reload
  echo "Installed. Running services keep the old unit until restarted: restart_services.sh"
fi
