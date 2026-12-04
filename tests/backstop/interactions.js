// Backstop onReadyScript for scenarios with hoverSelector or scrollToSelector.
// A custom onReadyScript replaces backstop's default one, which handled them.
const logHeaderWidth = require('./header-width');

module.exports = async (page, scenario, viewport) => {
  await logHeaderWidth(page, scenario, viewport);
  if (scenario.hoverSelector) await page.hover(scenario.hoverSelector);
  // instant: html has scroll-behavior: smooth.
  if (scenario.scrollToSelector) {
    await page.$eval(scenario.scrollToSelector, (target) => target.scrollIntoView({ behavior: 'instant' }));
  }
  await new Promise((resolve) => setTimeout(resolve, scenario.postInteractionWait || 0));
};
