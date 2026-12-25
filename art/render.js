// Renders camera.html and lessons.html into the app's images: node art/render.js (needs Playwright and network access for the font).
const { chromium } = require('playwright');
const path = require('path');
const out = name => path.join(__dirname, '..', 'Resources', name);

(async () => {
    const browser = await chromium.launch();
    const page = await browser.newPage({ viewport: { width: 700, height: 900 }, deviceScaleFactor: 2 });
    await page.goto('file://' + path.join(__dirname, 'camera.html'));
    await page.evaluate(() => document.fonts.ready);
    if (!await page.evaluate(() => document.fonts.check('700 12px "Barlow Condensed"'))) throw new Error('no font');
    const shoot = (selector, name) => page.locator(selector).screenshot({ path: out(name), omitBackground: true });
    for (const id of ['body', 'review', 'disc', 'cap', 'ridges', 'wheel', 'shutter', 'door', 'slot', 'fader'])
        await shoot('#' + id, id + '@2x.png');
    for (const can of await page.locator('.can').all())
        await can.screenshot({ path: out(await can.getAttribute('data-name') + '@2x.png'), omitBackground: true });
    await page.goto('file://' + path.join(__dirname, 'lessons.html'));
    for (const drawing of await page.locator('body > svg').all())
        await drawing.screenshot({ path: out(await drawing.getAttribute('id') + '@2x.png'), omitBackground: true });
    await page.goto('file://' + path.join(__dirname, 'camera.html'));
    const icon = (await page.locator('#icon').screenshot()).toString('base64');
    for (const [name, size] of [['Icon-60@2x', 120], ['Icon-60@3x', 180], ['Icon-40@2x', 80], ['Icon-29@2x', 58]]) {
        const small = await browser.newPage({ viewport: { width: size, height: size } });
        await small.setContent(`<body style="margin:0"><img width="${size}" height="${size}" style="display:block" src="data:image/png;base64,${icon}">`);
        await small.screenshot({ path: out(name + '.png') });
        await small.close();
    }
    await browser.close();
})();
