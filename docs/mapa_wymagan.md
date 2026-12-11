# Mapa wymagań – gdzie w projekcie jest każda technika PL/SQL

Wymagania z karty projektu: funkcje i procedury mają wykorzystywać poznane
struktury danych – kursory, obiekty, kolekcje, obsługę błędów – oraz interfejs
w APEX z obsługą błędów.

## Kursory

| Technika | Gdzie (pakiet → podprogram) | Użycie w APEX |
|---|---|---|
| Kursor jawny `OPEN / FETCH / CLOSE`, `%NOTFOUND`, `%ROWCOUNT`, `%ISOPEN` | `PKG_WYPOZYCZENIA.p_drukuj_historie_klienta` | – |
| Kursor z parametrami | `PKG_WYPOZYCZENIA.f_dostepne_auta`, `f_zaufanie_klienta`; `PKG_FLOTA.f_auta_do_przegladu`, `p_drukuj_raport_floty` | strona 3 – lista aut |
| Pętla kursorowa `FOR r IN kursor LOOP` | `PKG_WYPOZYCZENIA.f_zaufanie_klienta`; `PKG_FLOTA.f_auta_do_przegladu` | strona 3 – kaucja |
| Pętla kursorowa z zapytaniem w linii `FOR r IN (SELECT …)` | `PKG_ANALITYKA.p_wykryj_anomalie`, `f_przychod_oddzialow` | strona 2 |
| Zagnieżdżone pętle kursorowe (oddziały → auta) | `PKG_FLOTA.p_drukuj_raport_floty` | – |
| `FOR UPDATE` + `WHERE CURRENT OF` | `PKG_KLIENCI.p_anonimizuj_klienta` | – |
| `SELECT … FOR UPDATE` (blokada wiersza) | `PKG_WYPOZYCZENIA.p_utworz_rezerwacje`, `p_wydaj_auto`; `PKG_FLOTA.p_zmien_cennik` | strony 3, 4 |
| Kursor referencyjny **silnie typowany** (`TYPE … IS REF CURSOR RETURN rekord`) | `PKG_WYPOZYCZENIA.f_historia_klienta` (typ `t_historia_cur`) | strona 3 – historia |
| Kursor referencyjny **słabo typowany** `SYS_REFCURSOR` + dynamiczny SQL `OPEN … FOR … USING` | `PKG_WYPOZYCZENIA.f_rezerwacje`; `PKG_ANALITYKA.f_rozklad` | strona 2 – wykres kołowy |
| Odczyt kursora referencyjnego przez konsumenta | `PKG_WYPOZYCZENIA.f_historia_html` | strona 3 – historia |
| Atrybuty kursora niejawnego `SQL%ROWCOUNT` | `PKG_KLIENCI.p_ustaw_haslo`, `p_usun_karte`; `PKG_FLOTA.p_zmien_cennik` | – |

## Funkcje potokowe (PIPELINED)

| Funkcja | Technika | Użycie w APEX |
|---|---|---|
| `PKG_WYPOZYCZENIA.f_dostepne_auta` | `PIPE ROW`, `BULK COLLECT … LIMIT`, `CONTINUE WHEN`, obsługa `NO_DATA_NEEDED` | strona 3 – raport „Dostępne auta” |
| `PKG_FLOTA.f_auta_do_przegladu` | `PIPE ROW` w pętli kursorowej | strona Flota |
| `PKG_ANALITYKA.f_przychod_oddzialow` | `PIPE ROW` z tablicy asocjacyjnej | strona 2 |

Wszystkie wywoływane w SQL: `SELECT * FROM TABLE(pakiet.funkcja(...))`.

## Pętle

| Rodzaj | Gdzie |
|---|---|
| `LOOP … EXIT WHEN` | `p_drukuj_historie_klienta`, `f_dostepne_auta` (paczki `LIMIT`), `f_historia_html` |
| `WHILE` | `PKG_ANALITYKA.f_przychod_oddzialow`, `PKG_FLOTA.p_zmien_cennik` (po kluczach `FIRST/NEXT`) |
| `FOR` liczbowa | `f_dostepne_auta`, `p_przyjmij_zwrot` (po kolekcji szkód), progi `VARRAY` w `f_zaufanie_klienta` |
| `FOR … REVERSE` | `PKG_KLIENCI.luhn_ok` (algorytm Luhna) |
| pętla kursorowa `FOR` | patrz „Kursory” |
| `EXIT` z pętli `FOR` | `f_zaufanie_klienta` (pierwszy osiągnięty próg) |
| `CONTINUE WHEN` | `f_dostepne_auta` (pomijanie zajętych aut) |
| `FORALL … SAVE EXCEPTIONS` | `PKG_FLOTA.p_zmien_cennik` |

## Kolekcje

| Rodzaj | Gdzie |
|---|---|
| Tablica zagnieżdżona – typ SQL (`CREATE TYPE … AS TABLE OF obiekt`) | `t_auto_dostepne_tab`, `t_szkoda_tab`, `t_przeglad_tab`, `t_oblozenie_tab`, `t_karta_tab`, `t_punkt_tab`, … |
| Tablica zagnieżdżona – typ PL/SQL | `f_dostepne_auta` (`TABLE OF c_auta%ROWTYPE`), `f_rozklad` |
| **Tablica asocjacyjna** `INDEX BY PLS_INTEGER` | `PKG_FLOTA.p_zmien_cennik` |
| **Tablica asocjacyjna** `INDEX BY VARCHAR2` | `PKG_ANALITYKA.f_przychod_oddzialow` |
| **VARRAY** | `PKG_WYPOZYCZENIA.f_zaufanie_klienta` (progi, nazwy i mnożniki poziomów) |
| Kolekcja jako parametr procedury | `p_przyjmij_zwrot(p_szkody IN t_szkoda_tab)` |
| Kolekcja w SQL `TABLE(...)` | wszystkie funkcje raportowe |
| `BULK COLLECT` | `f_dostepne_auta`, `f_oblozenie_floty`, `f_karty_wygasajace`, `p_zmien_cennik`, … |
| Metody: `COUNT`, `EXTEND`, `LAST` | `f_rozklad`, `p_przyjmij_zwrot` |
| Metody: `EXISTS`, `DELETE`, `FIRST`, `NEXT` | `f_przychod_oddzialow`, `p_zmien_cennik` |
| Kolekcja APEX (`APEX_COLLECTION`) → `t_szkoda_tab` | strona 4 – zgłaszanie szkód przy zwrocie |

## Typy obiektowe

| Typ | Metoda | Gdzie |
|---|---|---|
| `t_koszt` | `opis()` | kalkulacja kosztu, rozliczenie zwrotu |
| `t_zaufanie` | `opis()` | wskaźnik zaufania |
| `t_raport_oddzialu` | `saldo()`, `srednia_na_wypozyczenie()` | raport oddziału |
| `t_profil_klienta` | `do_nastepnego_poziomu()` | profil i lojalność |
| `t_statystyki` | `wykorzystanie_floty_proc()` | dashboard (strona 2) |

## Obsługa błędów

| Technika | Gdzie |
|---|---|
| Własne wyjątki `EXCEPTION` + `PRAGMA EXCEPTION_INIT` (20 kodów) | specyfikacje wszystkich pakietów |
| `RAISE_APPLICATION_ERROR` z polskimi komunikatami | wszystkie pakiety |
| `SAVEPOINT` / `ROLLBACK TO` w każdej procedurze zmieniającej dane | wszystkie pakiety |
| Dziennik błędów w transakcji autonomicznej | `p_loguj_blad` → `ERROR_LOG` |
| Zamiana błędu systemowego na czytelny (`DUP_VAL_ON_INDEX`, ORA-02292) | `PKG_FLOTA.p_dodaj_pojazd`, `PKG_KLIENCI.p_usun_karte`, `p_zarejestruj_klienta` |
| Błędy pojedynczych wierszy w operacji masowej (`SQL%BULK_EXCEPTIONS`) | `PKG_FLOTA.p_zmien_cennik` |
| Obsługa błędów aplikacji APEX | `f_apex_obsluga_bledow` (Error Handling Function) |
| Walidacje APEX | strona 3 (daty), strona 4 (szkody) |
