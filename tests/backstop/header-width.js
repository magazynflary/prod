// Backstop onReadyScript: logs the header's natural width (where the
// space-evenly gap reaches 0) and warns when the page scrolls sideways.
// Header media query breakpoints = this width + room for the scrollbar
// and wider system fonts.
module.exports = async (page, scenario, viewport) => {
  const { naturalWidth, navNaturalWidth, scrollWidth, innerWidth } = await page.evaluate(() => {
    const isVisible = (element) => element.getClientRects().length > 0;

    // Width without shrinking; inline styles restored before the next paint.
    const maxContentWidth = (element) => {
      const savedStyle = element.getAttribute('style');
      element.style.width = 'max-content';
      element.style.flex = 'none';
      const computed = getComputedStyle(element);
      const width = element.getBoundingClientRect().width
        + parseFloat(computed.marginLeft) + parseFloat(computed.marginRight);
      if (savedStyle === null) element.removeAttribute('style');
      else element.setAttribute('style', savedStyle);
      return width;
    };

    const sum = (numbers) => numbers.reduce((total, number) => total + number, 0);

    const siteNav = document.querySelector('.site-nav');
    const navStyle = getComputedStyle(siteNav);
    const navLinksWidth = sum([...siteNav.children].filter(isVisible).map(maxContentWidth));

    const headerInner = document.querySelector('.header-inner');
    const headerStyle = getComputedStyle(headerInner);
    // The menu fixed to the bottom of a phone screen is not in the header row.
    const headerItems = [...headerInner.children].filter((item) => isVisible(item)
      && getComputedStyle(item).position !== 'fixed');
    const itemWidths = headerItems.map((item) => item === siteNav ? navLinksWidth : maxContentWidth(item));

    return {
      naturalWidth: Math.ceil(
        parseFloat(headerStyle.paddingLeft) + parseFloat(headerStyle.paddingRight)
        + parseFloat(headerStyle.columnGap) * (headerItems.length - 1)
        + sum(itemWidths)),
      navNaturalWidth: Math.ceil(parseFloat(navStyle.paddingLeft) + parseFloat(navStyle.paddingRight) + navLinksWidth),
      scrollWidth: document.documentElement.scrollWidth,
      innerWidth: window.innerWidth,
    };
  });

  console.log(`[header-width] ${viewport.label} ${scenario.label}: natural ${naturalWidth}px, nav ${navNaturalWidth}px`);
  if (scrollWidth > innerWidth) {
    console.warn(`[header-width] WARNING ${viewport.label} ${scenario.label}: page scrolls sideways, scrollWidth ${scrollWidth}px > ${innerWidth}px`);
  }
};
