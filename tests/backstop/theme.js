// Backstop onBeforeScript: scenario.theme via the same localStorage key the
// head script in baseof.html reads. Without it the result depends on the
// browser: full headless Chrome follows the system color scheme,
// chrome-headless-shell always renders light.
module.exports = async (page, scenario) => {
  await page.evaluateOnNewDocument((theme) => localStorage.setItem('theme', theme), scenario.theme);
};
