#!/bin/bash
# Run an nxtcm-components Playwright suite against a Vite server started here.
#
# The runner sandbox denies signals to process groups. Playwright stops its own
# webServer with a group signal, ignores the failure, and then waits forever for
# the server to exit. Starting the server here makes Playwright reuse it, so the
# npm script exits normally; this script then stops the server by its exact PID.
#
# Usage (from the nxtcm-components repository root, with Node 24 active):
#   run-playwright-suite.sh ct                  # npm run test:all:quiet
#   run-playwright-suite.sh e2e                 # npm run test:e2e
#   run-playwright-suite.sh ct test:ct -- <spec paths or Playwright args>
#
# Exits with the npm script's exit code.
set -uo pipefail

usage() {
    echo "Usage: $0 <ct|e2e> [npm-script] [-- playwright args]" >&2
    exit 2
}

suite=${1:-}
shift || true
case "$suite" in
    ct)
        config=playwright/vite.config.ts
        url=http://127.0.0.1:3100
        server_args=(--host 127.0.0.1 --port 3100)
        script=test:all:quiet
        ;;
    e2e)
        config=vite.e2e.config.ts
        url=http://localhost:3200
        server_args=()
        script=test:e2e
        ;;
    *) usage ;;
esac
if [[ $# -gt 0 && $1 != -- ]]; then
    script=$1
    shift
fi
if [[ $# -gt 0 && $1 == -- ]]; then
    shift
fi

vite=node_modules/vite/bin/vite.js
if [[ ! -f playwright-ct.config.ts || ! -f $config ]]; then
    echo "Run this from the nxtcm-components repository root." >&2
    exit 2
fi
if [[ ! -f $vite ]]; then
    echo "$vite is missing; run npm ci first." >&2
    exit 2
fi
if ! node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 24 ? 0 : 1)'; then
    echo "Node 24 is required; activate it with nvm before running this script." >&2
    exit 2
fi

responds() {
    curl --noproxy '*' --max-time 2 -s -o /dev/null "$url"
}

# A server left over from another checkout would serve the wrong code.
if responds; then
    echo "$url is already serving; stop that server first." >&2
    exit 2
fi

log=$(mktemp "${TMPDIR:-/tmp}/nxtcm-$suite-vite.XXXXXX")
node "$vite" --config "$config" ${server_args[@]+"${server_args[@]}"} >"$log" 2>&1 </dev/null &
server=$!

stop_server() {
    if kill -0 "$server" 2>/dev/null; then
        kill -TERM "$server" 2>/dev/null
        for _ in $(seq 1 20); do
            kill -0 "$server" 2>/dev/null || return 0
            sleep 0.5
        done
        kill -KILL "$server" 2>/dev/null
    fi
}
trap stop_server EXIT

for _ in $(seq 1 120); do
    responds && break
    if ! kill -0 "$server" 2>/dev/null; then
        echo "Vite exited before $url was ready. Log: $log" >&2
        tail -n 40 "$log" >&2
        exit 1
    fi
    sleep 1
done
if ! responds; then
    echo "Timed out waiting for Vite at $url. Log: $log" >&2
    tail -n 40 "$log" >&2
    exit 1
fi
echo "Vite (PID $server) is serving $url; log: $log"

# reuseExistingServer is disabled when CI or STRYKER_CT_CACHE_DIR is set, the CT
# config moves its port when STRYKER_CT_PORT is set, and the HTML reporter would
# otherwise wait for Ctrl+C after a failure.
env -u CI -u STRYKER_CT_CACHE_DIR -u STRYKER_CT_PORT PLAYWRIGHT_HTML_OPEN=never \
    npm run "$script" ${1+-- "$@"}
status=$?
echo "npm run $script exited with $status"
exit "$status"
