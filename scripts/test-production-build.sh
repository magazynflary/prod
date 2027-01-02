#!/bin/bash

# Symuluje build produkcyjny jak na GitHub Actions

set -e

echo "========================================="
echo "TEST: Production Build (GitHub Actions)"
echo "========================================="
echo ""

# Kolory
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Cleanup
echo "Czyszczenie poprzednich buildów..."
rm -rf public/ resources/ .hugo_build.lock

# Symulacja buildu jak na GitHub Actions
echo ""
echo "Buildowanie Hugo (production mode)..."
# S1: no content-test/ or assets-test/ among the production mounts.
python3 scripts/check-production-mounts.py --environment production
# Daty stron z przyszłą datą dla /next-due.json, jak w .github/actions/site-build.
future_list=$(HUGO_ENVIRONMENT=production hugo list future)
future_dates=$(python3 -I scripts/next-future.py <<<"$future_list")
if [ -n "$future_dates" ]; then export HUGO_PARAMS_FUTUREDATES="$future_dates"; fi
HUGO_ENVIRONMENT=production hugo \
  --gc \
  --minify \
  --baseURL "https://magazynflary.pl/"

echo ""
echo -e "${GREEN}✓ Build zakończony pomyślnie${NC}"
echo ""

# Konfiguracja Decap CMS (public/config.yml) = assets/decap/config.yml
echo "Sprawdzanie konfiguracji CMS..."
python3 scripts/check-decap-config.py public/ --environment production
echo ""

# Sprawdzenie outputu
echo "Sprawdzanie wygenerowanych plików..."
echo ""

if [ ! -d "public" ]; then
    echo -e "${RED}✗ Katalog public/ nie został utworzony${NC}"
    exit 1
fi

echo "Struktura public/:"
tree -L 2 public/ 2>/dev/null || find public/ -maxdepth 2 -type f | head -20

echo ""
echo "Rozmiar buildu:"
du -sh public/

echo ""
echo "Liczba plików:"
find public/ -type f | wc -l

echo ""
echo "Strony z przyszłą datą (kopia strony w tmp/)..."
./scripts/test-release-by-date.sh

echo ""
echo -e "${GREEN}=========================================${NC}"
echo -e "${GREEN}Build produkcyjny gotowy!${NC}"
echo -e "${GREEN}=========================================${NC}"
echo ""
echo "Pliki w public/ są gotowe do deployment na GitHub Pages."
echo ""
echo "baseURL: https://magazynflary.pl/ - jak w CI dla magazynflary/prod (build"
echo "production z innym hostem kończy się błędem, layouts/partials/decap-config.html)."
