#!/bin/bash
# Prints ALLOWED or BLOCKED for each hostname, as resolved by your Gateway location.
# Usage: DOH_URL="https://<id>.cloudflare-gateway.com/dns-query" ./check-allowed.sh host [host...]
set -u
: "${DOH_URL:?set DOH_URL to your Gateway DoH URL}"
[ $# -eq 0 ] && set -- dokers.qt80uk.com ian8lu.mgfe8.top an8.rushdrams.top

for host in "$@"; do
  answer=$(curl -s "$DOH_URL?name=$host&type=A" -H 'accept: application/dns-json')
  case "$answer" in
    *'"data":"0.0.0.0"'*) echo "BLOCKED  $host" ;;
    *'"data"'*) echo "ALLOWED  $host" ;;
    *) echo "NO-ANSWER $host" ;;
  esac
done
