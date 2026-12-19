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
| `test` | strona testowa `magazynflary.github.io/test/` (piaskownica `magazynflary/test`; jej workflow buduje zawsze `test`) | jak wyżej + `[params.decap]` z `config/test/hugo.toml` |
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
  site'u DecapBridge (UUID);
- istnieje `static/config.yml` (w każdym środowisku): konfiguracja CMS-a to
  `assets/decap/config.yml`, a wygenerowany `/config.yml` po cichu zastąpiłby
  stary plik razem z jego zmianami;
- build `production`, którego efektywne montowania (`hugo config mounts`)
  zawierają `content-test/` albo `assets-test/`
  (`scripts/check-production-mounts.py`, uruchamiany tuż przed każdym
  buildem produkcyjnym; gdy montowań nie da się odczytać, build też staje).
  `HUGO_CONTENTDIR=content-test` Hugo uwzględnia, a sprawdzenie je zatrzymuje
  (sprawdzone na Hugo v0.172.0). Znane ograniczenia (sprawdzenie czyta
  nazwy źródeł montowań, nie rozwiązane ścieżki): nie wykrywa montowania
  katalogu głównego projektu albo innego katalogu zawierającego
  `content-test/`/`assets-test/` zawężonego filtrem `files`, ani modułu lub
  motywu, którego katalog leży w katalogu testowym; nie wykrywa dowiązań
  symbolicznych z `content/` do plików testowych; nie widzi flag dopisanych
  do polecenia `hugo` w samym `action.yml` (np. `--contentDir`) - dziś są
  tam tylko `--minify --buildFuture --baseURL`.

`make test-guards` buduje celowo zepsute kopie strony (testowe treści w
montowaniach produkcji, nieznane środowisko, zły adres, brak ustawienia w
`test`, `config.yml` w podglądzie, powrót `static/config.yml`) i sprawdza,
że każda z tych osłon zatrzymuje build swoim komunikatem.

Strona testowa to piaskownica: repozytorium
[`magazynflary/test`](https://github.com/magazynflary/test) bez kodu strony
(od 2026-12-10). Jej workflow buduje zawsze w środowisku `test` gałąź tego
repozytorium wpisaną w pliku `source-ref`, akcją `.github/actions/site-build`
z tej gałęzi, a `content-test/` i `assets-test/` zasiewa z niej do siebie
(tam pisze testowy CMS). Kiedy treści testowe się odświeżają i jak
przetestować gałąź, opisuje README piaskownicy.

Treści testowe mają jeden dom: `content-test/` i `assets-test/` w tym
repozytorium (artykuły, autorzy, wydania i strony z fikcyjnymi danymi;
budowane tylko w środowiskach `test` i `preview-test`). To, co ktoś zapisze
w testowym CMS-ie, zostaje w piaskownicy do następnego odświeżenia. Stały
testowy artykuł (na przykład do nowego pola albo do zrzutów BackstopJS)
trafia tu przez PR do `content-test/`.

Znane ograniczenia strony testowej:
- `robots.txt` strony testowej (`/test/robots.txt`) nic nie daje:
  wyszukiwarki czytają `robots.txt` tylko w katalogu głównym domeny. Przed
  indeksowaniem chroni ją `noindex, nofollow` w HTML każdej strony Hugo.
  `sitemap.xml`, `podcast-index.json`, obrazki i pliki ze `static/`
  pozostają dostępne dla wyszukiwarek; pliki skopiowane ze `static/` nie
  mają `noindex, nofollow` (pliki weryfikacyjne nie mają żadnego,
  `wydania/2/index.html` ma własne `noindex`).
- Dopóki artykuł z bibliografią (`cwierc-gigabajta-solidarnosci.md`) jest
  wyłączony w `config/test/hugo.toml`, brakuje go też w testowym
  `podcast-index.json`.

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
- **Publish** = merge PR do master

**Szkic a zmiana tego samego pliku na `master`.** Szkic otwarty przed
zmianą tego samego pliku na master po publikacji przywraca swoją wersję
całego pliku, bez ostrzeżenia („Force merge of: …”). Przed zmianą pliku w
`content/` sprawdź otwarte szkice (`cms/...`). W piaskownicy to samo dotyczy
odświeżenia: szkic otwarty przed odświeżeniem po publikacji przywraca swoją
wersję całego pliku, także to, co odświeżenie w nim zmieniło.

## Autorzy artykułu

**Pole „Autorzy”** przyjmuje jedną lub kilka osób z kolekcji „Autorzy”. Strona pokazuje je w kolejności z pola: pod tytułem artykułu, na kartach artykułów i na stronie każdej z tych osób (`/autorzy/...`). Dla podcastu (`/podcast-index.json`) autorzy są jednym napisem: „A, B i C”.

**Puste pole:** artykuł nie ma podpisu, a dla podcastu autorem jest „Redakcja Flary”.

**Stary zapis jednego autora** (`author: jan-kowalski` zamiast `author: [jan-kowalski]`) jest przestarzały. Strona pokazuje taki artykuł tak samo, ale build wypisuje ostrzeżenie, a w CMS pole „Autorzy” jest dla niego puste. Wybierz autora ponownie i zapisz.

**Pole „Kolejność w numerze”** (artykuły) porządkuje teksty tylko wewnątrz numeru; puste pole znaczy „bez ustawionej kolejności”. Strona jeszcze z niego nie korzysta - porządkowanie według niego na stronie dojdzie później.

## Nabory tekstów

Kolekcja „Nabory tekstów” to ogłoszenia naboru tekstów do kolejnych numerów. Każdy nowy nabór ma własną stronę `/cfp/<nazwa-pliku>/`.

**Pola i co robią na stronie:**
- „Temat” - tytuł strony naboru, nagłówek bloku na stronie głównej i tekst paska; pasek pokazuje go dokładnie tak, jak został wpisany (Dominik, 2026-12-19).
- „Termin nadsyłania tekstów” - nabór jest otwarty do końca tego dnia. Puste pole: nabór nigdy nie jest otwarty, widać go tylko w archiwum.
- „Numer wydania” - numer, do którego zbieramy teksty. Strona naboru pokazuje „Do numeru …”, a po terminie, gdy wydanie o tym numerze już jest, link do niego. Od tego pola zależy też adres `/wydania/…/` (niżej).
- „Planowany miesiąc wydania” - pokazywany na stronie naboru i w bloku na stronie głównej.
- „Podpis (autorzy)” - pod tytułem naboru. Nabory nie trafiają na strony autorów (`/autorzy/...`).
- „Data publikacji” - kolejność naborów: gdy otwartych jest kilka, na pasku, na stronie głównej i pod `/cfp/` jest najnowszy.
- „Obrazek wyróżniający”, kadrowanie i autor obrazka - jak w artykułach.
- „Opis” - tekst bloku na stronie głównej (bez niego początek treści) i opis dla wyszukiwarek i podglądów linku, także `/cfp/`, gdy nabór jest otwarty.
- „Treść” - pełne ogłoszenie na stronie naboru.

Nabory są też w kanale RSS strony, razem z artykułami.

**Pasek:** dopóki nabór jest otwarty, jego pasek („Temat · do <termin>” i link „Napisz dla nas”) zastępuje na każdej stronie pasek „Pisz z nami”. Termin liczy się w czasie UTC: nabór zamyka się o północy UTC po dniu terminu, czyli o 1:00 czasu polskiego zimą i o 2:00 latem. Pasek i blok na stronie głównej znikają przy pierwszym buildzie po tej chwili, bez niczyjej publikacji: sprawdzenie „co godzinę” (opisane przy odtwarzaczu w „Podcaście”) wtedy przebudowuje stronę. GitHub uruchamia je rzadziej, niż obiecuje harmonogram, więc pasek może zostać jeszcze kilka godzin (krócej, jeśli w międzyczasie ktoś coś opublikuje).

**Strona główna:** dopóki nabór jest otwarty, po kartach bieżącego numeru stoi blok „Następny numer”: temat, opis, termin, planowany miesiąc wydania i dwa linki, „Temat i zasady naboru →” (strona naboru) i „Subskrybuj, damy znać o numerze →” (strona Subskrybuj).

**`/cfp/`** zawsze prowadzi do bieżącego naboru: pokazuje otwarty nabór w całości, a pod nim „Wcześniejsze nabory”. Gdy żaden nie jest otwarty, pisze „Teraz nie prowadzimy naboru tekstów.” i pokazuje archiwum. Opublikowane adresy się nie zmieniają (Dominik, 2026-12-19): dwa starsze nabory mają w pliku `url:` ze swoim dawnym adresem z datą. Tego pola nie ma w formularzu CMS-a; **nie usuwaj go z pliku**, bo bez niego stary adres przestanie działać.

**`/wydania/<numer>/` przed wydaniem:** dopóki nie ma wydania o danym numerze, jego adres `/wydania/<numer>/` (z „/” zamienionym na „-”) przekierowuje do najnowszego naboru z tym „Numerem wydania”, także zamkniętego. Gdy wydanie o tym numerze zostanie opublikowane, adres sam zaczyna pokazywać wydanie - w dniu wydania nic nie trzeba robić (Dominik, 2026-12-19).

**Zasada numeru:** w nowym wydaniu wpisz w polu „Numer” dokładnie to samo, co w polu „Numer wydania” jego naboru (te same cyfry i znaki, np. ukośnik). Inaczej nabór nie dostanie linku do wydania, a `/wydania/<numer>/` nie przejdzie z naboru na wydanie.

**Dla programistów:** który nabór jest otwarty: `layouts/partials/cfp-open.html` (wołany przez `partialCached`), chwila zamknięcia: `layouts/partials/cfp-expiry.html`; pasek w `layouts/_default/baseof.html` (tam też nagłówek `/cfp/` z tytułem, opisem i obrazkiem otwartego naboru), blok na stronie głównej `layouts/partials/cfp-next-issue.html` (z `layouts/index.html`), strona naboru `layouts/partials/cfp-article.html` i `cfp-details.html`, sekcja `layouts/cfp/`. `/next-due.json` (`layouts/index.nextdue.json`) to najbliższa chwila, w której strona zmienia się bez commita; sprawdzenie co godzinę w `.github/workflows/deploy.yml` buduje, gdy ta chwila nadeszła, według `scripts/next-due-check.py` (test: `tests/test_next_due_check.py`). Przekierowania `/wydania/<numer>/`: `layouts/partials/cfp-issue-redirects.html` (wołany z `layouts/index.html`). Prefiks `cfp` jest zarezerwowany dla pola „Stały adres”: `pattern` w `assets/decap/config.yml` i `tests/reference-integrity/url_collisions_test.go`. Nie ma `content/cfp/_index.md`, bo Decap pokazałby go w „Nabory tekstów” jako nabór (tytuł sekcji: `[params.sectionTitles]` w `hugo.toml`). Strona testowa (piaskownica) nie ma harmonogramu, więc testowy otwarty nabór (`content-test/cfp/`) ma termin daleko w przyszłości.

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

**Odtwarzacz na stronie artykułu:** artykuł z nagraniem dostaje pod tytułem odtwarzacz „Posłuchaj artykułu · N min”. Strona sprawdza listę nagrań według harmonogramu „co godzinę”, który GitHub w praktyce uruchamiał 1-3 razy dziennie (2026-11-26..12-10), i przebudowuje się wtedy, gdy lista się zmieniła (albo gdy kończy się nabór tekstów, zob. „Nabory tekstów”), więc odtwarzacz może pojawić się dopiero po kilku godzinach od wrzucenia pliku (od razu, jeśli w międzyczasie ktoś coś opublikuje). Jeśli w czasie buildu serwer audio nie odpowiada, strona korzysta z listy z poprzedniego buildu i odtwarzacze nie znikają. Gdy nagranie zostanie usunięte, odtwarzacz znika przy najbliższym buildzie, a do tego czasu po kliknięciu pokazuje „Nagranie jest chwilowo niedostępne”.

**Coś się nie pojawia?**
- `https://audio.magazynflary.pl/episodes.json`: `episodes` to przypisane nagrania, `not_in_feed` to pliki poza feedem z powodem, `warnings` to uwagi do artykułów (np. brak opisu).
- `https://audio.magazynflary.pl/manifest.json`, sekcja `ignored`: pliki o złej nazwie lub w złym formacie.

**Dla programistów:** `/podcast-index.json` (`layouts/index.podcastindex.json`) to kontrakt z serwerem. Odtwarzacz: `layouts/partials/podcast-player.html`, lista nagrań: `layouts/partials/podcast-episodes.html` (z serwera audio, a gdy nie odpowiada, z kopii `/podcast-episodes.json` opublikowanej przez poprzedni build), build produkcji: `.github/workflows/deploy.yml` (cron co godzinę, który GitHub uruchamiał 1-3 razy dziennie w dniach 2026-11-26..12-10; buduje, gdy zmieniła się lista nagrań albo gdy nadeszła chwila z `/next-due.json`). Strona testowa (piaskownica) nie ma harmonogramu: jej odtwarzacze odświeżają się przy jej następnym przebiegu (publikacja w testowym CMS-ie, zmiana `source-ref`, ręczne uruchomienie). Adres listy na stronie testowej ustawia zmienna repozytorium testowego `PODCAST_EPISODES_URL` (Settings → Secrets and variables → Actions → Variables); bez niej używany jest serwer produkcyjny. Nie zmieniaj nazw ani znaczenia pól i nie ograniczaj liczby artykułów: artykuł, którego brak w pliku, traci odcinek w podcaście. Szczegóły po stronie serwera: `docs/audio-hosting.md` w repo infrastruktury.

## Newsletter

Strona **Newsletter** (`/newsletter/`) ma formularz zapisu, który wysyła adres prosto do serwera newslettera (listmonk). Po zapisie serwer przekierowuje na stronę **Sprawdź skrzynkę** (`/newsletter/sprawdz-skrzynke/`). Tekst obu stron można zmieniać w CMS (kolekcja „Strony”), ale **nie zmieniaj ich adresów, nie przenoś ich i nie usuwaj**: serwer newslettera przekierowuje tylko na adres wpisany dokładnie w jego ustawieniach (Trusted URLs), a do `/newsletter/` prowadzi strona Subskrybuj.

**Dla programistów:** serwer i listę ustawiają `[params.newsletter]` w `hugo.toml` oraz zmienne repozytorium `NEWSLETTER_URL` i `NEWSLETTER_LIST_UUID` (Settings → Secrets and variables → Actions → Variables). Na stronie testowej `config/test/hugo.toml` czyści adres serwera (`url = ""`), a adres serwera testowego i UUID listy mogą przyjść tylko ze zmiennych repozytorium testowego. Na stronie produkcyjnej `hugo.toml` ma adres serwera produkcyjnego, a UUID listy w dniu startu przychodzi ze zmiennej `NEWSLETTER_LIST_UUID` (`NEWSLETTER_URL` nie jest tam ustawiana). Na stronie testowej `NEWSLETTER_URL` wskazuje **wyłącznie serwer testowy**, nigdy produkcyjny, a adres jej strony „Sprawdź skrzynkę” wpisuje się tylko w Trusted URLs serwera testowego. Gdy któraś z tych wartości jest pusta, zamiast formularza strona pokazuje „Zapisy do newslettera ruszą wkrótce”, a zaproszenie pod artykułami i strona Subskrybuj nie wspominają o newsletterze. Szczegóły po stronie serwera: `docs/newsletter.md` w repo infrastruktury.

## Polityka prywatności

Strona **Polityka prywatności** (`/polityka-prywatnosci/`, kolekcja „Strony”) jest podlinkowana w stopce i pod formularzem newslettera. **Nie zmieniaj jej adresu.** Gdy zmieniasz jej tekst, ustaw w polu „Data” dzień zmiany – strona pokazuje tę datę jako „Ostatnia zmiana”. Tekst musi zgadzać się z tym, co naprawdę dzieje się z danymi (serwery, dostawcy, okresy przechowywania): przed zmianą tekstu i gdy zmienia się praktyka, zapytaj Dominika.

W akapicie „Statystyki na naszym serwerze” link `(#toggle-site-stats)` wyłącza i ponownie włącza nasz licznik odwiedzin w przeglądarce czytelnika (opis niżej, w „Statystykach odwiedzin”). Zmieniając tekst, zostaw cel linku dokładnie taki, jaki jest: `(#toggle-site-stats)`.

## Statystyki odwiedzin

Odwiedziny liczy nasz GoatCounter na `static.magazynflary.pl`, tylko w buildzie `production` (magazynflary.pl). Przez czteromiesięczną fazę równoległą obok niego działa counter.dev (`layouts/_default/baseof.html`). Liczone są: odsłona strony (dopiero gdy karta jest widoczna), razem z nią zdarzenie `session` (tytuł „Sesja”, bez strony odsyłającej i bez części adresu po „?”), zdarzenia głębokości czytania (niżej), a bez JavaScriptu odsłona przez niewidoczny obrazek (`<noscript>`). Gdy przeglądarka wysyła Global Privacy Control albo Do Not Track, skrypt nie wysyła nic, a obrazek serwer ignoruje (counter.dev tych sygnałów nie uwzględnia). Serwer: `docs/site-stats.md` w repo infrastruktury.

**Ustawienie:** `[params.stats] endpoint` w `hugo.toml` (adres `/count`); puste = brak statystyk. Zmienna środowiskowa `HUGO_PARAMS_STATS_ENDPOINT` je nadpisuje.

**Pliki:**
- `assets/js/count.js` - skrypt GoatCountera, niezmieniona przypięta kopia (wersja i sha256 w komentarzu partiala);
- `assets/js/reading-depth.js` - kiedy liczyć, głębokość czytania, wyłączanie;
- `layouts/partials/site-stats.html` - oba skrypty jako jeden plik `js/site-stats.js` z odciskiem i SRI (nigdy z serwera statystyk) oraz obrazek `<noscript>`.

**Zdarzenia głębokości czytania:** ścieżka `depth/25|50|75|100/<ścieżka strony>`, tytuł „Przeczytano N%: <tytuł strony>”. Progi strony ustawia atrybut `data-depth` w `layouts/_default/single.html` (25/50/75 tylko dla tekstów od określonej tam liczby słów); strona bez `data-depth` wysyła tylko 100, gdy na ekranie pojawi się koniec `main`. Zdarzenie idzie, gdy niewidoczny znacznik w danym miejscu treści (100 - jej dolna krawędź) wejdzie na ekran, każdy próg raz na wczytanie strony, bez strony odsyłającej i bez części adresu po „?” (`countDepth` w `reading-depth.js`). Bez IntersectionObserver zdarzeń nie ma.

**Wyłączanie:** link `#toggle-site-stats` (polityka prywatności) zapisuje w przeglądarce `localStorage.skipgc = 't'`, klucz, który `count.js` sprawdza przed każdym wysłaniem; drugie kliknięcie go usuwa. Za akapitem z linkiem skrypt pokazuje stan. Działa tylko z JavaScriptem.

**Test lokalny:** `tests/site-stats-check.js` (co sprawdza - w nagłówku pliku). Serwuje `public/` z buildu produkcyjnego na porcie 1314 (musi być wolny) i nie wypuszcza żadnego zapytania poza komputer. Z katalogu workspace'u Flary (`~/dev/flary`, tam leży plik compose); bez `SITE` compose bierze `./prod`:

```bash
podman compose -p flary-agent --profile build run --rm build
HUGO_PORT=1314 podman compose -p flary-agent --profile backstop run --rm -e NODE_PATH=/usr/local/lib/node_modules/backstopjs/node_modules --entrypoint node backstop /src/tests/site-stats-check.js
```

Dla worktree dopisz przed oboma poleceniami `SITE=.worktrees/prod--<temat>`.

`hugo server` się do tego nie nadaje: poza `production` partial nic nie wstawia, a w `production` build zatrzymuje osłona `decap-config` (baseURL musi być `https://magazynflary.pl/`).

**Aktualizacja `count.js`:**
1. Pobierz `public/count.js` z nowego tagu (tu v2.7.0): `curl -s https://raw.githubusercontent.com/arp242/goatcounter/v2.7.0/public/count.js -o assets/js/count.js`.
2. `git hash-object assets/js/count.js` musi dać to samo co `gh api 'repos/arp242/goatcounter/contents/public/count.js?ref=v2.7.0' --jq .sha`.
3. Wpisz tag i wynik `sha256sum assets/js/count.js` do komentarza w `layouts/partials/site-stats.html`.
4. `reading-depth.js` podmienia publiczne `goatcounter.get_data` na otoczkę, która usuwa `q` ze zdarzeń. Sprawdź, czy `window.goatcounter.url` nadal woła `window.goatcounter.get_data`, czy puste wartości nadal nie są wysyłane (`urlencode`) i czy `filter()` nadal sprawdza `skipgc` (w v2.7.0 wiersze 126, 71 i 119). Inaczej zdarzenia po cichu przestaną iść albo znów wyślą `q`.
5. Uruchom test lokalny; najważniejsze są przypadki głębokości (g-m).

**Czytanie panelu:** zdarzenia są w GoatCounterze zwykłymi ścieżkami i wchodzą do każdego widżetu: Totals, Sizes, Browsers, Referrers (każde zdarzenie dodaje wiersz bez strony odsyłającej), Locations. Odsłony bez zdarzeń pokazuje filtr `is:pageview` (działa na wszystkie widżety) albo ustawienie `no-events` widżetu Totals (tylko ten widżet); filtr `is:pageview` sprawdzony w panelu. GoatCounter nie liczy surowych odsłon, tylko wizyty: każda para (sesja, ścieżka) raz, więc ta sama strona otwarta kilka razy w jednej sesji to jedna wizyta. Sesja to adres IP i przeglądarka czytelnika, najwyżej 8 godzin, więc wiersz `session` pokazuje liczbę sesji dziennie; `is:pageview` go ukrywa, jak inne zdarzenia. Liczb odsłon poszczególnych stron ani zdarzeń głębokości to zdarzenie nie zmienia, ale Totals bez filtra rośnie o mniej więcej jedną wizytę na sesję. Czytelników bez JavaScriptu (liczy ich obrazek `<noscript>`) w wierszu `session` nie ma.

**Znane ograniczenia:**
- `#toggle-goatcounter` (wbudowany w `count.js`) nadal działa przy wczytaniu strony i pokazuje okienko `alert()`; dlatego nasz link ma inną nazwę.
- Przeglądarka, w której localStorage jest zablokowany: nasz licznik nie liczy nic (`filter()` w `count.js` rzuca wyjątek), a wyłączanie pokazuje, że ustawienia nie da się zapisać.
- Na krótkiej stronie, której koniec widać od razu, 100 idzie przy wczytaniu: znaczy „strona pokazana w całości”, nie „przeczytana”.
- Ścieżki zdarzeń głębokości kończą się ukośnikiem, a GoatCounter zapisuje ścieżki stron bez niego.
- Obrazek `<noscript>` wysyła tytuł strony (np. „Subskrybuj”), skrypt - `document.title` („Subskrybuj | Flary”), więc tytuł ścieżki w panelu może się zmieniać.
- Obrazki w tekście ładowane leniwie, bez podanych wymiarów, przesuwają znaczniki głębokości po załadowaniu.
- Zdarzenia głębokości na tej samej stronie po wyłączeniu licznika nie są testowane (według kodu `filter()` w `count.js` je zatrzymuje).
- Bez JavaScriptu wyłączyć licznika się nie da; obrazek liczy wtedy dalej (poza GPC/DNT).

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
