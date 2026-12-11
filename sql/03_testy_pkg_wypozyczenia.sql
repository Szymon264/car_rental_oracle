/* =====================================================================
   TESTY PKG_WYPOZYCZENIA
   Uruchom w SQL Developerze klawiszem F5 (Run Script).
   Na końcu jest ROLLBACK – dane przykładowe wracają do stanu wyjściowego,
   zostają tylko wpisy w ERROR_LOG (zapisywane autonomicznie, celowo).
   Przy każdym teście w komentarzu jest OCZEKIWANY wynik.
   ===================================================================== */
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';


/* ---------------------------------------------------------------------
   TEST 1 – F1 f_czy_dostepne
   Oczekiwane: auto 2 = 0 (trwa wypożyczenie), auto 1 = 1, auto 5 = 0 (serwis)
   --------------------------------------------------------------------- */
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 1: dostępność aut ===');
  DBMS_OUTPUT.PUT_LINE('Auto 2 (wypożyczone): ' ||
    pkg_wypozyczenia.f_czy_dostepne(2, TRUNC(SYSDATE), TRUNC(SYSDATE) + 2));
  DBMS_OUTPUT.PUT_LINE('Auto 1 (wolne):       ' ||
    pkg_wypozyczenia.f_czy_dostepne(1, TRUNC(SYSDATE) + 1, TRUNC(SYSDATE) + 4));
  DBMS_OUTPUT.PUT_LINE('Auto 5 (w serwisie):  ' ||
    pkg_wypozyczenia.f_czy_dostepne(5, TRUNC(SYSDATE) + 1, TRUNC(SYSDATE) + 4));
END;
/


/* ---------------------------------------------------------------------
   TEST 2 – F3 f_dostepne_auta (kolekcja obiektów użyta w zwykłym SELECT)
   Oczekiwane: 8 aut (bez auta 3 – rezerwacja 5–7.11 – i auta 5 – serwis),
               koszt_szacowany = 3 dni x stawka - 10% (kod JESIEN26)
   --------------------------------------------------------------------- */
SELECT *
  FROM TABLE(pkg_wypozyczenia.f_dostepne_auta(DATE '2026-11-05', DATE '2026-11-08',
                                              p_kod_promocji => 'JESIEN26'));

-- Tylko oddział 1, tylko osobowe. Oczekiwane: RZ 1234A, RZ 5678B, RZ 3RAV4
SELECT vehicle_id, nr_rejestracyjny, marka, model_auta, stawka_dzienna, koszt_szacowany
  FROM TABLE(pkg_wypozyczenia.f_dostepne_auta(DATE '2026-11-05', DATE '2026-11-08', 1, 'CAR'));


/* ---------------------------------------------------------------------
   TEST 3 – F2 f_oblicz_koszt (obiekt T_KOSZT i jego metoda opis())
   Oczekiwane:
     a) 4 dni x 159.00 zł = 636.00 zł, rabat 10% (-63.60 zł); RAZEM: 572.40 zł
     b) jak wyżej + spóźnienie 2 dni (+318.00 zł); RAZEM: 890.40 zł
     c) błąd -20003 (LATO26 nie obowiązuje w listopadzie)
   --------------------------------------------------------------------- */
DECLARE
  l_k  t_koszt;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 3: kalkulacja kosztu ===');

  l_k := pkg_wypozyczenia.f_oblicz_koszt(1, DATE '2026-11-10', DATE '2026-11-14', 'JESIEN26');
  DBMS_OUTPUT.PUT_LINE('a) ' || l_k.opis());

  l_k := pkg_wypozyczenia.f_oblicz_koszt(1, DATE '2026-11-10', DATE '2026-11-14', 'JESIEN26',
                                         p_data_zwrotu => DATE '2026-11-16');
  DBMS_OUTPUT.PUT_LINE('b) ' || l_k.opis());

  BEGIN
    l_k := pkg_wypozyczenia.f_oblicz_koszt(1, DATE '2026-11-10', DATE '2026-11-14', 'LATO26');
    DBMS_OUTPUT.PUT_LINE('c) BŁĄD TESTU – kod powinien zostać odrzucony');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_zly_kod_rabatowy THEN
      DBMS_OUTPUT.PUT_LINE('c) OK, oczekiwany błąd: ' || SQLERRM);
  END;
END;
/

-- Ten sam obiekt użyty w SQL (np. do raportu w APEX)
SELECT t.k.liczba_dni AS dni, t.k.kwota_rabatu AS rabat, t.k.suma AS razem, t.k.opis() AS opis
  FROM (SELECT pkg_wypozyczenia.f_oblicz_koszt(4, DATE '2026-11-10', DATE '2026-11-13') AS k
          FROM dual) t;


/* ---------------------------------------------------------------------
   TEST 4 – F4 f_czy_klient_uprawniony
   Oczekiwane: klient 5 = 1, nowy 19-latek = 0, rezerwacja dla 19-latka = błąd -20004
   --------------------------------------------------------------------- */
DECLARE
  l_mlody  users.user_id%TYPE;
  l_rez    bookings.booking_id%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 4: uprawnienia klienta ===');
  DBMS_OUTPUT.PUT_LINE('Klient 5: ' || pkg_wypozyczenia.f_czy_klient_uprawniony(5));

  INSERT INTO users (first_name, last_name, street, city, region, zip_code,
                     date_of_birth, email, phone_number, password_hash)
  VALUES ('Test', 'Mlody', 'ul. Testowa 1', 'Rzeszów', 'podkarpackie', '35-001',
          ADD_MONTHS(TRUNC(SYSDATE), -12 * 19), 'test.mlody@test.pl', '+48699000111', 'HASH')
  RETURNING user_id INTO l_mlody;

  INSERT INTO customers (user_id, drivers_license_no, license_issue_date)
  VALUES (l_mlody, 'TEST-0001', ADD_MONTHS(TRUNC(SYSDATE), -6));

  DBMS_OUTPUT.PUT_LINE('Klient 19 lat (ID ' || l_mlody || '): '
                       || pkg_wypozyczenia.f_czy_klient_uprawniony(l_mlody));

  BEGIN
    pkg_wypozyczenia.p_utworz_rezerwacje(l_mlody, 4, 2, TRUNC(SYSDATE) + 1, TRUNC(SYSDATE) + 3,
                                         o_booking_id => l_rez);
    DBMS_OUTPUT.PUT_LINE('BŁĄD TESTU – rezerwacja nie powinna powstać');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_klient_nieuprawniony THEN
      DBMS_OUTPUT.PUT_LINE('OK, oczekiwany błąd: ' || SQLERRM);
  END;
END;
/


/* ---------------------------------------------------------------------
   TEST 4A – F6 / F7 wskaźnik zaufania (na danych wyjściowych)
   Oczekiwane:
     klient 5:  46 OBNIZONY  kaucja 750  (70 +3 za czysty zwrot -7 za spóźnienie -20 za szkodę MEDIUM)
     klienci 6, 7, 8: 73 STANDARD 500 (jeden czysty zwrot; szkoda klienta 7 nie z jego winy)
     klienci 9–12: 70 STANDARD 500 (brak zakończonych wypożyczeń)
     nowy klient z dwiema szkodami HIGH: 0 ZABLOKOWANY, rezerwacja = błąd -20014
   --------------------------------------------------------------------- */
SELECT z.customer_id, z.klient,
       z.zauf.wynik AS wynik, z.zauf.poziom AS poziom, z.zauf.kaucja AS kaucja,
       z.zauf.wypozyczen AS wypozyczen, z.zauf.bez_zastrzezen AS bez_zastrzezen,
       z.zauf.spoznien AS spoznien, z.zauf.szkod_z_winy AS szkody
  FROM (SELECT c.user_id AS customer_id, u.first_name || ' ' || u.last_name AS klient,
               pkg_wypozyczenia.f_zaufanie_klienta(c.user_id) AS zauf
          FROM customers c JOIN users u ON u.user_id = c.user_id) z
 ORDER BY z.customer_id;

DECLARE
  l_klient  users.user_id%TYPE;
  l_rez     bookings.booking_id%TYPE;
  l_z       t_zaufanie;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 4A: wskaźnik zaufania ===');
  l_z := pkg_wypozyczenia.f_zaufanie_klienta(5);
  DBMS_OUTPUT.PUT_LINE('Klient 5: ' || l_z.opis());
  DBMS_OUTPUT.PUT_LINE('Kaucja klienta 5: ' || pkg_wypozyczenia.f_kaucja_klienta(5) || ' zł');

  -- klient, który dwa razy oddał auto z poważną szkodą
  INSERT INTO users (first_name, last_name, street, city, region, zip_code,
                     date_of_birth, email, phone_number, password_hash)
  VALUES ('Test', 'Ryzykowny', 'ul. Testowa 2', 'Rzeszów', 'podkarpackie', '35-002',
          DATE '1990-01-01', 'test.ryzykowny@test.pl', '+48699000222', 'HASH')
  RETURNING user_id INTO l_klient;

  INSERT INTO customers (user_id, drivers_license_no, license_issue_date)
  VALUES (l_klient, 'TEST-0002', DATE '2010-01-01');

  FOR i IN 1 .. 2 LOOP
    INSERT INTO bookings (customer_id, vehicle_id, employee_id, booking_status, start_date,
                          planned_end_date, actual_return_date, start_mileage, end_mileage,
                          total_cost, created_at)
    VALUES (l_klient, 9, 4, 'COMPLETED', ADD_MONTHS(TRUNC(SYSDATE), -i * 2) - 3,
            ADD_MONTHS(TRUNC(SYSDATE), -i * 2), ADD_MONTHS(TRUNC(SYSDATE), -i * 2),
            30000, 30500, 477, ADD_MONTHS(TRUNC(SYSDATE), -i * 2) - 10)
    RETURNING booking_id INTO l_rez;

    INSERT INTO damages (booking_id, description, severity, repair_cost, charged_to_customer, reported_date)
    VALUES (l_rez, 'Test: rozbity przód', 'HIGH', 4000, 'Y', ADD_MONTHS(TRUNC(SYSDATE), -i * 2));
  END LOOP;

  l_z := pkg_wypozyczenia.f_zaufanie_klienta(l_klient);
  DBMS_OUTPUT.PUT_LINE('Klient ryzykowny: ' || l_z.opis());

  BEGIN
    pkg_wypozyczenia.p_utworz_rezerwacje(l_klient, 4, 2, TRUNC(SYSDATE) + 1, TRUNC(SYSDATE) + 3,
                                         o_booking_id => l_rez);
    DBMS_OUTPUT.PUT_LINE('BŁĄD TESTU – rezerwacja nie powinna powstać');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_niskie_zaufanie THEN
      DBMS_OUTPUT.PUT_LINE('OK, oczekiwany błąd: ' || SQLERRM);
  END;
END;
/


/* ---------------------------------------------------------------------
   TEST 5 – pełny cykl: P1 rezerwacja -> P3 wydanie -> P4 zwrot z poważną szkodą
   Auto 1 (Corolla, 159 zł/dzień), klient 5 (zaufanie 46 – OBNIZONY), pracownik 2, karta 1.
   Oczekiwane:
     - druga rezerwacja tego auta w tym terminie = błąd -20001
     - po wydaniu: status ACTIVE, auto RENTED, kaucja 750 (500 x 1,5 – podwyższona)
     - zwrot 1 dzień po terminie: 3 dni x 159 = 477 + spóźnienie 159 = 636.00
     - kara 1500 (tylko szkoda z winy klienta) > kaucja 750 -> DAMAGE_FEE 750, brak REFUND
     - auto w statusie MAINTENANCE, przebieg 45800, nowy wpis w MAINTENANCE
     - zaufanie klienta 5 po tym zwrocie: 4/100 ZABLOKOWANY (-7 spóźnienie, -35 szkoda HIGH)
   --------------------------------------------------------------------- */
DECLARE
  l_rez     bookings.booking_id%TYPE;
  l_rez2    bookings.booking_id%TYPE;
  l_koszt   t_koszt;
  l_status  VARCHAR2(200);
  l_z       t_zaufanie;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 5: rezerwacja -> wydanie -> zwrot ze szkodą ===');

  pkg_wypozyczenia.p_utworz_rezerwacje(
    p_customer_id => 5, p_vehicle_id => 1, p_employee_id => 2,
    p_od => TRUNC(SYSDATE), p_do => TRUNC(SYSDATE) + 3,
    o_booking_id => l_rez);
  DBMS_OUTPUT.PUT_LINE('Utworzono rezerwację nr ' || l_rez);

  BEGIN
    pkg_wypozyczenia.p_utworz_rezerwacje(6, 1, 2, TRUNC(SYSDATE) + 1, TRUNC(SYSDATE) + 2,
                                         o_booking_id => l_rez2);
    DBMS_OUTPUT.PUT_LINE('BŁĄD TESTU – podwójna rezerwacja');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_auto_niedostepne THEN
      DBMS_OUTPUT.PUT_LINE('OK, oczekiwany błąd: ' || SQLERRM);
  END;

  pkg_wypozyczenia.p_wydaj_auto(l_rez, p_employee_id => 2, p_metoda => 'CARD', p_karta_id => 1);
  SELECT b.booking_status || ' / auto: ' || v.vehicle_status
    INTO l_status
    FROM bookings b JOIN vehicles v ON v.vehicle_id = b.vehicle_id
   WHERE b.booking_id = l_rez;
  DBMS_OUTPUT.PUT_LINE('Po wydaniu: ' || l_status
                       || ', kaucja: ' || pkg_wypozyczenia.f_suma_wplat(l_rez, 'DEPOSIT'));

  pkg_wypozyczenia.p_przyjmij_zwrot(
    p_booking_id       => l_rez,
    p_przebieg_koncowy => 45800,
    p_metoda           => 'CARD',
    p_karta_id         => 1,
    p_szkody           => t_szkoda_tab(
                            t_szkoda('Pęknięta szyba czołowa', 'HIGH', 1500, 'Y'),
                            t_szkoda('Zarysowanie lusterka (sprzed wynajmu)', 'LOW', 150, 'N')),
    p_data_zwrotu      => TRUNC(SYSDATE) + 4,
    o_koszt            => l_koszt);

  DBMS_OUTPUT.PUT_LINE('Rozliczenie: ' || l_koszt.opis());

  FOR t IN (SELECT transaction_type, amount, payment_method
              FROM transactions WHERE booking_id = l_rez ORDER BY transaction_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE('  transakcja: ' || RPAD(t.transaction_type, 11)
                         || TO_CHAR(t.amount, 'FM9999990.00') || ' zł (' || t.payment_method || ')');
  END LOOP;

  SELECT v.vehicle_status || ', przebieg ' || v.mileage
    INTO l_status FROM vehicles v WHERE v.vehicle_id = 1;
  DBMS_OUTPUT.PUT_LINE('Auto 1 po zwrocie: ' || l_status);

  FOR m IN (SELECT description FROM maintenance WHERE vehicle_id = 1 AND end_date IS NULL) LOOP
    DBMS_OUTPUT.PUT_LINE('  serwis: ' || m.description);
  END LOOP;

  -- zwrot ma datę za 4 dni, więc wskaźnik liczymy na ten dzień
  l_z := pkg_wypozyczenia.f_zaufanie_klienta(5, TRUNC(SYSDATE) + 4);
  DBMS_OUTPUT.PUT_LINE('Klient 5 po zwrocie: ' || l_z.opis());
END;
/


/* ---------------------------------------------------------------------
   TEST 6 – P4 zwrot z drobną szkodą (kaucja pokrywa karę)
   Rezerwacja 6: auto 2 (Octavia 179 zł), 7 dni, kod JESIEN26 (-10%), kaucja 500 kartą 4.
   Oczekiwane: 7 x 179 = 1253.00 - 125.30 = 1127.70;
               kara 300 < kaucja 500 -> brak DAMAGE_FEE, REFUND 200.00; auto AVAILABLE
   --------------------------------------------------------------------- */
DECLARE
  l_koszt  t_koszt;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 6: zwrot – kaucja pokrywa karę ===');

  pkg_wypozyczenia.p_przyjmij_zwrot(
    p_booking_id       => 6,
    p_przebieg_koncowy => 31020,
    p_metoda           => 'CARD',
    p_karta_id         => 4,
    p_szkody           => t_szkoda_tab(t_szkoda('Wgniecenie drzwi kierowcy', 'LOW', 300, 'Y')),
    p_data_zwrotu      => DATE '2026-10-31',
    o_koszt            => l_koszt);

  DBMS_OUTPUT.PUT_LINE('Rozliczenie: ' || l_koszt.opis());
  FOR t IN (SELECT transaction_type, amount FROM transactions
             WHERE booking_id = 6 ORDER BY transaction_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE('  transakcja: ' || RPAD(t.transaction_type, 11)
                         || TO_CHAR(t.amount, 'FM9999990.00') || ' zł');
  END LOOP;
END;
/


/* ---------------------------------------------------------------------
   TEST 7 – obsługa błędów (każdy blok powinien wypisać "OK, oczekiwany błąd")
   --------------------------------------------------------------------- */
DECLARE
  l_koszt  t_koszt;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 7: błędy ===');

  -- a) wydanie auta z zakończonej rezerwacji -> -20005
  BEGIN
    pkg_wypozyczenia.p_wydaj_auto(1, 2, 'CASH');
    DBMS_OUTPUT.PUT_LINE('a) BŁĄD TESTU');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_zly_status THEN
      DBMS_OUTPUT.PUT_LINE('a) OK, oczekiwany błąd: ' || SQLERRM);
  END;

  -- b) przebieg mniejszy niż przy wydaniu (rez. 7: start 9800 km) -> -20007
  BEGIN
    pkg_wypozyczenia.p_przyjmij_zwrot(7, 9000, 'CASH', o_koszt => l_koszt);
    DBMS_OUTPUT.PUT_LINE('b) BŁĄD TESTU');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_zly_przebieg THEN
      DBMS_OUTPUT.PUT_LINE('b) OK, oczekiwany błąd: ' || SQLERRM);
  END;

  -- c) karta innego klienta (rez. 7 = klient 10, karta 1 = klient 5) -> -20008
  BEGIN
    pkg_wypozyczenia.p_przyjmij_zwrot(7, 10200, 'CARD', p_karta_id => 1, o_koszt => l_koszt);
    DBMS_OUTPUT.PUT_LINE('c) BŁĄD TESTU');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_platnosc THEN
      DBMS_OUTPUT.PUT_LINE('c) OK, oczekiwany błąd: ' || SQLERRM);
  END;

  -- d) nieprawidłowy stopień szkody -> -20009 (cały zwrot wycofany do savepointu)
  BEGIN
    pkg_wypozyczenia.p_przyjmij_zwrot(7, 10200, 'CASH',
      p_szkody => t_szkoda_tab(t_szkoda('Coś się stało', 'SUPER', 100, 'Y')),
      o_koszt  => l_koszt);
    DBMS_OUTPUT.PUT_LINE('d) BŁĄD TESTU');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_zle_dane_szkody THEN
      DBMS_OUTPUT.PUT_LINE('d) OK, oczekiwany błąd: ' || SQLERRM);
  END;

  -- e) nieistniejąca rezerwacja -> -20006
  BEGIN
    pkg_wypozyczenia.p_anuluj_rezerwacje(99999);
    DBMS_OUTPUT.PUT_LINE('e) BŁĄD TESTU');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_nie_znaleziono THEN
      DBMS_OUTPUT.PUT_LINE('e) OK, oczekiwany błąd: ' || SQLERRM);
  END;
END;
/


/* ---------------------------------------------------------------------
   TEST 8 – P2 anulowanie rezerwacji 9 (wpłacona zaliczka 300 zł przelewem)
   Oczekiwane: status CANCELLED, REFUND 300.00 (TRANSFER); ponowne anulowanie = -20005
   --------------------------------------------------------------------- */
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 8: anulowanie ===');
  pkg_wypozyczenia.p_anuluj_rezerwacje(9);

  FOR t IN (SELECT transaction_type, amount, payment_method
              FROM transactions WHERE booking_id = 9 ORDER BY transaction_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE('  transakcja: ' || RPAD(t.transaction_type, 11)
                         || TO_CHAR(t.amount, 'FM9999990.00') || ' zł (' || t.payment_method || ')');
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Saldo netto rezerwacji 9: ' || pkg_wypozyczenia.f_suma_wplat(9));

  BEGIN
    pkg_wypozyczenia.p_anuluj_rezerwacje(9);
  EXCEPTION
    WHEN pkg_wypozyczenia.e_zly_status THEN
      DBMS_OUTPUT.PUT_LINE('OK, oczekiwany błąd: ' || SQLERRM);
  END;
END;
/


/* ---------------------------------------------------------------------
   TEST 9 – P5 historia klienta (kursor jawny)
   Oczekiwane: rezerwacje 1 i 5 + rezerwacja z testu 5
   --------------------------------------------------------------------- */
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 9: historia klienta 5 ===');
  pkg_wypozyczenia.p_drukuj_historie_klienta(5);
END;
/


/* ---------------------------------------------------------------------
   TEST 10 – dziennik błędów (wpisy z testów 4, 5, 7, 8 zostają mimo ROLLBACK;
             funkcje nie logują – błąd z testu 3c trafia tylko do wywołującego)
   --------------------------------------------------------------------- */
SELECT log_id, TO_CHAR(log_date, 'HH24:MI:SS') AS czas, source_name, error_code, error_message
  FROM error_log
 ORDER BY log_id DESC
 FETCH FIRST 10 ROWS ONLY;


/* ---------------------------------------------------------------------
   TEST 11 – F3 jako funkcja PIPELINED + przerwanie pobierania (NO_DATA_NEEDED)
   Oczekiwane: 3 najtańsze wolne auta za miesiąc (pierwszy: KR 1GOLF, 447,00);
               zapytanie pobiera tylko 3 wiersze, funkcja kończy pracę bez błędu
   --------------------------------------------------------------------- */
SELECT nr_rejestracyjny, marka, model_auta, oddzial, koszt_szacowany
  FROM TABLE(pkg_wypozyczenia.f_dostepne_auta(TRUNC(SYSDATE) + 30, TRUNC(SYSDATE) + 33))
 FETCH FIRST 3 ROWS ONLY;


/* ---------------------------------------------------------------------
   TEST 12 – kursory referencyjne
   Oczekiwane:
     a) F8 (silnie typowany) dla klienta 6: 2 wiersze – #10 anulowana, #2 zakończona
     b) F9 (SYS_REFCURSOR) zakończone wg kosztu malejąco: pierwsza #2 – 1674.40
     c) nieznane sortowanie = błąd -20015
     d) F10: tabela HTML zaczynająca się od <table
   --------------------------------------------------------------------- */
DECLARE
  l_cur     pkg_wypozyczenia.t_historia_cur;
  r         pkg_wypozyczenia.t_historia_rec;
  l_rc      SYS_REFCURSOR;
  l_id      NUMBER;
  l_klient  VARCHAR2(110);
  l_nr      VARCHAR2(10);
  l_od      DATE;
  l_do      DATE;
  l_status  VARCHAR2(10);
  l_koszt   NUMBER;
  l_html    CLOB;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== TEST 12: kursory referencyjne ===');

  DBMS_OUTPUT.PUT_LINE('a) historia klienta 6 (kursor silnie typowany):');
  l_cur := pkg_wypozyczenia.f_historia_klienta(6);
  LOOP
    FETCH l_cur INTO r;
    EXIT WHEN l_cur%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE('   #' || r.booking_id || '  ' || RPAD(r.status, 14)
                         || TO_CHAR(r.data_od, 'YYYY-MM-DD') || '  ' || r.auto);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('   wierszy: ' || l_cur%ROWCOUNT);
  CLOSE l_cur;

  DBMS_OUTPUT.PUT_LINE('b) zakończone wypożyczenia wg kosztu (SYS_REFCURSOR):');
  l_rc := pkg_wypozyczenia.f_rezerwacje('COMPLETED', 'KOSZT');
  LOOP
    FETCH l_rc INTO l_id, l_klient, l_nr, l_od, l_do, l_status, l_koszt;
    EXIT WHEN l_rc%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE('   #' || RPAD(l_id, 5) || RPAD(l_klient, 24)
                         || TO_CHAR(l_koszt, 'FM9999990.00'));
  END LOOP;
  CLOSE l_rc;

  BEGIN
    l_rc := pkg_wypozyczenia.f_rezerwacje(NULL, 'KOLOR');
    DBMS_OUTPUT.PUT_LINE('c) BŁĄD TESTU');
  EXCEPTION
    WHEN pkg_wypozyczenia.e_zly_parametr THEN
      DBMS_OUTPUT.PUT_LINE('c) OK, oczekiwany błąd: ' || SQLERRM);
  END;

  l_html := pkg_wypozyczenia.f_historia_html(6);
  DBMS_OUTPUT.PUT_LINE('d) HTML: ' || DBMS_LOB.GETLENGTH(l_html) || ' znaków, początek: '
                       || DBMS_LOB.SUBSTR(l_html, 40, 1));
END;
/


/* ---------------------------------------------------------------------
   TEST 13 – progi zaufania w VARRAY (wyniki takie same jak przed zmianą)
   Oczekiwane: klient 5 = 46 OBNIZONY 750, klient 6 = 73 STANDARD 500
   --------------------------------------------------------------------- */
SELECT z.zauf.customer_id AS klient, z.zauf.wynik AS wynik,
       z.zauf.poziom AS poziom, z.zauf.kaucja AS kaucja
  FROM (SELECT pkg_wypozyczenia.f_zaufanie_klienta(c.user_id) AS zauf
          FROM customers c WHERE c.user_id IN (5, 6)) z
 ORDER BY 1;

-- Przywrócenie danych przykładowych
ROLLBACK;
