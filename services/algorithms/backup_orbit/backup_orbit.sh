#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail

usage() {
  printf '%s\n' "Usage: backup_orbit --input backups.csv [--hourly 6] [--daily 7] [--weekly 4] [--monthly 12]"
  printf '%s\n' "CSV: id,timestamp,size_mb,criticality"
}

hourly=6 daily=7 weekly=4 monthly=12 input=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --input) input="${2:-}"; shift 2 ;;
    --hourly) hourly="${2:-6}"; shift 2 ;;
    --daily) daily="${2:-7}"; shift 2 ;;
    --weekly) weekly="${2:-4}"; shift 2 ;;
    --monthly) monthly="${2:-12}"; shift 2 ;;
    --help) usage; exit 0 ;;
    *) printf 'unknown argument: %s\n' "$1" >&2; usage; exit 2 ;;
  esac
done
[ -n "$input" ] || { usage >&2; exit 2; }
[ -f "$input" ] || { printf 'input not found: %s\n' "$input" >&2; exit 2; }

awk -F, -v hourly="$hourly" -v daily="$daily" -v weekly="$weekly" -v monthly="$monthly" '
NR == 1 && tolower($1) == "id" { next }
NF >= 4 {
  id=$1; ts=$2; size=$3+0; crit=$4+0
  day=substr(ts,1,10); month=substr(ts,1,7)
  split(day, d, "-")
  y=d[1]; m=d[2]; dd=d[3]
  dow=(dd % 7) + 1
  records[++n]=id "|" ts "|" size "|" crit "|" day "|" month "|" dow
}
END {
  print "{\"algorithm\":\"backup_orbit\",\"keep\":["
  kept=0
  for (i=n; i>=1; i--) {
    split(records[i], r, "|"); reason=""
    if (hourly > 0) { reason="hourly"; hourly-- }
    else if (!(r[5] in seen_day) && daily > 0) { reason="daily"; seen_day[r[5]]=1; daily-- }
    else if (r[7] == 1 && weekly > 0) { reason="weekly"; weekly-- }
    else if (!(r[6] in seen_month) && monthly > 0) { reason="monthly"; seen_month[r[6]]=1; monthly-- }
    else if (r[4] >= 9) { reason="criticality" }
    if (reason != "") {
      printf "%s{\"id\":\"%s\",\"timestamp\":\"%s\",\"size_mb\":%s,\"reason\":\"%s\"}", kept?",":"", r[1], r[2], r[3], reason
      kept++
    }
  }
  print "],\"kept_count\":" kept "}"
}' "$input"

# End of file. © 2026 Devin B. Royal. All rights reserved.
