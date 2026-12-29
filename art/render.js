// Renders camera.html and icon.html into the app's images: node art/render.js (needs Playwright).
const { chromium } = require('playwright');
const path = require('path');
const out = name => path.join(__dirname, '..', 'Resources', name);

(async () => {
    const browser = await chromium.launch();
    const page = await browser.newPage({ viewport: { width: 700, height: 900 }, deviceScaleFactor: 3 });
    await page.goto('file://' + path.join(__dirname, 'camera.html'));
    for (const piece of await page.locator('.piece').all())
        await piece.screenshot({ path: out(await piece.getAttribute('id') + '@3x.png'), omitBackground: true });
    await page.goto('file://' + path.join(__dirname, 'icon.html'));
    const icon = (await page.locator('#icon').screenshot()).toString('base64');
    for (const [name, size] of [['Icon-60@2x', 120], ['Icon-60@3x', 180], ['Icon-40@2x', 80], ['Icon-29@2x', 58]]) {
        const small = await browser.newPage({ viewport: { width: size, height: size } });
        await small.setContent(`<body style="margin:0"><img width="${size}" height="${size}" style="display:block" src="data:image/png;base64,${icon}">`);
        await small.screenshot({ path: out(name + '.png') });
        await small.close();
    }
    await browser.close();
})();
