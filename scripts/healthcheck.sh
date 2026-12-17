#!/usr/bin/env bash
# Test the HTTP health endpoint, write one result per run and return 0 or 1.
set -u
if (( $# > 1 )); then
    echo "Usage: $0 [http://host/health.txt]" >&2
    exit 2
fi
url="${1:-http://localhost/health.txt}"
if [[ ! "$url" =~ ^https?://[^[:space:]]+/health\.txt$ ]]; then
    echo "Error: expected a complete HTTP(S) URL ending in /health.txt." >&2
    exit 2
fi
log_dir="${HOME}/portfolio-logs"
umask 077
mkdir -p "$log_dir" || { echo "Error: cannot create log directory." >&2; exit 1; }
status=$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 10 "$url")
curl_result=$?
result="FAIL"
if (( curl_result == 0 )) && [[ "$status" == 200 ]]; then
    result="OK"
fi
printf '%s %s HTTP=%s\n' "$(date -Is)" "$result" "${status:-000}" >> "$log_dir/healthcheck.log" || {
    echo "Error: unable to write health log." >&2
    exit 1
}
if [[ "$result" == OK ]]; then
    echo "Health check passed: HTTP 200."
    exit 0
fi
echo "Health check failed: HTTP ${status:-000} (curl exit $curl_result)." >&2
exit 1
