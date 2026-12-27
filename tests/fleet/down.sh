#!/bin/sh
# Stop every VM started by up.sh.
cd "$(dirname "$0")" || exit 1
count=0
for file in run/vm*/qemu.pid; do
  [ -f "$file" ] || continue
  kill "$(cat "$file")" 2>/dev/null && count=$((count + 1))
  rm -f "$file"
done
echo "stopped $count VMs"
