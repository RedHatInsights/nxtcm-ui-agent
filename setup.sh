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
test -x "$chrome"
ln -s "$chrome" "$browser_root/chrome"

# Resolve the writable cache when the entrypoint sources the preset's profile.
echo 'export PLAYWRIGHT_BROWSERS_PATH="${XDG_CACHE_HOME:-$HOME/.cache}/ms-playwright"' >> /etc/profile.d/browser-env.sh
install -m 755 instance/browser/start-chromium.sh presets/envs/browser/entrypoint.d/05-nxtcm-chromium.sh
rm -f /usr/local/bin/align-playwright-browsers

echo "Instance setup complete: nxtcm-ui-agent"
