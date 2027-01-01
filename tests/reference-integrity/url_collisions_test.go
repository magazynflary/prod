package referenceintegrity

import (
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// Reserved top-level paths. Article `url:` must not start with these — collision
// with Hugo section/asset output would silently overwrite files.
// Keep in sync with the `pattern` regex on the `url` field in assets/decap/config.yml.
var reservedTopLevelPaths = []string{
	"artykuly", "autorzy", "pages", "tags", "wydania", "cfp",
	"admin", "css", "images", "subskrybuj", "newsletter", "polityka-prywatnosci",
}

// frontMatterField returns the one-word value of a top-level front matter
// field, without its quotes; "" when the field is missing or empty (Decap
// saves `url: ""` for a cleared field).
func frontMatterField(t *testing.T, path, field string) string {
	t.Helper()
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("cannot read %s: %v", path, err)
	}
	text := string(data)
	if !strings.HasPrefix(text, "---") {
		return ""
	}
	end := strings.Index(text[3:], "---")
	if end < 0 {
		return ""
	}
	pattern := regexp.MustCompile(`(?m)^` + regexp.QuoteMeta(field) + `:[ \t]*["']?(\S*?)["']?[ \t\r]*$`)
	match := pattern.FindStringSubmatch(text[3 : 3+end])
	if match == nil {
		return ""
	}
	return match[1]
}

func extractFrontMatterURL(t *testing.T, path string) string {
	t.Helper()
	return frontMatterField(t, path, "url")
}

func articleSourceFiles(t *testing.T) []string {
	t.Helper()
	pattern := filepath.Join(projectRoot, "content/artykuly/*.md")
	matches, err := filepath.Glob(pattern)
	if err != nil || len(matches) == 0 {
		t.Fatal("no article sources found in content/artykuly/")
	}
	return matches
}

func pageSourceFiles(t *testing.T) []string {
	t.Helper()
	pattern := filepath.Join(projectRoot, "content/pages/*.md")
	matches, err := filepath.Glob(pattern)
	if err != nil || len(matches) == 0 {
		t.Fatal("no page sources found in content/pages/")
	}
	return matches
}

func callSourceFiles(t *testing.T) []string {
	t.Helper()
	pattern := filepath.Join(projectRoot, "content/cfp/*.md")
	matches, err := filepath.Glob(pattern)
	if err != nil || len(matches) == 0 {
		t.Fatal("no call sources found in content/cfp/")
	}
	return matches
}

// TestNoDuplicateArticleURLs fails if two articles declare the same `url:`.
// Hugo would silently overwrite the first build with the second.
func TestNoDuplicateArticleURLs(t *testing.T) {
	owners := map[string][]string{}
	for _, file := range articleSourceFiles(t) {
		customURL := extractFrontMatterURL(t, file)
		if customURL == "" {
			continue
		}
		owners[customURL] = append(owners[customURL], filepath.Base(file))
	}
	for customURL, files := range owners {
		if len(files) > 1 {
			t.Errorf("url %q declared by %d articles: %v", customURL, len(files), files)
		}
	}
}

// TestNoArticleURLCollidesWithReservedSection fails if an article's `url:`
// starts with a top-level path used by Hugo sections or static assets.
func TestNoArticleURLCollidesWithReservedSection(t *testing.T) {
	for _, file := range articleSourceFiles(t) {
		customURL := extractFrontMatterURL(t, file)
		if customURL == "" {
			continue
		}
		firstSegment := strings.SplitN(strings.Trim(customURL, "/"), "/", 2)[0]
		for _, reserved := range reservedTopLevelPaths {
			if firstSegment == reserved {
				t.Errorf("%s: url %q collides with reserved section /%s/", filepath.Base(file), customURL, reserved)
			}
		}
	}
}

// TestNoArticleURLCollidesWithPage fails if an article's `url:` equals the
// `url:` of a page in content/pages/ (e.g. /subskrybuj/). Hugo would silently
// overwrite the page. Covers pages not yet in reservedTopLevelPaths.
func TestNoArticleURLCollidesWithPage(t *testing.T) {
	pageOwners := map[string]string{}
	for _, file := range pageSourceFiles(t) {
		pageURL := extractFrontMatterURL(t, file)
		if pageURL == "" {
			continue
		}
		pageOwners[strings.Trim(pageURL, "/")] = filepath.Base(file)
	}
	for _, file := range articleSourceFiles(t) {
		customURL := extractFrontMatterURL(t, file)
		if customURL == "" {
			continue
		}
		if page, ok := pageOwners[strings.Trim(customURL, "/")]; ok {
			t.Errorf("%s: url %q collides with page %s", filepath.Base(file), customURL, page)
		}
	}
}

// TestNoDuplicateURLsAcrossSections fails if any two of the articles, pages
// and calls for texts declare the same `url:` (e.g. a call duplicated in the
// CMS with its url). Hugo would write both to one address without a warning.
func TestNoDuplicateURLsAcrossSections(t *testing.T) {
	owners := map[string][]string{}
	for _, files := range [][]string{articleSourceFiles(t), pageSourceFiles(t), callSourceFiles(t)} {
		for _, file := range files {
			customURL := strings.Trim(extractFrontMatterURL(t, file), "/")
			if customURL == "" {
				continue
			}
			owner := filepath.Join(filepath.Base(filepath.Dir(file)), filepath.Base(file))
			owners[customURL] = append(owners[customURL], owner)
		}
	}
	if len(owners) == 0 {
		t.Error("no url: found in content/artykuly/, content/pages/ and content/cfp/")
	}
	for customURL, files := range owners {
		if len(files) > 1 {
			t.Errorf("url %q declared by %d files: %v", customURL, len(files), files)
		}
	}
}
