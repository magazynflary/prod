// Marks the part being read in both forms of an article's contents list
// (layouts/partials/article-toc.html): aria-current="location" on the link of
// the last heading at or above the line where a followed link stops. Comfort
// only: without this script the lists are the same, unmarked.
(function () {
    'use strict';

    var article = document.querySelector('.article--toc');
    if (!article) return;
    var headings = [];
    // Each list with the box that scrolls it in a short window: beside the
    // text the whole list, in the folded form the panel.
    var lists = Array.prototype.map.call(article.querySelectorAll('.article-toc'), function (nav) {
        return {
            links: nav.querySelectorAll('a'),
            details: nav.querySelector('details'),
            box: nav.classList.contains('article-toc--side') ? nav : nav.querySelector('ul')
        };
    });
    Array.prototype.forEach.call(lists[0].links, function (link) {
        headings.push(document.getElementById(link.getAttribute('href').slice(1)));
    });
    if (headings.indexOf(null) !== -1) return;

    var current = -1;
    var waiting = false;

    // Keeps the marked link in view inside an open list. Only the list moves,
    // never the page.
    function reveal(list) {
        if (current < 0 || !list.details.open) return;
        var box = list.box.getBoundingClientRect();
        var item = list.links[current].getBoundingClientRect();
        if (item.top < box.top) list.box.scrollTop -= box.top - item.top;
        else if (item.bottom > box.bottom) list.box.scrollTop += item.bottom - box.bottom;
    }

    function mark() {
        waiting = false;
        // 8 px of tolerance: a followed link stops a fraction off the line.
        var line = parseFloat(getComputedStyle(headings[0]).scrollMarginTop) + 8;
        var now = -1;
        headings.forEach(function (heading, i) {
            if (heading.getBoundingClientRect().top <= line) now = i;
        });
        if (now === current) return;
        lists.forEach(function (list) {
            if (current >= 0) list.links[current].removeAttribute('aria-current');
            if (now >= 0) list.links[now].setAttribute('aria-current', 'location');
        });
        current = now;
        lists.forEach(reveal);
    }

    function schedule() {
        if (waiting) return;
        waiting = true;
        requestAnimationFrame(mark);
    }

    lists.forEach(function (list) {
        list.details.addEventListener('toggle', function () { reveal(list); });
    });
    window.addEventListener('scroll', schedule, { passive: true });
    window.addEventListener('resize', schedule);
    mark();
})();

// The folded list below 900 px (form "fold"): where the site header sticks, the
// list's bar sticks under it (style.css, .article--toc-sticks) and the open list
// closes when one of its links is followed. Without this script, or where the
// header does not stick, the list opens in the text and scrolls away with it.
(function () {
    'use strict';

    var article = document.querySelector('.article--toc');
    var fold = document.querySelector('.article-toc--fold details');
    var header = document.querySelector('.site-header');
    if (!article || !fold || !header) return;

    function measure() {
        // Rounded down: a fraction under the header rather than a gap.
        article.style.setProperty('--header-height', Math.floor(header.getBoundingClientRect().height) + 'px');
        article.classList.toggle('article--toc-sticks', getComputedStyle(header).position === 'sticky');
    }

    measure();
    window.addEventListener('resize', measure);
    if ('ResizeObserver' in window) new ResizeObserver(measure).observe(header);

    fold.addEventListener('click', function (e) {
        if (e.target.closest('a') && article.classList.contains('article--toc-sticks')) fold.open = false;
    });
})();
