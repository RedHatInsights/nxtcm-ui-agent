#!/bin/bash
set -euo pipefail

browser_root=/opt/rehor/nxtcm-playwright
baked="$browser_root/browsers"
cache=${PLAYWRIGHT_BROWSERS_PATH:?}
mkdir -p "$cache/.links"
if [[ -d "$baked" ]]; then
    cp "$baked"/.links/* "$cache/.links/" 2>/dev/null || true
    for artifact in "$baked"/*; do
        [[ -e "$artifact" ]] || continue
        dest="$cache/${artifact##*/}"
        if [[ -L "$dest" ]]; then
            ln -sfn "$artifact" "$dest"
        elif [[ ! -e "$dest" ]]; then
            ln -s "$artifact" "$dest"
        fi
    done
else
    echo "WARNING: no image-built Playwright browsers at $baked" >&2
fi

devtools_ready() {
    curl --noproxy '*' --max-time 1 -fsS http://127.0.0.1:9222/json/version 2>/dev/null |
        jq -e '.webSocketDebuggerUrl | startswith("ws://127.0.0.1:9222/devtools/browser/")' >/dev/null
}

check_renderer() {
    timeout 10s node "$browser_root/check-devtools.cjs"
}

if devtools_ready; then
    check_renderer
    exit 0
fi

chrome="$browser_root/chrome"
if [[ ! -x "$chrome" ]]; then
    echo "DevTools Chromium executable is unavailable: $chrome" >&2
    exit 1
fi
profile=$(mktemp -d)
echo "Starting DevTools with $chrome"
"$chrome" --headless --no-sandbox --disable-dev-shm-usage \
    --user-data-dir="$profile" --remote-debugging-address=127.0.0.1 \
    --remote-debugging-port=9222 --no-first-run --disable-sync \
    --proxy-server="${HTTPS_PROXY:-http://proxy:3128}" \
    --proxy-bypass-list='*.foo.redhat.com;localhost;127.0.0.1' >&2 &
pid=$!
for ((attempt = 0; attempt < 30; attempt++)); do
    if ! kill -0 "$pid" 2>/dev/null; then
        echo "DevTools Chromium exited before port 9222 was ready ($chrome)." >&2
        exit 1
    fi
    if devtools_ready; then
        if check_renderer; then
            echo "DevTools captured a page on 127.0.0.1:9222"
            exit 0
        fi
        kill "$pid" 2>/dev/null || true
        exit 1
    fi
    sleep 1
done
kill "$pid" 2>/dev/null || true
echo "Timed out waiting for DevTools at 127.0.0.1:9222 ($chrome)." >&2
exit 1
