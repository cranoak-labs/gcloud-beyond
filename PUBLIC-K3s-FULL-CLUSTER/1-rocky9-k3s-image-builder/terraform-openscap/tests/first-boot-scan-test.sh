#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/openscap-scan-test.XXXXXXXXXX")
cleanup() {
  while IFS= read -r -d '' path; do rm -f -- "$path"; done < <(find "$work" -type f -print0)
  while IFS= read -r -d '' path; do rmdir -- "$path"; done < <(find "$work" -depth -type d -print0)
}
trap cleanup EXIT

mkdir "$work/bin"
touch "$work/content"
cat > "$work/bin/oscap" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
echo scan >> "$MOCK_CALLS"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --results)
      printf 'mock report\n' > "$2"
      shift 2
      ;;
    --report)
      if [[ "${MOCK_OMIT_REPORT:-0}" != 1 ]]; then
        printf 'mock report\n' > "$2"
      fi
      shift 2
      ;;
    *) shift ;;
  esac
done
exit "$MOCK_STATUS"
MOCK
chmod 0755 "$work/bin/oscap"
export PATH="$work/bin:$PATH"

for status in 0 2 1 missing; do
  scenario="$work/status-$status"
  mkdir "$scenario"
  export MOCK_CALLS="$scenario/calls"
  export MOCK_STATUS="$status"
  unset MOCK_OMIT_REPORT
  if [[ "$status" == missing ]]; then
    export MOCK_STATUS=0
    export MOCK_OMIT_REPORT=1
  fi
  sed \
    -e "s|scan_root=/var/lib/openscap-scan|scan_root=$scenario/scans|" \
    -e "s|content=/usr/share/xml/scap/ssg/content/ssg-rl9-ds.xml|content=$work/content|" \
    -e "s|/run/lock/openscap-first-scan.lock|$scenario/scan.lock|" \
    "$root/openscap/first-boot-scan.sh" > "$scenario/scan.sh"

  if [[ "$status" == 1 || "$status" == missing ]]; then
    if bash "$scenario/scan.sh"; then
      echo "Expected a scanner error to fail the startup scan." >&2
      exit 1
    fi
    test ! -e "$scenario/scans/complete"
    export MOCK_STATUS=0
    unset MOCK_OMIT_REPORT
  fi

  bash "$scenario/scan.sh"
  report_dir=$(<"$scenario/scans/complete")
  test -s "$report_dir/results.xml"
  test -s "$report_dir/report.html"
  test "$(<"$report_dir/exit-status")" = "$MOCK_STATUS"
  calls_before=$(wc -l < "$MOCK_CALLS")
  bash "$scenario/scan.sh"
  test "$(wc -l < "$MOCK_CALLS")" -eq "$calls_before"
done

echo "First-boot scan tests passed."
