# Decap CMS - Instrukcja użytkowania

## Czym jest Decap CMS?

Decap CMS (dawniej Netlify CMS) to open-source'owy system zarządzania treścią dla stron statycznych. Działa bezpośrednio z plikami w repozytorium Git.

## Pliki CMS

| Plik | Rola |
|------|------|
| `static/admin/index.html` | Interfejs Decap CMS + logika JS (kadr obrazka, kompresja) |
| `assets/decap/config.yml` | Konfiguracja: backend, kolekcje, pola (źródło; Hugo publikuje z niej `/config.yml`) |
| `layouts/partials/decap-config.html` | Generuje `/config.yml` dla środowiska Hugo i pilnuje osłon |
| `config/test/hugo.toml` (`[params.decap]`) | Wartości CMS-a strony testowej |
| `assets/images/uploads/` | Nadesłane obrazki |

Widgety i pola: `static/admin/index.html`. Kolekcje i backend: `assets/decap/config.yml`.

## Konfiguracja generowana przez Hugo

Decap czyta `/config.yml`. Ten plik nie leży w repozytorium: Hugo czyta
`assets/decap/config.yml` jako dane, wstawia wartości środowiska i publikuje
wynik jako JSON (`jsonify`; JSON jest poprawnym YAML-em, Decap go czyta).
Edytuje się tylko `assets/decap/config.yml`. Wartości, które Decap czyta
inaczej w YAML 1.1 i 1.2 (`yes`/`no`/`on`/`off`, daty, liczby z zerem na
początku), trzeba ująć w cudzysłów - `make test-decap-config` odmawia.

Środowiska (`HUGO_ENVIRONMENT`):

| Środowisko | Kiedy | `/config.yml` |
|------|------|------|
| `production` | magazynflary.pl (CI `magazynflary/prod`) | wartości z `assets/decap/config.yml` (magazynflary/prod) |
| `test` | strona testowa (zmienna repozytorium `HUGO_ENVIRONMENT=test`) | jak wyżej + `[params.decap]` z `config/test/hugo.toml` |
| `preview` | podgląd wydania na serwerze (master + szkice CMS-a, prawdziwe artykuły) | brak; przekierowanie `/admin/` na produkcję robi nginx serwera podglądów (repozytorium infrastructure, gałąź feature/preview-site - planowane, nie w tym repozytorium) |
| `preview-test` | podglądy gałęzi na serwerze (`/galaz/prod/<gałąź>/`, artykuły testowe; `config/preview-test/hugo.toml`) | brak - podgląd gałęzi uruchamia jej kod, więc nie dostaje działającej konfiguracji CMS-a |
| `development` | lokalny `hugo server` | wartości produkcji, `local_backend` |

`[params.decap]` w `config/test/hugo.toml` - wszystkie pięć wymagane:
`repo`, `site_id` (site DecapBridge: oba endpointy `/sites/<id>/pkce` i
`/sites/<id>/token`), `site_url`, `media_folder` (`assets-test` albo w nim) i
`content_dir` (`content-test` albo w nim; każdy `folder` kolekcji
`content/...` -> `<content_dir>/...`). Obie ścieżki są normalizowane (`\`,
`//`, `./`, `..`, `/` na początku) i publikowane w tej postaci.

Osłony (build kończy się błędem):
- środowisko spoza `production`, `test`, `preview`, `preview-test`, `development`;
- build `production` z baseURL innym niż `https://magazynflary.pl/`
  (lokalnie: `--baseURL https://magazynflary.pl/`);
- tożsamość produkcji (`magazynflary/prod` albo jej site DecapBridge,
  dowolna wielkość liter) poza magazynflary.pl i poza lokalnym `hugo server`;
- w `test` brak któregoś z pięciu ustawień albo `content_dir`/`media_folder`
  (po normalizacji) poza `content-test`/`assets-test`. `site_id` musi być identyfikatorem
  site'u DecapBridge (UUID).

Strona testowa to repozytorium-piaskownica [`magazynflary/test`](https://github.com/magazynflary/test) ze zmienną
`HUGO_ENVIRONMENT=test`. Buduje gałąź tego repozytorium wpisaną w jego pliku
`source-ref`, akcją `.github/actions/site-build` z tej gałęzi, a
`content-test/` i `assets-test/` zasiewa z niej do siebie (tam pisze testowy
CMS). Kiedy treści testowe się odświeżają:
[README piaskownicy](https://github.com/magazynflary/test#readme).

`<base href>` panelu ustawia mały skrypt na początku `static/admin/index.html`:
katalog przed końcowym `admin/` w adresie strony, zawsze ścieżka w tej samej
domenie. Ten sam plik działa pod `/`, `/test/` i w podkatalogach; od `<base>`
zależą względne adresy `config.yml` i `public_folder` (`images/uploads`).

## Tryby pracy

### 1. Tryb lokalny (testowy)
Do testowania bez GitHuba.

**Użycie:**
1. `make hugo-cms`
2. Otwórz http://localhost:1313/admin/
3. Kliknij "Work with Local Repository"
4. Edytuj treści (zapisują się lokalnie)

### 2. Tryb produkcyjny (GitHub)
Wymaga połączenia z GitHubem.

## Editorial Workflow

Decap CMS używa **editorial workflow** dla procesu redakcyjnego:

### Stany artykułu:
1. **Draft** - szkic, prywatny
2. **In Review** - oczekuje na recenzję
3. **Ready** - gotowy do publikacji

### Proces:
```
Draft → In Review → Ready → Publish
  ↓         ↓         ↓        ↓
(PR)    (update)  (approve) (merge)
```

### W praktyce (GitHub):
- **Draft** = nowy branch + PR
- **In Review** = PR czeka na review
- **Publish** = merge PR do main

## Autorzy artykułu

**Pole „Autorzy”** przyjmuje jedną lub kilka osób z kolekcji „Autorzy”. Strona pokazuje je w kolejności z pola: pod tytułem artykułu, na kartach artykułów i na stronie każdej z tych osób (`/autorzy/...`). Dla podcastu (`/podcast-index.json`) autorzy są jednym napisem: „A, B i C”.

**Puste pole:** artykuł nie ma podpisu, a dla podcastu autorem jest „Redakcja Flary”.

**Stary zapis jednego autora** (`author: jan-kowalski` zamiast `author: [jan-kowalski]`) jest przestarzały. Strona pokazuje taki artykuł tak samo, ale build wypisuje ostrzeżenie, a w CMS pole „Autorzy” jest dla niego puste. Wybierz autora ponownie i zapisz.

## Media (obrazki)

**Lokalizacja:** `assets/images/uploads/`
**URL publiczny:** `/images/uploads/nazwa-pliku.jpg`

**Kompresja:** automatyczna, max 0.5 MB / 2000 px (biblioteka browser-image-compression, przechwycenie `<input type="file">` przed obróbką przez Decap CMS)

## Podcast (nagrania artykułów)

Nagrania nie leżą w tym repo, tylko na serwerze `audio.magazynflary.pl`. Feed podcastu (`https://audio.magazynflary.pl/podcast.xml`) też buduje serwer. Co 2 minuty łączy listę nagrań z plikiem `/podcast-index.json` tej strony (tytuły, autorzy, opisy, adresy artykułów).

**Dodanie nagrania:**
1. Nazwa pliku: `RRRR-MM-DD-nazwa-artykulu.mp3`, czyli data publikacji i nazwa pliku artykułu bez polskich znaków, np. `2026-05-13-samotni-wsrod-ludzi.mp3`. Tak nazywa pliki magazynflary-audio.
2. Wrzuć plik do folderu **Audio publiczne** w Nextcloud (grupa `audio`).
3. Po ok. 3 minutach odcinek jest w feedzie. W CMS nic nie trzeba zmieniać. Artykuł musi być już opublikowany na stronie.

**Poprawka nagrania:** nowy plik z `-v2` (potem `-v3` itd.), z resztą nazwy bez zmian, nawet jeśli w międzyczasie zmieniła się data artykułu. Feed bierze najwyższą wersję jako ten sam odcinek. Stary plik można potem usunąć. Nie podmieniaj pliku pod tą samą nazwą: aplikacje i przeglądarki trzymają stare kopie.

**Pole „Plik audio (podcast)”** wypełnia się tylko wyjątkowo, gdy nagranie nazywa się inaczej, niż wynika z daty i nazwy pliku artykułu. Puste pole = przypisanie po nazwie.

**Opis odcinka:** aplikacje podcastowe pokazują pole „Opis dla wyszukiwarek”, poprzedzone nazwiskiem autora. Bez niego pokazują lead, czyli pierwszy akapit artykułu (ten pogrubiony na stronie), więc warto je wypełnić, i to **przed wrzuceniem nagrania**. Późniejsze poprawki tytułu i opisu trafiają do feedu w kilka minut, ale część aplikacji (np. Pocket Casts) zapamiętuje odcinek przy pierwszym pobraniu i dalej pokazuje starą wersję.

**Odtwarzacz na stronie artykułu:** artykuł z nagraniem dostaje pod tytułem odtwarzacz „Posłuchaj artykułu · N min”. Strona przebudowuje się sama co godzinę, ale tylko wtedy, gdy zmieniła się lista nagrań, więc odtwarzacz pojawia się najpóźniej ok. godzinę po wrzuceniu pliku (od razu, jeśli w międzyczasie ktoś coś opublikuje). Jeśli w czasie buildu serwer audio nie odpowiada, strona korzysta z listy z poprzedniego buildu i odtwarzacze nie znikają. Gdy nagranie zostanie usunięte, odtwarzacz znika przy najbliższym buildzie, a do tego czasu po kliknięciu pokazuje „Nagranie jest chwilowo niedostępne”.

**Coś się nie pojawia?**
- `https://audio.magazynflary.pl/episodes.json`: `episodes` to przypisane nagrania, `not_in_feed` to pliki poza feedem z powodem, `warnings` to uwagi do artykułów (np. brak opisu).
- `https://audio.magazynflary.pl/manifest.json`, sekcja `ignored`: pliki o złej nazwie lub w złym formacie.

**Dla programistów:** `/podcast-index.json` (`layouts/index.podcastindex.json`) to kontrakt z serwerem. Odtwarzacz: `layouts/partials/podcast-player.html`, lista nagrań: `layouts/partials/podcast-episodes.html` (z serwera audio, a gdy nie odpowiada, z kopii `/podcast-episodes.json` opublikowanej przez poprzedni build), build co godzinę: `.github/workflows/deploy.yml`. Adres listy na stronie testowej ustawia zmienna repozytorium `PODCAST_EPISODES_URL` (Settings → Secrets and variables → Actions → Variables); bez niej używany jest serwer produkcyjny. Nie zmieniaj nazw ani znaczenia pól i nie ograniczaj liczby artykułów: artykuł, którego brak w pliku, traci odcinek w podcaście. Szczegóły po stronie serwera: `docs/audio-hosting.md` w repo infrastruktury.

## Newsletter

Strona **Newsletter** (`/newsletter/`) ma formularz zapisu, który wysyła adres prosto do serwera newslettera (listmonk). Po zapisie serwer przekierowuje na stronę **Sprawdź skrzynkę** (`/newsletter/sprawdz-skrzynke/`). Tekst obu stron można zmieniać w CMS (kolekcja „Strony”), ale **nie zmieniaj ich adresów, nie przenoś ich i nie usuwaj**: serwer newslettera przekierowuje tylko na adres wpisany dokładnie w jego ustawieniach (Trusted URLs), a do `/newsletter/` prowadzi strona Subskrybuj.

**Dla programistów:** serwer i listę ustawiają `[params.newsletter]` w `hugo.toml` oraz zmienne repozytorium `NEWSLETTER_URL` i `NEWSLETTER_LIST_UUID` (Settings → Secrets and variables → Actions → Variables). Na stronie testowej `hugo.toml` ma obie wartości puste, a adres serwera i UUID listy przychodzą tylko ze zmiennych repozytorium. Na stronie produkcyjnej `hugo.toml` ma adres serwera produkcyjnego, a UUID listy w dniu startu przychodzi ze zmiennej `NEWSLETTER_LIST_UUID` (`NEWSLETTER_URL` nie jest tam ustawiana). Na stronie testowej `NEWSLETTER_URL` wskazuje **wyłącznie serwer testowy**, nigdy produkcyjny, a adres jej strony „Sprawdź skrzynkę” wpisuje się tylko w Trusted URLs serwera testowego. Gdy któraś z tych wartości jest pusta, zamiast formularza strona pokazuje „Zapisy do newslettera ruszą wkrótce”, a zaproszenie pod artykułami i strona Subskrybuj nie wspominają o newsletterze. Szczegóły po stronie serwera: `docs/newsletter.md` w repo infrastruktury.

## Polityka prywatności

Strona **Polityka prywatności** (`/polityka-prywatnosci/`, kolekcja „Strony”) jest podlinkowana w stopce i pod formularzem newslettera. **Nie zmieniaj jej adresu.** Gdy zmieniasz jej tekst, ustaw w polu „Data” dzień zmiany – strona pokazuje tę datę jako „Ostatnia zmiana”. Tekst musi zgadzać się z tym, co naprawdę dzieje się z danymi (serwery, dostawcy, okresy przechowywania): przed zmianą tekstu i gdy zmienia się praktyka, zapytaj Dominika.

## Dostęp dla redaktorów

### Lokalnie (test):
- Każdy z dostępem do repo
- `make hugo-cms` → http://localhost:1313/admin/

### Produkcja (GitHub):
1. Redaktor loguje się przez GitHub
2. Musi mieć uprawnienia write w repo
3. Otwiera https://dlrzin.github.io/admin/
4. Tworzy/edytuje artykuły

## Zarządzanie redaktorami

### Dodanie nowego redaktora:
1. Zaproś do GitHub repo (Settings > Collaborators)
2. Nadaj uprawnienia "Write" lub "Maintain"
3. Redaktor może od razu logować się do CMS

### Role:
- **Read** - tylko podgląd (nie może edytować)
- **Write** - tworzenie i edycja (typowy redaktor)
- **Maintain** - + zarządzanie PR
- **Admin** - pełna kontrola

## Uwierzytelnianie

### Opcje (wybierz jedną):

#### 1. GitHub OAuth (zalecane dla małych zespołów)
- Bezpośrednie logowanie przez GitHub
- Darmowe
- **Wymaga:** GitHub OAuth App

#### 2. DecapBridge (proste dla większych zespołów)
- Serwer proxy dla OAuth
- Darmowy tier
- **Wymaga:** konfiguracja DecapBridge

### Zmiana providera uwierzytelniania

Wystarczy edytować `assets/decap/config.yml` (dla strony testowej - `[params.decap]` w `config/test/hugo.toml`):

```yaml
# GitHub OAuth
backend:
  name: github
  repo: user/repo
  branch: main

# DecapBridge
backend:
  name: github
  repo: user/repo
  branch: main
  base_url: https://your-decapbridge-url.com
  auth_endpoint: auth
```

## Testowanie CMS

### Test lokalny (bez GitHuba):
```bash
make test-cms        # Walidacja assets/decap/config.yml.
make test-decap-config  # /config.yml z Hugo = źródło (+ wartości test).
make hugo-cms        # Uruchamia serwer z lokalnym proxy CMS.
```

Otwórz: http://localhost:1313/admin/

### Test produkcyjny:
Po push do GitHub otwórz: https://dlrzin.github.io/admin/

## Troubleshooting

### Panel /admin/ nie ładuje się
- Sprawdź czy `static/admin/index.html` istnieje
- Sprawdź DevTools Console na błędy
- Sprawdź czy CDN Decap CMS jest dostępny

### "Error loading config.yml"
- Sprawdź składnię YAML: `make test-cms` (waliduje `assets/decap/config.yml`)
- Sprawdź, czy build nie zgłosił błędu `decap-config:` (osłony) i czy `/config.yml` istnieje (w `preview` i `preview-test` go nie ma)
- Sprawdź czy backend repo jest poprawny
- Sprawdź wcięcia (YAML wymaga spacji, nie tabów)

### Nie mogę się zalogować
- Sprawdź uprawnienia w GitHub repo
- Sprawdź czy OAuth App jest skonfigurowana
- Sprawdź czy backend w `assets/decap/config.yml` (albo `[params.decap]` na stronie testowej) jest poprawny

### Zmiany nie publikują się
- Sprawdź czy PR został zmergowany
- Sprawdź GitHub Actions - czy build się udał
- Może być opóźnienie 1-2 minuty

### Media nie wgrywają się
- Sprawdź czy katalog `assets/images/uploads/` istnieje
- Sprawdź uprawnienia zapisu
- Sprawdź rozmiar pliku — kompresja (max ~0.5 MB) działa automatycznie w przeglądarce

## Konfiguracja zaawansowana

### Dodanie nowej kolekcji

W `assets/decap/config.yml` dodaj:

```yaml
collections:
  - name: "nazwa"
    label: "Nazwa wyświetlana"
    folder: "content/nazwa"
    create: true
    fields:
      - {label: "Tytuł", name: "title", widget: "string"}
      - {label: "Treść", name: "body", widget: "markdown"}
```

### Pola kadrowania

Każdy obraz może mieć dwa niezależne kadry (baner vs karta):

```yaml
- label: "Focal point (baner)"
  name: "image_focus_banner"
  widget: "focal-point"  # Własny widget zarejestrowany w static/admin/index.html.
- label: "Focal point (karta)"
  name: "image_focus_card"
  widget: "focal-point"  # Jak wyżej.
```

Partial `focal-vars.html` przelicza wartości na zmienne CSS `--focal-pos` i `--focal-zoom`.

### Dostosowanie widgetów

Dostępne widgety:
- `string` - tekst krótki
- `text` - tekst wieloliniowy
- `markdown` - edytor Markdown
- `number` - liczba
- `boolean` - checkbox
- `datetime` - data i czas
- `image` - upload obrazka
- `file` - upload pliku
- `select` - lista wyboru
- `list` - lista elementów
- `object` - obiekt zagnieżdżony
- `relation` - powiązanie z inną kolekcją

### Walidacja pól

```yaml
fields:
  - label: "Email"
    name: "email"
    widget: "string"
    pattern: ['^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$', "Podaj poprawny email"]  # Notabene to kiepska walidacja
    required: true
```

## Limity

### GitHub:
- Max rozmiar pliku: 100MB
- Max rozmiar repo: 1GB (zalecane)
- Optimalizuj obrazki przed uploadem

### Decap CMS:
- Brak limitów (open-source)
- Wydajność zależy od rozmiaru repo

## Bezpieczeństwo

### Dobre praktyki:
1. **Nie commituj sekretów** - nigdy nie wrzucaj API keys do repo
2. **Uprawnienia minimalne** - dawaj tylko potrzebne uprawnienia
3. **Review PR** - zawsze review przed mergem
4. **Backupy** - Git to już backup, ale można też klonować repo

### Co Decap CMS NIE robi:
- Nie przechowuje haseł (używa GitHub)
- Nie ma dostępu do Twojego repo (działa w przeglądarce)
- Nie wysyła danych na zewnętrzne serwery

## Przydatne linki

- Dokumentacja Decap CMS: https://decapcms.org/docs/
- Widgety: https://decapcms.org/docs/widgets/
- Przykłady: https://decapcms.org/docs/examples/
- GitHub repo: https://github.com/decaporg/decap-cms
