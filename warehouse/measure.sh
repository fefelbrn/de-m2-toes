#!/usr/bin/env bash
set -euo pipefail

PROJECT=data-engineering-i2
LOCATION=europe-west1
CAP="${2:-1073741824}"
JOB="measure_$(date +%Y%m%d_%H%M%S)_$RANDOM"

bq query --project_id="$PROJECT" --location="$LOCATION" --use_legacy_sql=false --nouse_cache --maximum_bytes_billed="$CAP" --format=none --job_id="$JOB" < "$1"

bq show --project_id="$PROJECT" --location="$LOCATION" --format=json -j "$JOB" | python3 -c '
import json, sys
s = json.load(sys.stdin)["statistics"]
processed = int(s["totalBytesProcessed"])
billed = int(s["query"].get("totalBytesBilled", 0))
print(f"{sys.argv[1]}: {processed:,} bytes processed, {billed:,} billed, ${processed / 2**40 * 7.5:.6f} at $7.50/TiB, {int(s["endTime"]) - int(s["startTime"])} ms")
' "$1"

