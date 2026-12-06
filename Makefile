.PHONY: help test test-phase1 test-server test-cms test-links test-production validate-ready hugo hugo-cms cms build hugo-build purge-css lint-css clean backstop-ref backstop-test backstop-approve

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
	hugo --minify --buildFuture

purge-css:
	npx purgecss --config purgecss.config.js

lint-css:
	npx --yes -p stylelint@18 -p stylelint-config-recommended@19 -c \
		'stylelint --config-basedir "$$(dirname "$$(dirname "$$(command -v stylelint)")")" "assets/css/**/*.css"'

test: test-phase1 test-server test-cms test-links test-production backstop-test lint-css

test-phase1:
	@./tests/test-phase1.sh

test-server:
	@./tests/test-local-server.sh

test-cms:
	@./tests/test-decap-cms.sh

test-links:
	hugo --buildDrafts --buildFuture --quiet
	cd tests/reference-integrity && go test -count=1 -v .

test-production:
	@./scripts/test-production-build.sh

validate-ready:
	@./scripts/validate-github-ready.sh

# Placeholder listmonk so /newsletter/ renders the form; its captcha script
# then 404s on the local server instead of waiting on the network.
BACKSTOP_HUGO_ENV = HUGO_PARAMS_NEWSLETTER_URL=http://localhost:1313/test/no-listmonk \
	HUGO_PARAMS_NEWSLETTER_LISTUUID=00000000-0000-0000-0000-000000000000

# Another server on port 1313 (e.g. make hugo-cms) would be tested instead:
# our Hugo would fall back to another port, without the settings above.
# So stop whatever listens there and wait until the port is free.
BACKSTOP_FREE_PORT = port_listeners=$$(lsof -ti tcp:1313 -sTCP:LISTEN); \
	if [ -n "$$port_listeners" ]; then kill $$port_listeners; fi; \
	while lsof -ti tcp:1313 -sTCP:LISTEN > /dev/null; do sleep 0.2; done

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
