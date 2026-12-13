#!/bin/bash
set -euo pipefail
umask 077

scan_root=/var/lib/openscap-scan
content=/usr/share/xml/scap/ssg/content/ssg-rl9-ds.xml
profile=xccdf_org.ssgproject.content_profile_cis_server_l1

install -d -m 0700 "$scan_root" "$scan_root/runs"
exec 9>/run/lock/openscap-first-scan.lock
flock -w 1800 9

if [[ -f "$scan_root/complete" ]]; then
  echo "OpenSCAP first-boot assessment already completed."
  exit 0
fi

if ! command -v oscap >/dev/null || [[ ! -r "$content" ]]; then
  echo "OpenSCAP or Rocky Linux 9 SCAP content is unavailable." >&2
  exit 1
fi

run_dir=$(mktemp -d "$scan_root/runs/scan-XXXXXXXXXX")
status=0
oscap xccdf eval \
  --profile "$profile" \
  --results "$run_dir/results.xml" \
  --report "$run_dir/report.html" \
  "$content" > "$run_dir/scan.log" 2>&1 || status=$?
printf '%s\n' "$status" > "$run_dir/exit-status"

if [[ "$status" != 0 && "$status" != 2 ]]; then
  echo "OpenSCAP assessment failed with exit status $status; see $run_dir." >&2
  exit "$status"
fi

if [[ ! -s "$run_dir/results.xml" || ! -s "$run_dir/report.html" ]]; then
  echo "OpenSCAP did not produce both reports; see $run_dir." >&2
  exit 1
fi

printf '%s\n' "$run_dir" > "$scan_root/complete"
echo "OpenSCAP assessment completed with exit status $status; reports: $run_dir"
