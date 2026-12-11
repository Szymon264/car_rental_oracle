/* =====================================================================
   PAKIET 1: PKG_WYPOZYCZENIA – rezerwacje, wydanie i zwrot pojazdu
   Wymaga: 01_schemat_i_dane.sql (tabele + dane)

   Zawartość skryptu:
     0. Tabela ERROR_LOG + procedura P_LOGUJ_BLAD (wspólne dla obu pakietów)
     1. Usunięcie starego pakietu i typów (skrypt można uruchamiać ponownie)
     2. Typy obiektowe i kolekcje SQL
     3. Specyfikacja pakietu
     4. Ciało pakietu

   Funkcje (7):
     F1 f_czy_dostepne             – czy auto jest wolne w terminie (1/0)
     F2 f_oblicz_koszt             – kalkulacja kosztu -> obiekt T_KOSZT
     F3 f_dostepne_auta            – lista wolnych aut, funkcja PIPELINED -> T_AUTO_DOSTEPNE_TAB
     F4 f_czy_klient_uprawniony    – wiek >= 21 i prawo jazdy >= 1 rok (1/0)
     F5 f_suma_wplat               – suma wpłat dla rezerwacji (wg typu lub netto)
     F6 f_zaufanie_klienta         – wskaźnik zaufania 0–100 z historii -> obiekt T_ZAUFANIE
     F7 f_kaucja_klienta           – kaucja zależna od wskaźnika zaufania (progi w VARRAY)
     F8 f_historia_klienta         – kursor referencyjny SILNIE typowany (t_historia_cur)
     F9 f_rezerwacje               – kursor referencyjny SŁABO typowany (SYS_REFCURSOR, dynamiczny SQL)
     F10 f_historia_html           – odczyt kursora z F8 -> tabela HTML dla APEX
   Procedury (5):
     P1 p_utworz_rezerwacje        – UC03 (+ blokada przy zbyt niskim zaufaniu)
     P2 p_anuluj_rezerwacje        – UC04 (+ zwrot wpłaconej kaucji)
     P3 p_wydaj_auto               – UC06 (+ weryfikacja klienta, kaucja wg zaufania)
     P4 p_przyjmij_zwrot           – UC07 (+ rozliczenie, spóźnienie, szkody, kaucja)
     P5 p_drukuj_historie_klienta  – UC05 (kursor jawny OPEN/FETCH/CLOSE)

   Kody błędów (RAISE_APPLICATION_ERROR):
     -20001 auto niedostępne          -20006 nie znaleziono rekordu
     -20002 nieprawidłowe daty        -20007 nieprawidłowy przebieg
     -20003 zły kod rabatowy          -20008 błąd płatności
     -20004 klient nieuprawniony      -20009 nieprawidłowe dane szkody
     -20005 zły status rezerwacji     -20014 zbyt niski wskaźnik zaufania
                                      -20015 nieprawidłowy parametr

   Wskaźnik zaufania (liczony na bieżąco z historii – nigdzie nie jest
   zapisywany, więc nie łamie 3NF i nie trzeba go synchronizować):
     start 70 pkt; okno: zwroty z ostatnich 24 miesięcy
     +3   za każde wypożyczenie bez zastrzeżeń (łącznie max +30)
     -5   za zwrot po terminie i -2 za każdy dzień spóźnienia (max 10 dni)
     -10 / -20 / -35 za szkodę z winy klienta LOW / MEDIUM / HIGH
     wynik obcinany do 0–100
   Poziomy i kaucja (bazowo 500 zł):
     85–100 WYSOKI x0,6 = 300 zł | 60–84 STANDARD x1,0 = 500 zł
     40–59  OBNIZONY x1,5 = 750 zł | 20–39 NISKI x2,5 = 1250 zł
     0–19   ZABLOKOWANY – brak możliwości wynajmu
   ===================================================================== */


/* =====================================================================
   0. LOGOWANIE BŁĘDÓW (tworzone tylko, jeśli jeszcze nie istnieje)
   ===================================================================== */
BEGIN
  EXECUTE IMMEDIATE q'[
    CREATE TABLE error_log (
      log_id         NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
      log_date       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
      db_user        VARCHAR2(128) DEFAULT USER NOT NULL,
      app_user       VARCHAR2(255),
      source_name    VARCHAR2(100),
      error_code     NUMBER,
      error_message  VARCHAR2(4000),
      backtrace      VARCHAR2(4000)
    )]';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -955 THEN RAISE; END IF;   -- -955 = tabela już istnieje
END;
/

-- Zapis błędu w osobnej (autonomicznej) transakcji:
-- log zostaje w bazie nawet wtedy, gdy główna operacja zostanie wycofana.
CREATE OR REPLACE PROCEDURE p_loguj_blad (
  p_zrodlo     IN VARCHAR2,
  p_kod        IN NUMBER,
  p_komunikat  IN VARCHAR2,
  p_backtrace  IN VARCHAR2 DEFAULT NULL
) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
  l_app_user  VARCHAR2(255);
BEGIN
  BEGIN
    l_app_user := SYS_CONTEXT('APEX$SESSION', 'APP_USER');  -- użytkownik APEX (poza APEX = NULL)
  EXCEPTION
    WHEN OTHERS THEN l_app_user := NULL;
  END;

  INSERT INTO error_log (app_user, source_name, error_code, error_message, backtrace)
  VALUES (l_app_user, p_zrodlo, p_kod, SUBSTR(p_komunikat, 1, 4000), SUBSTR(p_backtrace, 1, 4000));
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;   -- błąd logowania nie może przykryć właściwego błędu
END p_loguj_blad;
/
SHOW ERRORS


/* =====================================================================
   1. USUNIĘCIE STAREGO PAKIETU I TYPÓW (ponowne uruchomienie skryptu)
   ===================================================================== */
BEGIN
  FOR p IN (SELECT object_name FROM user_objects
             WHERE object_type = 'PACKAGE' AND object_name = 'PKG_WYPOZYCZENIA')
  LOOP
    EXECUTE IMMEDIATE 'DROP PACKAGE pkg_wypozyczenia';
  END LOOP;

  -- najpierw kolekcje, potem typy elementów
  FOR t IN (SELECT type_name FROM user_types
             WHERE type_name IN ('T_AUTO_DOSTEPNE_TAB','T_SZKODA_TAB',
                                 'T_AUTO_DOSTEPNE','T_SZKODA','T_KOSZT','T_ZAUFANIE')
             ORDER BY CASE WHEN type_name LIKE '%TAB' THEN 0 ELSE 1 END)
  LOOP
    EXECUTE IMMEDIATE 'DROP TYPE ' || t.type_name || ' FORCE';
  END LOOP;
END;
/


/* =====================================================================
   2. TYPY OBIEKTOWE I KOLEKCJE
   ===================================================================== */

-- Wynik kalkulacji kosztu (obiekt z metodą)
CREATE OR REPLACE TYPE t_koszt AS OBJECT (
  liczba_dni          NUMBER,
  stawka_dzienna      NUMBER(8,2),
  kwota_bazowa        NUMBER(10,2),
  rabat_proc          NUMBER(5,2),
  kwota_rabatu        NUMBER(10,2),
  dni_spoznienia      NUMBER,
  doplata_spoznienie  NUMBER(10,2),
  suma                NUMBER(10,2),
  MEMBER FUNCTION opis RETURN VARCHAR2
);
/
SHOW ERRORS

CREATE OR REPLACE TYPE BODY t_koszt AS
  MEMBER FUNCTION opis RETURN VARCHAR2 IS
  BEGIN
    RETURN liczba_dni || ' dni x ' || TO_CHAR(stawka_dzienna, 'FM99990.00') || ' zł = '
        || TO_CHAR(kwota_bazowa, 'FM9999990.00') || ' zł'
        || CASE WHEN kwota_rabatu > 0 THEN
             ', rabat ' || rabat_proc || '% (-' || TO_CHAR(kwota_rabatu, 'FM9999990.00') || ' zł)'
           END
        || CASE WHEN dni_spoznienia > 0 THEN
             ', spóźnienie ' || dni_spoznienia || ' dni (+' || TO_CHAR(doplata_spoznienie, 'FM9999990.00') || ' zł)'
           END
        || '; RAZEM: ' || TO_CHAR(suma, 'FM9999990.00') || ' zł';
  END opis;
END;
/
SHOW ERRORS

-- Pojedyncze wolne auto + kolekcja (zwracana przez F3, używana w APEX przez TABLE())
CREATE OR REPLACE TYPE t_auto_dostepne AS OBJECT (
  vehicle_id        NUMBER,
  nr_rejestracyjny  VARCHAR2(10 CHAR),
  marka             VARCHAR2(50 CHAR),
  model_auta        VARCHAR2(50 CHAR),
  kategoria         VARCHAR2(10 CHAR),
  skrzynia          VARCHAR2(10 CHAR),
  paliwo            VARCHAR2(10 CHAR),
  oddzial           VARCHAR2(60 CHAR),
  stawka_dzienna    NUMBER(8,2),
  koszt_szacowany   NUMBER(10,2)
);
/
CREATE OR REPLACE TYPE t_auto_dostepne_tab AS TABLE OF t_auto_dostepne;
/

-- Szkoda zgłaszana przy zwrocie + kolekcja (parametr wejściowy P4)
CREATE OR REPLACE TYPE t_szkoda AS OBJECT (
  opis            VARCHAR2(400 CHAR),
  stopien         VARCHAR2(6 CHAR),     -- LOW / MEDIUM / HIGH
  koszt_naprawy   NUMBER(10,2),
  z_winy_klienta  CHAR(1)               -- Y / N
);
/
CREATE OR REPLACE TYPE t_szkoda_tab AS TABLE OF t_szkoda;
/

-- Wskaźnik zaufania klienta (wynik F6) – obiekt z metodą
CREATE OR REPLACE TYPE t_zaufanie AS OBJECT (
  customer_id       NUMBER,
  wynik             NUMBER(3),            -- 0–100
  poziom            VARCHAR2(12 CHAR),    -- WYSOKI / STANDARD / OBNIZONY / NISKI / ZABLOKOWANY
  mnoznik_kaucji    NUMBER(3,1),          -- NULL = wynajem zablokowany
  kaucja            NUMBER(10,2),         -- NULL = wynajem zablokowany
  wypozyczen        NUMBER,               -- zwroty w oknie 24 miesięcy
  bez_zastrzezen    NUMBER,
  spoznien          NUMBER,
  dni_spoznienia    NUMBER,
  szkod_z_winy      NUMBER,
  MEMBER FUNCTION opis RETURN VARCHAR2
);
/
SHOW ERRORS

CREATE OR REPLACE TYPE BODY t_zaufanie AS
  MEMBER FUNCTION opis RETURN VARCHAR2 IS
  BEGIN
    RETURN 'Zaufanie ' || wynik || '/100 (' || poziom || ')'
        || CASE WHEN kaucja IS NULL THEN ' – wynajem zablokowany'
                ELSE ' – kaucja ' || TO_CHAR(kaucja, 'FM9999990.00') || ' zł' END
        || '; wypożyczeń: ' || wypozyczen
        || ', bez zastrzeżeń: ' || bez_zastrzezen
        || ', spóźnień: ' || spoznien
        || ', szkód z winy klienta: ' || szkod_z_winy;
  END opis;
END;
/
SHOW ERRORS


/* =====================================================================
   3. SPECYFIKACJA PAKIETU
   ===================================================================== */
CREATE OR REPLACE PACKAGE pkg_wypozyczenia AS

  -- Stałe reguł biznesowych
  c_kaucja         CONSTANT NUMBER := 500;    -- kaucja bazowa (mnożona wg zaufania)
  c_min_wiek       CONSTANT NUMBER := 21;
  c_min_staz_lat   CONSTANT NUMBER := 1;

  -- Wskaźnik zaufania
  c_zaufanie_start     CONSTANT NUMBER := 70;
  c_zaufanie_okres_mc  CONSTANT NUMBER := 24;
  c_zaufanie_bonus     CONSTANT NUMBER := 3;     -- za wypożyczenie bez zastrzeżeń
  c_zaufanie_max_bonus CONSTANT NUMBER := 30;

  -- Wyjątki nazwane (można je łapać po nazwie: WHEN pkg_wypozyczenia.e_auto_niedostepne)
  e_auto_niedostepne      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_auto_niedostepne,     -20001);
  e_zle_daty              EXCEPTION;  PRAGMA EXCEPTION_INIT(e_zle_daty,             -20002);
  e_zly_kod_rabatowy      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_zly_kod_rabatowy,     -20003);
  e_klient_nieuprawniony  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_klient_nieuprawniony, -20004);
  e_zly_status            EXCEPTION;  PRAGMA EXCEPTION_INIT(e_zly_status,           -20005);
  e_nie_znaleziono        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_nie_znaleziono,       -20006);
  e_zly_przebieg          EXCEPTION;  PRAGMA EXCEPTION_INIT(e_zly_przebieg,         -20007);
  e_platnosc              EXCEPTION;  PRAGMA EXCEPTION_INIT(e_platnosc,             -20008);
  e_zle_dane_szkody       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_zle_dane_szkody,      -20009);
  e_niskie_zaufanie       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_niskie_zaufanie,      -20014);
  e_zly_parametr          EXCEPTION;  PRAGMA EXCEPTION_INIT(e_zly_parametr,         -20015);

  /* ---------------- FUNKCJE ---------------- */

  -- F1: 1 = auto wolne w terminie [p_od, p_do), 0 = zajęte / w serwisie / wycofane
  FUNCTION f_czy_dostepne (
    p_vehicle_id         IN vehicles.vehicle_id%TYPE,
    p_od                 IN DATE,
    p_do                 IN DATE,
    p_pomin_rezerwacje   IN bookings.booking_id%TYPE DEFAULT NULL
  ) RETURN NUMBER;

  -- F2: kalkulacja kosztu wynajmu (opcjonalnie z kodem rabatowym i datą faktycznego zwrotu)
  FUNCTION f_oblicz_koszt (
    p_vehicle_id     IN vehicles.vehicle_id%TYPE,
    p_od             IN DATE,
    p_do             IN DATE,
    p_kod_promocji   IN promotions.promo_code%TYPE DEFAULT NULL,
    p_data_zwrotu    IN DATE DEFAULT NULL
  ) RETURN t_koszt;

  -- F3: lista wolnych aut w terminie (do użycia w SQL: SELECT * FROM TABLE(...))
  FUNCTION f_dostepne_auta (
    p_od             IN DATE,
    p_do             IN DATE,
    p_oddzial_id     IN branches.branch_id%TYPE DEFAULT NULL,
    p_kategoria      IN vehicle_types.category%TYPE DEFAULT NULL,
    p_kod_promocji   IN promotions.promo_code%TYPE DEFAULT NULL
  ) RETURN t_auto_dostepne_tab PIPELINED;

  -- F4: 1 = klient spełnia wymagania (wiek i staż prawa jazdy) na dany dzień
  FUNCTION f_czy_klient_uprawniony (
    p_customer_id  IN customers.user_id%TYPE,
    p_na_dzien     IN DATE DEFAULT SYSDATE
  ) RETURN NUMBER;

  -- F5: suma transakcji rezerwacji danego typu; bez typu = saldo netto (zwroty na minus)
  FUNCTION f_suma_wplat (
    p_booking_id  IN bookings.booking_id%TYPE,
    p_typ         IN transactions.transaction_type%TYPE DEFAULT NULL
  ) RETURN NUMBER;

  -- F6: wskaźnik zaufania klienta wyliczony z historii zwrotów
  FUNCTION f_zaufanie_klienta (
    p_customer_id  IN customers.user_id%TYPE,
    p_na_dzien     IN DATE DEFAULT SYSDATE
  ) RETURN t_zaufanie;

  -- F7: kaucja, jaką klient zapłaci przy wydaniu auta (NULL = wynajem zablokowany)
  FUNCTION f_kaucja_klienta (
    p_customer_id  IN customers.user_id%TYPE
  ) RETURN NUMBER;

  /* ---------------- PROCEDURY ---------------- */

  -- P1 (UC03): nowa rezerwacja
  PROCEDURE p_utworz_rezerwacje (
    p_customer_id   IN  customers.user_id%TYPE,
    p_vehicle_id    IN  vehicles.vehicle_id%TYPE,
    p_employee_id   IN  employees.user_id%TYPE,
    p_od            IN  DATE,
    p_do            IN  DATE,
    p_kod_promocji  IN  promotions.promo_code%TYPE DEFAULT NULL,
    o_booking_id    OUT bookings.booking_id%TYPE
  );

  -- P2 (UC04): anulowanie rezerwacji (tylko RESERVED) + zwrot wpłaconej kaucji
  PROCEDURE p_anuluj_rezerwacje (
    p_booking_id  IN bookings.booking_id%TYPE
  );

  -- P3 (UC06): wydanie auta – weryfikacja klienta, pobranie kaucji, status ACTIVE/RENTED
  PROCEDURE p_wydaj_auto (
    p_booking_id   IN bookings.booking_id%TYPE,
    p_employee_id  IN employees.user_id%TYPE,
    p_metoda       IN transactions.payment_method%TYPE,
    p_karta_id     IN payment_details.payment_details_id%TYPE DEFAULT NULL
  );

  -- P4 (UC07): przyjęcie zwrotu – koszt, spóźnienie, szkody, kara, rozliczenie kaucji
  PROCEDURE p_przyjmij_zwrot (
    p_booking_id        IN  bookings.booking_id%TYPE,
    p_przebieg_koncowy  IN  vehicles.mileage%TYPE,
    p_metoda            IN  transactions.payment_method%TYPE,
    p_karta_id          IN  payment_details.payment_details_id%TYPE DEFAULT NULL,
    p_szkody            IN  t_szkoda_tab DEFAULT NULL,
    p_data_zwrotu       IN  DATE DEFAULT SYSDATE,
    o_koszt             OUT t_koszt
  );

  -- P5 (UC05): wydruk historii klienta (DBMS_OUTPUT)
  PROCEDURE p_drukuj_historie_klienta (
    p_customer_id  IN customers.user_id%TYPE
  );

  /* ---------------- KURSORY REFERENCYJNE ---------------- */

  -- Wiersz historii wypożyczeń i kursor SILNIE typowany, który zwraca takie wiersze
  TYPE t_historia_rec IS RECORD (
    booking_id  bookings.booking_id%TYPE,
    status      VARCHAR2(20),
    data_od     DATE,
    data_do     DATE,
    auto        VARCHAR2(110),
    nr_rej      vehicles.license_plate%TYPE,
    koszt       bookings.total_cost%TYPE
  );
  TYPE t_historia_cur IS REF CURSOR RETURN t_historia_rec;

  -- F8: historia klienta jako otwarty kursor silnie typowany (zamyka go wywołujący)
  FUNCTION f_historia_klienta (
    p_customer_id  IN customers.user_id%TYPE
  ) RETURN t_historia_cur;

  -- F9: rezerwacje o danym statusie (NULL = wszystkie) jako kursor SŁABO typowany
  --     (SYS_REFCURSOR); sortowanie: DATA / KLIENT / KOSZT
  FUNCTION f_rezerwacje (
    p_status  IN bookings.booking_status%TYPE DEFAULT NULL,
    p_sortuj  IN VARCHAR2 DEFAULT 'DATA'
  ) RETURN SYS_REFCURSOR;

  -- F10: historia klienta jako tabela HTML (region "Dynamic Content" w APEX);
  --      odczytuje kursor z F8 w pętli LOOP ... FETCH ... EXIT WHEN %NOTFOUND
  FUNCTION f_historia_html (
    p_customer_id  IN customers.user_id%TYPE
  ) RETURN CLOB;

END pkg_wypozyczenia;
/
SHOW ERRORS


/* =====================================================================
   4. CIAŁO PAKIETU
   ===================================================================== */
CREATE OR REPLACE PACKAGE BODY pkg_wypozyczenia AS

  /* =================== ELEMENTY PRYWATNE =================== */

  -- Kontrola zakresu dat
  PROCEDURE sprawdz_daty (p_od IN DATE, p_do IN DATE) IS
  BEGIN
    IF p_od IS NULL OR p_do IS NULL OR TRUNC(p_do) <= TRUNC(p_od) THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Data zakończenia musi być późniejsza niż data rozpoczęcia.');
    END IF;
  END sprawdz_daty;

  -- Stawka dzienna konkretnego auta
  FUNCTION stawka_auta (p_vehicle_id IN vehicles.vehicle_id%TYPE) RETURN NUMBER IS
    l_stawka  vehicle_types.daily_rate%TYPE;
  BEGIN
    SELECT vt.daily_rate
      INTO l_stawka
      FROM vehicles v
      JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
     WHERE v.vehicle_id = p_vehicle_id;
    RETURN l_stawka;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono pojazdu o ID ' || p_vehicle_id || '.');
  END stawka_auta;

  -- Kod rabatowy -> ID i procent (kod musi obowiązywać w dniu rozpoczęcia wynajmu)
  PROCEDURE pobierz_promocje (
    p_kod   IN  VARCHAR2,
    p_data  IN  DATE,
    o_id    OUT promotions.promotion_id%TYPE,
    o_proc  OUT promotions.discount_percent%TYPE
  ) IS
  BEGIN
    SELECT promotion_id, discount_percent
      INTO o_id, o_proc
      FROM promotions
     WHERE UPPER(promo_code) = UPPER(TRIM(p_kod))
       AND TRUNC(p_data) BETWEEN valid_from AND valid_to;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Kod rabatowy "' || p_kod || '" nie istnieje lub nie obowiązuje w dniu '
        || TO_CHAR(p_data, 'YYYY-MM-DD') || '.');
  END pobierz_promocje;

  -- Rdzeń kalkulacji kosztu.
  -- Dni planowane: stawka z rabatem. Każdy dzień spóźnienia: pełna stawka (bez rabatu).
  -- Wcześniejszy zwrot nie obniża ceny (płaci się za zarezerwowany okres).
  FUNCTION oblicz (
    p_stawka  IN NUMBER,
    p_od      IN DATE,
    p_do      IN DATE,
    p_rabat   IN NUMBER,
    p_zwrot   IN DATE
  ) RETURN t_koszt IS
    l_dni       NUMBER := GREATEST(1, TRUNC(p_do) - TRUNC(p_od));
    l_bazowa    NUMBER;
    l_rabat     NUMBER;
    l_spoz      NUMBER := 0;
    l_doplata   NUMBER := 0;
  BEGIN
    l_bazowa := ROUND(l_dni * p_stawka, 2);
    l_rabat  := ROUND(l_bazowa * NVL(p_rabat, 0) / 100, 2);

    IF p_zwrot IS NOT NULL AND TRUNC(p_zwrot) > TRUNC(p_do) THEN
      l_spoz    := TRUNC(p_zwrot) - TRUNC(p_do);
      l_doplata := ROUND(l_spoz * p_stawka, 2);
    END IF;

    RETURN t_koszt(l_dni, p_stawka, l_bazowa, NVL(p_rabat, 0), l_rabat,
                   l_spoz, l_doplata, l_bazowa - l_rabat + l_doplata);
  END oblicz;

  -- Pobranie rezerwacji z blokadą wiersza (chroni przed równoczesną obsługą)
  FUNCTION pobierz_rezerwacje (p_booking_id IN bookings.booking_id%TYPE)
    RETURN bookings%ROWTYPE
  IS
    l_b  bookings%ROWTYPE;
  BEGIN
    SELECT * INTO l_b FROM bookings WHERE booking_id = p_booking_id FOR UPDATE;
    RETURN l_b;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono rezerwacji nr ' || p_booking_id || '.');
  END pobierz_rezerwacje;

  -- Walidacja metody płatności i karty klienta
  PROCEDURE sprawdz_platnosc (
    p_customer_id  IN customers.user_id%TYPE,
    p_metoda       IN VARCHAR2,
    p_karta_id     IN NUMBER
  ) IS
    l_ile  NUMBER;
  BEGIN
    IF p_metoda IS NULL OR p_metoda NOT IN ('CARD', 'CASH', 'TRANSFER') THEN
      RAISE_APPLICATION_ERROR(-20008,
        'Nieznana metoda płatności: ' || NVL(p_metoda, '(brak)') || '. Dozwolone: CARD, CASH, TRANSFER.');
    END IF;

    IF p_metoda = 'CARD' THEN
      IF p_karta_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20008, 'Przy płatności kartą należy wskazać kartę klienta.');
      END IF;

      SELECT COUNT(*)
        INTO l_ile
        FROM payment_details
       WHERE payment_details_id = p_karta_id
         AND customer_id        = p_customer_id
         AND expiry_date       >= TRUNC(SYSDATE);

      IF l_ile = 0 THEN
        RAISE_APPLICATION_ERROR(-20008,
          'Karta ID ' || p_karta_id || ' nie należy do klienta lub straciła ważność.');
      END IF;
    END IF;
  END sprawdz_platnosc;

  -- Zapis transakcji (kwoty <= 0 są pomijane)
  PROCEDURE dodaj_transakcje (
    p_booking_id  IN NUMBER,
    p_karta_id    IN NUMBER,
    p_kwota       IN NUMBER,
    p_metoda      IN VARCHAR2,
    p_typ         IN VARCHAR2
  ) IS
  BEGIN
    IF p_kwota > 0 THEN
      INSERT INTO transactions (booking_id, payment_details_id, amount,
                                transaction_date, payment_method, transaction_type)
      VALUES (p_booking_id,
              CASE WHEN p_metoda = 'CARD' THEN p_karta_id END,
              ROUND(p_kwota, 2), SYSDATE, p_metoda, p_typ);
    END IF;
  END dodaj_transakcje;


  /* =================== FUNKCJE PUBLICZNE =================== */

  -- F1
  FUNCTION f_czy_dostepne (
    p_vehicle_id         IN vehicles.vehicle_id%TYPE,
    p_od                 IN DATE,
    p_do                 IN DATE,
    p_pomin_rezerwacje   IN bookings.booking_id%TYPE DEFAULT NULL
  ) RETURN NUMBER IS
    l_status   vehicles.vehicle_status%TYPE;
    l_kolizje  NUMBER;
  BEGIN
    sprawdz_daty(p_od, p_do);

    BEGIN
      SELECT vehicle_status INTO l_status FROM vehicles WHERE vehicle_id = p_vehicle_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono pojazdu o ID ' || p_vehicle_id || '.');
    END;

    IF l_status IN ('MAINTENANCE', 'RETIRED') THEN
      RETURN 0;
    END IF;

    -- Kolizja terminów: [start, koniec) nachodzi na [p_od, p_do).
    -- Aktywne wypożyczenie po terminie blokuje auto co najmniej do jutra.
    SELECT COUNT(*)
      INTO l_kolizje
      FROM bookings b
     WHERE b.vehicle_id = p_vehicle_id
       AND b.booking_status IN ('RESERVED', 'ACTIVE')
       AND (p_pomin_rezerwacje IS NULL OR b.booking_id <> p_pomin_rezerwacje)
       AND TRUNC(b.start_date) < TRUNC(p_do)
       AND TRUNC(p_od) < CASE
                           WHEN b.booking_status = 'ACTIVE'
                             THEN GREATEST(TRUNC(b.planned_end_date), TRUNC(SYSDATE) + 1)
                           ELSE TRUNC(b.planned_end_date)
                         END;

    RETURN CASE WHEN l_kolizje = 0 THEN 1 ELSE 0 END;
  END f_czy_dostepne;

  -- F2
  FUNCTION f_oblicz_koszt (
    p_vehicle_id     IN vehicles.vehicle_id%TYPE,
    p_od             IN DATE,
    p_do             IN DATE,
    p_kod_promocji   IN promotions.promo_code%TYPE DEFAULT NULL,
    p_data_zwrotu    IN DATE DEFAULT NULL
  ) RETURN t_koszt IS
    l_promo_id  promotions.promotion_id%TYPE;
    l_rabat     promotions.discount_percent%TYPE := 0;
  BEGIN
    sprawdz_daty(p_od, p_do);

    IF p_kod_promocji IS NOT NULL THEN
      pobierz_promocje(p_kod_promocji, p_od, l_promo_id, l_rabat);
    END IF;

    RETURN oblicz(stawka_auta(p_vehicle_id), p_od, p_do, l_rabat, p_data_zwrotu);
  END f_oblicz_koszt;

  -- F3: funkcja PIPELINED – kursor z parametrami, BULK COLLECT ... LIMIT w pętli LOOP,
  --     CONTINUE dla aut zajętych, PIPE ROW zwraca wiersze na bieżąco do zapytania SQL
  FUNCTION f_dostepne_auta (
    p_od             IN DATE,
    p_do             IN DATE,
    p_oddzial_id     IN branches.branch_id%TYPE DEFAULT NULL,
    p_kategoria      IN vehicle_types.category%TYPE DEFAULT NULL,
    p_kod_promocji   IN promotions.promo_code%TYPE DEFAULT NULL
  ) RETURN t_auto_dostepne_tab PIPELINED IS

    CURSOR c_auta (cp_oddzial NUMBER, cp_kategoria VARCHAR2) IS
      SELECT v.vehicle_id, v.license_plate, m.make_name, vt.model_name,
             vt.category, vt.transmission, vt.fuel_type, b.branch_name, vt.daily_rate
        FROM vehicles v
        JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
        JOIN makes m          ON m.make_id          = vt.make_id
        JOIN branches b       ON b.branch_id        = v.branch_id
       WHERE v.vehicle_status IN ('AVAILABLE', 'RENTED')
         AND (cp_oddzial   IS NULL OR v.branch_id = cp_oddzial)
         AND (cp_kategoria IS NULL OR vt.category = cp_kategoria)
       ORDER BY vt.daily_rate, v.license_plate;

    TYPE t_kandydaci IS TABLE OF c_auta%ROWTYPE;      -- kolekcja PL/SQL rekordów kursora

    c_paczka     CONSTANT PLS_INTEGER := 20;          -- ile wierszy pobierać naraz

    l_kandydaci  t_kandydaci;
    l_koszt      t_koszt;
    l_promo_id   promotions.promotion_id%TYPE;
    l_rabat      promotions.discount_percent%TYPE := 0;
  BEGIN
    sprawdz_daty(p_od, p_do);

    IF p_kod_promocji IS NOT NULL THEN
      pobierz_promocje(p_kod_promocji, p_od, l_promo_id, l_rabat);
    END IF;

    OPEN c_auta(p_oddzial_id, UPPER(p_kategoria));
    LOOP
      FETCH c_auta BULK COLLECT INTO l_kandydaci LIMIT c_paczka;
      EXIT WHEN l_kandydaci.COUNT = 0;

      FOR i IN 1 .. l_kandydaci.COUNT LOOP
        -- auto zajęte w terminie – pomijamy i przechodzimy do następnego
        CONTINUE WHEN f_czy_dostepne(l_kandydaci(i).vehicle_id, p_od, p_do) = 0;

        l_koszt := oblicz(l_kandydaci(i).daily_rate, p_od, p_do, l_rabat, NULL);

        PIPE ROW (t_auto_dostepne(
          l_kandydaci(i).vehicle_id,
          l_kandydaci(i).license_plate,
          l_kandydaci(i).make_name,
          l_kandydaci(i).model_name,
          l_kandydaci(i).category,
          l_kandydaci(i).transmission,
          l_kandydaci(i).fuel_type,
          l_kandydaci(i).branch_name,
          l_kandydaci(i).daily_rate,
          l_koszt.suma));
      END LOOP;
    END LOOP;
    CLOSE c_auta;

    RETURN;
  EXCEPTION
    WHEN NO_DATA_NEEDED THEN
      -- zapytanie przestało pobierać wiersze (np. FETCH FIRST n ROWS) – sprzątamy
      IF c_auta%ISOPEN THEN CLOSE c_auta; END IF;
      RETURN;
    WHEN OTHERS THEN
      IF c_auta%ISOPEN THEN CLOSE c_auta; END IF;
      RAISE;
  END f_dostepne_auta;

  -- F4
  FUNCTION f_czy_klient_uprawniony (
    p_customer_id  IN customers.user_id%TYPE,
    p_na_dzien     IN DATE DEFAULT SYSDATE
  ) RETURN NUMBER IS
    l_urodzony     users.date_of_birth%TYPE;
    l_prawo_jazdy  customers.license_issue_date%TYPE;
  BEGIN
    SELECT u.date_of_birth, c.license_issue_date
      INTO l_urodzony, l_prawo_jazdy
      FROM customers c
      JOIN users u ON u.user_id = c.user_id
     WHERE c.user_id = p_customer_id;

    IF MONTHS_BETWEEN(TRUNC(p_na_dzien), l_urodzony)    / 12 < c_min_wiek
    OR MONTHS_BETWEEN(TRUNC(p_na_dzien), l_prawo_jazdy) / 12 < c_min_staz_lat
    THEN
      RETURN 0;
    END IF;
    RETURN 1;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono klienta o ID ' || p_customer_id || '.');
  END f_czy_klient_uprawniony;

  -- F5
  FUNCTION f_suma_wplat (
    p_booking_id  IN bookings.booking_id%TYPE,
    p_typ         IN transactions.transaction_type%TYPE DEFAULT NULL
  ) RETURN NUMBER IS
    l_suma  NUMBER;
  BEGIN
    SELECT NVL(SUM(CASE
                     WHEN p_typ IS NOT NULL THEN amount
                     WHEN transaction_type = 'REFUND' THEN -amount
                     ELSE amount
                   END), 0)
      INTO l_suma
      FROM transactions
     WHERE booking_id = p_booking_id
       AND (p_typ IS NULL OR transaction_type = p_typ);
    RETURN l_suma;
  END f_suma_wplat;

  -- F6: kursor z parametrami po zakończonych wypożyczeniach klienta
  FUNCTION f_zaufanie_klienta (
    p_customer_id  IN customers.user_id%TYPE,
    p_na_dzien     IN DATE DEFAULT SYSDATE
  ) RETURN t_zaufanie IS
    CURSOR c_historia (cp_klient NUMBER, cp_od DATE, cp_do DATE) IS
      SELECT b.booking_id,
             GREATEST(0, TRUNC(b.actual_return_date) - TRUNC(b.planned_end_date)) AS dni_spoznienia,
             COUNT(d.damage_id) AS szkody,
             NVL(SUM(CASE d.severity
                       WHEN 'LOW'    THEN 10
                       WHEN 'MEDIUM' THEN 20
                       WHEN 'HIGH'   THEN 35
                     END), 0) AS punkty_kary
        FROM bookings b
        LEFT JOIN damages d
               ON d.booking_id = b.booking_id
              AND d.charged_to_customer = 'Y'
       WHERE b.customer_id    = cp_klient
         AND b.booking_status = 'COMPLETED'
         AND TRUNC(b.actual_return_date) >  cp_od
         AND TRUNC(b.actual_return_date) <= cp_do
       GROUP BY b.booking_id, b.actual_return_date, b.planned_end_date;

    l_ile        NUMBER;
    l_bonus      NUMBER := 0;
    l_kary       NUMBER := 0;
    l_wypoz      NUMBER := 0;
    l_czyste     NUMBER := 0;
    l_spoznien   NUMBER := 0;
    l_dni_spoz   NUMBER := 0;
    l_szkody     NUMBER := 0;
    l_wynik      NUMBER;
    l_poziom     VARCHAR2(12);
    l_mnoznik    NUMBER;

    -- Poziomy zaufania jako trzy równoległe tablice VARRAY (stała, mała liczba elementów).
    -- Poziom i-ty obowiązuje od progu l_progi(i) w górę; ostatni (próg 0) blokuje wynajem.
    TYPE t_progi    IS VARRAY(5) OF NUMBER(3);
    TYPE t_nazwy    IS VARRAY(5) OF VARCHAR2(12);
    TYPE t_mnozniki IS VARRAY(5) OF NUMBER(3,1);
    l_progi     t_progi    := t_progi(85, 60, 40, 20, 0);
    l_nazwy     t_nazwy    := t_nazwy('WYSOKI', 'STANDARD', 'OBNIZONY', 'NISKI', 'ZABLOKOWANY');
    l_mnozniki  t_mnozniki := t_mnozniki(0.6, 1.0, 1.5, 2.5, NULL);
  BEGIN
    SELECT COUNT(*) INTO l_ile FROM customers WHERE user_id = p_customer_id;
    IF l_ile = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono klienta o ID ' || p_customer_id || '.');
    END IF;

    FOR r IN c_historia(p_customer_id,
                        ADD_MONTHS(TRUNC(p_na_dzien), -c_zaufanie_okres_mc),
                        TRUNC(p_na_dzien))
    LOOP
      l_wypoz := l_wypoz + 1;

      IF r.dni_spoznienia = 0 AND r.szkody = 0 THEN
        l_czyste := l_czyste + 1;
        l_bonus  := l_bonus + c_zaufanie_bonus;
      END IF;

      IF r.dni_spoznienia > 0 THEN
        l_spoznien := l_spoznien + 1;
        l_dni_spoz := l_dni_spoz + r.dni_spoznienia;
        l_kary     := l_kary + 5 + 2 * LEAST(r.dni_spoznienia, 10);
      END IF;

      l_szkody := l_szkody + r.szkody;
      l_kary   := l_kary + r.punkty_kary;
    END LOOP;

    l_wynik := GREATEST(0, LEAST(100,
                 c_zaufanie_start + LEAST(l_bonus, c_zaufanie_max_bonus) - l_kary));

    -- pierwszy próg (od najwyższego), który wynik osiąga
    FOR i IN 1 .. l_progi.COUNT LOOP
      IF l_wynik >= l_progi(i) THEN
        l_poziom  := l_nazwy(i);
        l_mnoznik := l_mnozniki(i);
        EXIT;
      END IF;
    END LOOP;

    RETURN t_zaufanie(p_customer_id, l_wynik, l_poziom, l_mnoznik,
                      ROUND(c_kaucja * l_mnoznik, 2),
                      l_wypoz, l_czyste, l_spoznien, l_dni_spoz, l_szkody);
  END f_zaufanie_klienta;

  -- F7
  FUNCTION f_kaucja_klienta (
    p_customer_id  IN customers.user_id%TYPE
  ) RETURN NUMBER IS
    l_z  t_zaufanie;
  BEGIN
    l_z := f_zaufanie_klienta(p_customer_id);
    RETURN l_z.kaucja;
  END f_kaucja_klienta;

  -- Prywatna: blokada wynajmu przy zbyt niskim wskaźniku zaufania
  PROCEDURE sprawdz_zaufanie (p_customer_id IN customers.user_id%TYPE) IS
    l_z  t_zaufanie;
  BEGIN
    l_z := f_zaufanie_klienta(p_customer_id);
    IF l_z.kaucja IS NULL THEN
      RAISE_APPLICATION_ERROR(-20014,
        'Wskaźnik zaufania klienta wynosi ' || l_z.wynik || '/100 (' || l_z.poziom
        || ') – wynajem niemożliwy z powodu wcześniejszych szkód lub spóźnień.');
    END IF;
  END sprawdz_zaufanie;


  /* =================== PROCEDURY PUBLICZNE =================== */

  -- P1
  PROCEDURE p_utworz_rezerwacje (
    p_customer_id   IN  customers.user_id%TYPE,
    p_vehicle_id    IN  vehicles.vehicle_id%TYPE,
    p_employee_id   IN  employees.user_id%TYPE,
    p_od            IN  DATE,
    p_do            IN  DATE,
    p_kod_promocji  IN  promotions.promo_code%TYPE DEFAULT NULL,
    o_booking_id    OUT bookings.booking_id%TYPE
  ) IS
    l_vehicle_id  vehicles.vehicle_id%TYPE;
    l_ile         NUMBER;
    l_promo_id    promotions.promotion_id%TYPE;
    l_rabat       promotions.discount_percent%TYPE;
    l_kod         NUMBER;
    l_msg         VARCHAR2(4000);
    l_bt          VARCHAR2(4000);
  BEGIN
    SAVEPOINT sp_rezerwacja;

    sprawdz_daty(p_od, p_do);
    IF TRUNC(p_od) < TRUNC(SYSDATE) THEN
      RAISE_APPLICATION_ERROR(-20002, 'Nie można utworzyć rezerwacji z datą w przeszłości.');
    END IF;

    SELECT COUNT(*) INTO l_ile FROM employees WHERE user_id = p_employee_id;
    IF l_ile = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono pracownika o ID ' || p_employee_id || '.');
    END IF;

    -- blokada wiersza auta: dwie osoby nie zarezerwują go jednocześnie
    BEGIN
      SELECT vehicle_id INTO l_vehicle_id
        FROM vehicles WHERE vehicle_id = p_vehicle_id
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono pojazdu o ID ' || p_vehicle_id || '.');
    END;

    IF f_czy_klient_uprawniony(p_customer_id, p_od) = 0 THEN
      RAISE_APPLICATION_ERROR(-20004,
        'Klient nie spełnia wymagań: min. ' || c_min_wiek || ' lat i prawo jazdy od min. '
        || c_min_staz_lat || ' roku.');
    END IF;

    sprawdz_zaufanie(p_customer_id);

    IF f_czy_dostepne(p_vehicle_id, p_od, p_do) = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Pojazd ID ' || p_vehicle_id || ' jest niedostępny w terminie '
        || TO_CHAR(p_od, 'YYYY-MM-DD') || ' – ' || TO_CHAR(p_do, 'YYYY-MM-DD') || '.');
    END IF;

    IF p_kod_promocji IS NOT NULL THEN
      pobierz_promocje(p_kod_promocji, p_od, l_promo_id, l_rabat);
    END IF;

    INSERT INTO bookings (customer_id, vehicle_id, employee_id, promotion_id,
                          booking_status, start_date, planned_end_date)
    VALUES (p_customer_id, p_vehicle_id, p_employee_id, l_promo_id,
            'RESERVED', TRUNC(p_od), TRUNC(p_do))
    RETURNING booking_id INTO o_booking_id;

  EXCEPTION
    WHEN OTHERS THEN
      l_kod := SQLCODE; l_msg := SQLERRM; l_bt := DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      ROLLBACK TO sp_rezerwacja;
      p_loguj_blad('PKG_WYPOZYCZENIA.P_UTWORZ_REZERWACJE', l_kod, l_msg, l_bt);
      RAISE;
  END p_utworz_rezerwacje;

  -- P2
  PROCEDURE p_anuluj_rezerwacje (
    p_booking_id  IN bookings.booking_id%TYPE
  ) IS
    l_b        bookings%ROWTYPE;
    l_wplacono NUMBER;
    l_metoda   transactions.payment_method%TYPE;
    l_karta    transactions.payment_details_id%TYPE;
    l_kod      NUMBER;
    l_msg      VARCHAR2(4000);
    l_bt       VARCHAR2(4000);
  BEGIN
    SAVEPOINT sp_anulowanie;

    l_b := pobierz_rezerwacje(p_booking_id);

    IF l_b.booking_status <> 'RESERVED' THEN
      RAISE_APPLICATION_ERROR(-20005,
        'Można anulować tylko rezerwację o statusie RESERVED (rezerwacja nr '
        || p_booking_id || ' ma status ' || l_b.booking_status || ').');
    END IF;

    UPDATE bookings SET booking_status = 'CANCELLED' WHERE booking_id = p_booking_id;

    -- zwrot wpłaconej zaliczki/kaucji tą samą metodą, którą klient zapłacił
    l_wplacono := f_suma_wplat(p_booking_id);
    IF l_wplacono > 0 THEN
      SELECT payment_method, payment_details_id
        INTO l_metoda, l_karta
        FROM (SELECT payment_method, payment_details_id
                FROM transactions
               WHERE booking_id = p_booking_id
                 AND transaction_type = 'DEPOSIT'
               ORDER BY transaction_date DESC, transaction_id DESC)
       WHERE ROWNUM = 1;

      dodaj_transakcje(p_booking_id, l_karta, l_wplacono, l_metoda, 'REFUND');
    END IF;

  EXCEPTION
    WHEN OTHERS THEN
      l_kod := SQLCODE; l_msg := SQLERRM; l_bt := DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      ROLLBACK TO sp_anulowanie;
      p_loguj_blad('PKG_WYPOZYCZENIA.P_ANULUJ_REZERWACJE', l_kod, l_msg, l_bt);
      RAISE;
  END p_anuluj_rezerwacje;

  -- P3
  PROCEDURE p_wydaj_auto (
    p_booking_id   IN bookings.booking_id%TYPE,
    p_employee_id  IN employees.user_id%TYPE,
    p_metoda       IN transactions.payment_method%TYPE,
    p_karta_id     IN payment_details.payment_details_id%TYPE DEFAULT NULL
  ) IS
    l_b          bookings%ROWTYPE;
    l_status     vehicles.vehicle_status%TYPE;
    l_przebieg   vehicles.mileage%TYPE;
    l_ile        NUMBER;
    l_do_zaplaty NUMBER;
    l_kod        NUMBER;
    l_msg        VARCHAR2(4000);
    l_bt         VARCHAR2(4000);
  BEGIN
    SAVEPOINT sp_wydanie;

    l_b := pobierz_rezerwacje(p_booking_id);

    IF l_b.booking_status <> 'RESERVED' THEN
      RAISE_APPLICATION_ERROR(-20005,
        'Wydać można tylko auto z rezerwacji o statusie RESERVED (rezerwacja nr '
        || p_booking_id || ' ma status ' || l_b.booking_status || ').');
    END IF;

    IF TRUNC(SYSDATE) < TRUNC(l_b.start_date) THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Rezerwacja zaczyna się ' || TO_CHAR(l_b.start_date, 'YYYY-MM-DD')
        || ' – auta nie można wydać wcześniej.');
    ELSIF TRUNC(SYSDATE) >= TRUNC(l_b.planned_end_date) THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Termin rezerwacji minął (' || TO_CHAR(l_b.planned_end_date, 'YYYY-MM-DD') || ').');
    END IF;

    SELECT COUNT(*) INTO l_ile FROM employees WHERE user_id = p_employee_id;
    IF l_ile = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono pracownika o ID ' || p_employee_id || '.');
    END IF;

    IF f_czy_klient_uprawniony(l_b.customer_id) = 0 THEN
      RAISE_APPLICATION_ERROR(-20004,
        'Klient nie spełnia wymagań: min. ' || c_min_wiek || ' lat i prawo jazdy od min. '
        || c_min_staz_lat || ' roku.');
    END IF;

    SELECT vehicle_status, mileage
      INTO l_status, l_przebieg
      FROM vehicles
     WHERE vehicle_id = l_b.vehicle_id
       FOR UPDATE;

    IF l_status <> 'AVAILABLE' THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Pojazd ID ' || l_b.vehicle_id || ' nie może zostać wydany (status: ' || l_status || ').');
    END IF;

    sprawdz_zaufanie(l_b.customer_id);
    sprawdz_platnosc(l_b.customer_id, p_metoda, p_karta_id);

    -- kaucja zależna od wskaźnika zaufania: dopłata do pełnej kwoty
    -- (część mogła zostać wpłacona przy rezerwacji)
    l_do_zaplaty := f_kaucja_klienta(l_b.customer_id) - f_suma_wplat(p_booking_id, 'DEPOSIT');
    dodaj_transakcje(p_booking_id, p_karta_id, l_do_zaplaty, p_metoda, 'DEPOSIT');

    UPDATE bookings
       SET booking_status = 'ACTIVE',
           start_mileage  = l_przebieg,
           employee_id    = p_employee_id
     WHERE booking_id = p_booking_id;

    UPDATE vehicles SET vehicle_status = 'RENTED' WHERE vehicle_id = l_b.vehicle_id;

  EXCEPTION
    WHEN OTHERS THEN
      l_kod := SQLCODE; l_msg := SQLERRM; l_bt := DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      ROLLBACK TO sp_wydanie;
      p_loguj_blad('PKG_WYPOZYCZENIA.P_WYDAJ_AUTO', l_kod, l_msg, l_bt);
      RAISE;
  END p_wydaj_auto;

  -- P4
  PROCEDURE p_przyjmij_zwrot (
    p_booking_id        IN  bookings.booking_id%TYPE,
    p_przebieg_koncowy  IN  vehicles.mileage%TYPE,
    p_metoda            IN  transactions.payment_method%TYPE,
    p_karta_id          IN  payment_details.payment_details_id%TYPE DEFAULT NULL,
    p_szkody            IN  t_szkoda_tab DEFAULT NULL,
    p_data_zwrotu       IN  DATE DEFAULT SYSDATE,
    o_koszt             OUT t_koszt
  ) IS
    l_b          bookings%ROWTYPE;
    l_rabat      promotions.discount_percent%TYPE := 0;
    l_kara       NUMBER := 0;
    l_kaucja     NUMBER;
    l_potracenie NUMBER;
    l_powazna    BOOLEAN := FALSE;
    l_nowy_status vehicles.vehicle_status%TYPE;
    l_suma       NUMBER;
    l_typ_serw   maintenance_types.maintenance_type_id%TYPE;
    l_kod        NUMBER;
    l_msg        VARCHAR2(4000);
    l_bt         VARCHAR2(4000);
  BEGIN
    SAVEPOINT sp_zwrot;

    l_b := pobierz_rezerwacje(p_booking_id);

    IF l_b.booking_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20005,
        'Zwrot można przyjąć tylko dla aktywnego wypożyczenia (rezerwacja nr '
        || p_booking_id || ' ma status ' || l_b.booking_status || ').');
    END IF;

    IF p_data_zwrotu IS NULL OR TRUNC(p_data_zwrotu) < TRUNC(l_b.start_date) THEN
      RAISE_APPLICATION_ERROR(-20002, 'Data zwrotu nie może być wcześniejsza niż data wydania.');
    END IF;

    IF p_przebieg_koncowy IS NULL OR p_przebieg_koncowy < l_b.start_mileage THEN
      RAISE_APPLICATION_ERROR(-20007,
        'Przebieg końcowy (' || NVL(TO_CHAR(p_przebieg_koncowy), 'brak')
        || ' km) nie może być mniejszy niż przy wydaniu (' || l_b.start_mileage || ' km).');
    END IF;

    sprawdz_platnosc(l_b.customer_id, p_metoda, p_karta_id);

    -- 1) koszt wynajmu (rabat z rezerwacji, spóźnienie po pełnej stawce)
    IF l_b.promotion_id IS NOT NULL THEN
      SELECT discount_percent INTO l_rabat
        FROM promotions WHERE promotion_id = l_b.promotion_id;
    END IF;

    o_koszt := oblicz(stawka_auta(l_b.vehicle_id), l_b.start_date, l_b.planned_end_date,
                      l_rabat, p_data_zwrotu);

    l_suma := o_koszt.suma;
    dodaj_transakcje(p_booking_id, p_karta_id, l_suma, p_metoda, 'PAYMENT');

    -- 2) szkody (kolekcja obiektów T_SZKODA)
    IF p_szkody IS NOT NULL THEN
      FOR i IN 1 .. p_szkody.COUNT LOOP
        IF p_szkody(i) IS NULL
        OR p_szkody(i).opis IS NULL
        OR NVL(p_szkody(i).stopien, 'X') NOT IN ('LOW', 'MEDIUM', 'HIGH')
        OR NVL(p_szkody(i).z_winy_klienta, 'N') NOT IN ('Y', 'N')
        OR NVL(p_szkody(i).koszt_naprawy, 0) < 0
        THEN
          RAISE_APPLICATION_ERROR(-20009,
            'Nieprawidłowe dane szkody nr ' || i
            || ' (wymagany opis, stopień LOW/MEDIUM/HIGH, koszt >= 0, wina Y/N).');
        END IF;

        INSERT INTO damages (booking_id, description, severity, repair_cost,
                             charged_to_customer, reported_date)
        VALUES (p_booking_id, p_szkody(i).opis, p_szkody(i).stopien,
                p_szkody(i).koszt_naprawy, NVL(p_szkody(i).z_winy_klienta, 'N'),
                TRUNC(p_data_zwrotu));

        IF NVL(p_szkody(i).z_winy_klienta, 'N') = 'Y' THEN
          l_kara := l_kara + NVL(p_szkody(i).koszt_naprawy, 0);
        END IF;

        IF p_szkody(i).stopien = 'HIGH' THEN
          l_powazna := TRUE;
        END IF;
      END LOOP;
    END IF;

    -- 3) kara za szkody: najpierw z kaucji, nadwyżka jako DAMAGE_FEE, reszta kaucji jako REFUND
    l_kaucja     := f_suma_wplat(p_booking_id, 'DEPOSIT');
    l_potracenie := LEAST(l_kara, l_kaucja);

    dodaj_transakcje(p_booking_id, p_karta_id, l_kara - l_kaucja,       p_metoda, 'DAMAGE_FEE');
    dodaj_transakcje(p_booking_id, p_karta_id, l_kaucja - l_potracenie, p_metoda, 'REFUND');

    -- 4) zamknięcie rezerwacji i aktualizacja pojazdu
    UPDATE bookings
       SET booking_status     = 'COMPLETED',
           actual_return_date = p_data_zwrotu,
           end_mileage        = p_przebieg_koncowy,
           total_cost         = l_suma
     WHERE booking_id = p_booking_id;

    -- (BOOLEAN nie może trafić do SQL, więc status wyliczamy w PL/SQL)
    IF l_powazna THEN
      l_nowy_status := 'MAINTENANCE';
    ELSE
      l_nowy_status := 'AVAILABLE';
    END IF;

    UPDATE vehicles
       SET mileage        = p_przebieg_koncowy,
           vehicle_status = l_nowy_status
     WHERE vehicle_id = l_b.vehicle_id;

    -- 5) poważna szkoda -> automatyczne zlecenie naprawy
    IF l_powazna THEN
      BEGIN
        SELECT maintenance_type_id INTO l_typ_serw
          FROM maintenance_types WHERE type_name = 'Naprawa blacharska';
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20006, 'Brak typu serwisu "Naprawa blacharska" w słowniku.');
      END;

      INSERT INTO maintenance (vehicle_id, maintenance_type_id, employee_id, start_date,
                               mileage_at_service, description)
      VALUES (l_b.vehicle_id, l_typ_serw, l_b.employee_id, TRUNC(p_data_zwrotu),
              p_przebieg_koncowy,
              'Automatycznie: poważna szkoda przy zwrocie (rezerwacja nr ' || p_booking_id || ')');
    END IF;

  EXCEPTION
    WHEN OTHERS THEN
      l_kod := SQLCODE; l_msg := SQLERRM; l_bt := DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      ROLLBACK TO sp_zwrot;
      p_loguj_blad('PKG_WYPOZYCZENIA.P_PRZYJMIJ_ZWROT', l_kod, l_msg, l_bt);
      RAISE;
  END p_przyjmij_zwrot;

  -- P5: kursor jawny z parametrem (OPEN / FETCH / CLOSE, %ROWTYPE, %NOTFOUND, %ROWCOUNT)
  PROCEDURE p_drukuj_historie_klienta (
    p_customer_id  IN customers.user_id%TYPE
  ) IS
    CURSOR c_historia (cp_klient NUMBER) IS
      SELECT b.booking_id, b.booking_status, b.start_date, b.planned_end_date,
             v.license_plate, m.make_name || ' ' || vt.model_name AS auto, b.total_cost
        FROM bookings b
        JOIN vehicles v       ON v.vehicle_id       = b.vehicle_id
        JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
        JOIN makes m          ON m.make_id          = vt.make_id
       WHERE b.customer_id = cp_klient
       ORDER BY b.start_date;

    r_hist     c_historia%ROWTYPE;
    l_klient   VARCHAR2(200);
    l_ile      NUMBER;
    l_zaplacil NUMBER;
    l_kod      NUMBER;
    l_msg      VARCHAR2(4000);
    l_bt       VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT u.first_name || ' ' || u.last_name
        INTO l_klient
        FROM customers c JOIN users u ON u.user_id = c.user_id
       WHERE c.user_id = p_customer_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono klienta o ID ' || p_customer_id || '.');
    END;

    DBMS_OUTPUT.PUT_LINE('Historia klienta: ' || l_klient || ' (ID ' || p_customer_id || ')');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 90, '-'));

    OPEN c_historia(p_customer_id);
    LOOP
      FETCH c_historia INTO r_hist;
      EXIT WHEN c_historia%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE(
           RPAD('#' || r_hist.booking_id, 6)
        || RPAD(r_hist.booking_status, 11)
        || TO_CHAR(r_hist.start_date, 'YYYY-MM-DD') || ' -> '
        || TO_CHAR(r_hist.planned_end_date, 'YYYY-MM-DD') || '  '
        || RPAD(r_hist.auto, 20) || RPAD(r_hist.license_plate, 10)
        || CASE WHEN r_hist.total_cost IS NULL THEN '-'
                ELSE TO_CHAR(r_hist.total_cost, 'FM9999990.00') || ' zł' END);
    END LOOP;
    l_ile := c_historia%ROWCOUNT;
    CLOSE c_historia;

    IF l_ile = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(brak wypożyczeń)');
    END IF;

    SELECT NVL(SUM(CASE WHEN t.transaction_type = 'REFUND' THEN -t.amount ELSE t.amount END), 0)
      INTO l_zaplacil
      FROM transactions t
      JOIN bookings b ON b.booking_id = t.booking_id
     WHERE b.customer_id = p_customer_id;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 90, '-'));
    DBMS_OUTPUT.PUT_LINE('Rezerwacji: ' || l_ile || ', wpłaty netto: '
                         || TO_CHAR(l_zaplacil, 'FM9999990.00') || ' zł');

  EXCEPTION
    WHEN OTHERS THEN
      l_kod := SQLCODE; l_msg := SQLERRM; l_bt := DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      IF c_historia%ISOPEN THEN CLOSE c_historia; END IF;
      p_loguj_blad('PKG_WYPOZYCZENIA.P_DRUKUJ_HISTORIE_KLIENTA', l_kod, l_msg, l_bt);
      RAISE;
  END p_drukuj_historie_klienta;


  /* =================== KURSORY REFERENCYJNE =================== */

  -- F8: OPEN ... FOR na kursorze silnie typowanym (kompilator sprawdza zgodność kolumn)
  FUNCTION f_historia_klienta (
    p_customer_id  IN customers.user_id%TYPE
  ) RETURN t_historia_cur IS
    l_cur  t_historia_cur;
    l_ile  NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_ile FROM customers WHERE user_id = p_customer_id;
    IF l_ile = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono klienta o ID ' || p_customer_id || '.');
    END IF;

    OPEN l_cur FOR
      SELECT b.booking_id,
             CASE b.booking_status
               WHEN 'RESERVED'  THEN 'zarezerwowana'
               WHEN 'ACTIVE'    THEN 'w trakcie'
               WHEN 'COMPLETED' THEN 'zakończona'
               ELSE 'anulowana'
             END,
             b.start_date,
             NVL(b.actual_return_date, b.planned_end_date),
             m.make_name || ' ' || vt.model_name,
             v.license_plate,
             b.total_cost
        FROM bookings b
        JOIN vehicles v       ON v.vehicle_id       = b.vehicle_id
        JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
        JOIN makes m          ON m.make_id          = vt.make_id
       WHERE b.customer_id = p_customer_id
       ORDER BY b.start_date DESC;

    RETURN l_cur;
  END f_historia_klienta;

  -- F9: OPEN ... FOR z dynamicznym SQL; kolumna sortowania wybierana z białej listy,
  --     wartości przekazywane zmiennymi wiązanymi (bez ryzyka SQL injection)
  FUNCTION f_rezerwacje (
    p_status  IN bookings.booking_status%TYPE DEFAULT NULL,
    p_sortuj  IN VARCHAR2 DEFAULT 'DATA'
  ) RETURN SYS_REFCURSOR IS
    l_cur      SYS_REFCURSOR;
    l_sortuj   VARCHAR2(60);
  BEGIN
    l_sortuj := CASE UPPER(TRIM(p_sortuj))
                  WHEN 'DATA'   THEN 'b.start_date, b.booking_id'
                  WHEN 'KLIENT' THEN 'u.last_name, u.first_name, b.start_date'
                  WHEN 'KOSZT'  THEN 'NVL(b.total_cost, 0) DESC, b.booking_id'
                END;

    IF l_sortuj IS NULL THEN
      RAISE_APPLICATION_ERROR(-20015,
        'Nieznany sposób sortowania "' || p_sortuj || '". Dozwolone: DATA, KLIENT, KOSZT.');
    END IF;

    IF p_status IS NOT NULL
       AND p_status NOT IN ('RESERVED', 'ACTIVE', 'COMPLETED', 'CANCELLED') THEN
      RAISE_APPLICATION_ERROR(-20015, 'Nieznany status rezerwacji "' || p_status || '".');
    END IF;

    OPEN l_cur FOR
         'SELECT b.booking_id, u.first_name || '' '' || u.last_name AS klient, '
      || '       v.license_plate, b.start_date, b.planned_end_date, '
      || '       b.booking_status, b.total_cost '
      || '  FROM bookings b '
      || '  JOIN users u    ON u.user_id    = b.customer_id '
      || '  JOIN vehicles v ON v.vehicle_id = b.vehicle_id '
      || ' WHERE (:p_status IS NULL OR b.booking_status = :p_status) '
      || ' ORDER BY ' || l_sortuj
      USING p_status, p_status;

    RETURN l_cur;
  END f_rezerwacje;

  -- Prywatna: zabezpieczenie tekstu wstawianego do HTML.
  -- CHR(38) to znak "&" – zapisany kodem, żeby SQL Developer nie traktował go
  -- jako zmiennej podstawienia.
  FUNCTION html (p_tekst IN VARCHAR2) RETURN VARCHAR2 IS
    c_amp CONSTANT VARCHAR2(1) := CHR(38);
  BEGIN
    RETURN REPLACE(REPLACE(REPLACE(REPLACE(p_tekst,
             c_amp, c_amp || 'amp;'),
             '<',   c_amp || 'lt;'),
             '>',   c_amp || 'gt;'),
             '"',   c_amp || 'quot;');
  END html;

  -- F10: konsument kursora referencyjnego z F8
  FUNCTION f_historia_html (
    p_customer_id  IN customers.user_id%TYPE
  ) RETURN CLOB IS
    l_cur   t_historia_cur;
    r       t_historia_rec;
    l_html  CLOB;
    l_ile   PLS_INTEGER;
  BEGIN
    l_cur := f_historia_klienta(p_customer_id);

    l_html := '<table class="t-Report-report" style="width:100%">'
           || '<tr><th class="t-Report-colHead">Nr</th>'
           || '<th class="t-Report-colHead">Status</th>'
           || '<th class="t-Report-colHead">Od</th>'
           || '<th class="t-Report-colHead">Do</th>'
           || '<th class="t-Report-colHead">Auto</th>'
           || '<th class="t-Report-colHead">Nr rej.</th>'
           || '<th class="t-Report-colHead">Koszt</th></tr>';

    LOOP
      FETCH l_cur INTO r;
      EXIT WHEN l_cur%NOTFOUND;

      l_html := l_html
        || '<tr><td class="t-Report-cell">' || r.booking_id || '</td>'
        || '<td class="t-Report-cell">' || html(r.status) || '</td>'
        || '<td class="t-Report-cell">' || TO_CHAR(r.data_od, 'YYYY-MM-DD') || '</td>'
        || '<td class="t-Report-cell">' || TO_CHAR(r.data_do, 'YYYY-MM-DD') || '</td>'
        || '<td class="t-Report-cell">' || html(r.auto) || '</td>'
        || '<td class="t-Report-cell">' || html(r.nr_rej) || '</td>'
        || '<td class="t-Report-cell" style="text-align:right">'
        || CASE WHEN r.koszt IS NULL THEN '–'
                ELSE TO_CHAR(r.koszt, 'FM9999990.00') || ' zł' END
        || '</td></tr>';
    END LOOP;
    l_ile := l_cur%ROWCOUNT;
    CLOSE l_cur;

    IF l_ile = 0 THEN
      RETURN '<p>Brak wypożyczeń.</p>';
    END IF;

    RETURN l_html || '</table>';
  EXCEPTION
    WHEN OTHERS THEN
      IF l_cur%ISOPEN THEN CLOSE l_cur; END IF;
      RAISE;
  END f_historia_html;

END pkg_wypozyczenia;
/
SHOW ERRORS
