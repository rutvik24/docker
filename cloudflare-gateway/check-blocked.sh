#!/bin/bash
# Prints the domains in ad-domains.txt that your Gateway location does NOT block.
# Usage: DOH_URL="https://<id>.cloudflare-gateway.com/dns-query" ./check-blocked.sh
set -u
: "${DOH_URL:?set DOH_URL to your Gateway DoH URL}"

while read -r domain; do
  [ -z "$domain" ] && continue
  answer=$(curl -s "$DOH_URL?name=$domain&type=A" -H 'accept: application/dns-json')
  case "$answer" in
    *'"data":"0.0.0.0"'*) ;;
    *) echo "$domain" ;;
  esac
done < "$(dirname "$0")/ad-domains.txt"
