// Backstop onReadyScript for scenarios with hoverSelector or scrollToSelector.
// A custom onReadyScript replaces backstop's default one, which handled them.
const logHeaderWidth = require('./header-width');

module.exports = async (page, scenario, viewport) => {
  await logHeaderWidth(page, scenario, viewport);
  if (scenario.hoverSelector) {
    await page.hover(scenario.hoverSelector);
    await page.evaluate(() => Promise.all(document.getAnimations().map((animation) => animation.finished)));
  }
  // instant: html has scroll-behavior: smooth.
  if (scenario.scrollToSelector) {
    await page.$eval(scenario.scrollToSelector, (target) => target.scrollIntoView({ behavior: 'instant' }));
  }
};
