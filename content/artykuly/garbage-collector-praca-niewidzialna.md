---
edition: 2026-12
author:
  - olga-zabicka
title: Garbage collector, czyli praca, której nie widać
lead: "Sprzątanie pamięci i sprzątanie biur łączy jedno: zauważamy je dopiero
  wtedy, gdy ktoś przestanie to robić."
date: 2026-11-27
draft: false
tags:
  - technologia
  - praca
---

W językach takich jak Java czy Go pamięć sprząta *garbage collector*. Programista tworzy obiekty, porzuca je, idzie dalej. Ktoś inny, w tle, zbiera po nim nieużywane bajty. Nikt mu nie dziękuje, a w profilerze widać go głównie wtedy, gdy na chwilę zatrzyma cały program.

Ten artykuł jest tekstem testowym dla systemu wydawniczego *Flar*. Niewidzialna praca jest jednak prawdziwa i ma swoją ekonomię.

## Pauza stop-the-world

Najprostsze odśmiecacze działają w trybie *stop-the-world*: zatrzymują wszystkie wątki, sprzątają i dopiero wtedy pozwalają pracować dalej. Użytkownik widzi przycięcie i narzeka na wydajność, nie na bałagan, który ktoś po sobie zostawił.

Feministyczna ekonomia opisała to samo zjawisko kilkadziesiąt lat wcześniej. Praca opiekuńcza i domowa nie trafia do PKB, dopóki trwa. Widać ją dopiero podczas strajku, gdy obiad nie pojawia się na stole sam z siebie.

## Odśmiecanie współbieżne

Nowoczesne odśmiecacze, jak G1 czy ZGC, sprzątają współbieżnie, obok pracującego programu. Pauzy skracają się do milisekund. Koszt nie znika: płaci się go rdzeniami procesora i pamięcią zarezerwowaną na zapas.

Wniosek dla działu kadr jest prosty. Sprzątanie nie jest darmowe tylko dlatego, że odbywa się po godzinach. Trzeba je zaplanować, wycenić i zapłacić. Albo pogodzić się z tym, że kiedyś cały system stanie.
