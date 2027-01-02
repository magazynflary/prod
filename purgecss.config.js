module.exports = {
    content: ['public/**/*.html'],
    css: ['public/css/style.css'],
    output: 'public/css/',
    // Theme toggle sets data-theme via JS; attribute never appears in static HTML.
    // article--toc-sticks is added by assets/js/article-toc.js.
    safelist: {
        standard: ['article--toc-sticks'],
        greedy: [/^\[data-theme/],
    },
};
