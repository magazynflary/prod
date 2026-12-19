# Instrukcja Deploy na GitHub Pages

## Walidacja przed deploymentem

Przed rozpoczęciem upewnij się, że projekt jest gotowy:

```bash
make validate-ready
```

Powinieneś zobaczyć: `✓ Projekt gotowy do GitHub Pages!`

## Krok 1: Utwórz GitHub Repository

### Opcja A: Repo osobiste
1. Przejdź na https://github.com/new
2. Nazwa repo: dowolna (np. `medium-test`, `gazeta`, etc.)
3. **NIE** zaznaczaj "Initialize with README"
4. Kliknij "Create repository"

### Opcja B: Repo organizacji
1. Przejdź na https://github.com/organizations/TWOJA-ORG/repositories/new
2. Postępuj jak w opcji A

## Krok 2: baseURL

`hugo.toml` ma `baseURL = 'https://magazynflary.pl/'` i tak zostaje. Build
na GitHubie podaje Hugo adres strony z ustawień Pages (`--baseURL` z
`actions/configure-pages`), a build produkcyjny z innym hostem niż
`magazynflary.pl` kończy się błędem (osłona g3 w
`layouts/partials/decap-config.html`, `DECAP_CMS.md`). Usunięcie własnej
domeny w Settings > Pages zatrzyma więc każdy build produkcyjny - celowo:
strona z tożsamością CMS-a produkcji nie wyjdzie pod innym adresem.

Strona testowa (`magazynflary.github.io/test/`, piaskownica, `DECAP_CMS.md`)
buduje się w środowisku `test`, bez zmiany `hugo.toml`
(`config/test/hugo.toml`).

## Budowanie lokalne

- Build produkcyjny: `hugo --minify --baseURL https://magazynflary.pl/`
  (to adres z `hugo.toml`; build produkcyjny z innym hostem, np. z
  `HUGO_BASEURL` albo `--baseURL` strony testowej, zatrzyma osłona g3).
- Treści testowe (`content-test/`, `assets-test/`):
  `HUGO_ENVIRONMENT=test hugo server`; strona jest pod
  http://localhost:1313/ (nie pod `/test/`).
- `make hugo` (lokalny `hugo server`, środowisko `development`) pokazuje
  prawdziwe artykuły z `content/`, też pod http://localhost:1313/.

## Krok 3: Dodaj Remote i Push

```bash
# Dodaj remote (zastąp USERNAME i REPO)
git remote add origin https://github.com/USERNAME/REPO.git

# Sprawdź remote
git remote -v

# Push do GitHub
git push -u origin main
```

## Krok 4: Włącz GitHub Pages

1. Przejdź do swojego repo na GitHub
2. Kliknij **Settings** (zakładka na górze)
3. W lewym menu kliknij **Pages**
4. W sekcji "Build and deployment":
   - **Source**: wybierz "GitHub Actions"
5. Zapisz

## Krok 5: Zaczekaj na deployment

1. Przejdź do zakładki **Actions** w repo
2. Zobaczysz workflow "Deploy Hugo site to Pages"
3. Poczekaj aż skończy (zielony ✓)
4. Strona będzie dostępna pod: `https://USERNAME.github.io/REPO/`

Pierwszy deployment może zająć 2-5 minut.

## Testowanie przed pushem

### Test lokalny buildu produkcyjnego
```bash
make test-production
```

Symuluje dokładnie to, co wykona GitHub Actions.

### Test wszystkich komponentów
```bash
make test
```

### Metryki kodu
Rozmiary szablonów, CSS i JS (`code-metrics.toml`) - informacja, nie warunek: `uvx --from git+https://github.com/magazynflary/code-metrics@v0.1.0 code-metrics .`

## Troubleshooting

### Workflow nie startuje automatycznie
- Sprawdź czy plik `.github/workflows/deploy.yml` jest w repo
- Sprawdź zakładkę Actions - czy workflow jest widoczny

### 404 na stronie
- Sprawdź czy baseURL w `hugo.toml` jest poprawny
- Upewnij się że kończy się na `/`
- Zaczekaj kilka minut - może być opóźnienie

### CSS się nie ładuje
- Sprawdź baseURL - musi być poprawny
- Sprawdź czy `/css/style.css` i `/css/style-magazine.css` istnieją w wyniku
- Sprawdź DevTools > Network w przeglądarce

### Workflow fail
- Przejdź do Actions i kliknij na failed workflow
- Sprawdź logi
- Najczęstszy problem: błąd w hugo.toml lub brak plików

## Automatyczny deployment

Po pierwszym setupie każdy `git push` do brancha `main` automatycznie:
1. Triggeruje workflow
2. Builduje stronę
3. Deployuje na GitHub Pages

## Custom Domain (opcjonalnie)

Jeśli masz swoją domenę:

1. W Settings > Pages dodaj custom domain
2. Zaktualizuj baseURL w `hugo.toml`
3. Skonfiguruj DNS u swojego providera:
   - Typ: CNAME
   - Name: www (lub @)
   - Value: USERNAME.github.io

## Przydatne komendy

```bash
make validate-ready
make test-production
make test
```

## Limity GitHub Pages

- **Bandwidth**: 100GB/miesiąc
- **Build**: 10 builds/godzinę
- **Rozmiar repo**: 1GB (zalecane)
- **Rozmiar strony**: 1GB

## Następne kroki po deployment

Po udanym deploymencie możesz:
1. Dodać Decap CMS (Faza 3)
2. Skonfigurować uwierzytelnianie (Faza 4)
3. Dodać więcej treści (Faza 5)
4. Zaprosić redaktorów

