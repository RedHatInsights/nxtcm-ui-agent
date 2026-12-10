const { chromium } = require('playwright-core');

async function checkDevTools() {
    const browser = await chromium.connectOverCDP('http://127.0.0.1:9222');
    try {
        const page = await browser.contexts()[0].newPage();
        try {
            await page.screenshot({ timeout: 5000 });
        } finally {
            await page.close();
        }
    } finally {
        await browser.close();
    }
}

checkDevTools().catch(error => {
    console.error('DevTools could not capture a page:', error.message);
    process.exitCode = 1;
});
