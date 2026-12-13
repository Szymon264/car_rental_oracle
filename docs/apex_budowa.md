# Budowa aplikacji APEX – instrukcja i stan prac

Aplikacja: **Wypożyczalnia samochodów**, ID **173508**, workspace `wypozyczalnia`
na apex.oracle.com (APEX 26.2).

## Stan prac

| Element | Stan |
|---|---|
| Skrypty 01–08, 10 w SQL Workshop | gotowe |
| Logowanie z bazy (`pkg_klienci.f_zaloguj`), role, obsługa błędów | gotowe |
| Strona 1 – Home | gotowa |
| Strona 2 – Dashboard (kierownik) | gotowa |
| Strona 3 – Rezerwacja | gotowa, z regionem „Historia wypożyczeń” (kursor referencyjny) |
| Strona 4 – Wydania i zwroty (pracownik) | gotowa, przetestowana 11.12.2026 (rez. #140) |
| Strona 5 – Moje konto (klient) | gotowa, przetestowana 11.12.2026 |
| Strona 6 – Flota i serwis (+ cennik dla kierownika) | gotowa, przetestowana 11.12.2026 |
| Uzupełnienie strony 6 (cała PKG_FLOTA) | gotowe, przetestowane 11.12.2026 |
| Strona 7 – Klienci i rezerwacje | gotowa, przetestowana 12.12.2026 |
| Strona 8 – Raporty (PKG_ANALITYKA) | gotowa, przetestowana 12.12.2026 |
| Ulepszenia UI (`docs/ulepszenia_ui.md`): wygląd, mapa, strona 9 harmonogram, strona 10 wydruki | gotowe, przetestowane 12.12.2026 |

**Zasada bezpieczeństwa:** po każdej skończonej stronie zrób eksport aplikacji
(App Builder → aplikacja → **Export / Import → Export** → plik `f173508.sql`)
i dodaj go do repozytorium w folderze `apex/`.

Ostatni eksport: `apex/f173508.sql` – 14.12.2026 (strony 1–10, 9999, 0; Etap 2: podsumowanie ceny i anulowanie rezerwacji przez klienta na stronie 3).
serwerze apex.oracle.com – eksport to jedyna kopia zapasowa.

## Zasady przy wgrywaniu skryptów (SQL Workshop → SQL Scripts → Upload)

- **File Character Set: Unicode UTF-8** (inaczej psują się polskie znaki).
- Kolejność: 01 → 02 → 04 → 06 → 08 → 10. Skryptów testowych (03, 05, 07, 09) nie wgrywamy.
- Po uruchomieniu licznik **With Errors** musi wynosić 0.
- Kontrola w SQL Commands: `SELECT object_type, object_name FROM user_objects WHERE status <> 'VALID';` → brak wierszy.
- W skryptach nie wolno pisać komentarza za średnikiem w tej samej linii (APEX skleja wtedy instrukcje).

### Aktualizacja z grudnia 2026 (uwagi prowadzącego)

Na istniejącej bazie (bez kasowania danych) uruchom kolejno:
**11 → 02 → 04 → 08**. Skrypt 11 zmienia tylko ograniczenie widełek cennika
(50–1000 zł); 02, 04, 08 podmieniają pakiety. Potem kontrola `status <> 'VALID'`.

## Ustawienia aplikacji (gotowe)

- **Authentication Scheme** „logowanie z bazy”: Custom, funkcja `pkg_klienci.f_zaloguj`,
  Post-Authentication `po_zalogowaniu`:
  ```sql
  PROCEDURE po_zalogowaniu IS
  BEGIN
    :G_USER_ID := pkg_klienci.f_id_uzytkownika(:APP_USER);
    :G_ROLA    := pkg_klienci.f_rola(:APP_USER);
  END;
  ```
- **Application Items:** `G_USER_ID`, `G_ROLA`.
- **Authorization Schemes** (PL/SQL Function Returning Boolean, *Once per page view*):
  `Klient` → `RETURN :G_ROLA = 'CUSTOMER';`,
  `Pracownik` → `RETURN :G_ROLA IN ('CLERK','MANAGER','ADMIN');`,
  `Kierownik` → `RETURN :G_ROLA IN ('MANAGER','ADMIN');`,
  `Administrator` → `RETURN :G_ROLA = 'ADMIN';`
- **Error Handling Function:** `f_apex_obsluga_bledow`.
- Konta testowe (hasło `Haslo123!`): tomasz.wojcik@wypozyczalnia.pl (ADMIN),
  anna.kowalska@wypozyczalnia.pl (MANAGER), piotr.nowak@wypozyczalnia.pl (CLERK),
  michal.kaminski@gmail.com (klient).

## Strona 2 – Dashboard (gotowa)

Autoryzacja: `Kierownik`. Regiony:
- **Stan floty** – Classic Report, szablon *Badge List*, źródło `pkg_analityka.f_statystyki_dashboard()`.
- **Przychód** – Chart *Bar*: `SELECT etykieta, przychod FROM TABLE(pkg_analityka.f_przychod_miesieczny(ADD_MONTHS(TRUNC(SYSDATE,'MM'),-11), SYSDATE))`.
- **Rozkład** – Chart *Pie*: `SELECT etykieta, wartosc FROM TABLE(pkg_analityka.f_rozklad(:P2_WYMIAR))`;
  pole `P2_WYMIAR` (Select List) + dynamiczna akcja *Change → Refresh* regionu.
- **Najpopularniejsze modele** – Classic Report z `pkg_analityka.f_ranking_modeli`.

## Strona 3 – Rezerwacja (gotowa)

Autoryzacja: *Must Not Be Public User*. Pola: `P3_KLIENT` (tylko pracownik),
`P3_OD`, `P3_DO`, `P3_ODDZIAL`, `P3_KATEGORIA`, `P3_KOD`, ukryte `P3_VEHICLE_ID`.
Regiony: kryteria, „Twoja kaucja” (`f_zaufanie_klienta`), „Dostępne auta”
(`TABLE(pkg_wypozyczenia.f_dostepne_auta(...))` – funkcja PIPELINED) z linkiem
`javascript:apex.page.submit({request:'REZERWUJ', set:{'P3_VEHICLE_ID':'#VEHICLE_ID#'}, showWait:true});`.
Walidacja dat, proces `Utwórz rezerwację` (request `REZERWUJ`) wywołujący
`pkg_wypozyczenia.p_utworz_rezerwacje`.

### Nowy region: Historia wypożyczeń (kursor referencyjny)

1. Prawy klik **Body** → Create Region. **Name/Title:** `Historia wypożyczeń`,
   **Type:** `Dynamic Content`.
2. **Source → PL/SQL Function Body returning a CLOB:**
   ```sql
   RETURN pkg_wypozyczenia.f_historia_html(NVL(:P3_KLIENT, :G_USER_ID));
   ```
3. **Server-side Condition → Expression (PL/SQL):**
   `:G_ROLA = 'CUSTOMER' OR :P3_KLIENT IS NOT NULL`
4. Jeśli APEX pyta o **Items to Submit**: `P3_KLIENT`.

Funkcja `f_historia_html` odczytuje w pętli kursor silnie typowany zwrócony
przez `f_historia_klienta` i składa tabelę HTML.

## Strona 4 – Wydania i zwroty (gotowa)

> **Uwaga:** procesy wydania/zwrotu muszą mieć *Execution → Point = Processing*
> (nie *Before Header*), a warunek regionu to osobne zapytanie – nie zapytanie raportu.

**Create Page → Blank Page**, numer `4`, nazwa `Wydania i zwroty`, pozycja w menu.
Autoryzacja strony: `Pracownik`.

### Region „Rezerwacja” (Static Content)

`P4_BOOKING_ID` – Select List, Label `Rezerwacja`, LOV SQL:
```sql
SELECT '#' || b.booking_id || ' – ' || u.last_name || ' ' || u.first_name
       || ' – ' || v.license_plate || ' ('
       || CASE b.booking_status WHEN 'RESERVED' THEN 'do wydania'
                               WHEN 'ACTIVE'   THEN 'do zwrotu'
                               ELSE 'zakończona' END
       || ', ' || TO_CHAR(b.start_date, 'YYYY-MM-DD')
       || ' → ' || TO_CHAR(b.planned_end_date, 'YYYY-MM-DD') || ')' AS d,
       b.booking_id AS r
  FROM bookings b
  JOIN users u    ON u.user_id    = b.customer_id
  JOIN vehicles v ON v.vehicle_id = b.vehicle_id
 WHERE b.booking_status IN ('RESERVED', 'ACTIVE')
    OR b.booking_id = :P4_BOOKING_ID
 ORDER BY b.booking_status DESC, b.start_date
```
Display Null Value: On (`- wybierz rezerwację -`), Display Extra Values: On,
**Page Action on Selection: Submit Page**.

### Region „Płatność” (Static Content, warunek: *Item is NOT NULL* `P4_BOOKING_ID`)

- `P4_METODA` – Select List, Static Values: `Karta`/`CARD`, `Gotówka`/`CASH`, `Przelew`/`TRANSFER`; Display Null Value: Off.
- `P4_KARTA` – Select List, Start New Row: Off, LOV SQL:
  ```sql
  SELECT card_type || ' ****' || card_last4
         || ' (ważna do ' || TO_CHAR(expiry_date, 'MM/YYYY') || ')' AS d,
         payment_details_id AS r
    FROM payment_details
   WHERE customer_id = (SELECT customer_id FROM bookings WHERE booking_id = :P4_BOOKING_ID)
     AND expiry_date >= TRUNC(SYSDATE)
   ORDER BY expiry_date DESC
  ```
- Dynamiczna akcja `Pokaż kartę` na `P4_METODA`: Event *Change*, Client-side Condition
  *Item = Value* `CARD`; True → *Show* `P4_KARTA`; False → *Hide* `P4_KARTA`;
  w obu *Fire on Initialization: On*.

### Region „Wydanie auta” (Classic Report, Badge List, bez paginacji)

```sql
SELECT z.zauf.wynik || '/100 (' || z.zauf.poziom || ')'   AS "Zaufanie klienta",
       NVL(TO_CHAR(z.zauf.kaucja) || ' zł', 'zablokowany') AS "Kaucja",
       NVL(TO_CHAR(z.zauf.kaucja - pkg_wypozyczenia.f_suma_wplat(b.booking_id, 'DEPOSIT')) || ' zł', '-')
                                                           AS "Do pobrania teraz"
  FROM bookings b
 CROSS JOIN LATERAL (SELECT pkg_wypozyczenia.f_zaufanie_klienta(b.customer_id) AS zauf FROM dual) z
 WHERE b.booking_id = :P4_BOOKING_ID
```
Page Items to Submit: `P4_BOOKING_ID`. Warunek *Rows returned*:
`SELECT 1 FROM bookings WHERE booking_id = :P4_BOOKING_ID AND booking_status = 'RESERVED'`.
Przycisk `WYDAJ` („Wydaj auto”, Submit Page, Hot).

### Region „Zwrot auta” (Static Content)

Warunek *Rows returned*:
`SELECT 1 FROM bookings WHERE booking_id = :P4_BOOKING_ID AND booking_status = 'ACTIVE'`.

| Pole | Typ | Ustawienia |
|---|---|---|
| `P4_PRZEBIEG` | Number Field | Label `Przebieg przy zwrocie (km)`; Default SQL: `SELECT start_mileage FROM bookings WHERE booking_id = :P4_BOOKING_ID` |
| `P4_DATA_ZWROTU` | Date Picker | Format `YYYY-MM-DD`; Default Expression: `TO_CHAR(SYSDATE, 'YYYY-MM-DD')`; Start New Row: Off |
| `P4_SZKODA_OPIS` | Text Field | Label `Opis szkody` |
| `P4_SZKODA_STOPIEN` | Select List | `Lekka`/`LOW`, `Średnia`/`MEDIUM`, `Poważna`/`HIGH`; Start New Row: Off |
| `P4_SZKODA_KOSZT` | Number Field | Label `Koszt naprawy`; Start New Row: Off |
| `P4_SZKODA_WINA` | Switch | On `Y` / Off `N`; Label `Z winy klienta`; Start New Row: Off |

Przyciski (Submit Page): `DODAJ_SZKODE` („Dodaj szkodę”), `PRZYJMIJ_ZWROT` („Przyjmij zwrot”, Hot).

### Region „Zgłoszone szkody” (Classic Report, ten sam warunek co „Zwrot auta”)

```sql
SELECT c001 AS "Opis", c002 AS "Stopień", n001 AS "Koszt naprawy",
       CASE c003 WHEN 'Y' THEN 'tak' ELSE 'nie' END AS "Z winy klienta"
  FROM apex_collections
 WHERE collection_name = 'SZKODY'
 ORDER BY seq_id
```
No Data Found: `Brak szkód – auto oddane bez uszkodzeń.`

### Region „Transakcje rezerwacji” (Classic Report, warunek *Item is NOT NULL* `P4_BOOKING_ID`)

```sql
SELECT transaction_date AS "Data", transaction_type AS "Typ",
       amount AS "Kwota", payment_method AS "Metoda"
  FROM transactions
 WHERE booking_id = :P4_BOOKING_ID
 ORDER BY transaction_id
```

### Procesy

**Pre-Rendering → Before Header:** `Przygotuj kolekcję szkód`
```sql
IF NOT apex_collection.collection_exists('SZKODY') THEN
  apex_collection.create_collection('SZKODY');
END IF;
```

**Processing** (Execute Code), w tej kolejności:

a) `Wyczyść szkody przy zmianie rezerwacji` – warunek *Request = Value* `P4_BOOKING_ID`:
```sql
apex_collection.create_or_truncate_collection('SZKODY');
```

b) `Wydaj auto` – *When Button Pressed* `WYDAJ`:
```sql
pkg_wypozyczenia.p_wydaj_auto(
  p_booking_id  => :P4_BOOKING_ID,
  p_employee_id => :G_USER_ID,
  p_metoda      => :P4_METODA,
  p_karta_id    => CASE WHEN :P4_METODA = 'CARD' THEN :P4_KARTA END);
apex_application.g_print_success_message := 'Auto wydane, kaucja pobrana.';
```

c) `Dodaj szkodę` – *When Button Pressed* `DODAJ_SZKODE`:
```sql
IF :P4_SZKODA_OPIS IS NULL OR :P4_SZKODA_STOPIEN IS NULL THEN
  raise_application_error(-20009, 'Podaj opis i stopień szkody.');
END IF;

apex_collection.add_member(
  p_collection_name => 'SZKODY',
  p_c001 => :P4_SZKODA_OPIS,
  p_c002 => :P4_SZKODA_STOPIEN,
  p_n001 => NVL(TO_NUMBER(:P4_SZKODA_KOSZT), 0),
  p_c003 => NVL(:P4_SZKODA_WINA, 'N'));

:P4_SZKODA_OPIS  := NULL;
:P4_SZKODA_KOSZT := NULL;
```

d) `Przyjmij zwrot` – *When Button Pressed* `PRZYJMIJ_ZWROT`:
```sql
DECLARE
  l_szkody  t_szkoda_tab;
  l_koszt   t_koszt;
BEGIN
  -- kolekcja APEX -> kolekcja obiektów T_SZKODA (parametr procedury pakietu)
  SELECT t_szkoda(c001, c002, n001, c003)
    BULK COLLECT INTO l_szkody
    FROM apex_collections
   WHERE collection_name = 'SZKODY'
   ORDER BY seq_id;

  pkg_wypozyczenia.p_przyjmij_zwrot(
    p_booking_id       => :P4_BOOKING_ID,
    p_przebieg_koncowy => :P4_PRZEBIEG,
    p_metoda           => :P4_METODA,
    p_karta_id         => CASE WHEN :P4_METODA = 'CARD' THEN :P4_KARTA END,
    p_szkody           => l_szkody,
    p_data_zwrotu      => TO_DATE(:P4_DATA_ZWROTU, 'YYYY-MM-DD'),
    o_koszt            => l_koszt);

  apex_collection.truncate_collection('SZKODY');
  apex_application.g_print_success_message := 'Zwrot przyjęty. ' || l_koszt.opis();
END;
```

### Test strony 4

Jako Anna (MANAGER):
1. Rezerwacja **#102** (Lewandowska) → „Wydanie auta”: kaucja **500 zł**. Karta MASTERCARD ****1934 → **Wydaj auto** → w transakcjach `DEPOSIT 500`.
2. Ponownie #102 (teraz „do zwrotu”) → przebieg +300 km → szkoda „Rysa na zderzaku”, Lekka, 200, z winy klienta → **Dodaj szkodę** → **Przyjmij zwrot**.
3. Oczekiwane transakcje: `PAYMENT` = liczba dni × stawka dzienna auta (ewentualnie z rabatem), `REFUND 300` (kaucja 500 − kara za szkodę 200).
4. Na stronie Rezerwacja wskaźnik Agnieszki spada z 73 do **63/100** (−10 za lekką szkodę z jej winy), kaucja nadal 500 zł.
5. Błędy: rezerwacja #8 (termin minął) → „Termin rezerwacji minął”; płatność kartą bez wybranej karty → komunikat o karcie.

## Strona 5 – Moje konto (klient) – gotowa

**Create Page → Blank Page**, numer `5`, nazwa `Moje konto`, pozycja w menu.
Autoryzacja strony: `Klient`. Test jako michal.kaminski@gmail.com.

### Region „Mój profil” (Classic Report, szablon Badge List, Pagination: No Pagination)

```sql
SELECT p.pr.poziom                                         AS "Poziom lojalności",
       p.pr.rabat_proc || '%'                              AS "Rabat",
       TO_CHAR(p.pr.wydano_12m, 'FM999G990') || ' zł'      AS "Wydano w 12 mies.",
       NVL(TO_CHAR(p.pr.do_nastepnego_poziomu(), 'FM999G990') || ' zł',
           'najwyższy poziom')                             AS "Do następnego poziomu",
       p.pr.liczba_wypozyczen                              AS "Wypożyczenia"
  FROM (SELECT pkg_klienci.f_profil_klienta(:G_USER_ID) AS pr FROM dual) p
```

### Region „Dane konta” (Classic Report, szablon *Value Attribute Pairs - Column*)

```sql
SELECT p.pr.imie_nazwisko                         AS "Imię i nazwisko",
       p.pr.email                                 AS "E-mail",
       p.pr.telefon                               AS "Telefon",
       TO_CHAR(p.pr.klient_od, 'YYYY-MM-DD')      AS "Klient od",
       NVL(p.pr.ulubiony_model, '-')              AS "Ulubiony model",
       p.pr.szkody_z_winy                         AS "Szkody z mojej winy"
  FROM (SELECT pkg_klienci.f_profil_klienta(:G_USER_ID) AS pr FROM dual) p
```

### Region „Moje karty” (Classic Report)

```sql
SELECT payment_details_id,
       card_type                             AS "Typ",
       '**** ' || card_last4                 AS "Numer",
       card_holder_name                      AS "Właściciel",
       TO_CHAR(expiry_date, 'MM/YYYY')       AS "Ważna do",
       CASE WHEN expiry_date < TRUNC(SYSDATE)      THEN 'wygasła'
            WHEN expiry_date < TRUNC(SYSDATE) + 60 THEN 'wygasa wkrótce'
            ELSE 'aktywna' END               AS "Status",
       'Usuń'                                AS usun
  FROM payment_details
 WHERE customer_id = :G_USER_ID
 ORDER BY expiry_date DESC
```
Kolumna `PAYMENT_DETAILS_ID`: Type **Hidden Column**. Kolumna `USUN`: Type **Link**, Heading `Akcja`,
Target → Type URL:
`javascript:apex.confirm('Usunąć tę kartę?', {request:'USUN_KARTE', set:{'P5_KARTA_ID':'#PAYMENT_DETAILS_ID#'}});`
Link Text `#USUN#`.
Ukryte pole `P5_KARTA_ID` (Hidden, Value Protected: Off) w tym regionie.

### Region „Dodaj kartę” (Static Content)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P5_NUMER` | Text Field | Label `Numer karty`; **Session State → Storage: Per Request (Memory Only)** |
| `P5_WLASCICIEL` | Text Field | Label `Imię i nazwisko na karcie`; Start New Row: Off |
| `P5_WAZNOSC` | Date Picker | Label `Ważna do`; Format Mask `YYYY-MM-DD`; Start New Row: Off |

Przycisk `DODAJ_KARTE` („Dodaj kartę”, Submit Page, Hot).

### Region „Zmiana hasła” (Static Content)

`P5_STARE_HASLO`, `P5_NOWE_HASLO`, `P5_POWTORZ_HASLO` – wszystkie typu **Password**,
Session State Storage: *Per Request (Memory Only)*. Przycisk `ZMIEN_HASLO` („Zmień hasło”, Submit Page).

### Region „Historia wypożyczeń” (Dynamic Content)

PL/SQL Function Body returning a CLOB: `RETURN pkg_wypozyczenia.f_historia_html(:G_USER_ID);`

### Walidacje (Processing → Validations)

1. `Uzupełnij dane karty` – Type *Expression* (PL/SQL):
   `:P5_NUMER IS NOT NULL AND :P5_WLASCICIEL IS NOT NULL AND :P5_WAZNOSC IS NOT NULL`;
   Error Message `Podaj numer karty, właściciela i datę ważności.`; When Button Pressed `DODAJ_KARTE`.
2. `Hasła takie same` – Type *Expression* (PL/SQL): `:P5_NOWE_HASLO = :P5_POWTORZ_HASLO`;
   Error Message `Nowe hasło i powtórzenie różnią się.`; Associated Item `P5_POWTORZ_HASLO`;
   When Button Pressed `ZMIEN_HASLO`.

### Procesy (Processing → Processes, Execution Point: **Processing**)

a) `Dodaj kartę` – When Button Pressed `DODAJ_KARTE`:
```sql
DECLARE
  l_id NUMBER;
BEGIN
  pkg_klienci.p_dodaj_karte(
    p_customer_id   => :G_USER_ID,
    p_numer_karty   => :P5_NUMER,
    p_wlasciciel    => UPPER(:P5_WLASCICIEL),
    p_data_waznosci => TO_DATE(:P5_WAZNOSC, 'YYYY-MM-DD'),
    o_karta_id      => l_id);
  apex_application.g_print_success_message := 'Karta została dodana.';
END;
```

b) `Usuń kartę` – Server-side Condition *Request = Value* `USUN_KARTE`:
```sql
pkg_klienci.p_usun_karte(p_karta_id => :P5_KARTA_ID, p_customer_id => :G_USER_ID);
apex_application.g_print_success_message := 'Karta została usunięta.';
```

c) `Zmień hasło` – When Button Pressed `ZMIEN_HASLO`:
```sql
pkg_klienci.p_zmien_haslo(
  p_email       => :APP_USER,
  p_stare_haslo => :P5_STARE_HASLO,
  p_nowe_haslo  => :P5_NOWE_HASLO);
apex_application.g_print_success_message := 'Hasło zostało zmienione.';
```

### Test strony 5 (jako Michał)

| Akcja | Oczekiwany wynik |
|---|---|
| Wejście na stronę | profil, 2 karty (VISA ****4821, MASTERCARD ****6619), historia |
| Dodaj `4111 1111 1111 1111`, MICHAL KAMINSKI, 2029-08-31 | „Karta została dodana.”, nowa VISA ****1111 |
| Dodaj ponownie ten sam numer i datę | „Ta karta jest już zapisana na koncie klienta.” |
| Dodaj `4111111111111112` | „Numer karty jest nieprawidłowy (błędna suma kontrolna).” (algorytm Luhna) |
| Dodaj ważną kartę z datą 2020-01-01 | „Karta straciła ważność.” |
| Usuń VISA ****4821 (użyta w płatnościach) | „Karta była używana w płatnościach – … nie można jej usunąć.” |
| Usuń nową VISA ****1111 | „Karta została usunięta.” |
| Zmiana hasła: złe obecne hasło | „Obecne hasło jest nieprawidłowe.” |
| Zmiana hasła: nowe `abc` | „Hasło musi mieć min. 8 znaków…” |
| Zmiana hasła: różne powtórzenie | „Nowe hasło i powtórzenie różnią się.” (walidacja APEX) |
| `Haslo123!` → `Nowe1234!` | „Hasło zostało zmienione.”; potem zmień z powrotem na `Haslo123!` |
| Wejście jako Anna (kierownik) | brak strony w menu / „Brak uprawnień do tej strony.” |

## Strona 6 – Flota i serwis (pracownik; cennik – kierownik) – gotowa

**Create Page → Blank Page**, numer `6`, nazwa `Flota i serwis`, pozycja w menu.
Autoryzacja strony: `Pracownik`.

### Region „Filtr” (Static Content)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P6_PROG` | Number Field | Label `Próg km do przeglądu`; Default `3000` |
| `P6_ODDZIAL` | Select List | Label `Oddział`; LOV `SELECT branch_name d, branch_id r FROM branches ORDER BY 1`; Display Null Value: On (`Wszystkie oddziały`); Start New Row: Off |

Dynamiczna akcja `Odśwież flotę`: Event *Change*, Items `P6_PROG,P6_ODDZIAL` →
True: *Refresh* region „Auta do przeglądu”, druga akcja *Refresh* region „Obłożenie floty”.

### Region „Auta do przeglądu” (Classic Report) – funkcja PIPELINED

```sql
SELECT nr_rejestracyjny AS "Nr rej.",
       pojazd           AS "Pojazd",
       oddzial          AS "Oddział",
       przebieg         AS "Przebieg",
       km_do_przegladu  AS "Km do przeglądu",
       CASE pilnosc WHEN 'PRZETERMINOWANY' THEN 'przeterminowany'
                    ELSE 'wkrótce' END AS "Pilność"
  FROM TABLE(pkg_flota.f_auta_do_przegladu(NVL(:P6_PROG, 3000), :P6_ODDZIAL))
 ORDER BY km_do_przegladu
```
Page Items to Submit: `P6_PROG,P6_ODDZIAL`. No Data Found: `Żadne auto nie wymaga przeglądu.`

### Region „Skieruj do serwisu” (Static Content)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P6_AUTO` | Select List | Label `Pojazd`; LOV niżej; Display Null Value: On |
| `P6_TYP` | Select List | Label `Rodzaj serwisu`; LOV `SELECT type_name d, maintenance_type_id r FROM maintenance_types ORDER BY 1`; Start New Row: Off |
| `P6_OPIS` | Text Field | Label `Opis`; Start New Row: Off |

```sql
SELECT v.license_plate || ' – ' || m.make_name || ' ' || vt.model_name
       || ' (' || CASE v.vehicle_status WHEN 'AVAILABLE'   THEN 'dostępne'
                                        WHEN 'RENTED'      THEN 'wypożyczone'
                                        WHEN 'MAINTENANCE' THEN 'w serwisie'
                                        ELSE v.vehicle_status END || ')' AS d,
       v.vehicle_id AS r
  FROM vehicles v
  JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
  JOIN makes m          ON m.make_id = vt.make_id
 WHERE v.vehicle_status <> 'RETIRED'
 ORDER BY v.license_plate
```
Przycisk `SKIERUJ` („Skieruj do serwisu”, Submit Page, Hot).

### Region „Auta w serwisie” (Classic Report)

```sql
SELECT mt.maintenance_id                         AS "Nr",
       v.license_plate                           AS "Nr rej.",
       t.type_name                               AS "Rodzaj",
       TO_CHAR(mt.start_date, 'YYYY-MM-DD')      AS "Od",
       TRUNC(SYSDATE) - mt.start_date            AS "Dni",
       mt.description                            AS "Opis"
  FROM maintenance mt
  JOIN vehicles v           ON v.vehicle_id = mt.vehicle_id
  JOIN maintenance_types t  ON t.maintenance_type_id = mt.maintenance_type_id
 WHERE mt.end_date IS NULL
 ORDER BY mt.start_date
```
No Data Found: `Brak aut w serwisie.`

### Region „Zakończ serwis” (Static Content)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P6_SERWIS_ID` | Select List | Label `Serwis`; LOV niżej; Display Null Value: On |
| `P6_KOSZT` | Number Field | Label `Koszt (zł)`; Start New Row: Off |
| `P6_UWAGI` | Text Field | Label `Uwagi`; Start New Row: Off |

```sql
SELECT '#' || mt.maintenance_id || ' – ' || v.license_plate || ' – ' || t.type_name d,
       mt.maintenance_id r
  FROM maintenance mt
  JOIN vehicles v          ON v.vehicle_id = mt.vehicle_id
  JOIN maintenance_types t ON t.maintenance_type_id = mt.maintenance_type_id
 WHERE mt.end_date IS NULL
 ORDER BY mt.maintenance_id
```
Przycisk `ZAKONCZ` („Zakończ serwis”, Submit Page).

### Region „Obłożenie floty – ostatnie 90 dni” (Classic Report)

```sql
SELECT nr_rejestracyjny AS "Nr rej.", pojazd AS "Pojazd", oddzial AS "Oddział",
       dni_wynajmu AS "Dni wynajmu", oblozenie_proc || '%' AS "Obłożenie",
       przychod AS "Przychód"
  FROM TABLE(pkg_flota.f_oblozenie_floty(TRUNC(SYSDATE) - 90, TRUNC(SYSDATE), :P6_ODDZIAL))
 ORDER BY oblozenie_proc DESC
```
Page Items to Submit: `P6_ODDZIAL`. Kolumna „Przychód”: Format Mask `999G990D00`.

### Region „Cennik” (Static Content) – **Security → Authorization Scheme: `Kierownik`**

Podregion / raport „Aktualne stawki” (Classic Report):
```sql
SELECT m.make_name || ' ' || vt.model_name AS "Model",
       vt.category                         AS "Rodzaj",
       vt.daily_rate                       AS "Stawka / dzień"
  FROM vehicle_types vt
  JOIN makes m ON m.make_id = vt.make_id
 ORDER BY vt.category, vt.daily_rate
```

| Pole | Typ | Ustawienia |
|---|---|---|
| `P6_PROCENT` | Number Field | Label `Zmiana (%)`; Help: od -50 do 300 |
| `P6_KATEGORIA` | Select List | Static `Osobowe;CAR,Dostawcze;TRUCK`; Display Null Value: On (`Wszystkie`); Start New Row: Off |

Przycisk `ZMIEN_CENNIK` („Zmień cennik”, Submit Page), Authorization Scheme `Kierownik`.

Raport „Odrzucone zmiany cennika” (Classic Report, ten sam region):
```sql
SELECT TO_CHAR(log_date, 'YYYY-MM-DD HH24:MI') AS "Kiedy",
       error_message                           AS "Powód"
  FROM error_log
 WHERE source_name = 'PKG_FLOTA.P_ZMIEN_CENNIK'
 ORDER BY log_id DESC
 FETCH FIRST 5 ROWS ONLY
```

### Walidacje (When Button Pressed)

| Nazwa | Typ | Przycisk | Komunikat |
|---|---|---|---|
| `Wybierz auto i rodzaj` | Expression: `:P6_AUTO IS NOT NULL AND :P6_TYP IS NOT NULL` | `SKIERUJ` | `Wybierz pojazd i rodzaj serwisu.` |
| `Wybierz serwis` | Item is NOT NULL `P6_SERWIS_ID` | `ZAKONCZ` | `Wybierz serwis do zakończenia.` |
| `Podaj procent` | Item is NOT NULL `P6_PROCENT` | `ZMIEN_CENNIK` | `Podaj procent zmiany.` |

### Procesy (Execution Point: **Processing**)

a) `Skieruj do serwisu` – When Button Pressed `SKIERUJ`:
```sql
DECLARE
  l_id NUMBER;
BEGIN
  pkg_flota.p_skieruj_do_serwisu(
    p_vehicle_id     => :P6_AUTO,
    p_typ_id         => :P6_TYP,
    p_employee_id    => :G_USER_ID,
    p_opis           => :P6_OPIS,
    o_maintenance_id => l_id);
  apex_application.g_print_success_message := 'Auto skierowane do serwisu (zlecenie nr ' || l_id || ').';
END;
```

b) `Zakończ serwis` – When Button Pressed `ZAKONCZ`:
```sql
pkg_flota.p_zakoncz_serwis(
  p_maintenance_id => :P6_SERWIS_ID,
  p_koszt          => :P6_KOSZT,
  p_uwagi          => :P6_UWAGI);
apex_application.g_print_success_message := 'Serwis zakończony, auto jest znowu dostępne.';
```

c) `Zmień cennik` – When Button Pressed `ZMIEN_CENNIK`:
```sql
DECLARE
  l_zmienione PLS_INTEGER;
  l_odrzucone PLS_INTEGER;
BEGIN
  pkg_flota.p_zmien_cennik(
    p_procent   => :P6_PROCENT,
    p_kategoria => :P6_KATEGORIA,
    o_zmienione => l_zmienione,
    o_odrzucone => l_odrzucone);
  apex_application.g_print_success_message :=
    'Zmieniono stawek: ' || l_zmienione || ', odrzucono: ' || l_odrzucone
    || CASE WHEN l_odrzucone > 0 THEN ' (poza widełkami 50–1000 zł – patrz tabela poniżej).' END;
END;
```

### Test strony 6 (jako Anna)

| Akcja | Oczekiwany wynik |
|---|---|
| Wejście, próg 3000 | lista aut do przeglądu od najbardziej przeterminowanego (RZ 9012C) |
| Zmiana oddziału na Warszawa Mokotów | lista i obłożenie tylko dla Warszawy (bez przeładowania strony) |
| Zakończ serwis #4 (KR 77RAV), koszt 1150 | „Serwis zakończony…”, KR 77RAV znika z „Auta w serwisie” |
| Ponowne zakończenie tego samego (jeśli zostanie na liście) | „Serwis nr 4 został już zakończony…” |
| Skieruj KR 4T3SL (Tesla) – Przegląd okresowy | „Auto skierowane do serwisu (zlecenie nr 1xx)” |
| Skieruj ponownie KR 4T3SL | „Pojazd KR 4T3SL jest już w serwisie.” |
| Skieruj RZ 5678B (wypożyczone) | „…ma status RENTED – do serwisu można skierować tylko auto dostępne.” |
| Cennik: -60% | „Zmiana cennika musi wynosić od -50% do +300%…” (błąd -20012) |
| Cennik: +250%, Osobowe | „Zmieniono stawek: 5, odrzucono: 1”; w tabeli odrzuconych Tesla Model 3 299 → 1046.5 |

Po teście cennika przywróć stawki w SQL Commands (jedno polecenie):
```sql
UPDATE vehicle_types SET daily_rate = CASE vehicle_type_id
  WHEN 1 THEN 159 WHEN 2 THEN 179 WHEN 3 THEN 149 WHEN 4 THEN 299
  WHEN 5 THEN 249 WHEN 6 THEN 279 WHEN 7 THEN 259 WHEN 8 THEN 219 END
```
i zakończ serwis Tesli na stronie 6 (żeby była dostępna do rezerwacji).

## Strona 6 – uzupełnienie (pełne pokrycie PKG_FLOTA)

Najpierw w SQL Scripts wgraj i uruchom **`12_apex_pomocnicze.sql`** (funkcja `f_dbms_output_html`).

### Region „Pojazdy” (Classic Report) – F1 `f_km_do_przegladu`, F5 `f_koszt_serwisu`
```sql
SELECT v.license_plate                                AS "Nr rej.",
       m.make_name || ' ' || vt.model_name            AS "Pojazd",
       b.branch_name                                  AS "Oddział",
       CASE v.vehicle_status WHEN 'AVAILABLE'   THEN 'dostępne'
                             WHEN 'RENTED'      THEN 'wypożyczone'
                             WHEN 'MAINTENANCE' THEN 'w serwisie' END AS "Status",
       v.mileage                                      AS "Przebieg",
       pkg_flota.f_km_do_przegladu(v.vehicle_id)      AS "Km do przeglądu",
       pkg_flota.f_koszt_serwisu(v.vehicle_id)        AS "Koszt serwisu (zł)"
  FROM vehicles v
  JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
  JOIN makes m          ON m.make_id = vt.make_id
  JOIN branches b       ON b.branch_id = v.branch_id
 WHERE v.vehicle_status <> 'RETIRED'
   AND (:P6_ODDZIAL IS NULL OR v.branch_id = :P6_ODDZIAL)
 ORDER BY b.branch_name, v.license_plate
```
Page Items to Submit: `P6_ODDZIAL`. Dodaj ten region do dynamicznej akcji „Odśwież flotę” (kolejna akcja *Refresh*).

### Region „Dodaj pojazd” (Static Content) – P4 `p_dodaj_pojazd`

| Pole | Typ | Ustawienia |
|---|---|---|
| `P6_NOWY_ODDZIAL` | Select List | Label `Oddział`; LOV `SELECT branch_name d, branch_id r FROM branches ORDER BY 1` |
| `P6_NOWY_TYP` | Select List | Label `Model`; LOV niżej; Start New Row: Off |
| `P6_NR_REJ` | Text Field | Label `Nr rejestracyjny`; Start New Row: Off |
| `P6_VIN` | Text Field | Label `VIN (17 znaków)` |
| `P6_KOLOR` | Text Field | Label `Kolor`; Start New Row: Off |
| `P6_PRZEBIEG` | Number Field | Label `Przebieg`; Default `0`; Start New Row: Off |

```sql
SELECT m.make_name || ' ' || vt.model_name || ' ' || vt.production_year
       || ' (' || vt.daily_rate || ' zł/dzień)' d,
       vt.vehicle_type_id r
  FROM vehicle_types vt JOIN makes m ON m.make_id = vt.make_id
 ORDER BY 1
```
Przycisk `DODAJ_POJAZD` („Dodaj pojazd”, Submit Page).

### Region „Przenieś / wycofaj pojazd” (Static Content) – P3 `p_przenies_auto`, P5 `p_wycofaj_pojazd`

| Pole | Typ | Ustawienia |
|---|---|---|
| `P6_POJAZD` | Select List | Label `Pojazd`; ten sam LOV co `P6_AUTO`; Display Null Value: On |
| `P6_ODDZIAL_DOCELOWY` | Select List | Label `Oddział docelowy`; LOV oddziałów; Display Null Value: On; Start New Row: Off |

Przyciski:
- `PRZENIES` („Przenieś do oddziału”, Submit Page),
- `WYCOFAJ` („Wycofaj z floty”) – Behavior → Action **Redirect to URL**, Target URL:
  `javascript:apex.confirm('Na pewno wycofać pojazd z floty?', 'WYCOFAJ');`

### Region „Raport oddziału od początku roku” (Classic Report, szablon Value Attribute Pairs - Column) – F3 `f_raport_oddzialu`
```sql
SELECT r.rap.oddzial                    AS "Oddział",
       r.rap.liczba_wypozyczen          AS "Wypożyczenia",
       r.rap.przychod_najem             AS "Przychód z najmu",
       r.rap.oplaty_szkody              AS "Opłaty za szkody",
       r.rap.kaucje_pobrane             AS "Kaucje pobrane",
       r.rap.zwroty                     AS "Zwroty kaucji",
       r.rap.koszt_serwisu              AS "Koszt serwisu",
       r.rap.saldo()                    AS "Saldo",
       r.rap.srednia_na_wypozyczenie()  AS "Średnio na wypożyczenie"
  FROM (SELECT pkg_flota.f_raport_oddzialu(:P6_ODDZIAL, TRUNC(SYSDATE, 'YYYY'), TRUNC(SYSDATE)) AS rap
          FROM dual) r
```
Page Items to Submit: `P6_ODDZIAL`. Server-side Condition: *Item is NOT NULL* `P6_ODDZIAL`
(raport pokazuje się po wybraniu oddziału w filtrze – strona musi się wtedy przeładować,
więc w `P6_ODDZIAL` ustaw **Page Action on Selection: Submit Page**; dynamiczna akcja
może zostać – nadal odświeża listę po zmianie progu km).

### Region „Raport floty (tekst)” (Dynamic Content, szablon Collapsible) – P6 `p_drukuj_raport_floty`
PL/SQL Function Body returning a CLOB:
```sql
DBMS_OUTPUT.ENABLE(NULL);
pkg_flota.p_drukuj_raport_floty(TRUNC(SYSDATE, 'YYYY'), TRUNC(SYSDATE));
RETURN f_dbms_output_html;
```

### Walidacje i procesy (Processing)

Walidacje (When Button Pressed):
- `Dane pojazdu` – Expression `:P6_NOWY_ODDZIAL IS NOT NULL AND :P6_NOWY_TYP IS NOT NULL`, przycisk `DODAJ_POJAZD`, komunikat `Wybierz oddział i model.`
- `Wybierz pojazd` – Expression `:P6_POJAZD IS NOT NULL`, Server-side Condition *Request is contained in Value* `PRZENIES,WYCOFAJ`, komunikat `Wybierz pojazd.`

Procesy:

a) `Dodaj pojazd` – When Button Pressed `DODAJ_POJAZD`:
```sql
DECLARE
  l_id NUMBER;
BEGIN
  pkg_flota.p_dodaj_pojazd(
    p_branch_id       => :P6_NOWY_ODDZIAL,
    p_vehicle_type_id => :P6_NOWY_TYP,
    p_nr_rej          => :P6_NR_REJ,
    p_vin             => :P6_VIN,
    p_kolor           => :P6_KOLOR,
    p_przebieg        => NVL(:P6_PRZEBIEG, 0),
    o_vehicle_id      => l_id);
  apex_application.g_print_success_message := 'Dodano pojazd (ID ' || l_id || ').';
END;
```

b) `Przenieś pojazd` – When Button Pressed `PRZENIES`:
```sql
pkg_flota.p_przenies_auto(p_vehicle_id => :P6_POJAZD, p_branch_docelowy => :P6_ODDZIAL_DOCELOWY);
apex_application.g_print_success_message := 'Pojazd przeniesiony.';
```

c) `Wycofaj pojazd` – Server-side Condition *Request = Value* `WYCOFAJ`:
```sql
pkg_flota.p_wycofaj_pojazd(p_vehicle_id => :P6_POJAZD);
:P6_POJAZD := NULL;   -- wycofane auto znika z listy wyboru
apex_application.g_print_success_message := 'Pojazd wycofany z floty.';
```

### Test uzupełnienia

| Akcja | Oczekiwany wynik |
|---|---|
| Region „Pojazdy” | km do przeglądu jak w liście przeglądów; koszt serwisu np. WA 3REN7 = 850, RZ 1234A = 400 |
| Dodaj: Rzeszów Centrum, Golf, `RZ 777TE`, VIN `WVWZZZ1KZAW000777`, Biały, 100 | „Dodano pojazd (ID 1xx)” |
| Dodaj ponownie ten sam numer/VIN | „Pojazd o numerze RZ 777TE lub VIN … już istnieje w bazie.” |
| Dodaj z VIN `ABC` | „VIN musi mieć 17 znaków (cyfry i litery bez I, O, Q).” |
| Przenieś RZ 777TE → Kraków Lotnisko | „Pojazd przeniesiony.” |
| Przenieś RZ 777TE → Kraków Lotnisko ponownie | „Pojazd RZ 777TE już jest w tym oddziale.” |
| Przenieś RZ 5678B (wypożyczone) | „…przenieść można tylko auto dostępne.” |
| Wycofaj RZ 777TE (potwierdź) | „Pojazd wycofany z floty.”, auto znika z list |
| Wycofaj RZ 5678B | „Nie można wycofać pojazdu RZ 5678B (status: RENTED).” |
| Filtr: Rzeszów Centrum | pojawia się raport oddziału z saldem i średnią |
| Rozwiń „Raport floty (tekst)” | tekstowy raport wszystkich oddziałów (z DBMS_OUTPUT) |


## Strona 7 – Klienci i rezerwacje (pracownik)

Wymaga ponownego uruchomienia **`12_apex_pomocnicze.sql`** (doszła funkcja `f_rezerwacje_html`).

**Create Page → Blank Page**, numer `7`, nazwa `Klienci`, pozycja w menu. Autoryzacja: `Pracownik`.

### Region „Rezerwacje” (Dynamic Content) – F9 `f_rezerwacje` (SYS_REFCURSOR + dynamiczny SQL)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P7_STATUS` | Select List | Static `Zarezerwowane;RESERVED,W trakcie;ACTIVE,Zakończone;COMPLETED,Anulowane;CANCELLED`; Display Null Value: On (`Wszystkie`); **Page Action on Selection: Submit Page** |
| `P7_SORT` | Select List | Static `Wg daty;DATA,Wg klienta;KLIENT,Wg kosztu;KOSZT`; Display Null Value: Off; Start New Row: Off; **Page Action on Selection: Submit Page** |

PL/SQL Function Body returning a CLOB:
```sql
RETURN f_rezerwacje_html(:P7_STATUS, NVL(:P7_SORT, 'DATA'));
```

### Region „Anuluj rezerwację” (Static Content) – P2 `p_anuluj_rezerwacje`

`P7_REZ` – Select List, LOV:
```sql
SELECT '#' || b.booking_id || ' – ' || u.last_name || ' ' || u.first_name
       || ' – ' || v.license_plate || ' (' || TO_CHAR(b.start_date, 'YYYY-MM-DD') || ')' d,
       b.booking_id r
  FROM bookings b
  JOIN users u    ON u.user_id = b.customer_id
  JOIN vehicles v ON v.vehicle_id = b.vehicle_id
 WHERE b.booking_status = 'RESERVED'
 ORDER BY b.start_date
```
Display Null Value: On. Przycisk `ANULUJ` („Anuluj rezerwację”) – Action **Redirect to URL**:
`javascript:apex.confirm('Anulować wybraną rezerwację?', 'ANULUJ');`

### Region „Kalkulator wynajmu” (Static Content) – F1 `f_czy_dostepne`, F2 `f_oblicz_koszt`

| Pole | Typ | Ustawienia |
|---|---|---|
| `P7_K_AUTO` | Select List | LOV jak `P6_AUTO` na stronie 6 |
| `P7_K_OD` | Date Picker | Format `YYYY-MM-DD`; Start New Row: Off |
| `P7_K_DO` | Date Picker | Format `YYYY-MM-DD`; Start New Row: Off |
| `P7_K_KOD` | Text Field | Label `Kod rabatowy`; Start New Row: Off |

Przycisk `OBLICZ` („Oblicz”, Submit Page).

Podregion „Wynik” (Classic Report, szablon Value Attribute Pairs - Column),
Server-side Condition: *Expression* `:P7_K_AUTO IS NOT NULL AND :P7_K_OD IS NOT NULL AND :P7_K_DO IS NOT NULL`
(nie „Request = OBLICZ” – po przesłaniu strona ładuje się od nowa i REQUEST jest pusty):
```sql
SELECT CASE pkg_wypozyczenia.f_czy_dostepne(:P7_K_AUTO,
                TO_DATE(:P7_K_OD, 'YYYY-MM-DD'), TO_DATE(:P7_K_DO, 'YYYY-MM-DD'))
         WHEN 1 THEN 'tak' ELSE 'NIE – auto zajęte lub niedostępne' END AS "Dostępne w terminie",
       k.ko.liczba_dni      AS "Dni",
       k.ko.stawka_dzienna  AS "Stawka",
       k.ko.kwota_bazowa    AS "Kwota bazowa",
       k.ko.rabat_proc      AS "Rabat (%)",
       k.ko.kwota_rabatu    AS "Kwota rabatu",
       k.ko.suma            AS "Do zapłaty",
       k.ko.opis()          AS "Opis"
  FROM (SELECT pkg_wypozyczenia.f_oblicz_koszt(:P7_K_AUTO,
                 TO_DATE(:P7_K_OD, 'YYYY-MM-DD'), TO_DATE(:P7_K_DO, 'YYYY-MM-DD'),
                 :P7_K_KOD) AS ko
          FROM dual) k
```

### Region „Klienci” (Classic Report) – PKG_KLIENCI F4, F5; PKG_WYPOZYCZENIA F4
```sql
SELECT u.last_name || ' ' || u.first_name                          AS "Klient",
       u.email                                                     AS "E-mail",
       pkg_klienci.f_poziom_lojalnosci(c.user_id)                  AS "Poziom",
       pkg_klienci.f_rabat_lojalnosciowy(c.user_id) || '%'         AS "Rabat",
       CASE pkg_wypozyczenia.f_czy_klient_uprawniony(c.user_id)
         WHEN 1 THEN 'tak' ELSE 'nie' END                          AS "Może wypożyczać"
  FROM customers c
  JOIN users u ON u.user_id = c.user_id
 ORDER BY u.last_name, u.first_name
```

### Region „Karty wygasające” (Classic Report) – F7 `f_karty_wygasajace`
`P7_DNI` – Number Field, Label `W ciągu dni`, Default `365`, Page Action… (Number Field nie ma –
dodaj przycisk `POKAZ_KARTY` „Pokaż”, Submit Page).
```sql
SELECT klient AS "Klient", email AS "E-mail", typ_karty AS "Typ",
       '**** ' || ostatnie_cyfry AS "Numer",
       TO_CHAR(data_waznosci, 'MM/YYYY') AS "Ważna do",
       CASE WHEN dni_do_wygasniecia < 0 THEN 'wygasła'
            ELSE dni_do_wygasniecia || ' dni' END AS "Pozostało"
  FROM TABLE(pkg_klienci.f_karty_wygasajace(NVL(:P7_DNI, 365)))
 ORDER BY dni_do_wygasniecia
```
No Data Found: `Brak kart wygasających w tym okresie.`

### Region „Rejestracja klienta” (Static Content) – P1 `p_zarejestruj_klienta`

Pola (Text Field, chyba że napisano inaczej): `P7_IMIE`, `P7_NAZWISKO`, `P7_EMAIL`, `P7_TELEFON`,
`P7_ULICA`, `P7_MIASTO`, `P7_WOJ`, `P7_KOD_POCZT`, `P7_DATA_UR` (Date Picker `YYYY-MM-DD`),
`P7_PRAWO_JAZDY`, `P7_DATA_PJ` (Date Picker `YYYY-MM-DD`), `P7_HASLO` (Password,
Storage: Per Request). Ustaw po 3 pola w wierszu (Start New Row: Off).
Przycisk `ZAREJESTRUJ` („Zarejestruj klienta”, Submit Page).

### Region „Konto klienta” (Static Content) – P2 `p_ustaw_haslo`, P6 `p_anonimizuj_klienta`, P6 `p_drukuj_historie_klienta`

| Pole | Typ | Ustawienia |
|---|---|---|
| `P7_KLIENT` | Select List | LOV jak `P3_KLIENT` (klienci); Display Null Value: On; **Page Action on Selection: Submit Page** |
| `P7_NOWE_HASLO` | Password | Label `Nowe hasło`; Storage: Per Request; Start New Row: Off |

Przyciski:
- `USTAW_HASLO` („Ustaw nowe hasło”, Submit Page),
- `ANONIMIZUJ` („Anonimizuj klienta (RODO)”) – Action Redirect to URL:
  `javascript:apex.confirm('Dane klienta zostaną nieodwracalnie usunięte. Kontynuować?', 'ANONIMIZUJ');`

Podregion „Historia klienta (raport tekstowy)” (Dynamic Content), Server-side Condition *Item is NOT NULL* `P7_KLIENT`:
```sql
DBMS_OUTPUT.ENABLE(NULL);
pkg_wypozyczenia.p_drukuj_historie_klienta(:P7_KLIENT);
RETURN f_dbms_output_html;
```

### Walidacje (When Button Pressed / Request)

| Nazwa | Warunek | Kiedy | Komunikat |
|---|---|---|---|
| Wybierz rezerwację | Item is NOT NULL `P7_REZ` | Request = `ANULUJ` | `Wybierz rezerwację do anulowania.` |
| Dane kalkulatora | Expression `:P7_K_AUTO IS NOT NULL AND :P7_K_OD IS NOT NULL AND :P7_K_DO IS NOT NULL` | przycisk `OBLICZ` | `Wybierz auto i daty.` |
| Wybierz klienta | Item is NOT NULL `P7_KLIENT` | Request is contained in `USTAW_HASLO,ANONIMIZUJ` | `Wybierz klienta.` |

### Procesy (Processing)

a) `Anuluj rezerwację` – Request = Value `ANULUJ`:
```sql
pkg_wypozyczenia.p_anuluj_rezerwacje(p_booking_id => :P7_REZ);
:P7_REZ := NULL;
apex_application.g_print_success_message := 'Rezerwacja anulowana (wpłacona kaucja zwrócona).';
```

b) `Zarejestruj klienta` – przycisk `ZAREJESTRUJ`:
```sql
DECLARE
  l_id NUMBER;
BEGIN
  pkg_klienci.p_zarejestruj_klienta(
    p_imie             => :P7_IMIE,
    p_nazwisko         => :P7_NAZWISKO,
    p_ulica            => :P7_ULICA,
    p_miasto           => :P7_MIASTO,
    p_wojewodztwo      => :P7_WOJ,
    p_kod_pocztowy     => :P7_KOD_POCZT,
    p_data_urodzenia   => TO_DATE(:P7_DATA_UR, 'YYYY-MM-DD'),
    p_email            => :P7_EMAIL,
    p_telefon          => :P7_TELEFON,
    p_haslo            => :P7_HASLO,
    p_nr_prawa_jazdy   => :P7_PRAWO_JAZDY,
    p_data_prawa_jazdy => TO_DATE(:P7_DATA_PJ, 'YYYY-MM-DD'),
    o_user_id          => l_id);
  apex_application.g_print_success_message := 'Zarejestrowano klienta (ID ' || l_id || ').';
END;
```

c) `Ustaw hasło` – przycisk `USTAW_HASLO`:
```sql
pkg_klienci.p_ustaw_haslo(p_user_id => :P7_KLIENT, p_nowe_haslo => :P7_NOWE_HASLO);
apex_application.g_print_success_message := 'Hasło klienta zostało ustawione.';
```

d) `Anonimizuj klienta` – Request = Value `ANONIMIZUJ`:
```sql
pkg_klienci.p_anonimizuj_klienta(p_customer_id => :P7_KLIENT);
apex_application.g_print_success_message := 'Dane klienta zostały zanonimizowane.';
```

### Test strony 7 (jako Anna)

| Akcja | Oczekiwany wynik |
|---|---|
| Rezerwacje: status Wszystkie, sort. Wg kosztu | tabela z kursora, najdroższe na górze |
| Status: Zakończone | tylko zakończone; licznik „Liczba rezerwacji: …” |
| Anuluj #8 (Kozłowski) | „Rezerwacja anulowana…”, #8 znika z listy |
| Kalkulator: RZ 1234A, 2026-12-20 → 2026-12-23 | dostępne: tak, 3 dni × 159 = 477 |
| Kalkulator z kodem `LATO26` | błąd z pakietu o nieważnym kodzie (-20003) |
| Kalkulator: RZ 5678B (wypożyczone), dziś → +2 dni | „NIE – auto zajęte…” |
| Rejestracja: Jan Testowy, jan.testowy@test.pl, 600123456, ul. Prosta 1, Rzeszów, podkarpackie, 35-001, 1995-05-05, PL-12345/15, 2015-06-01, hasło `Testowe123` | „Zarejestrowano klienta (ID 1xx)” |
| To samo jeszcze raz | „Konto z adresem jan.testowy@test.pl już istnieje.” |
| Kod pocztowy `35001` | „Kod pocztowy musi mieć format 00-000.” |
| Data urodzenia 2010-01-01 | „Rejestracja możliwa od 18. roku życia.” |
| Konto klienta: Jan Testowy, nowe hasło `Nowe1234` | „Hasło klienta zostało ustawione.” (logowanie jako jan.testowy działa) |
| Konto klienta: Joanna Dąbrowska → Anonimizuj | „Klient ma … aktywnych lub przyszłych rezerwacji – anonimizacja niemożliwa.” |
| Konto klienta: Jan Testowy → Anonimizuj | „Dane klienta zostały zanonimizowane.”, na liście „Anonim Klient #1xx” |
| Konto klienta: wybór Agnieszki | raport tekstowy jej historii (DBMS_OUTPUT) |
| Karty wygasające (365 dni) | karty ważne do 2027 r. (np. Joanna VISA ****3047 06/2027) |

## Strona 8 – Raporty (kierownik) – pełne pokrycie PKG_ANALITYKA

**Create Page → Blank Page**, numer `8`, nazwa `Raporty`, pozycja w menu. Autoryzacja: `Kierownik`.

### Region „Parametry” (Static Content)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P8_OD` | Date Picker | Label `Od`; Format `YYYY-MM-DD`; Default (Static) `2026-07-01` |
| `P8_DO` | Date Picker | Label `Do`; Format `YYYY-MM-DD`; Default (Static) `2026-10-31`; Start New Row: Off |
| `P8_TOP` | Number Field | Label `Ilu klientów`; Default `5`; Start New Row: Off |
| `P8_POMIN` | Switch | Label `Pomiń oddziały bez przychodu`; On `Y` / Off `N`; Start New Row: Off |
| `P8_ROK` | Number Field | Label `Rok raportu miesięcznego`; Default `2026` |
| `P8_MIESIAC` | Select List | Label `Miesiąc`; Static `Styczeń;1,Luty;2,Marzec;3,Kwiecień;4,Maj;5,Czerwiec;6,Lipiec;7,Sierpień;8,Wrzesień;9,Październik;10,Listopad;11,Grudzień;12`; Default `8`; Start New Row: Off |
| `P8_DNI` | Number Field | Label `Dni postoju (anomalie)`; Default `60`; Start New Row: Off |

Przycisk `POKAZ` („Pokaż raporty”, Submit Page, Hot). Nie potrzebuje procesu – raporty czytają pola z sesji.

### Region „Najlepsi klienci” (Classic Report) – F2 `f_top_klienci`
```sql
SELECT pozycja AS "Miejsce", klient AS "Klient", liczba_wypozyczen AS "Wypożyczenia",
       wydano AS "Wydano", srednia_wartosc AS "Średnio", poziom AS "Poziom"
  FROM TABLE(pkg_analityka.f_top_klienci(NVL(:P8_TOP, 5),
               TO_DATE(:P8_OD, 'YYYY-MM-DD'), TO_DATE(:P8_DO, 'YYYY-MM-DD')))
```

### Region „Przychód wg oddziałów” (Chart, Attributes → Type: Bar) – F6 `f_przychod_oddzialow` (PIPELINED, tablica INDEX BY VARCHAR2)
Seria – SQL Query:
```sql
SELECT etykieta, wartosc
  FROM TABLE(pkg_analityka.f_przychod_oddzialow(
               TO_DATE(:P8_OD, 'YYYY-MM-DD'), TO_DATE(:P8_DO, 'YYYY-MM-DD'),
               NVL(:P8_POMIN, 'N')))
```
Label: `ETYKIETA`, Value: `WARTOSC`. Start New Row: Off (obok tabeli klientów).

### Region „Porównanie oddziałów” (Dynamic Content) – P2 `p_porownaj_oddzialy`
```sql
DBMS_OUTPUT.ENABLE(NULL);
pkg_analityka.p_porownaj_oddzialy(TO_DATE(:P8_OD, 'YYYY-MM-DD'), TO_DATE(:P8_DO, 'YYYY-MM-DD'));
RETURN f_dbms_output_html;
```

### Region „Raport miesięczny” (Dynamic Content) – P1 `p_raport_miesieczny`
```sql
DBMS_OUTPUT.ENABLE(NULL);
pkg_analityka.p_raport_miesieczny(NVL(:P8_ROK, 2026), NVL(:P8_MIESIAC, 8));
RETURN f_dbms_output_html;
```
Start New Row: Off (obok porównania).

### Region „Wykrywanie anomalii” (Dynamic Content) – P4 `p_wykryj_anomalie` (parametr OUT)
```sql
DECLARE
  l_liczba PLS_INTEGER;
BEGIN
  DBMS_OUTPUT.ENABLE(NULL);
  pkg_analityka.p_wykryj_anomalie(NVL(:P8_DNI, 60), l_liczba);
  RETURN '<p><strong>Liczba alertów: ' || l_liczba || '</strong></p>' || f_dbms_output_html;
END;
```

### Region „Eksport JSON” (Dynamic Content, szablon Collapsible) – P3 `p_raport_json` (OUT CLOB)
```sql
DECLARE
  l_json    CLOB;
  l_ladny   CLOB;
BEGIN
  pkg_analityka.p_raport_json(TO_DATE(:P8_OD, 'YYYY-MM-DD'), TO_DATE(:P8_DO, 'YYYY-MM-DD'), l_json);
  SELECT JSON_SERIALIZE(l_json RETURNING CLOB PRETTY) INTO l_ladny FROM dual;
  RETURN '<pre style="white-space:pre-wrap;font-size:12px">'
         || REPLACE(l_ladny, '<', CHR(38) || 'lt;') || '</pre>';
END;
```

### Test strony 8 (jako Anna, domyślne parametry 2026-07-01 – 2026-10-31)

| Region | Oczekiwany wynik |
|---|---|
| Najlepsi klienci | ranking klientów z wydatkami i poziomem lojalności |
| Przychód wg oddziałów | 3 słupki (Kraków Lotnisko najwyższy) |
| Porównanie oddziałów | 1. Kraków Lotnisko 4116.40 (73.8%), 2. Rzeszów Centrum 736.00 (13.2%), … |
| Raport miesięczny (2026, sierpień) | przychód 1373.00 zł, poprzedni 2310.40 zł, zmiana -40.6% |
| Anomalie (60 dni) | liczba alertów + lista (np. Michał Kamiński: szkoda 1200 zł, auta stojące bez wynajmu) |
| Eksport JSON | sformatowany JSON z tablicami top_modele, top_klienci, … |
| Od = 2026-10-31, Do = 2026-07-01 | w regionach błąd z pakietu o nieprawidłowym okresie (-20002) |
| Miesiąc 13 lub TOP 0 | błąd -20030 z polskim komunikatem |


## Pokrycie pakietów w APEX (stan 12.12.2026)

Wszystkie 50 podprogramów 4 pakietów jest wywoływanych z aplikacji. Dwie funkcje zwracające
kursor referencyjny są wywoływane pośrednio, bo APEX nie przyjmuje kursora jako źródła raportu:

| Funkcja | Wywołana przez | Strona |
|---|---|---|
| `pkg_wypozyczenia.f_historia_klienta` (REF CURSOR silnie typowany) | `pkg_wypozyczenia.f_historia_html` | 3, 5 |
| `pkg_wypozyczenia.f_rezerwacje` (SYS_REFCURSOR, dynamiczny SQL) | `f_rezerwacje_html` (skrypt 12) | 7 |
