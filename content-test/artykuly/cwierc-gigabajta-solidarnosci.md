---
edition: 2026-3
author: [rosa-luksemburg]
title: "Żądania z dołu, źródła z góry"
date: 2026-12-02T10:00:00
draft: false
tags:
  - praca
  - solidarność
image_focus_banner: 50% 50%
image_focus_card: 50% 50%
sources:
  - key: marx
    type: book
    author: Marx, K.
    year: "1867"
    title: Das Kapital. Kritik der politischen Oekonomie
    publisher: Verlag von Otto Meissner
  - key: graeber
    type: book
    author: Graeber, D.
    year: "2018"
    title: "Bullshit Jobs: A Theory"
    publisher: Simon & Schuster
  - key: zuboff
    type: book
    author: Zuboff, S.
    year: "2019"
    title: The Age of Surveillance Capitalism
    publisher: PublicAffairs
  - key: hardin
    type: article
    author: Hardin, G.
    year: "1968"
    title: The Tragedy of the Commons
    journal: Science
    volume: "162"
    issue: "3859"
    pages: 1243–1248
  - key: stallman
    type: web
    author: Stallman, R.
    year: "1985"
    title: The GNU Manifesto
    site: GNU Project
    url: https://www.gnu.org/gnu/manifesto.html
---

*Nota redakcji: to tekst testowy. Sprawdza bibliografię, indeksy górne i dolne oraz polskie znaki w tytule. Róża Luksemburg nie pisała o chmurze obliczeniowej, ale przy odrobinie wyobraźni można uznać, że pisała o niczym innym.*

Programista, który rano otwiera laptopa, staje przed tym samym pytaniem co tkacz z Manchesteru: do kogo należy owoc jego pracy? Tkacz miał przynajmniej warsztat, który mógł zobaczyć. Programista ma `git push` i nadzieję, że repozytorium nie zniknie razem z firmą {{< cite marx >}}.

## Złożoność obliczeniowa wyzysku

Kierownictwo lubi algorytmy liniowe: jeden pracownik, jedno zadanie, jedna wypłata. Problem w tym, że liczba spotkań rośnie jak O(n^2^), gdzie *n* to liczba osób w zespole. Przy dziesięciu osobach daje to sto okazji, żeby ktoś powiedział „to można było załatwić mailem”. David Graeber nazwał takie zajęcia pracą bez sensu {{< cite graeber >}}. Redakcja testowa nazywa je *standupem*.

Wyszukiwanie binarne w aktach osobowych działa w czasie log~2~ *n*. Wyszukiwanie podwyżki działa w czasie nieokreślonym.

## Chmura, która paruje

Centrum danych chłodzi się wodą — H~2~O w ilościach, które zawstydziłyby niejedną gminę. Do atmosfery idzie CO~2~, do akcjonariuszy dywidenda, do użytkownika reklama butów, które oglądał wczoraj o 23:47. Shoshana Zuboff opisała ten układ jako kapitalizm inwigilacji {{< cite zuboff >}}: dane o naszym zachowaniu to surowiec, a my — kopalnia, która nie dostaje wierszówki.

Jeden terabajt to 10^12^ bajtów. Ćwierć gigabajta to 2,5 × 10^8^ bajtów — mniej więcej tyle, ile zajmuje regulamin serwisu, którego nikt nie przeczytał.

## Tragedia wspólnego repozytorium

Garrett Hardin twierdził, że dobro wspólne zawsze zostanie zadeptane, bo każdy pasterz dopuści na łąkę jeszcze jedną owcę {{< cite hardin >}}. Wolne oprogramowanie od czterdziestu lat dowodzi, że łąka może przetrwać, jeśli pasterze piszą licencję. Richard Stallman ujął to w manifeście, który dziś czyta się jak program polityczny, a nie instrukcję kompilacji {{< cite stallman >}}.

Hardin nie przewidział tylko jednego: korporacji, która przychodzi na wspólną łąkę, strzyże wszystkie owce i sprzedaje wełnę jako usługę w abonamencie.

## Wniosek redakcji testowej

{{< pullquote >}}
Solidarność to protokół bez centralnego serwera. Działa, dopóki węzły odpowiadają sobie nawzajem.
{{< /pullquote >}}

Redakcja *Flar* sprawdziła: indeks górny wyświetla się nad linią, dolny pod linią, a bibliografia poniżej jest posortowana po nazwisku. Jeśli coś się rozjechało, prosimy zgłaszać to przez związek zawodowy, nie przez Jirę.

{{< bibliography >}}
