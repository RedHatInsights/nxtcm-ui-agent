#!/bin/bash
set -euo pipefail

echo "nxtcm-ui-agent" > /home/botuser/app/.instance-id

# Match @playwright/test in nxtcm-components/package-lock.json.
playwright_version=1.62.1
# The dispatcher's private sandbox policy grants read access to /opt/rehor.
browser_root=/opt/rehor/nxtcm-playwright
export PLAYWRIGHT_BROWSERS_PATH="$browser_root/browsers"
npm install --prefix "$browser_root" --no-audit --no-fund --ignore-scripts "playwright-core@$playwright_version"
"$browser_root/node_modules/.bin/playwright-core" install chromium
chrome=$(node -p "require('$browser_root/node_modules/playwright-core').chromium.executablePath()")
# The Linux archive names the headless shell differently on x86_64 and ARM64.
headless_shell=$(find "$PLAYWRIGHT_BROWSERS_PATH"/chromium_headless_shell-* -type f \( -name chrome-headless-shell -o -name headless_shell \))
for executable in "$chrome" "$headless_shell"; do
    if [[ ! -f "$executable" || ! -x "$executable" ]]; then
        echo "Expected an executable Chromium binary in $PLAYWRIGHT_BROWSERS_PATH (found '$executable')." >&2
        exit 1
    fi
    mv "$executable" "$executable.bin"
    install -m 755 instance/browser/chromium-launcher.sh "$executable"
done
ln -s "$chrome" "$browser_root/chrome"
install -m 644 instance/browser/check-devtools.cjs "$browser_root/check-devtools.cjs"
install -m 755 instance/browser/run-playwright-suite.sh "$browser_root/run-playwright-suite.sh"

# Resolve the writable cache when the entrypoint sources the preset's profile.
echo 'export PLAYWRIGHT_BROWSERS_PATH="${XDG_CACHE_HOME:-$HOME/.cache}/ms-playwright"' >> /etc/profile.d/browser-env.sh
install -m 755 instance/browser/start-chromium.sh presets/envs/browser/entrypoint.d/05-nxtcm-chromium.sh
rm -f /usr/local/bin/align-playwright-browsers

echo "Instance setup complete: nxtcm-ui-agent"
