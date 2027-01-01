package referenceintegrity

import (
	"path/filepath"
	"strings"
	"testing"
)

// The links between an issue, its articles and their authors, by the classes
// of the templates that write them.
const (
	// An article's tile in any list of texts (partials/issue-tile.html).
	articleTileLink = "a.issue-tile__link"
	// "czytaj dalej" in an issue's head, to its main article
	// (partials/issue-head.html).
	mainArticleLink = ".issue-head__sig a"
	// An issue's title on /wydania/ (wydania/list.html).
	editionListLink = ".issue-archive__issue-title a"
	// The issue's sign and title above an article's title (_default/single.html).
	articleEditionLink = "a.article-kicker__link"
	// The authors below an article's title (_default/single.html).
	articleAuthorLink = "a.article-author-link"
)

// Canary: always skipped. Confirms the test runner executes this package.
func TestCanary(t *testing.T) {
	t.Skip("Canary.")
}

// --- Home page ---

func TestHomePageHasArticles(t *testing.T) {
	assertHasHTMLElement(t, "public/index.html", ".issue-feed "+articleTileLink)
}

func TestHomePageArticleLinksAreValid(t *testing.T) {
	assertSelectorLinksToValidFile(t, "public/index.html", ".issue-feed "+articleTileLink)
	assertSelectorLinksToValidFile(t, "public/index.html", ".issue-feed "+mainArticleLink)
}

// --- Edition list ---

func TestEditionsPageHasEditions(t *testing.T) {
	assertHasHTMLElement(t, "public/wydania/index.html", ".issue-archive__issue")
}

func TestEditionsPageLinksAreValid(t *testing.T) {
	assertSelectorLinksToValidFile(t, "public/wydania/index.html", editionListLink)
}

// --- Single edition ---

func TestEditionHasFeaturedArticle(t *testing.T) {
	assertHasHTMLElement(t, "public/wydania/2026-1/index.html", mainArticleLink)
}

func TestEditionArticleLinksAreValid(t *testing.T) {
	assertSelectorLinksToValidFile(t, "public/wydania/2026-1/index.html", articleTileLink)
	assertSelectorLinksToValidFile(t, "public/wydania/2026-1/index.html", mainArticleLink)
}

// --- All editions ---

// An issue links to its main article when its front matter names one
// (artykul_glowny).
func TestAllEditionHasFeaturedArticle(t *testing.T) {
	checked := 0
	for _, file := range editionFiles(t) {
		if editionMainArticle(t, file) == "" {
			continue
		}
		checked++
		assertSelectorLinksToValidFile(t, file, mainArticleLink)
	}
	if checked == 0 {
		t.Error("no issue in content-test/wydania/ has a main article (artykul_glowny)")
	}
}

// An issue lists every other article as a tile; an issue that no article
// names in its front matter (edition) has no tiles.
func TestAllEditionArticleLinksAreValid(t *testing.T) {
	articles := testArticlesByEdition(t)
	checked := 0
	for _, file := range editionFiles(t) {
		mainArticle := editionMainArticle(t, file)
		hasTiles := false
		for _, article := range articles[editionName(file)] {
			hasTiles = hasTiles || article != mainArticle
		}
		if !hasTiles {
			continue
		}
		checked++
		assertSelectorLinksToValidFile(t, file, articleTileLink)
	}
	if checked == 0 {
		t.Error("no issue in content-test/wydania/ has articles")
	}
}

// editionName returns the name of an issue's directory in public/wydania/,
// which is also the name of its source file.
func editionName(file string) string {
	return filepath.Base(filepath.Dir(file))
}

func editionMainArticle(t *testing.T, file string) string {
	t.Helper()
	source := filepath.Join(projectRoot, "content-test/wydania", editionName(file)+".md")
	return frontMatterField(t, source, "artykul_glowny")
}

// testArticlesByEdition returns the names of the test articles' source files
// by the issue they belong to.
func testArticlesByEdition(t *testing.T) map[string][]string {
	t.Helper()
	sources, err := filepath.Glob(filepath.Join(projectRoot, "content-test/artykuly/*.md"))
	if err != nil || len(sources) == 0 {
		t.Fatal("no article sources found in content-test/artykuly/")
	}
	articles := map[string][]string{}
	for _, source := range sources {
		edition := frontMatterField(t, source, "edition")
		articles[edition] = append(articles[edition], strings.TrimSuffix(filepath.Base(source), ".md"))
	}
	return articles
}

// editionFiles returns the built issue pages. The redirects beside them
// (static/wydania/, partials/cfp-issue-redirects.html) are not issue pages.
func editionFiles(t *testing.T) []string {
	t.Helper()
	pattern := filepath.Join(projectRoot, "public/wydania/*/index.html")
	abs, err := filepath.Glob(pattern)
	if err != nil || len(abs) == 0 {
		t.Fatal("no edition files found in public/ — run hugo build first")
	}
	var rel []string
	for _, f := range abs {
		file, _ := filepath.Rel(projectRoot, f)
		if openDocument(t, file).Find("meta[http-equiv=refresh]").Length() == 0 {
			rel = append(rel, file)
		}
	}
	if len(rel) == 0 {
		t.Fatal("public/wydania/ has only redirects, no edition files")
	}
	return rel
}

// --- All authors ---

// Every test author has written or illustrated at least one article, so each
// page has tiles.
func TestAllAuthorPagesListArticles(t *testing.T) {
	for _, file := range authorFiles(t) {
		assertHasHTMLElement(t, file, articleTileLink)
	}
}

func TestAllAuthorArticleLinksAreValid(t *testing.T) {
	for _, file := range authorFiles(t) {
		assertSelectorLinksToValidFile(t, file, articleTileLink)
	}
}

func authorFiles(t *testing.T) []string {
	t.Helper()
	pattern := filepath.Join(projectRoot, "public/autorzy/*/index.html")
	abs, err := filepath.Glob(pattern)
	if err != nil || len(abs) == 0 {
		t.Fatal("no author files found in public/ — run hugo build first")
	}
	rel := make([]string, len(abs))
	for i, f := range abs {
		rel[i], _ = filepath.Rel(projectRoot, f)
	}
	return rel
}

// --- Single article ---

const testArticle = "public/2026/02/10/czy-poganin-może-mieć-prawa-pytamy-redakcję/index.html"

func TestArticleHasAuthorLink(t *testing.T) {
	assertHasHTMLElement(t, testArticle, articleAuthorLink)
}

func TestArticleAuthorLinkIsValid(t *testing.T) {
	assertSelectorLinksToValidFile(t, testArticle, articleAuthorLink)
}

func TestArticleHasEditionLink(t *testing.T) {
	assertHasHTMLElement(t, testArticle, articleEditionLink)
}

func TestArticleEditionLinkIsValid(t *testing.T) {
	assertSelectorLinksToValidFile(t, testArticle, articleEditionLink)
}

// --- All articles ---

// Every test article has an author with a page and belongs to an issue.

func TestAllArticleAuthorLinks(t *testing.T) {
	for _, file := range articleFiles(t) {
		assertSelectorLinksToValidFile(t, file, articleAuthorLink)
	}
}

func TestAllArticleEditionLinks(t *testing.T) {
	for _, file := range articleFiles(t) {
		assertSelectorLinksToValidFile(t, file, articleEditionLink)
	}
}

func articleFiles(t *testing.T) []string {
	t.Helper()
	pattern := filepath.Join(projectRoot, "public/[0-9][0-9][0-9][0-9]/[0-9][0-9]/[0-9][0-9]/*/index.html")
	abs, err := filepath.Glob(pattern)
	if err != nil || len(abs) == 0 {
		t.Fatal("no article files found in public/ — run hugo build first")
	}
	rel := make([]string, len(abs))
	for i, f := range abs {
		rel[i], _ = filepath.Rel(projectRoot, f)
	}
	return rel
}
