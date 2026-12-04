// Backstop onBeforeScript: scenario.theme via the same localStorage key the
// head script in baseof.html reads. Without it headless Chrome follows the
// system color scheme.
module.exports = async (page, scenario) => {
  await page.evaluateOnNewDocument((theme) => localStorage.setItem('theme', theme), scenario.theme);
};
