// Backstop onReadyScript for scenarios with clickIfVisibleSelector,
// hoverSelector or scrollToSelector. A custom onReadyScript replaces
// backstop's default one, which handled the last two.
const logHeaderWidth = require('./header-width');

const animationsFinished = (page) => page.evaluate(
  () => Promise.all(document.getAnimations().map((animation) => animation.finished)));

module.exports = async (page, scenario, viewport) => {
  await logHeaderWidth(page, scenario, viewport);
  // Clicked only where it is shown: the "Menu" button opens the popover menu
  // on phones and is hidden on wider screens, where the menu is in the header.
  if (scenario.clickIfVisibleSelector) {
    const visible = await page.$eval(scenario.clickIfVisibleSelector,
      (element) => element.getClientRects().length > 0);
    if (visible) {
      await page.click(scenario.clickIfVisibleSelector);
      await animationsFinished(page);
    }
  }
  if (scenario.hoverSelector) {
    await page.hover(scenario.hoverSelector);
    await animationsFinished(page);
  }
  // instant: html has scroll-behavior: smooth.
  if (scenario.scrollToSelector) {
    await page.$eval(scenario.scrollToSelector, (target) => target.scrollIntoView({ behavior: 'instant' }));
  }
};
