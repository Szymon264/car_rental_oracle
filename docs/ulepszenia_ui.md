# Ulepszenia interfejsu APEX – instrukcja wdrożenia

Cztery ulepszenia: **mapa oddziałów**, **harmonogram floty**, **dokumenty do druku (PDF)**
i **nowy wygląd**. Wszystko działa na darmowym apex.oracle.com, bez płatnych wtyczek
i bez serwera druku.

Zasady jak dotąd: skrypty w SQL Scripts z kodowaniem **UTF-8**, procesy w **Processing**
(nie w Before Header), warunki regionów jako osobne wyrażenia, a nie zapytania raportu.

---

## Krok 1. Skrypt `13_ulepszenia_ui.sql`

SQL Workshop → SQL Scripts → Upload (UTF-8) → Run. Wynik: 0 błędów.

Co tworzy (nic nie usuwa i nie zmienia pakietów, można uruchamiać wielokrotnie):

| Obiekt | Do czego |
|---|---|
| `BRANCHES.LATITUDE`, `BRANCHES.LONGITUDE` | współrzędne 3 oddziałów (nowe kolumny dopuszczające NULL) |
| widok `V_MAPA_ODDZIALOW` | pinezki na mapie + liczba aut dostępnych / wypożyczonych / w serwisie |
| widok `V_HARMONOGRAM` | rezerwacje i serwisy jako zdarzenia (kalendarz APEX) |
| funkcja `F_PIGULKA` | kolorowa „pigułka” statusu w raportach |
| funkcja `F_HARMONOGRAM_HTML` | oś czasu floty (wykres Gantta) |
| funkcja `F_DOKUMENT_HTML` | potwierdzenie rezerwacji / protokół wydania / protokół zwrotu |

Kontrola w SQL Commands (jedno polecenie naraz):
```sql
SELECT branch_name, latitude, longitude, aut_dostepnych, aut_wypozyczonych, aut_w_serwisie
  FROM v_mapa_oddzialow
```
Powinny być 3 wiersze ze współrzędnymi.
```sql
SELECT object_name FROM user_objects WHERE status <> 'VALID'
```
Wynik pusty.

> Uwaga: skrypt 01 tworzy tabele od zera. Jeśli kiedyś uruchomisz go ponownie,
> uruchom potem jeszcze raz 02 → 04 → 06 → 08 → 10 → 12 → 13.

---

## Krok 2. Wygląd: Theme Roller i własny CSS

### 2.1 Paleta

| Rola | Kolor | HEX |
|---|---|---|
| Nagłówek i menu boczne | ciemny granat | `#1E2A3A` |
| Zaznaczona pozycja menu / najechanie | granat jaśniejszy | `#2C3E55` |
| Tło strony | szaro-błękitne | `#EEF2F7` |
| Tło regionów | biel | `#FFFFFF` |
| Akcent główny (przyciski Hot, wyróżnienia) | bursztyn | `#F2A93B` |
| Tekst | antracyt | `#1F2933` |
| Dostępne / w trakcie | szmaragd | `#10B981` |
| Wypożyczone / zarezerwowane | niebieski | `#3B82F6` |
| Serwis | pomarańcz | `#F59E0B` |
| Anulowane / serwis w toku | czerwony | `#EF4444` |

### 2.2 Theme Roller

1. Uruchom aplikację → na dolnym pasku programisty **Customize → Theme Roller**.
2. Na górze wybierz styl bazowy **Vita** (jeśli jest **Vita - Slate**, możesz od niego zacząć).
3. Ustaw kolory (nazwy pól mogą się nieco różnić między wersjami APEX – szukaj najbliższej):

| Sekcja Theme Roller | Pole | Wartość |
|---|---|---|
| Global Colors | Header Accent / Header Background | `#1E2A3A` |
| Global Colors | Body Accent / Primary Accent | `#F2A93B` |
| Navigation | Background / Navigation Background | `#1E2A3A` |
| Navigation | Selected / Accent | `#2C3E55` |
| Body | Body Background | `#EEF2F7` |
| Regions | Region Background | `#FFFFFF` |
| Buttons (Hot) | Background | `#F2A93B`, tekst `#1E2A3A` |

4. Rozwiń sekcję **Custom CSS** i wklej cały kod z punktu 2.3.
5. **Save As** → nazwa `Wypozyczalnia` → potem **Set as Current**.

CSS z punktu 2.3 sam nadpisuje najważniejsze kolory, więc nawet jeśli któreś pole
w Theme Roller nazywa się inaczej, wygląd i tak będzie spójny.

### 2.3 Custom CSS

```css
/* ===== Nagłówek i menu ===== */
.t-Header { background: #1E2A3A !important; box-shadow: 0 2px 6px rgba(0,0,0,.25); }
.t-Header-logo, .t-Header-logo-link, .t-Header-navBar .t-Button,
.t-Header-controls .t-Button { color: #FFFFFF !important; }
.t-Body-nav, .t-TreeNav, .t-TreeNav .a-TreeView-content { background: #1E2A3A !important; }
.t-TreeNav .a-TreeView-label, .t-TreeNav .fa { color: #DCE3EC !important; }
.t-TreeNav .a-TreeView-row.is-selected,
.t-TreeNav .a-TreeView-node.is-current--top > .a-TreeView-row,
.t-TreeNav .a-TreeView-row:hover { background: #2C3E55 !important; }
.t-TreeNav .a-TreeView-node.is-current--top > .a-TreeView-row { box-shadow: inset 4px 0 0 #F2A93B; }

/* ===== Tło i regiony (karty z cieniem) ===== */
.t-Body, .t-Body-main, .t-Body-content { background: #EEF2F7 !important; }
.t-Body-title { background: #EEF2F7 !important; border: 0 !important; }
.t-Region:not(.t-Region--removeHeader):not(.t-BreadcrumbRegion) {
  border: 0 !important; border-radius: 12px !important;
  box-shadow: 0 2px 10px rgba(30,42,58,.08) !important; overflow: hidden;
}
.t-Region-header { background: #FFFFFF !important; border-bottom: 2px solid #F2A93B !important; }
.t-Region-title { font-weight: 700; color: #1E2A3A; }
.t-Region-headerIcon .t-Icon { color: #F2A93B !important; }

/* ===== Przyciski ===== */
.t-Button--hot { background: #F2A93B !important; color: #1E2A3A !important; font-weight: 700; }
.t-Button--hot:hover { background: #E0952A !important; }
.t-Button { border-radius: 8px !important; }

/* ===== Raporty ===== */
.t-Report-colHead { background: #1E2A3A !important; color: #FFFFFF !important; }
.t-Report-report tr:hover .t-Report-cell { background: #FFF7E6 !important; }
.t-AVPList-label { color: #52606D; font-weight: 600; }

/* ===== Pigułki statusów (funkcja F_PIGULKA) ===== */
.u-pill { display: inline-block; padding: 3px 10px; border-radius: 999px;
          font-size: 12px; font-weight: 700; line-height: 1.4; white-space: nowrap; }
.u-pill--green  { background: #D1FAE5; color: #047857; }
.u-pill--blue   { background: #DBEAFE; color: #1D4ED8; }
.u-pill--orange { background: #FEF3C7; color: #B45309; }
.u-pill--red    { background: #FEE2E2; color: #B91C1C; }
.u-pill--gray   { background: #E5E7EB; color: #4B5563; }
.u-pill--steel  { background: #E0E7EF; color: #334E68; }
.u-pill--silver { background: linear-gradient(135deg,#F3F4F6,#C9CED6); color: #374151; }
.u-pill--gold   { background: linear-gradient(135deg,#FDE68A,#F2A93B); color: #78350F; }
.u-pill--plat   { background: linear-gradient(135deg,#E0E7FF,#94A3B8); color: #1E293B; }

/* ===== Kafelki KPI (Badge List) ===== */
.t-BadgeList--circular .t-BadgeList-item { padding: 12px 8px; }
.t-BadgeList--circular .t-BadgeList-value {
  border: 4px solid #F2A93B !important; background: linear-gradient(160deg,#FFFFFF,#FFF4E0) !important;
  color: #1E2A3A !important; font-weight: 800; box-shadow: 0 4px 10px rgba(30,42,58,.12);
}
.t-BadgeList--circular .t-BadgeList-item:nth-child(5n+1) .t-BadgeList-value { border-color: #10B981 !important; background: linear-gradient(160deg,#FFF,#E6F8F1) !important; }
.t-BadgeList--circular .t-BadgeList-item:nth-child(5n+2) .t-BadgeList-value { border-color: #3B82F6 !important; background: linear-gradient(160deg,#FFF,#E8F0FE) !important; }
.t-BadgeList--circular .t-BadgeList-item:nth-child(5n+3) .t-BadgeList-value { border-color: #F59E0B !important; background: linear-gradient(160deg,#FFF,#FEF5E2) !important; }
.t-BadgeList--circular .t-BadgeList-item:nth-child(5n+4) .t-BadgeList-value { border-color: #8B5CF6 !important; background: linear-gradient(160deg,#FFF,#F1ECFE) !important; }
.t-BadgeList--circular .t-BadgeList-item:nth-child(5n+5) .t-BadgeList-value { border-color: #F2A93B !important; }
.t-BadgeList-label { font-weight: 600; color: #52606D; text-transform: uppercase; font-size: 11px; letter-spacing: .4px; }

/* ===== Kafelki KPI – wersja odporna na różne nazwy klas (APEX 26) ===== */
[class*="BadgeList--circular"] [class*="BadgeList-value"] {
  border: 4px solid #F2A93B !important; box-shadow: 0 4px 10px rgba(30,42,58,.12) !important;
  background: linear-gradient(160deg,#FFFFFF,#FFF4E0) !important; color: #1E2A3A !important; font-weight: 800;
}
[class*="BadgeList-item"]:nth-child(5n+1) [class*="BadgeList-value"] { border-color: #10B981 !important; background: linear-gradient(160deg,#FFF,#E6F8F1) !important; }
[class*="BadgeList-item"]:nth-child(5n+2) [class*="BadgeList-value"] { border-color: #3B82F6 !important; background: linear-gradient(160deg,#FFF,#E8F0FE) !important; }
[class*="BadgeList-item"]:nth-child(5n+3) [class*="BadgeList-value"] { border-color: #F59E0B !important; background: linear-gradient(160deg,#FFF,#FEF5E2) !important; }
[class*="BadgeList-item"]:nth-child(5n+4) [class*="BadgeList-value"] { border-color: #8B5CF6 !important; background: linear-gradient(160deg,#FFF,#F1ECFE) !important; }

/* ===== Kalendarz (V_HARMONOGRAM, kolumna KLASA) ===== */
.ev-res      { --fc-event-bg-color:#3B82F6; --fc-event-border-color:#3B82F6; }
.ev-act      { --fc-event-bg-color:#10B981; --fc-event-border-color:#10B981; }
.ev-done     { --fc-event-bg-color:#9CA3AF; --fc-event-border-color:#9CA3AF; }
.ev-srv      { --fc-event-bg-color:#F59E0B; --fc-event-border-color:#F59E0B; }
.ev-srv-open { --fc-event-bg-color:#EF4444; --fc-event-border-color:#EF4444; }
.ev-res .fc-event-main, .ev-act .fc-event-main, .ev-done .fc-event-main,
.ev-srv .fc-event-main, .ev-srv-open .fc-event-main { color: #fff !important; }
.fc-event.ev-res, .ev-res  { background: #3B82F6 !important; border-color: #3B82F6 !important; color: #fff !important; }
.fc-event.ev-act, .ev-act  { background: #10B981 !important; border-color: #10B981 !important; color: #fff !important; }
.fc-event.ev-done, .ev-done { background: #9CA3AF !important; border-color: #9CA3AF !important; color: #fff !important; }
.fc-event.ev-srv, .ev-srv  { background: #F59E0B !important; border-color: #F59E0B !important; color: #fff !important; }
.fc-event.ev-srv-open, .ev-srv-open { background: #EF4444 !important; border-color: #EF4444 !important; color: #fff !important; }
```

### 2.4 Ikony w nagłówkach regionów

W ważnych regionach: **Appearance → Icon** (np. `fa-car`, `fa-map-marker`, `fa-calendar`,
`fa-wrench`, `fa-users`, `fa-bar-chart`), potem **Template Options → Header: Show Region Icon**
(w niektórych wersjach „Show Region Icon” jako przełącznik). Ikona pokaże się w kolorze akcentu.

Propozycje: Stan floty `fa-dashboard`, Dostępne auta `fa-car`, Wydanie auta `fa-key`,
Zwrot auta `fa-undo`, Auta w serwisie `fa-wrench`, Cennik `fa-tags`, Klienci `fa-users`,
Raporty `fa-bar-chart`, Mapa `fa-map-marker`, Harmonogram `fa-calendar`.

### 2.5 Pigułki w raportach (zmiany w istniejących zapytaniach)

W każdej poniższej kolumnie ustaw **Security → Escape special characters: No**.

- **Strona 6, region „Pojazdy”** – kolumnę statusu zamień na:
  `f_pigulka(v.vehicle_status) AS "Status"`
- **Strona 7, region „Klienci”** – kolumnę poziomu zamień na:
  `f_pigulka(pkg_klienci.f_poziom_lojalnosci(c.user_id)) AS "Poziom"`
- **Strona 6, region „Skieruj do serwisu”** – bez zmian (to lista wyboru, nie raport).

### 2.6 KPI na stronie 1 (Home)

Na stronie 1 dodaj region **Flota w liczbach** (Classic Report, Template Options:
Badge List, Large, Circular; Pagination: No Pagination; Icon `fa-dashboard`):
```sql
SELECT s.st.aut_dostepnych           AS "Dostępne auta",
       s.st.aut_wypozyczonych        AS "Wypożyczone",
       s.st.aut_w_serwisie           AS "W serwisie",
       s.st.liczba_klientow          AS "Klienci",
       s.st.wykorzystanie_floty_proc() || '%' AS "Wykorzystanie floty"
  FROM (SELECT pkg_analityka.f_statystyki_dashboard() AS st FROM dual) s
```
Region „Witaj” zostaw nad nim. Kafelki dostaną kolorowe obramowania z CSS (2.3).

---

## Krok 3. Mapa oddziałów (strona 1 – Home)

1. Strona 1 → prawy klik **Body** → **Create Region**.
   - Title: `Nasze oddziały`, Type: **Map**, Icon: `fa-map-marker`.
2. Kliknij region → zakładka **Attributes**:
   - Height: `420`
   - **Initial Position and Zoom** → Type **Static Values**: Longitude `20.2`, Latitude `51.2`, Zoom `6`
   - (jeśli jest opcja) **Navigation Bar / Zoom controls**: On
3. W drzewie pod regionem jest warstwa (Layer, zwykle „New”). Kliknij ją:
   - Name: `Oddziały`, **Layer Type: Points**
   - Source → Type **SQL Query**:
     ```sql
     SELECT branch_id, branch_name, adres, phone_number, latitude, longitude,
            aut_dostepnych, aut_wypozyczonych, aut_w_serwisie
       FROM v_mapa_oddzialow
     ```
   - **Column Mapping → Geometry Column Data Type: Longitude/Latitude**,
     Longitude Column: `LONGITUDE`, Latitude Column: `LATITUDE`, Primary Key: `BRANCH_ID`
   - **Point Objects → Style**: Icon / Pin, kolor wypełnienia `#F2A93B` (albo ikona `fa-car`)
   - **Tooltip** → Column: `BRANCH_NAME`
   - **Info Window** → Advanced Formatting: **On**, HTML Expression:
     ```html
     <div style="min-width:220px">
       <h3 style="margin:0 0 4px;color:#1E2A3A">&BRANCH_NAME.</h3>
       <div style="color:#52606D">&ADRES.</div>
       <div style="margin-bottom:8px">tel. &PHONE_NUMBER.</div>
       <span class="u-pill u-pill--green">dostępne: &AUT_DOSTEPNYCH.</span>
       <span class="u-pill u-pill--blue">wypożyczone: &AUT_WYPOZYCZONYCH.</span>
       <span class="u-pill u-pill--orange">w serwisie: &AUT_W_SERWISIE.</span>
     </div>
     ```
4. Save → uruchom stronę 1. Po kliknięciu pinezki pokazuje się okno z danymi i stanem floty
   (liczby liczone na bieżąco z tabeli VEHICLES).

---

## Krok 4. Harmonogram floty (nowa strona 9)

**Create Page → Blank Page**, numer `9`, nazwa `Harmonogram floty`, pozycja w menu,
Authorization Scheme: `Pracownik`.

### 4.1 Region „Parametry” (Static Content)

| Pole | Typ | Ustawienia |
|---|---|---|
| `P9_OD` | Date Picker | Label `Od dnia`; Format `YYYY-MM-DD`; Default → Type **Expression** (PL/SQL): `TO_CHAR(TRUNC(SYSDATE) - 7, 'YYYY-MM-DD')` |
| `P9_DNI` | Select List | Label `Zakres`; Static `2 tygodnie;14,5 tygodni;35,2 miesiące;60,3 miesiące;90`; Default `35`; Start New Row: Off |
| `P9_ODDZIAL` | Select List | Label `Oddział`; LOV `SELECT branch_name d, branch_id r FROM branches ORDER BY 1`; Display Null Value: On (`Wszystkie oddziały`); Start New Row: Off |

Dynamiczna akcja `Odśwież harmonogram`: Event **Change**, Items `P9_OD,P9_DNI,P9_ODDZIAL`
→ True: **Refresh** regionu „Oś czasu floty” (i drugi **Refresh** regionu „Kalendarz”).

### 4.2 Region „Oś czasu floty” (Dynamic Content) – wykres Gantta

- Icon: `fa-calendar`
- PL/SQL Function Body returning a CLOB:
  ```sql
  RETURN f_harmonogram_html(TO_DATE(:P9_OD, 'YYYY-MM-DD'), TO_NUMBER(NVL(:P9_DNI, 35)), :P9_ODDZIAL);
  ```
- **Page Items to Submit**: `P9_OD,P9_DNI,P9_ODDZIAL`

Wiersze to pojazdy, kolumny to dni (weekendy ciemniejsze, dziś na bursztynowo). Paski:
niebieski = zarezerwowana, zielony = w trakcie, szary = zakończona, pomarańczowy = serwis
zakończony, czerwony = serwis w toku. Najechanie na pasek pokazuje dymek: nr rezerwacji,
klient, daty, status.

### 4.3 Region „Kalendarz” (Calendar) – widok miesiąc / tydzień / lista

1. Create Region → Type **Calendar**, Title `Kalendarz`, Template **Collapsible**.
2. Source → SQL Query:
   ```sql
   SELECT zdarzenie_id, tytul, data_od, data_do - 1 AS data_do_kal, klasa, opis
     FROM v_harmonogram
    WHERE (:P9_ODDZIAL IS NULL OR branch_id = :P9_ODDZIAL)
   ```
   Page Items to Submit: `P9_ODDZIAL`
3. Attributes (Settings):
   - Display Column: `TYTUL`
   - Start Date Column: `DATA_OD`, End Date Column: `DATA_DO_KAL`
     (kalendarz APEX traktuje datę końcową włącznie, stąd `- 1`)
   - Primary Key Column: `ZDARZENIE_ID`
   - CSS Class: `KLASA`
   - Supplemental Information: `OPIS`, **Show Tooltip: On**
   - Views: Month, Week, List (wg dostępnych opcji); Show Time: Off

Kolory zdarzeń w kalendarzu nadaje CSS z kroku 2.3 (klasy `ev-res`, `ev-act`, `ev-done`,
`ev-srv`, `ev-srv-open`).

---

## Krok 5. Dokumenty do druku / PDF

Dokumenty są generowane przez `f_dokument_html` jako elegancka strona HTML ze stylem
`@media print` (A4, ukryte menu APEX). Przeglądarka sama otwiera okno druku – tam wybierasz
**„Zapisz jako PDF”**. Klient może wydrukować tylko własne rezerwacje (kontrola w funkcji, błąd -20040).

### 5.1 Strona 10 „Wydruk”

1. **Create Page → Blank Page**, numer `10`, nazwa `Wydruk`, **bez** pozycji w menu.
2. Atrybuty strony:
   - **Appearance → Page Template: Minimal (No Navigation)**
   - **Security → Authorization Scheme: Must Not Be Public User**
   - **JavaScript → Execute when Page Loads**:
     ```javascript
     setTimeout(function () { window.print(); }, 600);
     ```
3. Pola (Hidden) w regionie z punktu 4:
   - `P10_ID` – Value Protected: On; **Session State Protection: Checksum Required - Session Level**
   - `P10_TYP` – tak samo
4. Region `Dokument` (Dynamic Content, Template: **Blank with Attributes**):
   ```sql
   RETURN f_dokument_html(:P10_ID, :P10_TYP, :G_USER_ID, :G_ROLA);
   ```

Na dokumencie są przyciski „Drukuj / zapisz jako PDF” i „Wróć” (nie drukują się).

### 5.2 Strona 4 – protokoły dla pracownika

Najpierw rozszerz listę `P4_BOOKING_ID` o rezerwacje zakończone w ostatnich 30 dniach
(inaczej po zwrocie nie da się wybrać rezerwacji do protokołu). W LOV zamień warunek WHERE na:
```sql
 WHERE b.booking_status IN ('RESERVED', 'ACTIVE')
    OR (b.booking_status = 'COMPLETED' AND b.actual_return_date >= TRUNC(SYSDATE) - 30)
    OR b.booking_id = :P4_BOOKING_ID
```

W regionie **Rezerwacja** (pod listą wyboru) dodaj dwa przyciski:

| Przycisk | Napis | Warunek (Server-side Condition → Rows returned) |
|---|---|---|
| `DRUK_WYDANIE` | Protokół wydania (PDF) | `SELECT 1 FROM bookings WHERE booking_id = :P4_BOOKING_ID AND booking_status IN ('ACTIVE','COMPLETED')` |
| `DRUK_ZWROT` | Protokół zwrotu (PDF) | `SELECT 1 FROM bookings WHERE booking_id = :P4_BOOKING_ID AND booking_status = 'COMPLETED'` |

Dla obu: **Behavior → Action: Redirect to Page in this Application** → Target:
- Page: `10`
- Set Items: `P10_ID` = `&P4_BOOKING_ID.` i `P10_TYP` = `WYDANIE` (albo `ZWROT`)
- Clear Cache: `10`

APEX sam doda sumę kontrolną do linku, więc numeru nie da się podmienić w przeglądarce.

### 5.3 Strona 3 – potwierdzenie po utworzeniu rezerwacji

1. W regionie „Wyszukaj auto” dodaj pole **Hidden** `P3_OSTATNIA_REZ` (Value Protected: On).
2. W procesie **Utwórz rezerwację** dopisz po wywołaniu `p_utworz_rezerwacje`:
   ```sql
   :P3_OSTATNIA_REZ := l_rez;
   ```
3. Przycisk `DRUK_POTW` „Drukuj potwierdzenie (PDF)”, Hot:
   - Server-side Condition: **Item is NOT NULL** `P3_OSTATNIA_REZ`
   - Action: Redirect to Page in this Application → Page `10`,
     Set Items `P10_ID` = `&P3_OSTATNIA_REZ.`, `P10_TYP` = `POTWIERDZENIE`, Clear Cache `10`

### 5.4 Strona 5 – „Moje rezerwacje” z wydrukami dla klienta

Nowy region **Moje rezerwacje** (Classic Report, Icon `fa-file-pdf-o`) nad historią:
```sql
SELECT b.booking_id,
       '#' || b.booking_id                         AS "Nr",
       m.make_name || ' ' || vt.model_name         AS "Auto",
       v.license_plate                             AS "Nr rej.",
       TO_CHAR(b.start_date, 'YYYY-MM-DD')         AS "Od",
       TO_CHAR(b.planned_end_date, 'YYYY-MM-DD')   AS "Do",
       f_pigulka(b.booking_status)                 AS "Status",
       'Potwierdzenie'                             AS druk_potw,
       CASE WHEN b.booking_status IN ('ACTIVE', 'COMPLETED') THEN 'Wydanie' END AS druk_wyd,
       CASE WHEN b.booking_status = 'COMPLETED' THEN 'Zwrot' END                AS druk_zwr
  FROM bookings b
  JOIN vehicles v       ON v.vehicle_id = b.vehicle_id
  JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
  JOIN makes m          ON m.make_id = vt.make_id
 WHERE b.customer_id = :G_USER_ID
   AND b.booking_status <> 'CANCELLED'
 ORDER BY b.start_date DESC
```
Kolumny:
- `BOOKING_ID` – Hidden Column
- `Status` – Escape special characters: **No**
- `DRUK_POTW` – Type **Link**, Heading `Dokumenty`, Link Text `#DRUK_POTW#`,
  Target: Page `10`, Set Items `P10_ID` = `#BOOKING_ID#`, `P10_TYP` = `POTWIERDZENIE`
- `DRUK_WYD` – Link, Heading pusty, Link Text `#DRUK_WYD#`, Page `10`,
  `P10_ID` = `#BOOKING_ID#`, `P10_TYP` = `WYDANIE`
- `DRUK_ZWR` – Link, Link Text `#DRUK_ZWR#`, Page `10`, `P10_ID` = `#BOOKING_ID#`, `P10_TYP` = `ZWROT`

(Gdy tekst linku jest pusty, link się nie wyświetla – np. „Zwrot” tylko dla zakończonych.)

---

## Krok 6. Checklista testów

| # | Test | Oczekiwany wynik |
|---|---|---|
| 1 | Skrypt 13 + `status <> 'VALID'` | 0 błędów, brak nieprawidłowych obiektów |
| 2 | Dowolna strona | granatowe menu i nagłówek, szaro-błękitne tło, karty z cieniem, bursztynowe przyciski Hot |
| 3 | Dashboard / Home – kafelki KPI | kolorowe obramowania kółek |
| 4 | Strona 6 „Pojazdy”, strona 7 „Klienci” | kolorowe pigułki statusów i poziomów (nie surowy HTML) |
| 5 | Home – mapa | 3 pinezki (Rzeszów, Balice, Warszawa); klik → nazwa, adres, telefon, liczby aut |
| 6 | Skieruj auto do serwisu (strona 6), wróć na mapę | w oknie oddziału rośnie „w serwisie” |
| 7 | Strona 9 – oś czasu | paski rezerwacji/serwisu, dymek po najechaniu, dzisiejszy dzień wyróżniony |
| 8 | Strona 9 – zmiana oddziału / zakresu | oś czasu i kalendarz odświeżają się bez przeładowania |
| 9 | Strona 9 – kalendarz | zdarzenia w kolorach statusów, dymek z opisem |
| 10 | Strona 4, rezerwacja zakończona (np. #140) | przyciski „Protokół wydania” i „Protokół zwrotu”; dokument z danymi, szkodą „Rysa na zderzaku”, rozliczeniem i miejscem na podpisy; okno druku → Zapisz jako PDF |
| 11 | Strona 3 – nowa rezerwacja | przycisk „Drukuj potwierdzenie” → koszt szacowany i kaucja |
| 12 | Strona 5 jako Michał – Moje rezerwacje | linki do dokumentów tylko jego rezerwacji |
| 13 | Podgląd wydruku | bez menu i nagłówka APEX, format A4 |

---

## Etap 2. Strona 3 – podsumowanie ceny przed rezerwacją i anulowanie przez klienta

Cel: klient (i pracownik) po kliknięciu auta widzi **pełne podsumowanie kosztu** (dni × stawka,
rabat z kodu, cena najmu, zwrotna kaucja wg wskaźnika zaufania, dostępność) i dopiero wtedy
**potwierdza** rezerwację. Klient widzi też swoje nadchodzące rezerwacje i może je **anulować**.
Bez zmian w pakietach – używamy `f_oblicz_koszt`, `f_czy_dostepne`, `f_kaucja_klienta`,
`p_utworz_rezerwacje`, `p_anuluj_rezerwacje`.

### 1. Raport „Dostępne auta” – wybór zamiast natychmiastowej rezerwacji

- Kolumna `KOSZT_SZACOWANY`: Heading `Cena za cały okres`.
- Kolumna `AKCJA`: w zapytaniu zamień `'Rezerwuj' AS akcja` na `'Wybierz' AS akcja`,
  a Link Target (URL) na:
  ```
  javascript:apex.page.submit({request:'WYBIERZ', set:{'P3_VEHICLE_ID':'#VEHICLE_ID#'}, showWait:true});
  ```

### 2. Region „Podsumowanie rezerwacji” (nowy)

Classic Report, Template Options: **Value Attribute Pairs - Column**, Icon `fa-calculator`,
Sequence tak, aby był **między** „Wyszukaj auto” a „Dostępne auta” (np. 15).
Server-side Condition: **Item is NOT NULL** `P3_VEHICLE_ID`.
Page Items to Submit: `P3_VEHICLE_ID,P3_OD,P3_DO,P3_KOD,P3_KLIENT`.

```sql
SELECT m.make_name || ' ' || vt.model_name || ' (' || v.license_plate || ')'      AS "Auto",
       b.branch_name || ', ' || b.street || ', ' || b.city                          AS "Odbiór i zwrot",
       :P3_OD || ' → ' || :P3_DO                                                     AS "Termin",
       k.ko.liczba_dni || ' dni × ' || TO_CHAR(k.ko.stawka_dzienna, 'FM999G990D00') || ' zł' AS "Cena za dzień",
       TO_CHAR(k.ko.kwota_bazowa, 'FM999G990D00') || ' zł'                           AS "Cena podstawowa",
       CASE WHEN k.ko.rabat_proc > 0
            THEN '−' || k.ko.rabat_proc || '% (kod ' || UPPER(:P3_KOD) || ') = −'
                 || TO_CHAR(k.ko.kwota_rabatu, 'FM999G990D00') || ' zł'
            ELSE 'brak' END                                                          AS "Rabat",
       '<span class="u-pill u-pill--gold" style="font-size:15px">'
         || TO_CHAR(k.ko.suma, 'FM999G990D00') || ' zł</span>'                       AS "Do zapłaty za najem",
       NVL(TO_CHAR(pkg_wypozyczenia.f_kaucja_klienta(NVL(:P3_KLIENT, :G_USER_ID)), 'FM999G990D00')
           || ' zł – pobierana przy odbiorze, zwracana po oddaniu auta',
           'wynajem zablokowany (niski wskaźnik zaufania)')                          AS "Kaucja",
       CASE pkg_wypozyczenia.f_czy_dostepne(v.vehicle_id,
              TO_DATE(:P3_OD, 'YYYY-MM-DD'), TO_DATE(:P3_DO, 'YYYY-MM-DD'))
         WHEN 1 THEN f_pigulka('AVAILABLE')
         ELSE '<span class="u-pill u-pill--red">zajęte – wybierz inny termin</span>' END AS "Dostępność"
  FROM vehicles v
  JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
  JOIN makes m          ON m.make_id = vt.make_id
  JOIN branches b       ON b.branch_id = v.branch_id
 CROSS JOIN (SELECT pkg_wypozyczenia.f_oblicz_koszt(TO_NUMBER(V('P3_VEHICLE_ID')),
                      TO_DATE(V('P3_OD'), 'YYYY-MM-DD'), TO_DATE(V('P3_DO'), 'YYYY-MM-DD'), V('P3_KOD')) AS ko
               FROM dual) k
 WHERE v.vehicle_id = :P3_VEHICLE_ID
```
Kolumny „Do zapłaty za najem” i „Dostępność”: **Escape special characters: No**.

> W wywołaniu `f_oblicz_koszt` wewnątrz `CROSS JOIN` używamy `V('P3_…')` zamiast zmiennych
> wiązanych `:P3_…`. Z bindami APEX nie zapisywał zapytania (ORA-00932 przy parsowaniu,
> gdy wynik funkcji obiektowej jest potem czytany przez `k.ko.atrybut`). Reszta zapytania
> zostaje na bindach.

Przyciski w tym regionie:
- `POTWIERDZ` – „Potwierdź rezerwację”, Hot, Submit Page, slot **Next**
- `ZMIEN_WYBOR` – „Zmień wybór”, Submit Page, slot **Previous**,
  **Execute Validations: No** (zmiana wyboru nie powinna blokować się na walidacji dat)

### 3. Procesy i pola

- W procesie **Utwórz rezerwację** zmień warunek z *Request = REZERWUJ* na
  **When Button Pressed: `POTWIERDZ`**, a po linii `:P3_OSTATNIA_REZ := l_rez;` dopisz:
  ```sql
  :P3_VEHICLE_ID := NULL;
  ```
- Nowy proces **Wyczyść wybór auta** (Processing, Sequence 5), Server-side Condition
  *Request is contained in Value* `SZUKAJ,ZMIEN_WYBOR`:
  ```sql
  :P3_VEHICLE_ID := NULL;
  ```

- Istniejąca walidacja **„Data zwrotu po dacie odbioru”**: dodaj Server-side Condition
  *Request ≠ Value* `ANULUJ_REZ`. Bez tego anulowanie przy pustych datach w wyszukiwarce
  kończyło się błędem walidacji.

### 4. Region „Moje nadchodzące rezerwacje” (tylko klient)

Classic Report, Icon `fa-calendar-check-o`, Sequence np. 35 (pod „Dostępne auta”),
Server-side Condition: Expression `:G_ROLA = 'CUSTOMER'`.
No Data Found: `Nie masz nadchodzących rezerwacji.`

```sql
SELECT b.booking_id,
       '#' || b.booking_id                                       AS "Nr",
       m.make_name || ' ' || vt.model_name || ' (' || v.license_plate || ')' AS "Auto",
       br.branch_name                                            AS "Oddział",
       TO_CHAR(b.start_date, 'YYYY-MM-DD')                       AS "Od",
       TO_CHAR(b.planned_end_date, 'YYYY-MM-DD')                 AS "Do",
       f_pigulka(b.booking_status)                               AS "Status",
       TO_CHAR(k.ko.suma, 'FM999G990D00') || ' zł'               AS "Koszt najmu",
       CASE WHEN b.booking_status = 'RESERVED' AND b.start_date > TRUNC(SYSDATE)
            THEN 'Anuluj' END                                    AS anuluj
  FROM bookings b
  JOIN vehicles v       ON v.vehicle_id = b.vehicle_id
  JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
  JOIN makes m          ON m.make_id = vt.make_id
  JOIN branches br      ON br.branch_id = v.branch_id
  LEFT JOIN promotions pr ON pr.promotion_id = b.promotion_id
 OUTER APPLY (SELECT pkg_wypozyczenia.f_oblicz_koszt(b.vehicle_id, b.start_date,
                       b.planned_end_date, pr.promo_code) AS ko FROM dual) k
 WHERE b.customer_id = :G_USER_ID
   AND b.booking_status IN ('RESERVED', 'ACTIVE')
 ORDER BY b.start_date
```
Kolumny: `BOOKING_ID` – Hidden Column; `Status` – Escape special characters: No;
`ANULUJ` – Type **Link**, Heading `Akcja`, Link Text `#ANULUJ#`, Target URL:
```
javascript:apex.confirm('Anulować rezerwację nr #BOOKING_ID#? Wpłacona kaucja zostanie zwrócona.', {request:'ANULUJ_REZ', set:{'P3_REZ_ID':'#BOOKING_ID#'}});
```
W tym regionie pole **Hidden** `P3_REZ_ID` (Value Protected: **Off**).

Proces **Anuluj rezerwację klienta** (Processing), *Request = Value* `ANULUJ_REZ`:
```sql
DECLARE
  l_klient  NUMBER;
  l_od      DATE;
BEGIN
  SELECT customer_id, start_date INTO l_klient, l_od
    FROM bookings WHERE booking_id = :P3_REZ_ID;

  -- klient może anulować tylko własną rezerwację, najpóźniej dzień przed odbiorem
  IF l_klient <> :G_USER_ID THEN
    raise_application_error(-20040, 'Możesz anulować tylko własną rezerwację.');
  END IF;
  IF l_od <= TRUNC(SYSDATE) THEN
    raise_application_error(-20005, 'Rezerwację można anulować online najpóźniej dzień przed odbiorem – skontaktuj się z oddziałem.');
  END IF;

  pkg_wypozyczenia.p_anuluj_rezerwacje(p_booking_id => :P3_REZ_ID);
  :P3_REZ_ID := NULL;
  apex_application.g_print_success_message := 'Rezerwacja została anulowana.';
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    raise_application_error(-20006, 'Nie znaleziono rezerwacji.');
END;
```

### 5. Test

| Krok (jako michal.kaminski@gmail.com) | Oczekiwany wynik |
|---|---|
| Od = jutro, Do = +3 dni → Szukaj → „Wybierz” przy Corolli | region „Podsumowanie”: 3 dni × 159 zł, cena 477 zł, kaucja 750 zł, „dostępne” |
| Kod `STUDENT` → Szukaj → Wybierz | rabat −15% = −71,55 zł, do zapłaty 405,45 zł |
| „Zmień wybór” | podsumowanie znika |
| Wybierz → „Potwierdź rezerwację” | „Utworzono rezerwację nr …”, przycisk „Drukuj potwierdzenie”, rezerwacja w „Moje nadchodzące rezerwacje” |
| „Anuluj” przy nowej rezerwacji → potwierdź | „Rezerwacja została anulowana.”, znika z listy |
| Rezerwacje #100/#101 (termin minął) | brak linku „Anuluj” |
| Jako Anna (pracownik) | wybór klienta, podsumowanie z kaucją wybranego klienta; region „Moje nadchodzące rezerwacje” niewidoczny |
