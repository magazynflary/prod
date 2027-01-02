.PHONY: help test test-phase1 test-server test-cms test-decap-config test-guards test-links test-production validate-ready hugo hugo-cms cms build hugo-build purge-css lint-css clean backstop-ref backstop-test backstop-approve

help:
	@echo "Dostępne komendy:"
	@echo "  make hugo             - Uruchom serwer lokalny Hugo"
	@echo "  make hugo-cms         - Uruchom Hugo + CMS server"
	@echo "  make cms              - Uruchom tylko CMS server (decap-server)"
	@echo "  make build            - Zbuduj stronę produkcyjną"
	@echo "  make test             - Uruchom wszystkie testy"
	@echo "  make test-phase1      - Uruchom testy Fazy 1"
	@echo "  make test-server      - Uruchom testy lokalnego serwera"
	@echo "  make test-cms         - Uruchom testy Decap CMS"
	@echo "  make test-links       - Uruchom testy integralności odnośników"
	@echo "  make test-decap-config - Konfiguracja CMS z Hugo (production i test)"
	@echo "  make test-guards      - Złe buildy muszą paść (osłony S1, S3-S7, w tym g5)"
	@echo "  make test-production  - Test buildu produkcyjnego"
	@echo "  make validate-ready   - Sprawdź czy projekt gotowy do GitHub Pages"
	@echo "  make lint-css         - Sprawdź CSS (stylelint, bez zmian w plikach)"
	@echo "  make backstop-ref     - Zrzuty referencyjne (przed zmianami)"
	@echo "  make backstop-test    - Porównaj z referencją (po zmianach)"
	@echo "  make backstop-approve - Zatwierdź nowe zrzuty jako referencję"
	@echo "  make clean            - Wyczyść wygenerowane pliki"

hugo:
	hugo server --buildDrafts --buildFuture

hugo-cms:
	@./scripts/start-cms-local.sh

cms:
	@echo "Uruchamianie Decap CMS server..."
	npx decap-server

build: hugo-build purge-css

hugo-build:
	hugo --minify

purge-css:
	npx purgecss --config purgecss.config.js

lint-css:
	npx --yes -p stylelint@18 -p stylelint-config-recommended@19 -c \
		'stylelint --config-basedir "$$(dirname "$$(dirname "$$(command -v stylelint)")")" "assets/css/**/*.css"'

test: test-phase1 test-server test-cms test-links test-production backstop-test lint-css

test-phase1:
	@./tests/test-phase1.sh

# test-server and test-links check the test articles (content-test/), which
# only the Hugo environment test builds.
test-server:
	@HUGO_ENVIRONMENT=test ./tests/test-local-server.sh

test-cms:
	@./tests/test-decap-cms.sh

test-links:
	HUGO_ENVIRONMENT=test hugo --buildDrafts --buildFuture --quiet --cleanDestinationDir
	cd tests/reference-integrity && go test -count=1 -v .

test-decap-config:
	python3 -m unittest tests/test_check_decap_config.py
	hugo --gc --minify --quiet --cleanDestinationDir --baseURL https://magazynflary.pl/ -d tmp/decap-production
	python3 scripts/check-decap-config.py tmp/decap-production --environment production
	HUGO_ENVIRONMENT=test hugo --gc --minify --quiet --cleanDestinationDir --baseURL https://example.github.io/test/ -d tmp/decap-test
	python3 scripts/check-decap-config.py tmp/decap-test --environment test
	HUGO_ENVIRONMENT=preview-test hugo --gc --minify --quiet --cleanDestinationDir --baseURL https://example.invalid/galaz/prod/x/ -d tmp/decap-preview-test
	python3 scripts/check-decap-config.py tmp/decap-preview-test --environment preview-test

# Builds that must fail: each guard stops a deliberately broken copy of the
# site (tests/test-guards.sh, tmp/guards.*/).
test-guards:
	@./tests/test-guards.sh

test-production:
	python3 -m unittest tests/test_next_future.py tests/test_next_due_check.py tests/test_live_pages_guard.py
	@./scripts/test-production-build.sh

validate-ready:
	@./scripts/validate-github-ready.sh

# The test articles (content-test/) exist only in the Hugo environment test.
# Placeholder listmonk so /newsletter/ renders the form; its captcha script
# then 404s on the local server instead of waiting on the network.
BACKSTOP_HUGO_ENV = HUGO_ENVIRONMENT=test \
	HUGO_PARAMS_NEWSLETTER_URL=http://localhost:1313/no-listmonk \
	HUGO_PARAMS_NEWSLETTER_LISTUUID=00000000-0000-0000-0000-000000000000

# Another server on port 1313 (e.g. make hugo-cms) would be tested instead:
# our Hugo would fall back to another port, without the settings above.
# So stop with a message naming the listener; it may be someone else's
# preview, so it is never killed from here.
BACKSTOP_FREE_PORT = if port_listeners=$$(lsof -nP -i tcp:1313 -sTCP:LISTEN); then \
	echo "Port 1313 jest zajęty (podgląd Hugo?). Zatrzymaj go i uruchom ponownie." >&2; \
	echo "$$port_listeners" >&2; exit 1; fi

# make hugo in the background for the run; pkill: make does not pass the kill on to hugo.
backstop-ref:
	@$(BACKSTOP_FREE_PORT); \
	$(BACKSTOP_HUGO_ENV) $(MAKE) hugo > /tmp/hugo-backstop.log 2>&1 & trap 'pkill -P $$!' EXIT; \
	until curl -so /dev/null http://localhost:1313/; do kill -0 $$! || exit 1; sleep 0.5; done; \
	npx -p backstopjs backstop reference

backstop-test:
	@$(BACKSTOP_FREE_PORT); \
	$(BACKSTOP_HUGO_ENV) $(MAKE) hugo > /tmp/hugo-backstop.log 2>&1 & trap 'pkill -P $$!' EXIT; \
	until curl -so /dev/null http://localhost:1313/; do kill -0 $$! || exit 1; sleep 0.5; done; \
	npx -p backstopjs backstop test

backstop-approve:
	npx -p backstopjs backstop approve

clean:
	rm -rf public/ resources/ .hugo_build.lock
	go clean -testcache
