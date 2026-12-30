// Backstop onReadyScript of the scenarios without interactions: logs the
// header width (header-width.js), loads every image, and for full-page shots
// ("document") makes the viewport as tall as the page. A tiled full-page shot
// repeats the sticky header every viewport height; one tall viewport shoots
// the page in one piece, so two runs of the same commit match.
//
// Known limitations of the comparison:
// - a "pass" allows misMatchThreshold (backstop.json) of difference, and a
//   scenario that errors in both runs passes: for a byte verdict compare the
//   PNGs (cmp) and check engineErrorMsg in the report;
// - serve the base and the change on the same port: pages print the feed
//   address with it (feed-address.html);
// - a run on the production content errors on the scenarios whose pages
//   exist only in the test content;
// - a page whose height never settles is shot tiled (the warning below).
const logHeaderWidth = require('./header-width');

// Lazy images below the fold load only when scrolled to: made eager, then
// awaited (decode() resolves once loaded and decoded; a broken image rejects
// and is ignored). Fonts too, as they change the page height.
const loadImages = (page) => page.evaluate(async () => {
  const images = [...document.images];
  for (const image of images) image.loading = 'eager';
  await Promise.all(images.map((image) => image.decode().catch(() => {})));
  await document.fonts.ready;
});

// The page height can follow the viewport height (min-height: 100vh), so
// resized until it stops changing.
const fitViewportToPage = async (page, scenario, viewport) => {
  for (let attempt = 0; attempt < 5; attempt += 1) {
    const height = await page.evaluate(() => document.documentElement.scrollHeight);
    const current = page.viewport();
    if (current.height === height) return;
    await page.setViewport({ ...current, height });
    await loadImages(page);
  }
  console.warn(`[ready] WARNING ${viewport.label} ${scenario.label}: page height does not settle`);
};

module.exports = async (page, scenario, viewport) => {
  await logHeaderWidth(page, scenario, viewport);
  await loadImages(page);
  const selectors = scenario.selectors || ['document'];
  if (selectors.length === 1 && selectors[0] === 'document') {
    await fitViewportToPage(page, scenario, viewport);
  }
};
