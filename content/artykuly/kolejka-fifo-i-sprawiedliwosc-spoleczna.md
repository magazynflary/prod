---
edition: 2026-12
author:
  - olga-zabicka
title: Kolejka FIFO i sprawiedliwość społeczna
lead: Kto pierwszy, ten lepszy brzmi uczciwie, dopóki ktoś nie kupi sobie
  priorytetu w kolejce do lekarza i do procesora.
date: 2026-11-20
draft: false
tags:
  - technologia
  - ekonomia
image: images/uploads/solidarnosc.jpg
image_focus_banner: 50% 44%
image_focus_card: 56% 52% 1.95
---

Kolejka FIFO, *first in, first out*, to najbardziej egalitarna struktura danych w informatyce. Nie pyta o pochodzenie, nie sprawdza konta, nie przyjmuje łapówek. Kto przyszedł pierwszy, ten pierwszy zostanie obsłużony.

Ten artykuł jest tekstem testowym dla systemu wydawniczego *Flar*. Kolejki są jednak prawdziwe, a ich historia to historia walki o to, kto stoi z przodu.

## Kolejka priorytetowa, czyli abonament premium

Informatyka zna też kolejkę priorytetową. Każde zadanie dostaje liczbę, a planista obsługuje najpierw te z najwyższą. Brzmi rozsądnie: wezwanie karetki powinno wyprzedzić zamówienie pizzy.

Kłopot zaczyna się, gdy priorytet przestaje wynikać z potrzeby, a zaczyna z zasobności portfela. W systemach operacyjnych zjawisko to ma nazwę: *zagłodzenie* (ang. *starvation*). Zadanie o niskim priorytecie czeka w nieskończoność, bo zawsze pojawi się ktoś ważniejszy. W ochronie zdrowia nazywa się to po prostu prywatną wizytą.

## Postarzanie, czyli lekarstwo inżynierów

Inżynierowie wymyślili na zagłodzenie prosty środek: *aging*. Priorytet zadania rośnie z każdą sekundą czekania. W końcu nawet najskromniejszy proces dochodzi do procesora.

To zasada, którą każdy związkowiec zrozumie bez dokumentacji: staż się liczy, a cierpliwość nie może być karą. Planista Linuksa przez lata dopracowywał sprawiedliwy przydział czasu. Polityka społeczna wciąż czeka na swój *Completely Fair Scheduler*.
