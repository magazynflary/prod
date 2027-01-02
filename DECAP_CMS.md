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
  tam tylko `--minify --baseURL` (poza produkcją także `--buildFuture`);
- build `production`, w którym strona opublikowana w serwisie (jest w jego
  `/live-pages.json`) ma datę w przyszłości i nie jest wersją roboczą
  (`scripts/next-future.py`; zob. „Wydanie numeru z datą”). Gdy
  `/live-pages.json` nie da się odczytać, build tylko ostrzega i idzie
  dalej; gdy nie da się odczytać `hugo list future`, staje.

`make test-guards` buduje celowo zepsute kopie strony (testowe treści w
montowaniach produkcji, nieznane środowisko, zły adres, brak ustawienia w
`test`, `config.yml` w podglądzie, powrót `static/config.yml`) i sprawdza,
że każda z tych osłon zatrzymuje build swoim komunikatem. Ostatnią osłonę
z listy, przyszłą datę opublikowanej strony, sprawdza `make test-production`
(`tests/test_live_pages_guard.py`, `scripts/test-release-by-date.sh`).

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

## Treść artykułu – konwencje

**Lead i śródtytuły.** Pierwszy akapit artykułu to lead: strona pokazuje go większą, pogrubioną czcionką. Śródtytuły to nagłówki `##`, nie pogrubiony akapit.

**Cytat blokowy i jego źródło.** Cytat to akapity zaczynające się od `>`. Źródło cytatu to jego **ostatni akapit**: w edytorze nowy akapit w cytacie klawiszem Enter, nie Shift+Enter; w trybie Markdown pusta linia `>` przed nim:

```
> Co przyniesie nam przyszłość? …
>
> (Segal, 2006/2007, s. 44)
```

Źródło zaczyna się od półpauzy i spacji, „– ” (`> – John Milton, *Raj utracony*`), albo jest w całości w nawiasie z cyfrą (rok, strona), jak odwołanie APA. Dywiz „-” nie jest rozpoznawany. Bez pustej linii `>` Markdown dokleja źródło do poprzedniego akapitu i zostaje ono częścią cytatu. Strona pokazuje źródło mniejszą, szarą czcionką pod cytatem: w artykułach, na stronach naborów i na stronach tekstowych.

**Wyjątek - dialog:** gdy akapit przed ostatnim też zaczyna się od półpauzy (albo pauzy „—”), ostatni akapit zostaje w cytacie jako kolejna kwestia, nie jako źródło.

**Starsze teksty** mają źródło w akapicie zaraz pod cytatem. Strona artykułu też je rozpoznaje (warunki: `layouts/partials/quote-source.html`), ale nowe teksty piszemy po nowemu, ze źródłem w cytacie.

**Przypisy:** w artykule strona sama dodaje nad przypisami napis „Przypisy”, więc tekst nie potrzebuje własnego nagłówka. Gdy tekst kończy się własnym nagłówkiem autora (np. `## Przypisy` albo `## Bibliografia`), pod którym są już tylko przypisy, strona nie dodaje napisu ani kreski nad przypisami.

**Bibliografia:** w artykule wszystko pod nagłówkiem `## Bibliografia` (także z dwukropkiem), do końca tekstu, ma wygląd przypisów: mniejszą, szarą czcionkę; zwykły tekst wpisany po bibliografii też będzie mały.

**Podpis pod obrazkiem w tekście:** tytuł obrazka, `![opis](images/uploads/plik.jpg "Podpis i źródło")`, strona pokazuje pod obrazkiem jako podpis; obrazek musi stać sam w akapicie, a bez tytułu nie ma podpisu. Podpis liczy się jako tekst artykułu: blisko początku może trafić do zajawki na kafelku, a przy pustym polu „Opis dla wyszukiwarek” także do opisu strony.

**Spis treści:** artykuł z co najmniej dwoma nagłówkami `##` dostaje „Spis treści”, z tych nagłówków. Liczy się każdy, także `## Bibliografia` i `## Przypisy`.

**Strony tekstowe** (kolekcja „Strony”: O nas, Polityka prywatności, Subskrybuj, Newsletter, Sprawdź skrzynkę):
- Tytuł strony pokazuje szablon, z pola „Tytuł”; treść nie zaczyna się od nagłówka z tytułem (np. `## O nas`).
- Strona z układem `page` (Polityka prywatności) z co najmniej czterema nagłówkami `##` dostaje nad tekstem spis treści „Na tej stronie”, z tych nagłówków.
- Pole „Opis” - opis strony dla wyszukiwarek i podglądów linku. Bez niego strona bierze początek tekstu.

Znane ograniczenia:
- Na stronie artykułu krótki akapit zaraz pod cytatem, bez kropki na końcu (np. pytanie), wygląda jak źródło.
- Ostatni akapit cytatu w nawiasie z cyfrą, który nie jest źródłem (np. „(ok. 1850 r.)”), wygląda jak źródło.
- Na stronie naboru każdy akapit zaraz pod cytatem wygląda jak źródło.
- Na stronach tekstowych akapit pod cytatem nie jest rozpoznawany jako źródło (tylko źródło w cytacie).

**Dla programistów:** zasady wyglądu wspólne dla całej strony (linki, nagłówki sekcji, kolumna tekstu, ramki, znak numeru) opisuje `PLAN_PROJEKTU.md`, „Wygląd”. Źródło w cytacie `layouts/_default/_markup/render-blockquote.html` (na każdej stronie), źródło pod cytatem `layouts/partials/quote-source.html` (wołany tylko w `layouts/_default/single.html`); wygląd w `assets/css/style.css`: SINGLE ARTICLE (lead, cytat, przypisy: `.footnotes ol::before`, `h2 + .footnotes`), `.text-page` i `.cfp-body` (treść naboru dzieli z artykułem reguły akapitów, list, śródtytułów i cytatu). Nagłówki stron tekstowych: `layouts/pages/_markup/render-heading.html` (tylko sekcja `pages`; artykuły i inne strony mają nagłówki Goldmarka). Spis treści: `layouts/pages/page.html` (z nagłówków strony, `.Fragments`), w artykule `layouts/partials/article-toc.html` i `assets/js/article-toc.js`; opis strony: `layouts/partials/page-description.html`.

## Autorzy artykułu

**Pole „Autorzy”** przyjmuje jedną lub kilka osób z kolekcji „Autorzy”. Strona pokazuje je w kolejności z pola: pod tytułem artykułu, na kartach artykułów i na stronie każdej z tych osób (`/autorzy/...`). Dla podcastu (`/podcast-index.json`) autorzy są jednym napisem: „A, B i C”.

**Puste pole:** artykuł nie ma podpisu, a dla podcastu autorem jest „Redakcja Flary”.

**Stary zapis jednego autora** (`author: jan-kowalski` zamiast `author: [jan-kowalski]`) jest przestarzały. Strona pokazuje taki artykuł tak samo, ale build wypisuje ostrzeżenie, a w CMS pole „Autorzy” jest dla niego puste. Wybierz autora ponownie i zapisz.

**Pole „Kolejność w numerze”** (artykuły) porządkuje teksty tylko wewnątrz numeru; puste pole znaczy „bez ustawionej kolejności”. Strona numeru, strona główna i „W tym numerze” pod artykułem pokazują najpierw słowo od redakcji, potem teksty z numerem od 1 w górę, potem teksty bez numeru, od najnowszego (`layouts/partials/issue-pages.html`).

**Gdzie widać osobę z kolekcji „Autorzy”:**
- `/autorzy/` - lista osób, które mają opublikowany tekst albo ilustrację do cudzego tekstu; każdy wiersz prowadzi do strony osoby. Kogoś bez tekstu i bez ilustracji na liście nie ma (Dominik, 2026-12-31), więc nowo dodany autor pojawia się na niej dopiero z pierwszym opublikowanym tekstem albo ilustracją; podpis pod naborem się nie liczy. Kolejność jest alfabetyczna, według nazwiska, czyli ostatniego wyrazu pola „Imię i nazwisko”, a „Redakcja” stoi na końcu. Pola „Aktywny/-a”, „W redakcji” i „Kolejność” nie zmieniają tej listy.
- O nas - wszystkie osoby, także bez tekstów. „Aktywny/-a” i „W redakcji” decydują, w której części strony jest osoba, a „Kolejność” - na którym miejscu w tej części (niższy numer wyżej, przy równych według nazwiska). Nazwisko jest linkiem do strony osoby tylko wtedy, gdy osoba jest na liście `/autorzy/`.

Znane ograniczenia:
- Spacja wpisana po nazwie autora zbiorowego („Redakcja ”) dodaje na O nas kartę „Redakcja” wśród osób.

**Dla programistów:** teksty i ilustracje osoby wybiera jedno miejsce, `layouts/partials/author-works.html`; korzystają z niego strona osoby (`layouts/autorzy/single.html`), lista `/autorzy/` (`layouts/autorzy/list.html`) i linki na O nas (`layouts/partials/team-card.html`). Kolejność na O nas ustala `layouts/pages/about.html`.

## Wydania

Kolekcja „Wydania” to numery magazynu. Artykuł należy do numeru przez swoje pole „Wydanie”. Strona numeru ma adres `/wydania/<nazwa-pliku>/`; nowe wydanie dostaje nazwę pliku z pola „Numer” (z „/” zamienionym na „-”). **Nie zmieniaj nazwy pliku wydania:** zmieniłby się adres numeru, a artykuły straciłyby swoje wydanie, bo pole „Wydanie” wskazuje plik.

**Pola i co robią na stronie:**
- „Numer” - kolejne liczby całkowite: 1, 2, 3… (Dominik, 2026-12-20). Strona pokazuje go jako znak „Nr N”: duży na okładce, mały na osi numerów, nad tytułem karty i kafelka w listach tekstów. Dłuższy zapis (np. „2026/1”) strona też pokaże, ale z mniejszym dużym znakiem. Wydanie bez numeru nie ma znaku, a jego artykuły nie dostają bloku „W tym numerze”.
- „Tytuł” - tytuł numeru na jego stronie, na stronie głównej, w `/wydania/` i nad tytułami tekstów w listach (`/artykuly/`, tagi).
- „Data wydania” - kolejność numerów (najnowszy pierwszy) i miesiąc pokazywany przy numerze. Data w przyszłości ukrywa wydanie do tej chwili; wydania, które już jest w serwisie, nie przesuwaj tak od razu (zob. „Wydanie numeru z datą”).
- „Wersja robocza” - ukrywa stronę wydania, a z nią cały numer na stronie głównej i w `/wydania/`; artykuły zostają pod swoimi adresami.
- „Artykuł główny wydania” - słowo od redakcji: pod okładką jego początek i „czytaj dalej”, w spisie numeru pierwsze. Ten artykuł musi mieć też w polu „Wydanie” to wydanie, inaczej strona numeru go nie pokazuje, a wydanie bez innych tekstów jest puste (zob. „Wydanie bez tekstów”).
- „Obrazek wyróżniający” - okładka. Jej kadr na każdej szerokości ustawia „Kadrowanie: karta”; „Kadrowanie: baner” na okładkę nie działa. Bardzo szeroka okładka (panorama) jest na komputerze pokazana w całości (`layouts/partials/issue-head.html`). Wydanie bez okładki pokazuje sam duży znak.

**Gdzie widać numer:**
- strona główna: numery jeden pod drugim, od najnowszego, każdy w całości - okładka, początek słowa od redakcji, teksty jako kafelki i „Koniec numeru N”; po bieżącym numerze blok „Następny numer” (zob. „Nabory tekstów”);
- strona numeru: nad okładką oś numerów (ostatnie numery, a na stronie starszego numeru jego sąsiedzi i bieżący; „Wszystkie numery →” prowadzi do `/wydania/`), okładka, kafelki, „Koniec numeru N” i mały blok „Następny numer”;
- `/wydania/`: mały blok „Następny numer”, potem wszystkie numery;
- pod artykułem: „W tym numerze” - wszystkie teksty numeru po kolei, czytany oznaczony „czytasz”, następny „następny”, potem „Cały numer N →” i mały blok „Następny numer”.

**Wypełniony znak „Nr N”** znaczy „jesteś w tym numerze” (Dominik, 2026-12-31). Wypełnione są: okładka na stronie numeru, znak tego numeru na jej osi, znak nad tytułem artykułu z numeru i, na stronie głównej, okładka bieżącego numeru, bo strona główna otwiera się jego treścią. Wszędzie indziej (kafelki, `/wydania/`, karty przy naborach) znak jest w obrysie, a znak numeru w przygotowaniu jest przerywany i nigdy nie jest wypełniony; kliknięty na osi dostaje jasne tło.

**Wydanie bez tekstów**, nowsze od bieżącego numeru, jest „w przygotowaniu”: strona główna je pomija, a jego strona ma tylko oś i okładkę ze zdaniem „Numer w przygotowaniu. Teksty pojawią się tutaj po wydaniu.”. Bieżącym numerem staje się wtedy, gdy ma pierwszy opublikowany tekst. Wydania tworzy się dopiero w dniu wydania (Dominik, 2026-12-22) albo wcześniej, z datą w przyszłości; takiego wydania do tej daty w serwisie nie ma (zob. „Wydanie numeru z datą”).

**Stary adres:** `/wydania/2/` prowadzi do `/wydania/2-1/` (plik `static/wydania/2/index.html`), bo numer 2 ma plik o innej nazwie. Adresy `/wydania/<numer>/` przed wydaniem opisuje „Nabory tekstów”.

**Dla programistów:** numery z tekstami, bieżący i w przygotowaniu `layouts/partials/issues-with-texts.html`, kolejność tekstów `issue-pages.html`, znak `issue-sign.html` i `issue-sign-mark.html`, oś `issue-axis.html`, kadry `crop-vars.html`; strona numeru `layouts/wydania/single.html`, `/wydania/` `layouts/wydania/list.html`, strona główna `layouts/index.html`, „W tym numerze” `layouts/partials/article-issue.html`.

Znane ograniczenia:
- Po terminie naboru puste wydanie ma pierwszeństwo przed numerem z tego naboru: blok „Następny numer” i ramka newslettera pokazują jego znak, a oś pokazuje je zamiast znaku naboru. Zdarza się to tylko w dniu wydania, między opublikowaniem wydania a opublikowaniem pierwszego tekstu z tym wydaniem w polu „Wydanie”, bo wcześniej wydania nie ma w serwisie (gdy wydanie i teksty mają tę samą datę, pojawiają się razem): strona główna nie ma wtedy pełnego bloku „Następny numer”, a mały blok mówi „Teraz nie prowadzimy naboru” i zapowiada następny nabór po wydaniu tego numeru.

## Nabory tekstów

Kolekcja „Nabory tekstów” to ogłoszenia naboru tekstów do kolejnych numerów. Każdy nowy nabór ma własną stronę `/cfp/<nazwa-pliku>/`.

**Pola i co robią na stronie:**
- „Temat” - tytuł strony naboru i tekst paska; pasek pokazuje go dokładnie tak, jak został wpisany (Dominik, 2026-12-19). Blok „Następny numer”, lista naborów pod `/cfp/` i karta wydania pokazują go bez słów o naborze: część przed „ – nabór…” albo po „Nabór tekstów:” (`layouts/partials/cfp-topic.html`); to, jak redakcja zapisze tytuł, decyduje, co tam widać.
- „Termin nadsyłania tekstów” - nabór jest otwarty do końca tego dnia. Puste pole: nabór nigdy nie jest otwarty, widać go tylko w archiwum.
- „Numer wydania” - numer, do którego zbieramy teksty. Strona naboru pokazuje „Do numeru …”, a po terminie, gdy wydanie o tym numerze już jest, link do niego. Od tego pola zależy też adres `/wydania/…/` (niżej) i przerywany znak „Nr N” numeru w przygotowaniu w bloku „Następny numer”, na osi numerów i w ramce newslettera; nabór bez numeru nie ma znaku.
- „Planowany miesiąc wydania” - na stronie naboru tak, jak wpisany; w bloku „Następny numer”, w pasie `/cfp/` bez naboru i na karcie numeru w przygotowaniu jako „planujemy (na) marzec 2027”, gdy zaczyna się od nazwy miesiąca, po której jest najwyżej rok, a inny tekst jako „planowane wydanie: …” (`layouts/partials/month-locative.html`).
- „Objętość tekstów” i „Formy tekstów” - po jednym wierszu w ramce z faktami na stronie naboru i w jego wpisie w RSS; puste pole - bez tego wiersza. Nowy nabór dostaje je wypełnione domyślnym tekstem, starsze nabory nie. Ramka ma też „Termin” i, dopóki nabór jest otwarty, „Gdzie wysłać” (adres redakcji).
- „Podpis (autorzy)” - nie widać go na stronie naboru ani nigdzie indziej na stronie (lista `/cfp/`, pasek, bloki „Następny numer”, RSS); trafia tylko do danych strony naboru dla wyszukiwarek (JSON-LD, `layouts/_default/baseof.html`), a przy pustym polu jest tam „Redakcja Flary”. Nabory nie trafiają na strony autorów (`/autorzy/...`).
- „Data publikacji” - kolejność naborów: gdy otwartych jest kilka, na pasku, na stronie głównej i pod `/cfp/` jest najnowszy, a pozostałe otwarte stoją pod `/cfp/` w „Wcześniejszych naborach”, ze swoim przyszłym terminem. Data w przyszłości ukrywa nabór do tej chwili; naboru, który już jest w serwisie, nie przesuwaj tak od razu (zob. „Wydanie numeru z datą”).
- „Obrazek wyróżniający”, kadrowanie i autor obrazka - jak w artykułach.
- „Opis” - tekst bloku na stronie głównej (bez niego początek treści) i opis dla wyszukiwarek i podglądów linku, także `/cfp/`, gdy nabór jest otwarty.
- „Treść” - pełne ogłoszenie na stronie naboru. Akapity, listy, śródtytuły (`##`, `###`) i cytaty wyglądają tak jak w artykule.

Nabory są też w kanale RSS strony, razem z artykułami.

**Pasek:** dopóki nabór jest otwarty, jego pasek („Temat · do <termin>” i link „Zasady naboru →”) zastępuje na każdej stronie pasek „Pisz z nami”; nie ma go na stronie tego naboru ani pod `/cfp/`. Termin liczy się w czasie polskim: nabór zamyka się o północy po dniu terminu. Pasek znika, a blok „Następny numer” przechodzi w stan „nabór zakończony” (niżej) przy pierwszym buildzie po tej chwili, bez niczyjej publikacji: sprawdzenie „co godzinę” (opisane przy odtwarzaczu w „Podcaście”) wtedy przebudowuje stronę. GitHub uruchamia je rzadziej, niż obiecuje harmonogram, więc pasek może zostać jeszcze kilka godzin (krócej, jeśli w międzyczasie ktoś coś opublikuje).

**Strona główna:** dopóki nabór jest otwarty, po bieżącym numerze stoi blok „Następny numer”: temat, opis, termin, planowany miesiąc wydania i dwa linki, „Temat i zasady naboru →” (strona naboru) i „Subskrybuj, damy znać o numerze →” (strona Subskrybuj). Po terminie blok zostaje, dopóki numer z „Numeru wydania” tego naboru nie ma opublikowanego tekstu: temat, „Nabór tekstów zakończył się <dzień miesiąc>. Damy znać, gdy numer się ukaże.” i linki „Subskrybuj, damy znać o numerze →” oraz „Temat numeru →” (strona naboru). Potem, do następnego naboru, bloku na stronie głównej nie ma; nie ma go też po terminie naboru bez „Numeru wydania”.

**Mały blok „Następny numer”** stoi na końcu każdej strony numeru, pod każdym artykułem i na górze `/wydania/`, w każdym stanie: przy otwartym naborze temat, termin i oba linki; po terminie temat, „Nabór zakończony.” i oba linki; bez naboru „Teraz nie prowadzimy naboru.” i to samo zdanie o następnym naborze, co pas `/cfp/` (niżej).

**Oś numerów i ramka newslettera:** na stronie bieżącego i ostatnich numerów oś kończy się przerywanym znakiem numeru z naboru (otwartego, a po terminie do wydania numeru); kliknięty pokazuje pod osią pełny blok „Następny numer”, a znak bieżącej strony prowadzi z powrotem. Ramka newslettera na stronach Subskrybuj i Newsletter ma ten sam znak i słowa „Następny numer w przygotowaniu”.

**`/cfp/`** zawsze prowadzi do bieżącego naboru: pokazuje otwarty nabór w całości, a pod nim „Wcześniejsze nabory” ze zdaniem o rytmie naborów. Gdy żaden nie jest otwarty, ma na górze pas „Teraz nie prowadzimy naboru” ze zdaniem o następnym naborze („Następny, do numeru 4, ogłosimy po wydaniu numeru 3…”, z planowanym miesiącem wydania, a po wydaniu numeru „wkrótce”), przyciskiem „Subskrybuj, damy znać o naborze →” i linkiem do listy, a pod nim „Nabory”: każdy nabór obok numeru, który z niego powstał albo powstanie. Gdy numer ostatniego naboru jest liczbą i już wyszedł, lista zaczyna się szarym wierszem „Nabór do numeru N+1 · ogłosimy wkrótce”. Opublikowane adresy się nie zmieniają (Dominik, 2026-12-19): dwa starsze nabory mają w pliku `url:` ze swoim dawnym adresem z datą. Tego pola nie ma w formularzu CMS-a; **nie usuwaj go z pliku**, bo bez niego stary adres przestanie działać.

**`/wydania/<numer>/` przed wydaniem:** dopóki nie ma wydania o danym numerze, jego adres `/wydania/<numer>/` (z „/” zamienionym na „-”) przekierowuje do najnowszego naboru z tym „Numerem wydania”, także zamkniętego. Gdy wydanie o tym numerze zostanie opublikowane, adres sam zaczyna pokazywać wydanie - w dniu wydania nic nie trzeba robić (Dominik, 2026-12-19).

**Zasada numeru:** w nowym wydaniu wpisz w polu „Numer” dokładnie to samo, co w polu „Numer wydania” jego naboru (te same cyfry i znaki, np. ukośnik). Inaczej nabór nie dostanie linku do wydania, a `/wydania/<numer>/` nie przejdzie z naboru na wydanie.

Znane ograniczenia:
- Otwarty nabór bez „Numeru wydania” ukrywa numer zamkniętego naboru, który jeszcze nie wyszedł: blok „Następny numer” i ramka newslettera nie mają znaku, oś go nie pokazuje, a strona główna pokazuje otwarty nabór.
- „Następnym numerem” jest numer najnowszego naboru z terminem: gdy nabór do numeru 4 zamknie się przed wydaniem numeru 3, strona pokazuje jako następny numer 4.
- Po terminie blok „Następny numer” pokazuje planowany termin wydania tylko wtedy, gdy jest nazwą miesiąca; inny tekst („wiosna 2027”) nie pojawia się w bloku.
- Termin sprzed ponad roku w bloku „Następny numer” nie ma roku („zakończył się 20 grudnia”).
- Przycisk „Wyślij tekst do <dzień miesiąc>” na stronie naboru nie ma roku, nawet przy terminie za ponad rok.
- Nabór, z którego numer nigdy nie wyjdzie, na zawsze pokazuje „powstanie” i numer „w przygotowaniu”.
- Zdanie o rytmie naborów pod `/cfp/` jest w kodzie (`layouts/partials/cfp-past.html`); gdy rytm się zmieni, trzeba je zmienić tam.
- W treści naboru pierwszy akapit nie jest leadem, a przypisy nie dostają napisu „Przypisy”, inaczej niż w artykule.

**Dla programistów:** który nabór jest otwarty: `layouts/partials/cfp-open.html` (wołany przez `partialCached`), chwila zamknięcia: `layouts/partials/cfp-expiry.html`; pasek w `layouts/_default/baseof.html` (tam też nagłówek `/cfp/` z tytułem, opisem i obrazkiem otwartego naboru), blok „Następny numer” `layouts/partials/next-issue.html` (stany i miejsca w jego nagłówku; znak numeru `next-issue-sign.html`, stan po terminie `cfp-upcoming.html`, ostatni nabór `cfp-next-call.html`), strona naboru `layouts/partials/cfp-article.html` i `cfp-facts.html`, sekcja `layouts/cfp/` (bez naboru `cfp-none.html`, lista `cfp-past.html`). `editorialEmail` w `hugo.toml` to adres w stopce, w wierszu „Gdzie wysłać” i na przycisku „Wyślij tekst” (dwa ostatnie tylko przy otwartym naborze); pusty ukrywa wszystkie trzy. `/next-due.json` (`layouts/index.nextdue.json`) to najbliższa chwila, w której strona zmienia się bez commita; sprawdzenie co godzinę w `.github/workflows/deploy.yml` buduje, gdy ta chwila nadeszła, według `scripts/next-due-check.py` (test: `tests/test_next_due_check.py`). Przekierowania `/wydania/<numer>/`: `layouts/partials/cfp-issue-redirects.html` (wołany z `layouts/index.html`). Prefiks `cfp` jest zarezerwowany dla pola „Stały adres”: `pattern` w `assets/decap/config.yml` i `tests/reference-integrity/url_collisions_test.go`. Nie ma `content/cfp/_index.md`, bo Decap pokazałby go w „Nabory tekstów” jako nabór (tytuł sekcji: `[params.sectionTitles]` w `hugo.toml`). Strona testowa (piaskownica) nie ma harmonogramu, więc testowy otwarty nabór (`content-test/cfp/`) ma termin daleko w przyszłości.

## Wydanie numeru z datą

Artykuł, wydanie i nabór z datą w przyszłości czekają na nią poza stroną, a potem pojawiają się same. Datę i godzinę wpisuje się w czasie polskim. Działa to tak samo dla całego numeru i dla jednego tekstu.

**Jak wydać numer:**
1. Utwórz wydanie i w „Dacie wydania” ustaw dzień i godzinę premiery.
2. W każdym artykule numeru wybierz to wydanie i ustaw tę samą „Datę publikacji”.
3. Opublikuj wszystko w CMS-ie z wyłączoną „Wersją roboczą”. W dniu premiery nie trzeba nic robić.

Różne daty rozdzielają numer. Tekst z datą późniejszą niż wydanie dochodzi do numeru w swoim terminie. Tekst z datą wcześniejszą jest na stronie od razu po niej, ale bez znaku „Nr N” i bez „W tym numerze”, dopóki nie pojawi się wydanie.

**Kiedy dokładnie:** przy pierwszym buildzie po ustawionej chwili. Uruchamia go sprawdzenie „co godzinę”, w praktyce dużo rzadsze (zob. „Odtwarzacz na stronie artykułu” w „Podcaście”), więc strona może pojawić się wiele godzin później. Gdy liczy się godzina, zaraz po niej opublikuj cokolwiek w CMS-ie albo uruchom ręcznie workflow „Deploy Hugo site to Pages” w GitHub Actions.

**Do tej chwili** strony z przyszłą datą nie ma nigdzie w serwisie: ani pod jej adresem, ani na stronie głównej, w `/wydania/`, `/artykuly/`, na listach tagów i autorów, w RSS, mapie strony i `/podcast-index.json` (więc i w podcaście). Adres `/wydania/<numer>/` prowadzi do tego czasu do naboru do tego numeru. Wcześniej widać natomiast:
- treść w publicznym repozytorium na GitHubie;
- tekst w podglądzie wydania na serwerze, bo podgląd pokazuje przyszłe daty od razu;
- nowego autora: jego strona i karta na O nas nie mają daty, więc pojawiają się przy najbliższym buildzie.

**Nabór z datą:** nabór też można opublikować wcześniej. Od pierwszego buildu po swojej „Dacie publikacji” staje się otwartym naborem, także wtedy, gdy termin poprzedniego jeszcze nie minął; poprzedni przechodzi do „Wcześniejszych naborów”.

**Zmiana daty, zanim strona się pojawi:** ustaw nową datę, późniejszą albo wcześniejszą, i opublikuj.

**Przełożenie strony, która już jest w serwisie** (artykuł, wydanie, nabór), ma trzy kroki:
1. Włącz „Wersję roboczą” i opublikuj.
2. Poczekaj, aż strona zniknie z serwisu. Wydanie ma zniknąć z listy `/wydania/`: jego adres może wtedy prowadzić do naboru do tego samego numeru, więc nie musi pokazywać błędu.
3. W jednym zapisie ustaw przyszłą datę i wyłącz „Wersję roboczą”, potem opublikuj. Z włączoną „Wersją roboczą” build się uda, ale strona w swoim terminie się nie pojawi.

Przekładany artykuł od kroku 1 do nowej daty nie jest też w RSS ani w `/podcast-index.json`, więc jego odcinek znika na ten czas z podcastu („row 8” w `scripts/test-release-by-date.sh`).

Gdy wydanie jest wersją roboczą albo czeka na datę, jego numeru nie ma na stronie głównej i w `/wydania/`, a artykuły, które są już w serwisie, tracą znak „Nr N” i „W tym numerze”. Zostają pod swoimi adresami, w RSS i w podcaście.

**Build zatrzymany przez datę.** Przyszła data ustawiona od razu na stronie, która już jest w serwisie, zdjęłaby ją z niego, więc build produkcyjny staje (Dominik, 2027-01-02). Serwis zostaje w ostatniej wersji, a dopóki data nie jest naprawiona, nie pojawiają się w nim także publikacje innych osób.
- Na Talku przychodzi wiadomość „Site build failed … the site stays on the last good version” z linkiem do logu.
- W logu błąd wymienia plik strony, datę, z którą jest opublikowana, i nową datę („… is already published with the date …”).
- Naprawa: w CMS-ie przywróć datę z tego komunikatu, co do dnia, i opublikuj. Artykuł z innym dniem dostałby nowy adres, a stary link przestałby działać. Jeśli strona ma być przełożona, zamiast tego przejdź trzy kroki powyżej.
- Zatrzymany build naprawia się, a nie przeczekuje (Dominik, 2027-01-02): gdy ustawiona data minie, nic samo nie uruchomi buildu.

**Strony tekstowe** (kolekcja „Strony”) nie mają w CMS-ie daty publikacji, tylko pole „Ostatnia zmiana”. Przyszły dzień w tym polu nie ukrywa strony, ale czytelnicy go zobaczą. Nowa strona ma w nim dzisiejszy dzień; przy zmianie treści istniejącej strony trzeba go ustawić ręcznie. Gdy pole jest puste, strona pokazuje dzień z ukrytego pola „Data”: istniejąca swój dawny, a nowa umowny, wspólny dla wszystkich nowych stron (`default` tego pola w `assets/decap/config.yml`). Ten umowny dzień widać też na liście `/pages/` i w danych strony dla wyszukiwarek.

**Dla programistów:** build produkcyjny nie ma flagi `--buildFuture`; czas polski to `timeZone` w `hugo.toml`. Krok „Build with Hugo” w `.github/actions/site-build/action.yml` przekazuje listę przyszłych stron z `hugo list future` do `scripts/next-future.py`, a ich daty trafiają do `/next-due.json`, według którego sprawdzenie co godzinę uruchamia build. Ten sam skrypt pilnuje opublikowanych stron: porównuje listę z `/live-pages.json` (`layouts/index.livepages.json`: plik treści i jego data, dla każdej strony buildu), pobranym z działającego serwisu (`LIVE_PAGES_URL`). Plik powstaje w każdym środowisku, a czyta go tylko build produkcyjny. Jego daty różnią się od dat w `/podcast-index.json` celowo: daty tekstów opublikowanych przed wprowadzeniem strefy czasowej są w RSS i w podcaście zamrożone (`layouts/partials/feed-date.html`).

Testy: `make test-production` uruchamia testy jednostkowe wymienione w `Makefile`, build produkcyjny i `scripts/test-release-by-date.sh`, który buduje kolejne zmiany dat. Potrzebuje Hugo i python3 w wersji 3.11 lub nowszej.

Znane ograniczenia:
- Gdy `/live-pages.json` nie da się odczytać (także przy pierwszym buildzie, zanim serwis ma ten plik), build tylko ostrzega: opublikowana strona z przyszłą datą znika wtedy z serwisu (`tests/test_live_pages_guard.py`, `UNREADABLE`; `scripts/test-release-by-date.sh`, „row 12”).
- Tego ostrzeżenia nikt nie dostaje: build jest zielony, a na Talk trafiają tylko nieudane buildy po publikacji, nie te z harmonogramu ani uruchomione ręcznie (warunek `if` w `.github/workflows/ci-notifications.yml`).
- GitHub Pages może podawać `/live-pages.json` sprzed kilku minut, do dziesięciu (nagłówek `max-age=600`). Build zaraz po zniknięciu strony może więc jeszcze stanąć, a strona opublikowana przed chwilą może zostać przeoczona (`LIVE_PAGES_URL` w `.github/actions/site-build/action.yml`).
- Gdy „Wersja robocza” i przyszła data trafią do serwisu w jednym buildzie, bo drugi zapis nastąpił przed buildem pierwszego, build staje tak jak przy samej dacie („row 3”): krok z wersją roboczą trzeba powtórzyć.
- Data, która mija w trakcie buildu, może nie trafić ani do tego buildu, ani do `/next-due.json`: strona pojawi się wtedy dopiero przy następnym buildzie, uruchomionym z innego powodu (warunek `After now` w `layouts/index.nextdue.json`; `hugo list future` i `hugo` w `.github/actions/site-build/action.yml`).
- Plik, któremu ręcznie zmieniono nazwę, jest dla tej osłony nową stroną: z przyszłą datą znika bez komunikatu („row 13”).
- W `/live-pages.json` nie ma plików `_index.md` ani stron z `build: {list: never}`, więc osłona ich nie pilnuje (`site.RegularPages` w `layouts/index.livepages.json`).
- Artykuł z datą zmienioną na inny dzień dostaje nowy adres, a stary przestaje działać, także bez przyszłej daty („row 6”; `[permalinks]` w `hugo.toml`).
- Strefa czasowa wpisana ręcznie w dacie tekstu sprzed stałej `$frozenBefore` ginie w RSS i w podcaście (`layouts/partials/feed-date.html`).
- Przyszły dzień w „Ostatniej zmianie” trafia w mapie strony także do strony głównej i `/pages/` (`layouts/sitemap.xml`).
- Strona tekstowa napisana ręcznie, bez `date` i z przyszłym `lastmod`, nie powstaje, bo Hugo bierze wtedy datę z `lastmod`. Pilnuje tego przypadek „every text page has a date” w `scripts/test-release-by-date.sh`.

## Media (obrazki)

**Lokalizacja:** `assets/images/uploads/`
**URL publiczny:** `/images/uploads/nazwa-pliku.jpg`

**Kompresja:** automatyczna, max 0.5 MB / 2000 px (biblioteka browser-image-compression, przechwycenie `<input type="file">` przed obróbką przez Decap CMS)

## Podcast (nagrania artykułów)

Nagrania nie leżą w tym repo, tylko na serwerze `audio.magazynflary.pl`. Feed podcastu (`https://audio.magazynflary.pl/podcast.xml`) też buduje serwer. Co 2 minuty łączy listę nagrań z plikiem `/podcast-index.json` tej strony (tytuły, autorzy, opisy, adresy artykułów).

**Dodanie nagrania:**
1. Nazwa pliku: `RRRR-MM-DD-nazwa-artykulu.mp3`, czyli data publikacji i nazwa pliku artykułu bez polskich znaków, np. `2026-05-13-samotni-wsrod-ludzi.mp3`. Tak nazywa pliki magazynflary-audio.
2. Wrzuć plik do folderu **Audio publiczne** w Nextcloud (grupa `audio`).
3. Po ok. 3 minutach odcinek jest w feedzie. W CMS nic nie trzeba zmieniać. Artykuł musi być już opublikowany na stronie; artykułu z datą w przyszłości do tej daty na niej nie ma.

**Poprawka nagrania:** nowy plik z `-v2` (potem `-v3` itd.), z resztą nazwy bez zmian, nawet jeśli w międzyczasie zmieniła się data artykułu. Feed bierze najwyższą wersję jako ten sam odcinek. Stary plik można potem usunąć. Nie podmieniaj pliku pod tą samą nazwą: aplikacje i przeglądarki trzymają stare kopie.

**Pole „Plik audio (podcast)”** wypełnia się tylko wyjątkowo, gdy nagranie nazywa się inaczej, niż wynika z daty i nazwy pliku artykułu. Puste pole = przypisanie po nazwie.

**Opis odcinka:** aplikacje podcastowe pokazują pole „Opis dla wyszukiwarek”, poprzedzone nazwiskiem autora. Bez niego pokazują lead, czyli pierwszy akapit artykułu (ten pogrubiony na stronie), więc warto je wypełnić, i to **przed wrzuceniem nagrania**. Późniejsze poprawki tytułu i opisu trafiają do feedu w kilka minut, ale część aplikacji (np. Pocket Casts) zapamiętuje odcinek przy pierwszym pobraniu i dalej pokazuje starą wersję.

**Odtwarzacz na stronie artykułu:** artykuł z nagraniem dostaje pod tytułem odtwarzacz „Posłuchaj artykułu · N min”. Strona sprawdza listę nagrań według harmonogramu „co godzinę”, który GitHub w praktyce uruchamiał 1-3 razy dziennie (2026-11-26..12-10), i przebudowuje się wtedy, gdy lista się zmieniła (albo gdy kończy się nabór tekstów, zob. „Nabory tekstów”, lub nadeszła data strony, która na nią czekała, zob. „Wydanie numeru z datą”), więc odtwarzacz może pojawić się dopiero po kilku godzinach od wrzucenia pliku (od razu, jeśli w międzyczasie ktoś coś opublikuje). Jeśli w czasie buildu serwer audio nie odpowiada, strona korzysta z listy z poprzedniego buildu i odtwarzacze nie znikają. Gdy nagranie zostanie usunięte, odtwarzacz znika przy najbliższym buildzie, a do tego czasu po kliknięciu pokazuje „Nagranie jest chwilowo niedostępne”.

Znane ograniczenia:
- Prostokątny obrys odtwarzacza jest tylko dla przeglądarek, które znają pseudoelement paska odtwarzacza z Chromium, `::-webkit-media-controls-enclosure` (reguła `.article-audio__player` w `assets/css/style.css`).

**Coś się nie pojawia?**
- `https://audio.magazynflary.pl/episodes.json`: `episodes` to przypisane nagrania, `not_in_feed` to pliki poza feedem z powodem, `warnings` to uwagi do artykułów (np. brak opisu).
- `https://audio.magazynflary.pl/manifest.json`, sekcja `ignored`: pliki o złej nazwie lub w złym formacie.

**Dla programistów:** `/podcast-index.json` (`layouts/index.podcastindex.json`) to kontrakt z serwerem. Odtwarzacz: `layouts/partials/podcast-player.html`, lista nagrań: `layouts/partials/podcast-episodes.html` (z serwera audio, a gdy nie odpowiada, z kopii `/podcast-episodes.json` opublikowanej przez poprzedni build), build produkcji: `.github/workflows/deploy.yml` (cron co godzinę, który GitHub uruchamiał 1-3 razy dziennie w dniach 2026-11-26..12-10; buduje, gdy zmieniła się lista nagrań albo gdy nadeszła chwila z `/next-due.json`). Strona testowa (piaskownica) nie ma harmonogramu: jej odtwarzacze odświeżają się przy jej następnym przebiegu (publikacja w testowym CMS-ie, zmiana `source-ref`, ręczne uruchomienie). Adres listy na stronie testowej ustawia zmienna repozytorium testowego `PODCAST_EPISODES_URL` (Settings → Secrets and variables → Actions → Variables); bez niej używany jest serwer produkcyjny. Nie zmieniaj nazw ani znaczenia pól i nie ograniczaj liczby artykułów: artykuł, którego brak w pliku, traci odcinek w podcaście. Szczegóły po stronie serwera: `docs/audio-hosting.md` w repo infrastruktury.

## Newsletter

Strona **Newsletter** (`/newsletter/`) ma formularz zapisu, który wysyła adres prosto do serwera newslettera (listmonk). Po zapisie serwer przekierowuje na stronę **Sprawdź skrzynkę** (`/newsletter/sprawdz-skrzynke/`). Tekst obu stron można zmieniać w CMS (kolekcja „Strony”), ale **nie zmieniaj ich adresów, nie przenoś ich i nie usuwaj**: serwer newslettera przekierowuje tylko na adres wpisany dokładnie w jego ustawieniach (Trusted URLs), a do `/newsletter/` prowadzi strona Subskrybuj.

Strona **Subskrybuj** (`/subskrybuj/`, kolekcja „Strony”) pokazuje tekst z CMS-a, pod nim ramkę newslettera (ze znakiem następnego numeru, zob. „Nabory tekstów”), potem RSS, podcast i media społecznościowe; część, której ustawienie jest puste, znika (`layouts/pages/subscribe.html`). **Nie przenoś jej i nie zmieniaj nazwy pliku** (`content/pages/subskrybuj.md`): po nim menu i linki „Subskrybuj, damy znać…” w blokach naborów ją znajdują.

Znane ograniczenia:
- Linijka „Inne sposoby: RSS, podcast, media społecznościowe” na stronach Newsletter i Sprawdź skrzynkę jest stała: wymienia te kanały nawet wtedy, gdy strona Subskrybuj któregoś nie pokazuje.

**Dla programistów:** serwer i listę ustawiają `[params.newsletter]` w `hugo.toml` oraz zmienne repozytorium `NEWSLETTER_URL` i `NEWSLETTER_LIST_UUID` (Settings → Secrets and variables → Actions → Variables). Na stronie testowej `config/test/hugo.toml` czyści adres serwera (`url = ""`), a adres serwera testowego i UUID listy mogą przyjść tylko ze zmiennych repozytorium testowego. Na stronie produkcyjnej `hugo.toml` ma adres serwera produkcyjnego, a UUID listy w dniu startu przychodzi ze zmiennej `NEWSLETTER_LIST_UUID` (`NEWSLETTER_URL` nie jest tam ustawiana). Na stronie testowej `NEWSLETTER_URL` wskazuje **wyłącznie serwer testowy**, nigdy produkcyjny, a adres jej strony „Sprawdź skrzynkę” wpisuje się tylko w Trusted URLs serwera testowego. Gdy któraś z tych wartości jest pusta, zamiast formularza strona pokazuje „Zapisy do newslettera ruszą wkrótce”, a strona Subskrybuj nie pokazuje ramki newslettera (linki „Subskrybuj, damy znać…” w blokach „Następny numer” pod artykułami nadal do niej prowadzą). Szczegóły po stronie serwera: `docs/newsletter.md` w repo infrastruktury.

## Polityka prywatności

Strona **Polityka prywatności** (`/polityka-prywatnosci/`, kolekcja „Strony”) jest podlinkowana w stopce i pod formularzem newslettera. **Nie zmieniaj jej adresu.** Gdy zmieniasz jej tekst, ustaw w polu „Ostatnia zmiana” dzień zmiany – strona pokazuje tę datę pod tekstem. Tekst musi zgadzać się z tym, co naprawdę dzieje się z danymi (serwery, dostawcy, okresy przechowywania): przed zmianą tekstu i gdy zmienia się praktyka, zapytaj Dominika.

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
- Sprawdź datę: strona z datą w przyszłości pojawi się dopiero po niej (zob. „Wydanie numeru z datą”)
- Sprawdź na Talku, czy nie ma wiadomości „Site build failed”: jedna opublikowana strona z datą przesuniętą w przyszłość zatrzymuje publikacje wszystkich. Naprawa: „Build zatrzymany przez datę” w „Wydaniu numeru z datą”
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
