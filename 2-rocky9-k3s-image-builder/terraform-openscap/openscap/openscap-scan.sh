#!/bin/bash

set -euo pipefail

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
PROFILE="xccdf_org.ssgproject.content_profile_cis_server_l1"
CONTENT="/usr/share/xml/scap/ssg/content/ssg-rl9-ds.xml"

RESULTS="results-${TIMESTAMP}.xml"
REPORT="report-${TIMESTAMP}.html"
FIXSCRIPT="cis-fix-${TIMESTAMP}.sh"

echo "========================================="
echo " OpenSCAP CIS Assessment"
echo "========================================="

if ! command -v oscap >/dev/null 2>&1; then
    echo "ERROR: oscap is not installed."
    exit 1
fi

if [ ! -f "$CONTENT" ]; then
    echo "ERROR: SCAP content not found:"
    echo "$CONTENT"
    exit 1
fi

echo
echo "Using content:"
echo "  $CONTENT"

echo
echo "Running CIS Level 1 assessment..."
echo

sudo oscap xccdf eval \
  --profile "$PROFILE" \
  --results "$RESULTS" \
  --report "$REPORT" \
  "$CONTENT"

echo
echo "Generating remediation script..."

sudo oscap xccdf generate fix \
  --profile "$PROFILE" \
  --output "$FIXSCRIPT" \
  "$CONTENT"

echo
echo "========================================="
echo " Complete"
echo "========================================="
echo
echo "Results XML : $RESULTS"
echo "HTML Report : $REPORT"
echo "Fix Script  : $FIXSCRIPT"
echo

echo "Top recommendation:"
echo "Review the HTML report before running the remediation script."