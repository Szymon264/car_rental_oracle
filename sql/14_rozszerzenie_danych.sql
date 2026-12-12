/* =====================================================================
   14_rozszerzenie_danych.sql  –  powiększenie bazy
   ---------------------------------------------------------------------
   - 2 nowe oddziały: Wrocław Rynek, Poznań Lotnisko (ze współrzędnymi),
   - 3 nowe marki i 5 nowych modeli (BMW 320i, Hyundai i30, Hyundai Kona
     Electric, Skoda Fabia, Fiat Ducato),
   - 4 pracowników (kierownik i pracownik obsługi w każdym nowym oddziale),
   - 28 aut: po 10 we Wrocławiu i Poznaniu, 3 w Rzeszowie, 3 w Krakowie,
     2 w Warszawie – dodawane procedurą PKG_FLOTA.P_DODAJ_POJAZD,
   - 15 klientów – PKG_KLIENCI.P_ZAREJESTRUJ_KLIENTA, karty P_DODAJ_KARTE,
   - historia wypożyczeń nowych aut (VI–XII 2026): zakończone z płatnościami,
     kaucjami, rabatami, spóźnieniami i szkodami, trwające wypożyczenia,
     przyszłe rezerwacje oraz serwisy.

   Wymaga skryptów 01–13 (kolumny LATITUDE/LONGITUDE ze skryptu 13).
   Nie zmienia istniejących rekordów – testy 03/05/07/09 dotyczą danych
   ze skryptu 01. Skrypt można uruchomić ponownie: istniejące rekordy
   (e-mail, nr rejestracyjny, nazwa) są pomijane.
   Hasło wszystkich nowych kont: Haslo123!
   SQL Workshop -> SQL Scripts, kodowanie UTF-8.
   ===================================================================== */

-- 1. Marki i modele
INSERT INTO makes (make_name) SELECT 'BMW' FROM dual WHERE NOT EXISTS (SELECT 1 FROM makes WHERE make_name = 'BMW');
INSERT INTO makes (make_name) SELECT 'Hyundai' FROM dual WHERE NOT EXISTS (SELECT 1 FROM makes WHERE make_name = 'Hyundai');
INSERT INTO makes (make_name) SELECT 'Fiat' FROM dual WHERE NOT EXISTS (SELECT 1 FROM makes WHERE make_name = 'Fiat');
INSERT INTO vehicle_types (make_id, model_name, production_year, category, daily_rate, seating_capacity, max_load_kg, cargo_capacity_m3, fuel_type, transmission)
SELECT m.make_id, '320i', 2023, 'CAR', 329, 5, NULL, NULL, 'PETROL', 'AUTOMATIC'
  FROM makes m
 WHERE m.make_name = 'BMW'
   AND NOT EXISTS (SELECT 1 FROM vehicle_types vt WHERE vt.make_id = m.make_id AND vt.model_name = '320i');
INSERT INTO vehicle_types (make_id, model_name, production_year, category, daily_rate, seating_capacity, max_load_kg, cargo_capacity_m3, fuel_type, transmission)
SELECT m.make_id, 'i30', 2023, 'CAR', 139, 5, NULL, NULL, 'PETROL', 'MANUAL'
  FROM makes m
 WHERE m.make_name = 'Hyundai'
   AND NOT EXISTS (SELECT 1 FROM vehicle_types vt WHERE vt.make_id = m.make_id AND vt.model_name = 'i30');
INSERT INTO vehicle_types (make_id, model_name, production_year, category, daily_rate, seating_capacity, max_load_kg, cargo_capacity_m3, fuel_type, transmission)
SELECT m.make_id, 'Ducato', 2022, 'TRUCK', 289, 3, 1400, 13.0, 'DIESEL', 'MANUAL'
  FROM makes m
 WHERE m.make_name = 'Fiat'
   AND NOT EXISTS (SELECT 1 FROM vehicle_types vt WHERE vt.make_id = m.make_id AND vt.model_name = 'Ducato');
INSERT INTO vehicle_types (make_id, model_name, production_year, category, daily_rate, seating_capacity, max_load_kg, cargo_capacity_m3, fuel_type, transmission)
SELECT m.make_id, 'Fabia', 2023, 'CAR', 119, 5, NULL, NULL, 'PETROL', 'MANUAL'
  FROM makes m
 WHERE m.make_name = 'Skoda'
   AND NOT EXISTS (SELECT 1 FROM vehicle_types vt WHERE vt.make_id = m.make_id AND vt.model_name = 'Fabia');
INSERT INTO vehicle_types (make_id, model_name, production_year, category, daily_rate, seating_capacity, max_load_kg, cargo_capacity_m3, fuel_type, transmission)
SELECT m.make_id, 'Kona Electric', 2024, 'CAR', 239, 5, NULL, NULL, 'ELECTRIC', 'AUTOMATIC'
  FROM makes m
 WHERE m.make_name = 'Hyundai'
   AND NOT EXISTS (SELECT 1 FROM vehicle_types vt WHERE vt.make_id = m.make_id AND vt.model_name = 'Kona Electric');

-- 2. Oddziały
INSERT INTO branches (branch_name, street, city, region, zip_code, country, phone_number, latitude, longitude)
SELECT 'Wrocław Rynek', 'Rynek 33', 'Wrocław', 'dolnośląskie', '50-102', 'Polska', '+48717004000', 51.1097, 17.0318
  FROM dual
 WHERE NOT EXISTS (SELECT 1 FROM branches WHERE branch_name = 'Wrocław Rynek');
INSERT INTO branches (branch_name, street, city, region, zip_code, country, phone_number, latitude, longitude)
SELECT 'Poznań Lotnisko', 'ul. Bukowska 285', 'Poznań', 'wielkopolskie', '60-189', 'Polska', '+48617005000', 52.42095, 16.8263
  FROM dual
 WHERE NOT EXISTS (SELECT 1 FROM branches WHERE branch_name = 'Poznań Lotnisko');
COMMIT;

-- 3. Pracownicy nowych oddziałów
DECLARE
  PROCEDURE pracownik (
    p_imie IN VARCHAR2, p_nazwisko IN VARCHAR2, p_email IN VARCHAR2, p_tel IN VARCHAR2,
    p_oddzial IN VARCHAR2, p_rola IN VARCHAR2, p_pensja IN NUMBER, p_pesel IN VARCHAR2,
    p_ur IN DATE, p_ulica IN VARCHAR2, p_miasto IN VARCHAR2, p_woj IN VARCHAR2,
    p_kod IN VARCHAR2, p_zatr IN DATE
  ) IS
    l_id   NUMBER;
    l_odd  NUMBER;
    l_ile  NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_ile FROM users WHERE LOWER(email) = LOWER(p_email);
    IF l_ile > 0 THEN
      RETURN;
    END IF;
    SELECT branch_id INTO l_odd FROM branches WHERE branch_name = p_oddzial;
    INSERT INTO users (first_name, last_name, street, city, region, zip_code, country,
                       date_of_birth, email, phone_number, password_hash, created_at)
    VALUES (p_imie, p_nazwisko, p_ulica, p_miasto, p_woj, p_kod, 'Polska',
            p_ur, p_email, p_tel, 'HASH_PLACEHOLDER', p_zatr)
    RETURNING user_id INTO l_id;
    INSERT INTO employees (user_id, branch_id, monthly_salary, pesel, employee_role, hire_date)
    VALUES (l_id, l_odd, p_pensja, p_pesel, p_rola, p_zatr);
    pkg_klienci.p_ustaw_haslo(l_id, 'Haslo123!');
  END pracownik;
BEGIN
  pracownik('Barbara', 'Mazur', 'b.mazur@wypozyczalnia.pl', '+48505100200', 'Wrocław Rynek', 'MANAGER', 9200, '86052312345', DATE '1986-05-23', 'ul. Ruska 15', 'Wrocław', 'dolnośląskie', '50-079', DATE '2026-05-04');
  pracownik('Łukasz', 'Sikora', 'l.sikora@wypozyczalnia.pl', '+48505300400', 'Wrocław Rynek', 'CLERK', 6100, '94110867890', DATE '1994-11-08', 'ul. Oławska 9', 'Wrocław', 'dolnośląskie', '50-123', DATE '2026-05-11');
  pracownik('Monika', 'Baran', 'm.baran@wypozyczalnia.pl', '+48505500600', 'Poznań Lotnisko', 'MANAGER', 9100, '89021445678', DATE '1989-02-14', 'ul. Święty Marcin 30', 'Poznań', 'wielkopolskie', '61-806', DATE '2026-05-04');
  pracownik('Rafał', 'Kubiak', 'r.kubiak@wypozyczalnia.pl', '+48505700800', 'Poznań Lotnisko', 'CLERK', 6000, '96030398765', DATE '1996-03-03', 'ul. Dąbrowskiego 77', 'Poznań', 'wielkopolskie', '60-529', DATE '2026-05-18');
  COMMIT;
END;
/

-- 4. Pojazdy (PKG_FLOTA.P_DODAJ_POJAZD: walidacja VIN, duplikatów i przebiegu)
DECLARE
  PROCEDURE auto (
    p_oddzial IN VARCHAR2, p_marka IN VARCHAR2, p_model IN VARCHAR2,
    p_nr IN VARCHAR2, p_vin IN VARCHAR2, p_kolor IN VARCHAR2, p_km IN NUMBER
  ) IS
    l_odd  NUMBER;
    l_typ  NUMBER;
    l_id   NUMBER;
    l_ile  NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_ile FROM vehicles WHERE license_plate = p_nr;
    IF l_ile > 0 THEN
      RETURN;
    END IF;
    SELECT branch_id INTO l_odd FROM branches WHERE branch_name = p_oddzial;
    SELECT vt.vehicle_type_id INTO l_typ
      FROM vehicle_types vt JOIN makes m ON m.make_id = vt.make_id
     WHERE m.make_name = p_marka AND vt.model_name = p_model
     FETCH FIRST 1 ROW ONLY;
    pkg_flota.p_dodaj_pojazd(l_odd, l_typ, p_nr, p_vin, p_kolor, p_km, l_id);
  END auto;
BEGIN
  auto('Wrocław Rynek', 'Toyota', 'Corolla', 'DW 1001W', 'JTDZZZ26P00000001', 'Biały', 16890);
  auto('Wrocław Rynek', 'Skoda', 'Octavia', 'DW 2002W', 'TMBZZZ26P00000002', 'Grafitowy', 14273);
  auto('Wrocław Rynek', 'Volkswagen', 'Golf', 'DW 3003W', 'WVWZZZ26P00000003', 'Czerwony', 31304);
  auto('Wrocław Rynek', 'BMW', '320i', 'DW 4004W', 'WBAZZZ26P00000004', 'Czarny', 26523);
  auto('Wrocław Rynek', 'Hyundai', 'i30', 'DW 5005W', 'TMAZZZ26P00000005', 'Srebrny', 25383);
  auto('Wrocław Rynek', 'Skoda', 'Fabia', 'DW 6006W', 'TMBZZZ26P00000006', 'Niebieski', 36419);
  auto('Wrocław Rynek', 'Hyundai', 'Kona Electric', 'DW 7007W', 'TMAZZZ26P00000007', 'Biały', 11028);
  auto('Wrocław Rynek', 'Kia', 'Sportage', 'DW 8008W', 'U5YZZZ26P00000008', 'Szary', 13435);
  auto('Wrocław Rynek', 'Fiat', 'Ducato', 'DW 9009W', 'ZFAZZZ26P00000009', 'Biały', 11042);
  auto('Wrocław Rynek', 'Toyota', 'RAV4', 'DW 1010W', 'JTDZZZ26P00000010', 'Zielony', 29213);
  auto('Poznań Lotnisko', 'Tesla', 'Model 3', 'PO 1001P', '5YJZZZ26P00000011', 'Biały', 5241);
  auto('Poznań Lotnisko', 'BMW', '320i', 'PO 2002P', 'WBAZZZ26P00000012', 'Niebieski', 30898);
  auto('Poznań Lotnisko', 'Toyota', 'Corolla', 'PO 3003P', 'JTDZZZ26P00000013', 'Srebrny', 15457);
  auto('Poznań Lotnisko', 'Skoda', 'Fabia', 'PO 4004P', 'TMBZZZ26P00000014', 'Czerwony', 18839);
  auto('Poznań Lotnisko', 'Hyundai', 'i30', 'PO 5005P', 'TMAZZZ26P00000015', 'Biały', 39369);
  auto('Poznań Lotnisko', 'Toyota', 'RAV4', 'PO 6006P', 'JTDZZZ26P00000016', 'Czarny', 20517);
  auto('Poznań Lotnisko', 'Renault', 'Master', 'PO 7007P', 'VF1ZZZ26P00000017', 'Biały', 6589);
  auto('Poznań Lotnisko', 'Volkswagen', 'Golf', 'PO 8008P', 'WVWZZZ26P00000018', 'Szary', 8411);
  auto('Poznań Lotnisko', 'Hyundai', 'Kona Electric', 'PO 9009P', 'TMAZZZ26P00000019', 'Niebieski', 6043);
  auto('Poznań Lotnisko', 'Kia', 'Sportage', 'PO 1010P', 'U5YZZZ26P00000020', 'Grafitowy', 29864);
  auto('Rzeszów Centrum', 'BMW', '320i', 'RZ 4BMW3', 'WBAZZZ26P00000021', 'Biały', 30398);
  auto('Rzeszów Centrum', 'Skoda', 'Fabia', 'RZ 5FAB1', 'TMBZZZ26P00000022', 'Srebrny', 12655);
  auto('Rzeszów Centrum', 'Hyundai', 'i30', 'RZ 6I301', 'TMAZZZ26P00000023', 'Czerwony', 15701);
  auto('Kraków Lotnisko', 'Hyundai', 'Kona Electric', 'KR 2KONA', 'TMAZZZ26P00000024', 'Szary', 4387);
  auto('Kraków Lotnisko', 'Skoda', 'Fabia', 'KR 3FAB2', 'TMBZZZ26P00000025', 'Biały', 28436);
  auto('Kraków Lotnisko', 'Fiat', 'Ducato', 'KR 4DUC1', 'ZFAZZZ26P00000026', 'Biały', 13025);
  auto('Warszawa Mokotów', 'BMW', '320i', 'WA 6BMW2', 'WBAZZZ26P00000027', 'Czarny', 23403);
  auto('Warszawa Mokotów', 'Hyundai', 'i30', 'WA 7I302', 'TMAZZZ26P00000028', 'Niebieski', 37205);
  COMMIT;
END;
/

-- 5. Klienci (PKG_KLIENCI.P_ZAREJESTRUJ_KLIENTA) i karty (P_DODAJ_KARTE, algorytm Luhna)
DECLARE
  PROCEDURE klient (
    p_imie IN VARCHAR2, p_nazwisko IN VARCHAR2, p_email IN VARCHAR2, p_tel IN VARCHAR2,
    p_ulica IN VARCHAR2, p_miasto IN VARCHAR2, p_woj IN VARCHAR2, p_kod IN VARCHAR2,
    p_ur IN DATE, p_prawo IN VARCHAR2, p_data_pj IN DATE, p_od IN DATE,
    p_karta IN VARCHAR2, p_waznosc IN DATE, p_wlasciciel IN VARCHAR2
  ) IS
    l_id   NUMBER;
    l_k    NUMBER;
    l_ile  NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_ile FROM users WHERE LOWER(email) = LOWER(p_email);
    IF l_ile > 0 THEN
      RETURN;
    END IF;
    pkg_klienci.p_zarejestruj_klienta(p_imie, p_nazwisko, p_ulica, p_miasto, p_woj, p_kod,
                                      p_ur, p_email, p_tel, 'Haslo123!', p_prawo, p_data_pj, l_id);
    UPDATE users SET created_at = p_od WHERE user_id = l_id;
    IF p_karta IS NOT NULL THEN
      pkg_klienci.p_dodaj_karte(l_id, p_karta, p_wlasciciel, p_waznosc, l_k);
    END IF;
  END klient;
BEGIN
  klient('Jakub', 'Wróbel', 'jakub.wrobel@gmail.com', '+48602100201', 'ul. Świdnicka 12', 'Wrocław', 'dolnośląskie', '50-066', DATE '1991-03-12', 'PL-20101/10', DATE '2010-06-01', DATE '2026-04-01', '4158813998698797', DATE '2027-01-01', 'JAKUB WROBEL');
  klient('Natalia', 'Kaczmarek', 'natalia.kaczmarek@wp.pl', '+48602100202', 'ul. Półwiejska 8', 'Poznań', 'wielkopolskie', '61-888', DATE '1994-07-05', 'PL-20102/13', DATE '2013-09-10', DATE '2026-04-05', '5273091141707537', DATE '2028-06-01', 'NATALIA KACZMAREK');
  klient('Mateusz', 'Piotrowski', 'm.piotrowski@onet.pl', '+48602100203', 'ul. Grabiszyńska 101', 'Wrocław', 'dolnośląskie', '53-439', DATE '1988-11-30', 'PL-20103/07', DATE '2007-04-02', DATE '2026-04-09', '4645568151884474', DATE '2029-11-01', 'MATEUSZ PIOTROWSKI');
  klient('Zuzanna', 'Grabowska', 'zuzanna.grabowska@gmail.com', '+48602100204', 'ul. Głogowska 44', 'Poznań', 'wielkopolskie', '60-736', DATE '1997-01-21', 'PL-20104/16', DATE '2016-02-15', DATE '2026-04-13', '5429405576169877', DATE '2030-04-01', 'ZUZANNA GRABOWSKA');
  klient('Kacper', 'Pawlak', 'kacper.pawlak@interia.pl', '+48602100205', 'ul. Zwierzyniecka 5', 'Kraków', 'małopolskie', '31-103', DATE '1990-09-09', 'PL-20105/09', DATE '2009-10-20', DATE '2026-04-17', NULL, NULL, NULL);
  klient('Aleksandra', 'Michalska', 'ola.michalska@gmail.com', '+48602100206', 'ul. Grójecka 30', 'Warszawa', 'mazowieckie', '02-320', DATE '1985-05-17', 'PL-20106/04', DATE '2004-08-08', DATE '2026-04-21', '5116897684697880', DATE '2028-02-01', 'ALEKSANDRA MICHALSKA');
  klient('Szymon', 'Nowicki', 'szymon.nowicki@o2.pl', '+48602100207', 'ul. Kościuszki 7', 'Rzeszów', 'podkarpackie', '35-030', DATE '1993-12-01', 'PL-20107/12', DATE '2012-07-03', DATE '2026-04-25', '4093208196727316', DATE '2029-07-01', 'SZYMON NOWICKI');
  klient('Julia', 'Adamczyk', 'julia.adamczyk@gmail.com', '+48602100208', 'ul. Kromera 15', 'Wrocław', 'dolnośląskie', '51-163', DATE '1999-04-25', 'PL-20108/18', DATE '2018-05-30', DATE '2026-04-29', '5377848648876635', DATE '2030-12-01', 'JULIA ADAMCZYK');
  klient('Wojciech', 'Dudek', 'w.dudek@wp.pl', '+48602100209', 'ul. Garbary 50', 'Poznań', 'wielkopolskie', '61-758', DATE '1982-08-14', 'PL-20109/01', DATE '2001-03-12', DATE '2026-05-03', '4440029787534774', DATE '2027-05-01', 'WOJCIECH DUDEK');
  klient('Oliwia', 'Zając', 'oliwia.zajac@student.pl', '+48602100210', 'pl. Grunwaldzki 2', 'Wrocław', 'dolnośląskie', '50-384', DATE '2004-03-18', 'PL-20110/22', DATE '2022-05-06', DATE '2026-05-07', '5587680457178472', DATE '2028-10-01', 'OLIWIA ZAJAC');
  klient('Dawid', 'Król', 'dawid.krol@gmail.com', '+48602100211', 'ul. Długa 20', 'Gdańsk', 'pomorskie', '80-827', DATE '1987-06-06', 'PL-20111/06', DATE '2006-09-01', DATE '2026-05-11', '4267147513627017', DATE '2029-03-01', 'DAWID KROL');
  klient('Maja', 'Wieczorek', 'maja.wieczorek@onet.pl', '+48602100212', 'os. Bolesława Chrobrego 3', 'Poznań', 'wielkopolskie', '60-681', DATE '1996-10-10', 'PL-20112/15', DATE '2015-11-11', DATE '2026-05-15', '5207981933190846', DATE '2030-08-01', 'MAJA WIECZOREK');
  klient('Filip', 'Jabłoński', 'filip.jablonski@gmail.com', '+48602100213', 'ul. Piotrkowska 120', 'Łódź', 'łódzkie', '90-006', DATE '1992-02-02', 'PL-20113/11', DATE '2011-04-04', DATE '2026-05-19', NULL, NULL, NULL);
  klient('Wiktoria', 'Majewska', 'w.majewska@interia.pl', '+48602100214', 'ul. Floriańska 3', 'Kraków', 'małopolskie', '31-019', DATE '1995-08-19', 'PL-20114/14', DATE '2014-09-19', DATE '2026-05-23', '5452059972837924', DATE '2028-06-01', 'WIKTORIA MAJEWSKA');
  klient('Adrian', 'Olszewski', 'adrian.olszewski@gmail.com', '+48602100215', 'ul. Legnicka 60', 'Wrocław', 'dolnośląskie', '54-204', DATE '1989-01-27', 'PL-20115/08', DATE '2008-02-27', DATE '2026-05-27', '4984162294866280', DATE '2029-11-01', 'ADRIAN OLSZEWSKI');
  COMMIT;
END;
/

-- 6. Historia wypożyczeń, serwisy i końcowy stan aut
--    Koszt = dni x stawka - rabat + dni spóźnienia x stawka (jak w PKG_WYPOZYCZENIA).
--    Kaucja 500 zł: kara za szkodę z winy klienta potrącana z kaucji,
--    nadwyżka jako DAMAGE_FEE, reszta kaucji jako REFUND.
DECLARE
  l_ile  NUMBER;

  PROCEDURE wyp (
    p_email IN VARCHAR2, p_nr IN VARCHAR2, p_promo IN VARCHAR2, p_status IN VARCHAR2,
    p_od IN DATE, p_do IN DATE, p_zwrot IN DATE, p_km0 IN NUMBER, p_km1 IN NUMBER,
    p_koszt IN NUMBER, p_utw IN DATE, p_metoda IN VARCHAR2,
    p_sz_opis IN VARCHAR2 DEFAULT NULL, p_sz_st IN VARCHAR2 DEFAULT NULL,
    p_sz_koszt IN NUMBER DEFAULT NULL, p_sz_wina IN VARCHAR2 DEFAULT NULL
  ) IS
    l_klient  NUMBER;
    l_auto    NUMBER;
    l_prac    NUMBER;
    l_promo   NUMBER;
    l_karta   NUMBER;
    l_metoda  VARCHAR2(10) := p_metoda;
    l_rez     NUMBER;
    l_kara    NUMBER := 0;
    c_kaucja  CONSTANT NUMBER := 500;
  BEGIN
    SELECT user_id INTO l_klient FROM users WHERE LOWER(email) = LOWER(p_email);
    SELECT v.vehicle_id, (SELECT MIN(e.user_id) FROM employees e WHERE e.branch_id = v.branch_id)
      INTO l_auto, l_prac
      FROM vehicles v WHERE v.license_plate = p_nr;
    IF p_promo IS NOT NULL THEN
      SELECT promotion_id INTO l_promo FROM promotions WHERE promo_code = p_promo;
    END IF;
    IF l_metoda = 'CARD' THEN
      SELECT MIN(payment_details_id) INTO l_karta FROM payment_details WHERE customer_id = l_klient;
      IF l_karta IS NULL THEN
        l_metoda := 'CASH';
      END IF;
    END IF;

    INSERT INTO bookings (customer_id, vehicle_id, employee_id, promotion_id, booking_status,
                          start_date, planned_end_date, actual_return_date,
                          start_mileage, end_mileage, total_cost, created_at)
    VALUES (l_klient, l_auto, l_prac, l_promo, p_status, p_od, p_do, p_zwrot,
            p_km0, p_km1, p_koszt, p_utw)
    RETURNING booking_id INTO l_rez;

    IF p_status IN ('ACTIVE', 'COMPLETED') THEN
      INSERT INTO transactions (booking_id, payment_details_id, amount, transaction_date, payment_method, transaction_type)
      VALUES (l_rez, l_karta, c_kaucja, p_od, l_metoda, 'DEPOSIT');
    END IF;

    IF p_status = 'COMPLETED' THEN
      INSERT INTO transactions (booking_id, payment_details_id, amount, transaction_date, payment_method, transaction_type)
      VALUES (l_rez, l_karta, p_koszt, p_zwrot, l_metoda, 'PAYMENT');
      IF p_sz_opis IS NOT NULL THEN
        INSERT INTO damages (booking_id, description, severity, repair_cost, charged_to_customer, reported_date)
        VALUES (l_rez, p_sz_opis, p_sz_st, p_sz_koszt, p_sz_wina, p_zwrot);
        IF p_sz_wina = 'Y' THEN
          l_kara := p_sz_koszt;
        END IF;
      END IF;
      IF l_kara > c_kaucja THEN
        INSERT INTO transactions (booking_id, payment_details_id, amount, transaction_date, payment_method, transaction_type)
        VALUES (l_rez, l_karta, l_kara - c_kaucja, p_zwrot, l_metoda, 'DAMAGE_FEE');
      ELSIF l_kara < c_kaucja THEN
        INSERT INTO transactions (booking_id, payment_details_id, amount, transaction_date, payment_method, transaction_type)
        VALUES (l_rez, l_karta, c_kaucja - l_kara, p_zwrot, l_metoda, 'REFUND');
      END IF;
    END IF;
  END wyp;

  PROCEDURE serwis (
    p_nr IN VARCHAR2, p_typ IN VARCHAR2, p_od IN DATE, p_do IN DATE,
    p_km IN NUMBER, p_koszt IN NUMBER, p_opis IN VARCHAR2
  ) IS
  BEGIN
    INSERT INTO maintenance (vehicle_id, maintenance_type_id, employee_id, start_date, end_date,
                             mileage_at_service, cost, description)
    SELECT v.vehicle_id, t.maintenance_type_id,
           (SELECT MIN(e.user_id) FROM employees e WHERE e.branch_id = v.branch_id),
           p_od, p_do, p_km, p_koszt, NVL(p_opis, p_typ)
      FROM vehicles v, maintenance_types t
     WHERE v.license_plate = p_nr AND t.type_name = p_typ;
  END serwis;

  PROCEDURE stan (p_nr IN VARCHAR2, p_km IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    UPDATE vehicles SET mileage = p_km, vehicle_status = p_status WHERE license_plate = p_nr;
  END stan;
BEGIN
  -- ponowne uruchomienie: historia już jest
  SELECT COUNT(*) INTO l_ile
    FROM bookings b JOIN vehicles v ON v.vehicle_id = b.vehicle_id
   WHERE v.license_plate IN ('DW 1001W', 'PO 1001P');
  IF l_ile > 0 THEN
    RETURN;
  END IF;

  wyp('zuzanna.grabowska@gmail.com', 'PO 9009P', 'LATO26', 'COMPLETED', DATE '2026-06-15', DATE '2026-06-18', DATE '2026-06-18', 6043, 6457, 573.60, DATE '2026-06-12', 'CARD', 'Rysa na drzwiach', 'LOW', 200, 'Y');
  wyp('kacper.pawlak@interia.pl', 'RZ 6I301', NULL, 'COMPLETED', DATE '2026-06-15', DATE '2026-06-19', DATE '2026-06-19', 15701, 16069, 556.00, DATE '2026-06-12', 'TRANSFER');
  wyp('adrian.olszewski@gmail.com', 'DW 1010W', 'LATO26', 'COMPLETED', DATE '2026-06-16', DATE '2026-06-22', DATE '2026-06-22', 29213, 30371, 1195.20, DATE '2026-06-02', 'CASH');
  wyp('ola.michalska@gmail.com', 'WA 6BMW2', 'LATO26', 'COMPLETED', DATE '2026-06-17', DATE '2026-06-20', DATE '2026-06-20', 23403, 23787, 789.60, DATE '2026-06-04', 'CARD');
  wyp('ola.michalska@gmail.com', 'PO 6006P', NULL, 'COMPLETED', DATE '2026-06-18', DATE '2026-06-23', DATE '2026-06-23', 20517, 21057, 1245.00, DATE '2026-06-04', 'CARD');
  wyp('m.piotrowski@onet.pl', 'RZ 5FAB1', NULL, 'COMPLETED', DATE '2026-06-18', DATE '2026-06-25', DATE '2026-06-25', 12655, 14006, 833.00, DATE '2026-06-09', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 7007W', 'LATO26', 'COMPLETED', DATE '2026-06-19', DATE '2026-06-21', DATE '2026-06-21', 11028, 11386, 382.40, DATE '2026-06-04', 'CARD');
  wyp('dawid.krol@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-06-19', DATE '2026-06-26', DATE '2026-06-26', 13435, 13911, 1533.00, DATE '2026-06-11', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 9009W', NULL, 'COMPLETED', DATE '2026-06-19', DATE '2026-06-25', DATE '2026-06-25', 11042, 12332, 1734.00, DATE '2026-05-30', 'CARD');
  wyp('ola.michalska@gmail.com', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-06-21', DATE '2026-06-25', DATE '2026-06-25', 26523, 27247, 1316.00, DATE '2026-06-09', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'KR 2KONA', NULL, 'COMPLETED', DATE '2026-06-24', DATE '2026-06-26', DATE '2026-06-26', 4387, 4655, 478.00, DATE '2026-06-09', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 3003W', NULL, 'COMPLETED', DATE '2026-06-25', DATE '2026-07-01', DATE '2026-07-01', 31304, 31964, 894.00, DATE '2026-06-19', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'KR 4DUC1', NULL, 'COMPLETED', DATE '2026-06-25', DATE '2026-06-28', DATE '2026-06-28', 13025, 13538, 867.00, DATE '2026-06-14', 'CASH', 'Wgniecenie zderzaka', 'MEDIUM', 1100, 'Y');
  wyp('oliwia.zajac@student.pl', 'WA 7I302', 'STUDENT', 'COMPLETED', DATE '2026-06-25', DATE '2026-07-02', DATE '2026-07-02', 37205, 37674, 827.05, DATE '2026-06-17', 'TRANSFER');
  wyp('dawid.krol@gmail.com', 'DW 2002W', NULL, 'COMPLETED', DATE '2026-06-26', DATE '2026-07-02', DATE '2026-07-02', 14273, 14801, 1074.00, DATE '2026-06-17', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 1001P', NULL, 'COMPLETED', DATE '2026-06-26', DATE '2026-06-28', DATE '2026-06-28', 5241, 5651, 598.00, DATE '2026-06-19', 'TRANSFER');
  wyp('ola.michalska@gmail.com', 'PO 4004P', 'LATO26', 'COMPLETED', DATE '2026-06-26', DATE '2026-06-28', DATE '2026-06-28', 18839, 19275, 190.40, DATE '2026-06-14', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-06-27', DATE '2026-06-29', DATE '2026-06-29', 16890, 17036, 318.00, DATE '2026-06-24', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 8008P', NULL, 'COMPLETED', DATE '2026-06-27', DATE '2026-07-03', DATE '2026-07-03', 8411, 8909, 894.00, DATE '2026-06-21', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'KR 3FAB2', NULL, 'COMPLETED', DATE '2026-06-28', DATE '2026-06-30', DATE '2026-06-30', 28436, 28656, 238.00, DATE '2026-06-15', 'CASH');
  wyp('m.piotrowski@onet.pl', 'PO 5005P', NULL, 'COMPLETED', DATE '2026-06-29', DATE '2026-07-01', DATE '2026-07-01', 39369, 39805, 278.00, DATE '2026-06-13', 'CARD', 'Rysa na drzwiach', 'LOW', 200, 'Y');
  wyp('w.dudek@wp.pl', 'DW 5005W', 'LATO26', 'COMPLETED', DATE '2026-06-30', DATE '2026-07-02', DATE '2026-07-02', 25383, 25637, 222.40, DATE '2026-06-16', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 1010P', 'LATO26', 'COMPLETED', DATE '2026-06-30', DATE '2026-07-05', DATE '2026-07-05', 29864, 30569, 876.00, DATE '2026-06-10', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 2002P', 'LATO26', 'COMPLETED', DATE '2026-06-30', DATE '2026-07-04', DATE '2026-07-04', 30898, 31762, 1052.80, DATE '2026-06-18', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 3003P', 'LATO26', 'COMPLETED', DATE '2026-06-30', DATE '2026-07-06', DATE '2026-07-06', 15457, 16603, 763.20, DATE '2026-06-25', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-06-30', DATE '2026-07-03', DATE '2026-07-03', 6589, 7042, 777.00, DATE '2026-06-20', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'DW 6006W', 'LATO26', 'COMPLETED', DATE '2026-07-05', DATE '2026-07-12', DATE '2026-07-12', 36419, 37469, 666.40, DATE '2026-06-20', 'CARD');
  wyp('zuzanna.grabowska@gmail.com', 'RZ 4BMW3', NULL, 'COMPLETED', DATE '2026-07-05', DATE '2026-07-07', DATE '2026-07-07', 30398, 30694, 658.00, DATE '2026-07-02', 'CARD');
  wyp('oliwia.zajac@student.pl', 'PO 9009P', 'STUDENT', 'COMPLETED', DATE '2026-07-06', DATE '2026-07-09', DATE '2026-07-09', 6457, 6703, 609.45, DATE '2026-06-23', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'KR 4DUC1', 'LATO26', 'COMPLETED', DATE '2026-07-07', DATE '2026-07-14', DATE '2026-07-14', 13538, 14840, 1618.40, DATE '2026-06-21', 'CASH');
  wyp('szymon.nowicki@o2.pl', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-07-08', DATE '2026-07-14', DATE '2026-07-14', 17036, 17894, 954.00, DATE '2026-06-21', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'DW 7007W', NULL, 'COMPLETED', DATE '2026-07-09', DATE '2026-07-12', DATE '2026-07-12', 11386, 11614, 717.00, DATE '2026-06-20', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-07-09', DATE '2026-07-13', DATE '2026-07-13', 13911, 14619, 876.00, DATE '2026-07-01', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-07-10', DATE '2026-07-13', DATE '2026-07-13', 27247, 27430, 987.00, DATE '2026-07-06', 'TRANSFER');
  wyp('w.dudek@wp.pl', 'PO 8008P', NULL, 'COMPLETED', DATE '2026-07-13', DATE '2026-07-19', DATE '2026-07-19', 8909, 10151, 894.00, DATE '2026-07-02', 'TRANSFER');
  wyp('oliwia.zajac@student.pl', 'RZ 6I301', 'STUDENT', 'COMPLETED', DATE '2026-07-13', DATE '2026-07-17', DATE '2026-07-17', 16069, 16725, 472.60, DATE '2026-06-25', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 9009W', NULL, 'COMPLETED', DATE '2026-07-14', DATE '2026-07-18', DATE '2026-07-18', 12332, 12924, 1156.00, DATE '2026-07-03', 'CASH');
  wyp('natalia.kaczmarek@wp.pl', 'PO 4004P', 'LATO26', 'COMPLETED', DATE '2026-07-14', DATE '2026-07-21', DATE '2026-07-21', 19275, 20444, 666.40, DATE '2026-07-03', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 3003W', 'LATO26', 'COMPLETED', DATE '2026-07-15', DATE '2026-07-21', DATE '2026-07-21', 31964, 32864, 715.20, DATE '2026-07-12', 'TRANSFER');
  wyp('maja.wieczorek@onet.pl', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-07-16', DATE '2026-07-19', DATE '2026-07-19', 30569, 30872, 657.00, DATE '2026-06-30', 'CARD');
  wyp('ola.michalska@gmail.com', 'WA 6BMW2', NULL, 'COMPLETED', DATE '2026-07-16', DATE '2026-07-18', DATE '2026-07-18', 23787, 24145, 658.00, DATE '2026-06-26', 'TRANSFER');
  wyp('oliwia.zajac@student.pl', 'DW 1010W', 'STUDENT', 'COMPLETED', DATE '2026-07-17', DATE '2026-07-20', DATE '2026-07-20', 30371, 30716, 634.95, DATE '2026-06-30', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 1001P', 'LATO26', 'COMPLETED', DATE '2026-07-17', DATE '2026-07-20', DATE '2026-07-20', 5651, 6122, 717.60, DATE '2026-07-01', 'CARD', 'Pęknięta szyba (kamień z drogi)', 'LOW', 400, 'N');
  wyp('w.dudek@wp.pl', 'PO 5005P', NULL, 'COMPLETED', DATE '2026-07-17', DATE '2026-07-19', DATE '2026-07-19', 39805, 39961, 278.00, DATE '2026-07-13', 'TRANSFER');
  wyp('kacper.pawlak@interia.pl', 'PO 6006P', 'LATO26', 'COMPLETED', DATE '2026-07-17', DATE '2026-07-19', DATE '2026-07-19', 21057, 21323, 398.40, DATE '2026-06-27', 'CASH');
  wyp('dawid.krol@gmail.com', 'WA 7I302', 'LATO26', 'COMPLETED', DATE '2026-07-17', DATE '2026-07-24', DATE '2026-07-24', 37674, 38892, 778.40, DATE '2026-07-06', 'CARD', 'Pęknięta szyba (kamień z drogi)', 'LOW', 400, 'N');
  wyp('dawid.krol@gmail.com', 'PO 3003P', NULL, 'COMPLETED', DATE '2026-07-18', DATE '2026-07-20', DATE '2026-07-20', 16603, 16899, 318.00, DATE '2026-07-02', 'CASH');
  wyp('w.majewska@interia.pl', 'KR 2KONA', 'LATO26', 'COMPLETED', DATE '2026-07-19', DATE '2026-07-22', DATE '2026-07-22', 4655, 5288, 573.60, DATE '2026-07-11', 'CASH');
  wyp('oliwia.zajac@student.pl', 'RZ 5FAB1', 'LATO26', 'COMPLETED', DATE '2026-07-19', DATE '2026-07-25', DATE '2026-07-25', 14006, 14384, 571.20, DATE '2026-07-04', 'TRANSFER');
  wyp('m.piotrowski@onet.pl', 'DW 2002W', 'LATO26', 'COMPLETED', DATE '2026-07-20', DATE '2026-07-26', DATE '2026-07-26', 14801, 15563, 859.20, DATE '2026-07-14', 'CARD', 'Pęknięta szyba (kamień z drogi)', 'LOW', 400, 'N');
  wyp('oliwia.zajac@student.pl', 'RZ 4BMW3', NULL, 'COMPLETED', DATE '2026-07-21', DATE '2026-07-24', DATE '2026-07-24', 30694, 31318, 987.00, DATE '2026-07-10', 'CASH');
  wyp('kacper.pawlak@interia.pl', 'KR 3FAB2', 'LATO26', 'COMPLETED', DATE '2026-07-22', DATE '2026-07-24', DATE '2026-07-24', 28656, 28834, 190.40, DATE '2026-07-10', 'TRANSFER');
  wyp('szymon.nowicki@o2.pl', 'PO 2002P', NULL, 'COMPLETED', DATE '2026-07-25', DATE '2026-07-28', DATE '2026-07-28', 31762, 32017, 987.00, DATE '2026-07-12', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-07-25', DATE '2026-07-28', DATE '2026-07-28', 7042, 7573, 777.00, DATE '2026-07-21', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'DW 5005W', 'LATO26', 'COMPLETED', DATE '2026-07-26', DATE '2026-07-31', DATE '2026-07-31', 25637, 26392, 556.00, DATE '2026-07-12', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 6006W', 'LATO26', 'COMPLETED', DATE '2026-07-26', DATE '2026-07-28', DATE '2026-07-28', 37469, 37759, 190.40, DATE '2026-07-08', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-07-26', DATE '2026-07-31', DATE '2026-07-31', 14619, 14954, 1095.00, DATE '2026-07-06', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-07-27', DATE '2026-07-29', DATE '2026-07-29', 27430, 27620, 658.00, DATE '2026-07-24', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-07-28', DATE '2026-07-31', DATE '2026-07-31', 17894, 18332, 477.00, DATE '2026-07-23', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 8008P', NULL, 'COMPLETED', DATE '2026-07-28', DATE '2026-08-04', DATE '2026-08-04', 10151, 11061, 1043.00, DATE '2026-07-09', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 9009P', NULL, 'COMPLETED', DATE '2026-07-29', DATE '2026-08-01', DATE '2026-08-01', 6703, 6943, 717.00, DATE '2026-07-12', 'CARD');
  wyp('dawid.krol@gmail.com', 'WA 6BMW2', NULL, 'COMPLETED', DATE '2026-07-29', DATE '2026-08-03', DATE '2026-08-03', 24145, 24765, 1645.00, DATE '2026-07-14', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'KR 4DUC1', NULL, 'COMPLETED', DATE '2026-08-01', DATE '2026-08-04', DATE '2026-08-04', 14840, 15434, 867.00, DATE '2026-07-23', 'CARD');
  wyp('m.piotrowski@onet.pl', 'PO 5005P', NULL, 'COMPLETED', DATE '2026-08-01', DATE '2026-08-06', DATE '2026-08-06', 39961, 40626, 695.00, DATE '2026-07-15', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'KR 2KONA', NULL, 'COMPLETED', DATE '2026-08-02', DATE '2026-08-05', DATE '2026-08-05', 5288, 5921, 717.00, DATE '2026-07-28', 'TRANSFER');
  wyp('jakub.wrobel@gmail.com', 'DW 2002W', NULL, 'COMPLETED', DATE '2026-08-05', DATE '2026-08-09', DATE '2026-08-09', 15563, 15911, 716.00, DATE '2026-07-31', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 9009W', 'LATO26', 'COMPLETED', DATE '2026-08-05', DATE '2026-08-07', DATE '2026-08-07', 12924, 13274, 462.40, DATE '2026-07-19', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 3003P', 'LATO26', 'COMPLETED', DATE '2026-08-05', DATE '2026-08-09', DATE '2026-08-09', 16899, 17203, 508.80, DATE '2026-07-19', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'DW 7007W', 'LATO26', 'COMPLETED', DATE '2026-08-07', DATE '2026-08-11', DATE '2026-08-11', 11614, 12374, 764.80, DATE '2026-07-20', 'TRANSFER');
  wyp('w.dudek@wp.pl', 'PO 1001P', NULL, 'COMPLETED', DATE '2026-08-08', DATE '2026-08-14', DATE '2026-08-14', 6122, 7388, 1794.00, DATE '2026-07-24', 'CARD', 'Rysa na drzwiach', 'LOW', 250, 'Y');
  wyp('jakub.wrobel@gmail.com', 'PO 6006P', NULL, 'COMPLETED', DATE '2026-08-08', DATE '2026-08-11', DATE '2026-08-11', 21323, 21527, 747.00, DATE '2026-07-22', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-08-09', DATE '2026-08-12', DATE '2026-08-12', 30872, 31520, 657.00, DATE '2026-07-21', 'CARD');
  wyp('oliwia.zajac@student.pl', 'RZ 4BMW3', NULL, 'COMPLETED', DATE '2026-08-09', DATE '2026-08-12', DATE '2026-08-12', 31318, 31744, 987.00, DATE '2026-08-03', 'TRANSFER', 'Rysa na drzwiach', 'LOW', 200, 'Y');
  wyp('dawid.krol@gmail.com', 'DW 1010W', NULL, 'COMPLETED', DATE '2026-08-10', DATE '2026-08-12', DATE '2026-08-12', 30716, 31040, 498.00, DATE '2026-08-06', 'CARD');
  wyp('ola.michalska@gmail.com', 'KR 3FAB2', 'LATO26', 'COMPLETED', DATE '2026-08-10', DATE '2026-08-14', DATE '2026-08-14', 28834, 29434, 380.80, DATE '2026-07-31', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 5005W', NULL, 'COMPLETED', DATE '2026-08-11', DATE '2026-08-13', DATE '2026-08-13', 26392, 26670, 278.00, DATE '2026-08-03', 'CARD');
  wyp('oliwia.zajac@student.pl', 'DW 8008W', 'LATO26', 'COMPLETED', DATE '2026-08-11', DATE '2026-08-16', DATE '2026-08-16', 14954, 15669, 876.00, DATE '2026-07-24', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 9009P', 'LATO26', 'COMPLETED', DATE '2026-08-11', DATE '2026-08-17', DATE '2026-08-17', 6943, 8227, 1147.20, DATE '2026-08-08', 'CARD');
  wyp('oliwia.zajac@student.pl', 'DW 3003W', 'STUDENT', 'COMPLETED', DATE '2026-08-12', DATE '2026-08-18', DATE '2026-08-18', 32864, 33590, 759.90, DATE '2026-08-05', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'RZ 6I301', NULL, 'COMPLETED', DATE '2026-08-12', DATE '2026-08-18', DATE '2026-08-18', 16725, 17343, 834.00, DATE '2026-07-23', 'CASH');
  wyp('m.piotrowski@onet.pl', 'WA 7I302', 'LATO26', 'COMPLETED', DATE '2026-08-12', DATE '2026-08-14', DATE '2026-08-14', 38892, 39072, 222.40, DATE '2026-07-25', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 4004P', NULL, 'COMPLETED', DATE '2026-08-15', DATE '2026-08-20', DATE '2026-08-20', 20444, 21074, 595.00, DATE '2026-08-07', 'TRANSFER');
  wyp('dawid.krol@gmail.com', 'PO 8008P', 'LATO26', 'COMPLETED', DATE '2026-08-15', DATE '2026-08-21', DATE '2026-08-21', 11061, 11433, 715.20, DATE '2026-07-31', 'TRANSFER');
  wyp('maja.wieczorek@onet.pl', 'WA 6BMW2', NULL, 'COMPLETED', DATE '2026-08-15', DATE '2026-08-20', DATE '2026-08-20', 24765, 25505, 1645.00, DATE '2026-07-30', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'RZ 5FAB1', 'LATO26', 'COMPLETED', DATE '2026-08-19', DATE '2026-08-26', DATE '2026-08-26', 14384, 15602, 666.40, DATE '2026-08-11', 'CASH');
  wyp('kacper.pawlak@interia.pl', 'KR 4DUC1', NULL, 'COMPLETED', DATE '2026-08-20', DATE '2026-08-22', DATE '2026-08-22', 15434, 15666, 578.00, DATE '2026-08-09', 'TRANSFER');
  wyp('ola.michalska@gmail.com', 'DW 6006W', 'LATO26', 'COMPLETED', DATE '2026-08-21', DATE '2026-08-25', DATE '2026-08-26', 37759, 38371, 499.80, DATE '2026-08-02', 'TRANSFER');
  wyp('w.majewska@interia.pl', 'KR 2KONA', 'LATO26', 'COMPLETED', DATE '2026-08-21', DATE '2026-08-27', DATE '2026-08-27', 5921, 7145, 1147.20, DATE '2026-08-07', 'CASH');
  wyp('maja.wieczorek@onet.pl', 'PO 5005P', 'LATO26', 'COMPLETED', DATE '2026-08-21', DATE '2026-08-23', DATE '2026-08-23', 40626, 41020, 222.40, DATE '2026-08-17', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-08-22', DATE '2026-08-27', DATE '2026-08-27', 7573, 8038, 1295.00, DATE '2026-08-10', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'RZ 4BMW3', NULL, 'COMPLETED', DATE '2026-08-22', DATE '2026-08-29', DATE '2026-08-29', 31744, 33032, 2303.00, DATE '2026-08-04', 'CARD');
  wyp('m.piotrowski@onet.pl', 'PO 2002P', NULL, 'COMPLETED', DATE '2026-08-23', DATE '2026-08-28', DATE '2026-08-28', 32017, 33007, 1645.00, DATE '2026-08-12', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-08-24', DATE '2026-08-27', DATE '2026-08-27', 27620, 28238, 987.00, DATE '2026-08-05', 'CARD', 'Rysa na drzwiach', 'LOW', 300, 'Y');
  wyp('zuzanna.grabowska@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-08-25', DATE '2026-08-27', DATE '2026-08-27', 15669, 15919, 438.00, DATE '2026-08-06', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-08-25', DATE '2026-09-01', DATE '2026-09-01', 31520, 31982, 1533.00, DATE '2026-08-17', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-08-26', DATE '2026-08-31', DATE '2026-09-01', 18332, 18792, 954.00, DATE '2026-08-08', 'CASH');
  wyp('oliwia.zajac@student.pl', 'DW 2002W', 'LATO26', 'COMPLETED', DATE '2026-08-27', DATE '2026-08-31', DATE '2026-08-31', 15911, 16571, 572.80, DATE '2026-08-11', 'TRANSFER');
  wyp('ola.michalska@gmail.com', 'KR 3FAB2', 'LATO26', 'COMPLETED', DATE '2026-08-27', DATE '2026-08-29', DATE '2026-08-30', 29434, 29672, 309.40, DATE '2026-08-19', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 1010W', NULL, 'COMPLETED', DATE '2026-08-29', DATE '2026-09-01', DATE '2026-09-01', 31040, 31415, 747.00, DATE '2026-08-09', 'CASH');
  wyp('zuzanna.grabowska@gmail.com', 'WA 6BMW2', NULL, 'COMPLETED', DATE '2026-08-29', DATE '2026-09-05', DATE '2026-09-05', 25505, 26261, 2303.00, DATE '2026-08-13', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 7007W', 'LATO26', 'COMPLETED', DATE '2026-08-30', DATE '2026-09-06', DATE '2026-09-06', 12374, 13795, 1338.40, DATE '2026-08-19', 'CARD');
  wyp('zuzanna.grabowska@gmail.com', 'PO 1001P', NULL, 'COMPLETED', DATE '2026-08-30', DATE '2026-09-03', DATE '2026-09-03', 7388, 8208, 1196.00, DATE '2026-08-27', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 9009W', 'LATO26', 'COMPLETED', DATE '2026-08-31', DATE '2026-09-06', DATE '2026-09-08', 13274, 14434, 1965.20, DATE '2026-08-20', 'CARD', 'Pęknięta szyba (kamień z drogi)', 'LOW', 400, 'N');
  wyp('maja.wieczorek@onet.pl', 'PO 3003P', NULL, 'COMPLETED', DATE '2026-08-31', DATE '2026-09-02', DATE '2026-09-02', 17203, 17605, 318.00, DATE '2026-08-23', 'CARD');
  wyp('w.majewska@interia.pl', 'DW 3003W', NULL, 'COMPLETED', DATE '2026-09-01', DATE '2026-09-07', DATE '2026-09-09', 33590, 34372, 1192.00, DATE '2026-08-12', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 5005W', NULL, 'COMPLETED', DATE '2026-09-01', DATE '2026-09-06', DATE '2026-09-06', 26670, 27600, 695.00, DATE '2026-08-15', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 6006P', 'JESIEN26', 'COMPLETED', DATE '2026-09-01', DATE '2026-09-08', DATE '2026-09-08', 21527, 22689, 1568.70, DATE '2026-08-25', 'CARD', 'Wgniecenie zderzaka', 'MEDIUM', 900, 'Y');
  wyp('dawid.krol@gmail.com', 'PO 5005P', NULL, 'COMPLETED', DATE '2026-09-03', DATE '2026-09-08', DATE '2026-09-08', 41020, 41880, 695.00, DATE '2026-08-31', 'CARD');
  wyp('w.majewska@interia.pl', 'KR 2KONA', NULL, 'COMPLETED', DATE '2026-09-05', DATE '2026-09-12', DATE '2026-09-12', 7145, 8664, 1673.00, DATE '2026-08-28', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 9009P', NULL, 'COMPLETED', DATE '2026-09-05', DATE '2026-09-10', DATE '2026-09-10', 8227, 9317, 1195.00, DATE '2026-08-17', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'WA 7I302', NULL, 'COMPLETED', DATE '2026-09-08', DATE '2026-09-13', DATE '2026-09-13', 39072, 39762, 695.00, DATE '2026-08-22', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 2002W', NULL, 'COMPLETED', DATE '2026-09-09', DATE '2026-09-11', DATE '2026-09-11', 16571, 16739, 358.00, DATE '2026-08-26', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 4004P', NULL, 'COMPLETED', DATE '2026-09-09', DATE '2026-09-15', DATE '2026-09-15', 21074, 22364, 714.00, DATE '2026-08-27', 'TRANSFER');
  wyp('ola.michalska@gmail.com', 'RZ 4BMW3', 'JESIEN26', 'COMPLETED', DATE '2026-09-09', DATE '2026-09-16', DATE '2026-09-16', 33032, 34103, 2072.70, DATE '2026-09-05', 'CARD', 'Wgniecenie zderzaka', 'MEDIUM', 900, 'Y');
  wyp('m.piotrowski@onet.pl', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-09-10', DATE '2026-09-13', DATE '2026-09-13', 18792, 19368, 477.00, DATE '2026-09-02', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-09-10', DATE '2026-09-16', DATE '2026-09-16', 28238, 29108, 1974.00, DATE '2026-09-01', 'CARD');
  wyp('w.majewska@interia.pl', 'KR 3FAB2', NULL, 'COMPLETED', DATE '2026-09-10', DATE '2026-09-16', DATE '2026-09-16', 29672, 30122, 714.00, DATE '2026-08-31', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-09-10', DATE '2026-09-14', DATE '2026-09-14', 8038, 8722, 1036.00, DATE '2026-08-26', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'RZ 6I301', NULL, 'COMPLETED', DATE '2026-09-10', DATE '2026-09-15', DATE '2026-09-15', 17343, 18428, 695.00, DATE '2026-09-07', 'CASH');
  wyp('oliwia.zajac@student.pl', 'DW 8008W', 'JESIEN26', 'COMPLETED', DATE '2026-09-11', DATE '2026-09-13', DATE '2026-09-13', 15919, 16125, 394.20, DATE '2026-08-24', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 6006W', NULL, 'COMPLETED', DATE '2026-09-12', DATE '2026-09-18', DATE '2026-09-18', 38371, 39019, 714.00, DATE '2026-09-06', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 1001P', NULL, 'COMPLETED', DATE '2026-09-12', DATE '2026-09-16', DATE '2026-09-16', 8208, 9052, 1196.00, DATE '2026-09-04', 'CARD', 'Pęknięta szyba (kamień z drogi)', 'LOW', 400, 'N');
  wyp('m.piotrowski@onet.pl', 'DW 1010W', NULL, 'COMPLETED', DATE '2026-09-13', DATE '2026-09-18', DATE '2026-09-18', 31415, 32310, 1245.00, DATE '2026-09-09', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'KR 4DUC1', NULL, 'COMPLETED', DATE '2026-09-14', DATE '2026-09-19', DATE '2026-09-19', 15666, 16676, 1445.00, DATE '2026-09-09', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 3003P', NULL, 'COMPLETED', DATE '2026-09-14', DATE '2026-09-16', DATE '2026-09-16', 17605, 17775, 318.00, DATE '2026-08-29', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 8008P', 'JESIEN26', 'COMPLETED', DATE '2026-09-16', DATE '2026-09-23', DATE '2026-09-24', 11433, 11981, 1087.70, DATE '2026-09-03', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'DW 9009W', NULL, 'COMPLETED', DATE '2026-09-17', DATE '2026-09-19', DATE '2026-09-19', 14434, 14820, 578.00, DATE '2026-09-10', 'TRANSFER');
  wyp('natalia.kaczmarek@wp.pl', 'PO 2002P', NULL, 'COMPLETED', DATE '2026-09-17', DATE '2026-09-22', DATE '2026-09-22', 33007, 34102, 1645.00, DATE '2026-09-01', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 6006P', 'JESIEN26', 'COMPLETED', DATE '2026-09-18', DATE '2026-09-20', DATE '2026-09-20', 22689, 22911, 448.20, DATE '2026-09-15', 'CASH');
  wyp('maja.wieczorek@onet.pl', 'RZ 5FAB1', NULL, 'COMPLETED', DATE '2026-09-19', DATE '2026-09-23', DATE '2026-09-23', 15602, 15882, 476.00, DATE '2026-09-14', 'TRANSFER');
  wyp('zuzanna.grabowska@gmail.com', 'PO 9009P', 'JESIEN26', 'COMPLETED', DATE '2026-09-21', DATE '2026-09-28', DATE '2026-09-28', 9317, 9842, 1505.70, DATE '2026-09-02', 'CASH');
  wyp('oliwia.zajac@student.pl', 'DW 5005W', 'STUDENT', 'COMPLETED', DATE '2026-09-22', DATE '2026-09-29', DATE '2026-09-29', 27600, 28748, 827.05, DATE '2026-09-13', 'CARD');
  wyp('filip.jablonski@gmail.com', 'RZ 6I301', NULL, 'COMPLETED', DATE '2026-09-24', DATE '2026-09-30', DATE '2026-09-30', 18428, 18818, 834.00, DATE '2026-09-16', 'CASH', 'Rysa na drzwiach', 'LOW', 350, 'Y');
  wyp('julia.adamczyk@gmail.com', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-09-26', DATE '2026-09-29', DATE '2026-09-29', 31982, 32618, 657.00, DATE '2026-09-11', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 5005P', 'JESIEN26', 'COMPLETED', DATE '2026-09-26', DATE '2026-09-28', DATE '2026-09-28', 41880, 42236, 250.20, DATE '2026-09-13', 'CARD');
  wyp('oliwia.zajac@student.pl', 'KR 3FAB2', 'STUDENT', 'COMPLETED', DATE '2026-09-27', DATE '2026-10-01', DATE '2026-10-01', 30122, 30582, 404.60, DATE '2026-09-10', 'CARD');
  wyp('ola.michalska@gmail.com', 'PO 4004P', NULL, 'COMPLETED', DATE '2026-09-27', DATE '2026-10-04', DATE '2026-10-04', 22364, 23610, 833.00, DATE '2026-09-13', 'CARD');
  wyp('filip.jablonski@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-09-28', DATE '2026-10-02', DATE '2026-10-02', 16125, 16797, 876.00, DATE '2026-09-19', 'TRANSFER');
  wyp('filip.jablonski@gmail.com', 'WA 7I302', NULL, 'COMPLETED', DATE '2026-09-28', DATE '2026-10-01', DATE '2026-10-01', 39762, 40149, 417.00, DATE '2026-09-10', 'TRANSFER');
  wyp('dawid.krol@gmail.com', 'PO 3003P', NULL, 'COMPLETED', DATE '2026-09-29', DATE '2026-10-01', DATE '2026-10-03', 17775, 18127, 636.00, DATE '2026-09-11', 'CARD');
  wyp('oliwia.zajac@student.pl', 'WA 6BMW2', 'STUDENT', 'COMPLETED', DATE '2026-09-29', DATE '2026-10-01', DATE '2026-10-01', 26261, 26477, 559.30, DATE '2026-09-17', 'CARD', 'Wgniecenie zderzaka', 'MEDIUM', 750, 'Y');
  wyp('ola.michalska@gmail.com', 'DW 2002W', NULL, 'COMPLETED', DATE '2026-09-30', DATE '2026-10-05', DATE '2026-10-05', 16739, 17084, 895.00, DATE '2026-09-21', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-09-30', DATE '2026-10-04', DATE '2026-10-04', 29108, 29744, 1316.00, DATE '2026-09-27', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 6006W', 'JESIEN26', 'COMPLETED', DATE '2026-10-01', DATE '2026-10-05', DATE '2026-10-05', 39019, 39431, 428.40, DATE '2026-09-15', 'CARD');
  wyp('ola.michalska@gmail.com', 'DW 7007W', 'JESIEN26', 'COMPLETED', DATE '2026-10-01', DATE '2026-10-07', DATE '2026-10-07', 13795, 15085, 1290.60, DATE '2026-09-21', 'CARD');
  wyp('oliwia.zajac@student.pl', 'KR 2KONA', 'STUDENT', 'COMPLETED', DATE '2026-10-01', DATE '2026-10-06', DATE '2026-10-06', 8664, 9204, 1015.75, DATE '2026-09-16', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 1010W', 'JESIEN26', 'COMPLETED', DATE '2026-10-03', DATE '2026-10-10', DATE '2026-10-10', 32310, 32891, 1568.70, DATE '2026-09-24', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 3003W', 'JESIEN26', 'COMPLETED', DATE '2026-10-03', DATE '2026-10-08', DATE '2026-10-08', 34372, 35472, 670.50, DATE '2026-09-14', 'CASH');
  wyp('oliwia.zajac@student.pl', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-10-04', DATE '2026-10-08', DATE '2026-10-08', 19368, 20000, 636.00, DATE '2026-09-23', 'CARD');
  wyp('ola.michalska@gmail.com', 'PO 2002P', NULL, 'COMPLETED', DATE '2026-10-05', DATE '2026-10-10', DATE '2026-10-10', 34102, 34477, 1645.00, DATE '2026-09-16', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-10-05', DATE '2026-10-09', DATE '2026-10-09', 8722, 9570, 1036.00, DATE '2026-09-24', 'TRANSFER');
  wyp('julia.adamczyk@gmail.com', 'DW 9009W', NULL, 'COMPLETED', DATE '2026-10-07', DATE '2026-10-12', DATE '2026-10-12', 14820, 15430, 1445.00, DATE '2026-09-24', 'CARD');
  wyp('oliwia.zajac@student.pl', 'PO 8008P', 'JESIEN26', 'COMPLETED', DATE '2026-10-07', DATE '2026-10-09', DATE '2026-10-10', 11981, 12255, 417.20, DATE '2026-09-30', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-10-09', DATE '2026-10-16', DATE '2026-10-16', 32618, 34032, 1533.00, DATE '2026-09-26', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 6006P', NULL, 'COMPLETED', DATE '2026-10-09', DATE '2026-10-12', DATE '2026-10-14', 22911, 23690, 1245.00, DATE '2026-09-19', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'RZ 5FAB1', NULL, 'COMPLETED', DATE '2026-10-09', DATE '2026-10-15', DATE '2026-10-15', 15882, 16764, 714.00, DATE '2026-09-22', 'CARD', 'Rysa na drzwiach', 'LOW', 350, 'Y');
  wyp('dawid.krol@gmail.com', 'RZ 6I301', NULL, 'COMPLETED', DATE '2026-10-09', DATE '2026-10-14', DATE '2026-10-15', 18818, 19403, 834.00, DATE '2026-09-27', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 1001P', 'JESIEN26', 'COMPLETED', DATE '2026-10-11', DATE '2026-10-18', DATE '2026-10-18', 9052, 10564, 1883.70, DATE '2026-09-30', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'DW 5005W', NULL, 'COMPLETED', DATE '2026-10-12', DATE '2026-10-17', DATE '2026-10-17', 28748, 29598, 695.00, DATE '2026-10-01', 'TRANSFER');
  wyp('w.majewska@interia.pl', 'PO 5005P', 'JESIEN26', 'COMPLETED', DATE '2026-10-12', DATE '2026-10-19', DATE '2026-10-19', 42236, 43489, 875.70, DATE '2026-10-07', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'RZ 4BMW3', 'JESIEN26', 'COMPLETED', DATE '2026-10-12', DATE '2026-10-19', DATE '2026-10-19', 34103, 34705, 2072.70, DATE '2026-09-27', 'CARD');
  wyp('w.dudek@wp.pl', 'WA 7I302', NULL, 'COMPLETED', DATE '2026-10-13', DATE '2026-10-16', DATE '2026-10-16', 40149, 40338, 417.00, DATE '2026-10-02', 'TRANSFER');
  wyp('m.piotrowski@onet.pl', 'KR 4DUC1', 'JESIEN26', 'COMPLETED', DATE '2026-10-15', DATE '2026-10-17', DATE '2026-10-17', 16676, 17016, 520.20, DATE '2026-10-04', 'CASH');
  wyp('m.piotrowski@onet.pl', 'DW 1010W', NULL, 'COMPLETED', DATE '2026-10-19', DATE '2026-10-23', DATE '2026-10-23', 32891, 33395, 996.00, DATE '2026-09-30', 'CARD', 'Wgniecenie zderzaka', 'MEDIUM', 750, 'Y');
  wyp('adrian.olszewski@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-10-20', DATE '2026-10-27', DATE '2026-10-27', 16797, 18302, 1533.00, DATE '2026-10-11', 'CASH');
  wyp('kacper.pawlak@interia.pl', 'KR 3FAB2', NULL, 'COMPLETED', DATE '2026-10-20', DATE '2026-10-22', DATE '2026-10-22', 30582, 30848, 238.00, DATE '2026-10-08', 'TRANSFER');
  wyp('filip.jablonski@gmail.com', 'PO 9009P', 'JESIEN26', 'COMPLETED', DATE '2026-10-20', DATE '2026-10-22', DATE '2026-10-22', 9842, 10260, 430.20, DATE '2026-10-08', 'CASH');
  wyp('julia.adamczyk@gmail.com', 'KR 2KONA', NULL, 'COMPLETED', DATE '2026-10-21', DATE '2026-10-25', DATE '2026-10-25', 9204, 9476, 956.00, DATE '2026-10-08', 'TRANSFER');
  wyp('natalia.kaczmarek@wp.pl', 'DW 7007W', 'JESIEN26', 'COMPLETED', DATE '2026-10-22', DATE '2026-10-27', DATE '2026-10-27', 15085, 15655, 1075.50, DATE '2026-10-04', 'CARD');
  wyp('zuzanna.grabowska@gmail.com', 'PO 3003P', NULL, 'COMPLETED', DATE '2026-10-23', DATE '2026-10-30', DATE '2026-10-30', 18127, 19310, 1113.00, DATE '2026-10-03', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'RZ 5FAB1', NULL, 'COMPLETED', DATE '2026-10-24', DATE '2026-10-30', DATE '2026-10-30', 16764, 17460, 714.00, DATE '2026-10-16', 'CARD');
  wyp('oliwia.zajac@student.pl', 'DW 3003W', 'STUDENT', 'COMPLETED', DATE '2026-10-25', DATE '2026-10-29', DATE '2026-10-29', 35472, 35768, 506.60, DATE '2026-10-15', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 4004P', NULL, 'COMPLETED', DATE '2026-10-26', DATE '2026-11-02', DATE '2026-11-02', 23610, 24667, 833.00, DATE '2026-10-12', 'CARD', 'Rysa na drzwiach', 'LOW', 250, 'Y');
  wyp('m.piotrowski@onet.pl', 'WA 6BMW2', NULL, 'COMPLETED', DATE '2026-10-26', DATE '2026-10-31', DATE '2026-11-02', 26477, 27232, 2303.00, DATE '2026-10-17', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'KR 4DUC1', NULL, 'COMPLETED', DATE '2026-10-27', DATE '2026-11-01', DATE '2026-11-01', 17016, 17606, 1445.00, DATE '2026-10-18', 'TRANSFER');
  wyp('maja.wieczorek@onet.pl', 'PO 1001P', NULL, 'COMPLETED', DATE '2026-10-27', DATE '2026-11-01', DATE '2026-11-01', 10564, 11664, 1495.00, DATE '2026-10-17', 'CARD', 'Rysa na drzwiach', 'LOW', 350, 'Y');
  wyp('w.majewska@interia.pl', 'DW 2002W', 'JESIEN26', 'COMPLETED', DATE '2026-10-28', DATE '2026-11-02', DATE '2026-11-02', 17084, 17859, 805.50, DATE '2026-10-17', 'CARD');
  wyp('oliwia.zajac@student.pl', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-10-28', DATE '2026-11-02', DATE '2026-11-02', 29744, 30729, 1645.00, DATE '2026-10-20', 'CARD');
  wyp('zuzanna.grabowska@gmail.com', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-10-28', DATE '2026-11-02', DATE '2026-11-02', 34032, 34627, 1095.00, DATE '2026-10-15', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 5005P', NULL, 'COMPLETED', DATE '2026-10-28', DATE '2026-11-01', DATE '2026-11-01', 43489, 43953, 556.00, DATE '2026-10-16', 'CARD');
  wyp('w.majewska@interia.pl', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-10-28', DATE '2026-11-04', DATE '2026-11-04', 9570, 10578, 1813.00, DATE '2026-10-20', 'TRANSFER');
  wyp('dawid.krol@gmail.com', 'PO 2002P', 'JESIEN26', 'COMPLETED', DATE '2026-10-29', DATE '2026-11-04', DATE '2026-11-04', 34477, 35653, 1776.60, DATE '2026-10-10', 'TRANSFER');
  wyp('szymon.nowicki@o2.pl', 'RZ 6I301', NULL, 'COMPLETED', DATE '2026-10-29', DATE '2026-11-03', DATE '2026-11-03', 19403, 19898, 695.00, DATE '2026-10-24', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 6006W', 'JESIEN26', 'COMPLETED', DATE '2026-10-30', DATE '2026-11-06', DATE '2026-11-06', 39431, 40334, 749.70, DATE '2026-10-10', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'PO 6006P', NULL, 'COMPLETED', DATE '2026-10-30', DATE '2026-11-01', DATE '2026-11-01', 23690, 24062, 498.00, DATE '2026-10-14', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'RZ 4BMW3', 'JESIEN26', 'COMPLETED', DATE '2026-10-30', DATE '2026-11-01', DATE '2026-11-01', 34705, 35003, 592.20, DATE '2026-10-22', 'CARD', 'Rysa na drzwiach', 'LOW', 150, 'Y');
  wyp('jakub.wrobel@gmail.com', 'WA 7I302', NULL, 'COMPLETED', DATE '2026-10-30', DATE '2026-11-05', DATE '2026-11-05', 40338, 41154, 834.00, DATE '2026-10-25', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-10-31', DATE '2026-11-05', DATE '2026-11-05', 20000, 20895, 795.00, DATE '2026-10-14', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'DW 9009W', 'JESIEN26', 'COMPLETED', DATE '2026-11-03', DATE '2026-11-05', DATE '2026-11-05', 15430, 15646, 520.20, DATE '2026-10-19', 'TRANSFER');
  wyp('w.majewska@interia.pl', 'KR 2KONA', NULL, 'COMPLETED', DATE '2026-11-03', DATE '2026-11-05', DATE '2026-11-07', 9476, 9942, 956.00, DATE '2026-10-20', 'TRANSFER');
  wyp('zuzanna.grabowska@gmail.com', 'PO 8008P', NULL, 'COMPLETED', DATE '2026-11-03', DATE '2026-11-06', DATE '2026-11-06', 12255, 12459, 447.00, DATE '2026-10-15', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-11-08', DATE '2026-11-10', DATE '2026-11-10', 18302, 18502, 438.00, DATE '2026-10-23', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'KR 3FAB2', NULL, 'COMPLETED', DATE '2026-11-08', DATE '2026-11-15', DATE '2026-11-15', 30848, 32353, 833.00, DATE '2026-10-25', 'TRANSFER');
  wyp('ola.michalska@gmail.com', 'DW 5005W', NULL, 'COMPLETED', DATE '2026-11-09', DATE '2026-11-13', DATE '2026-11-13', 29598, 30174, 556.00, DATE '2026-11-03', 'CARD');
  wyp('filip.jablonski@gmail.com', 'DW 7007W', NULL, 'COMPLETED', DATE '2026-11-09', DATE '2026-11-15', DATE '2026-11-15', 15655, 16615, 1434.00, DATE '2026-11-02', 'CASH');
  wyp('jakub.wrobel@gmail.com', 'RZ 4BMW3', 'JESIEN26', 'COMPLETED', DATE '2026-11-10', DATE '2026-11-14', DATE '2026-11-14', 35003, 35787, 1184.40, DATE '2026-10-30', 'CARD');
  wyp('filip.jablonski@gmail.com', 'PO 6006P', NULL, 'COMPLETED', DATE '2026-11-11', DATE '2026-11-18', DATE '2026-11-18', 24062, 25448, 1743.00, DATE '2026-10-27', 'TRANSFER');
  wyp('w.dudek@wp.pl', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-11-15', DATE '2026-11-20', DATE '2026-11-20', 10578, 11273, 1295.00, DATE '2026-10-29', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'PO 9009P', NULL, 'COMPLETED', DATE '2026-11-15', DATE '2026-11-17', DATE '2026-11-17', 10260, 10540, 478.00, DATE '2026-10-30', 'CASH');
  wyp('w.dudek@wp.pl', 'WA 6BMW2', 'JESIEN26', 'COMPLETED', DATE '2026-11-15', DATE '2026-11-17', DATE '2026-11-18', 27232, 27522, 921.20, DATE '2026-11-02', 'CARD');
  wyp('w.majewska@interia.pl', 'PO 1010P', NULL, 'COMPLETED', DATE '2026-11-16', DATE '2026-11-21', DATE '2026-11-21', 34627, 35172, 1095.00, DATE '2026-11-09', 'CARD');
  wyp('dawid.krol@gmail.com', 'DW 1001W', NULL, 'COMPLETED', DATE '2026-11-17', DATE '2026-11-23', DATE '2026-11-23', 20895, 21399, 954.00, DATE '2026-11-12', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 1010W', NULL, 'COMPLETED', DATE '2026-11-18', DATE '2026-11-21', DATE '2026-11-21', 33395, 33749, 747.00, DATE '2026-11-08', 'CARD');
  wyp('maja.wieczorek@onet.pl', 'PO 4004P', 'JESIEN26', 'COMPLETED', DATE '2026-11-19', DATE '2026-11-24', DATE '2026-11-26', 24667, 25192, 773.50, DATE '2026-10-30', 'CARD');
  wyp('filip.jablonski@gmail.com', 'PO 1001P', NULL, 'COMPLETED', DATE '2026-11-20', DATE '2026-11-25', DATE '2026-11-25', 11664, 12314, 1495.00, DATE '2026-11-08', 'TRANSFER');
  wyp('maja.wieczorek@onet.pl', 'RZ 5FAB1', 'JESIEN26', 'COMPLETED', DATE '2026-11-20', DATE '2026-11-26', DATE '2026-11-26', 17460, 18774, 642.60, DATE '2026-11-08', 'CARD');
  wyp('jakub.wrobel@gmail.com', 'DW 4004W', NULL, 'COMPLETED', DATE '2026-11-21', DATE '2026-11-27', DATE '2026-11-27', 30729, 31875, 1974.00, DATE '2026-11-18', 'CARD');
  wyp('w.majewska@interia.pl', 'KR 4DUC1', NULL, 'COMPLETED', DATE '2026-11-21', DATE '2026-11-25', DATE '2026-11-25', 17606, 18302, 1156.00, DATE '2026-11-04', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'DW 3003W', NULL, 'COMPLETED', DATE '2026-11-22', DATE '2026-11-24', DATE '2026-11-24', 35768, 35964, 298.00, DATE '2026-11-08', 'TRANSFER');
  wyp('m.piotrowski@onet.pl', 'DW 2002W', 'JESIEN26', 'COMPLETED', DATE '2026-11-23', DATE '2026-11-27', DATE '2026-11-27', 17859, 18543, 644.40, DATE '2026-11-10', 'CARD');
  wyp('natalia.kaczmarek@wp.pl', 'PO 2002P', 'JESIEN26', 'COMPLETED', DATE '2026-11-24', DATE '2026-11-28', DATE '2026-11-28', 35653, 36321, 1184.40, DATE '2026-11-10', 'CARD');
  wyp('zuzanna.grabowska@gmail.com', 'PO 3003P', NULL, 'COMPLETED', DATE '2026-11-24', DATE '2026-11-27', DATE '2026-11-27', 19310, 19496, 477.00, DATE '2026-11-12', 'CARD');
  wyp('ola.michalska@gmail.com', 'DW 8008W', NULL, 'COMPLETED', DATE '2026-11-25', DATE '2026-11-30', DATE '2026-12-01', 18502, 19242, 1314.00, DATE '2026-11-22', 'CARD');
  wyp('szymon.nowicki@o2.pl', 'RZ 4BMW3', 'JESIEN26', 'COMPLETED', DATE '2026-11-26', DATE '2026-12-02', DATE '2026-12-02', 35787, 36171, 1776.60, DATE '2026-11-17', 'CARD');
  wyp('oliwia.zajac@student.pl', 'RZ 6I301', 'STUDENT', 'COMPLETED', DATE '2026-11-26', DATE '2026-12-01', DATE '2026-12-01', 19898, 20408, 590.75, DATE '2026-11-08', 'CARD');
  wyp('m.piotrowski@onet.pl', 'PO 5005P', 'JESIEN26', 'COMPLETED', DATE '2026-11-27', DATE '2026-12-03', DATE '2026-12-03', 43953, 44655, 750.60, DATE '2026-11-20', 'CARD');
  wyp('ola.michalska@gmail.com', 'DW 5005W', NULL, 'COMPLETED', DATE '2026-11-30', DATE '2026-12-04', DATE '2026-12-04', 30174, 30434, 556.00, DATE '2026-11-14', 'CARD');
  wyp('w.dudek@wp.pl', 'PO 7007P', NULL, 'COMPLETED', DATE '2026-11-30', DATE '2026-12-04', DATE '2026-12-04', 11273, 11809, 1036.00, DATE '2026-11-19', 'CARD');
  wyp('julia.adamczyk@gmail.com', 'PO 8008P', NULL, 'COMPLETED', DATE '2026-11-30', DATE '2026-12-05', DATE '2026-12-05', 12459, 13294, 745.00, DATE '2026-11-25', 'CARD');
  wyp('filip.jablonski@gmail.com', 'WA 7I302', NULL, 'COMPLETED', DATE '2026-11-30', DATE '2026-12-03', DATE '2026-12-03', 41154, 41805, 417.00, DATE '2026-11-18', 'TRANSFER');
  wyp('m.piotrowski@onet.pl', 'DW 1010W', NULL, 'COMPLETED', DATE '2026-12-01', DATE '2026-12-03', DATE '2026-12-03', 33749, 34187, 498.00, DATE '2026-11-11', 'CARD');
  wyp('adrian.olszewski@gmail.com', 'DW 6006W', NULL, 'COMPLETED', DATE '2026-12-01', DATE '2026-12-04', DATE '2026-12-04', 40334, 40775, 357.00, DATE '2026-11-13', 'CARD');
  wyp('w.majewska@interia.pl', 'KR 2KONA', NULL, 'COMPLETED', DATE '2026-12-03', DATE '2026-12-07', DATE '2026-12-07', 9942, 10454, 956.00, DATE '2026-11-21', 'CARD');
  wyp('dawid.krol@gmail.com', 'PO 4004P', NULL, 'COMPLETED', DATE '2026-12-06', DATE '2026-12-08', DATE '2026-12-08', 25192, 25464, 238.00, DATE '2026-12-03', 'TRANSFER');
  wyp('w.dudek@wp.pl', 'RZ 4BMW3', NULL, 'ACTIVE', DATE '2026-12-07', DATE '2026-12-12', NULL, 36171, NULL, NULL, DATE '2026-12-02', 'CARD');
  wyp('m.piotrowski@onet.pl', 'DW 1001W', NULL, 'ACTIVE', DATE '2026-12-08', DATE '2026-12-12', NULL, 21399, NULL, NULL, DATE '2026-12-03', 'CARD');
  wyp('filip.jablonski@gmail.com', 'PO 2002P', NULL, 'ACTIVE', DATE '2026-12-09', DATE '2026-12-18', NULL, 36321, NULL, NULL, DATE '2026-12-04', 'CASH');
  wyp('adrian.olszewski@gmail.com', 'PO 6006P', NULL, 'ACTIVE', DATE '2026-12-10', DATE '2026-12-17', NULL, 25448, NULL, NULL, DATE '2026-12-05', 'CARD');
  wyp('w.dudek@wp.pl', 'WA 6BMW2', NULL, 'ACTIVE', DATE '2026-12-10', DATE '2026-12-17', NULL, 27522, NULL, NULL, DATE '2026-12-05', 'CARD');
  wyp('kacper.pawlak@interia.pl', 'DW 4004W', NULL, 'ACTIVE', DATE '2026-12-11', DATE '2026-12-16', NULL, 31875, NULL, NULL, DATE '2026-12-06', 'CASH');
  wyp('natalia.kaczmarek@wp.pl', 'KR 2KONA', NULL, 'RESERVED', DATE '2026-12-15', DATE '2026-12-18', NULL, NULL, NULL, NULL, DATE '2026-12-12', NULL);
  wyp('szymon.nowicki@o2.pl', 'KR 4DUC1', NULL, 'RESERVED', DATE '2026-12-16', DATE '2026-12-20', NULL, NULL, NULL, NULL, DATE '2026-12-09', NULL);
  wyp('julia.adamczyk@gmail.com', 'PO 4004P', NULL, 'RESERVED', DATE '2026-12-16', DATE '2026-12-18', NULL, NULL, NULL, NULL, DATE '2026-12-10', NULL);
  wyp('adrian.olszewski@gmail.com', 'DW 1010W', NULL, 'RESERVED', DATE '2026-12-18', DATE '2026-12-21', NULL, NULL, NULL, NULL, DATE '2026-12-12', NULL);
  wyp('jakub.wrobel@gmail.com', 'DW 8008W', NULL, 'RESERVED', DATE '2026-12-18', DATE '2026-12-22', NULL, NULL, NULL, NULL, DATE '2026-12-11', NULL);
  wyp('kacper.pawlak@interia.pl', 'RZ 5FAB1', NULL, 'RESERVED', DATE '2026-12-18', DATE '2026-12-20', NULL, NULL, NULL, NULL, DATE '2026-12-09', NULL);
  wyp('w.dudek@wp.pl', 'PO 8008P', NULL, 'RESERVED', DATE '2026-12-19', DATE '2026-12-21', NULL, NULL, NULL, NULL, DATE '2026-12-12', NULL);
  wyp('w.dudek@wp.pl', 'PO 2002P', NULL, 'RESERVED', DATE '2026-12-20', DATE '2026-12-22', NULL, NULL, NULL, NULL, DATE '2026-12-11', NULL);
  wyp('szymon.nowicki@o2.pl', 'WA 7I302', NULL, 'RESERVED', DATE '2026-12-22', DATE '2026-12-27', NULL, NULL, NULL, NULL, DATE '2026-12-11', NULL);
  wyp('maja.wieczorek@onet.pl', 'PO 1010P', NULL, 'RESERVED', DATE '2026-12-24', DATE '2026-12-30', NULL, NULL, NULL, NULL, DATE '2026-12-12', NULL);
  wyp('adrian.olszewski@gmail.com', 'DW 2002W', NULL, 'RESERVED', DATE '2026-12-26', DATE '2026-12-28', NULL, NULL, NULL, NULL, DATE '2026-12-06', NULL);
  wyp('m.piotrowski@onet.pl', 'DW 6006W', NULL, 'RESERVED', DATE '2026-12-27', DATE '2026-12-31', NULL, NULL, NULL, NULL, DATE '2026-12-07', NULL);
  wyp('adrian.olszewski@gmail.com', 'DW 4004W', NULL, 'RESERVED', DATE '2026-12-29', DATE '2027-01-01', NULL, NULL, NULL, NULL, DATE '2026-12-12', NULL);
  wyp('ola.michalska@gmail.com', 'PO 6006P', NULL, 'RESERVED', DATE '2026-12-30', DATE '2027-01-01', NULL, NULL, NULL, NULL, DATE '2026-12-08', NULL);
  serwis('DW 1001W', 'Przegląd okresowy', DATE '2026-11-24', DATE '2026-11-25', 21399, 850, NULL);
  serwis('DW 4004W', 'Wymiana oleju', DATE '2026-11-28', DATE '2026-11-29', 31875, 350, NULL);
  serwis('DW 7007W', 'Przegląd okresowy', DATE '2026-11-16', DATE '2026-11-17', 16615, 850, NULL);
  serwis('DW 9009W', 'Naprawa blacharska', DATE '2026-12-09', NULL, 15646, NULL, 'Wymiana drzwi przesuwnych po kolizji parkingowej');
  serwis('DW 1010W', 'Wymiana opon', DATE '2026-12-04', DATE '2026-12-05', 34187, 400, NULL);
  serwis('PO 3003P', 'Przegląd okresowy', DATE '2026-11-28', DATE '2026-11-29', 19496, 850, NULL);
  serwis('PO 6006P', 'Wymiana oleju', DATE '2026-11-19', DATE '2026-11-20', 25448, 350, NULL);
  serwis('PO 9009P', 'Wymiana oleju', DATE '2026-11-18', DATE '2026-11-19', 10540, 350, NULL);
  serwis('RZ 5FAB1', 'Przegląd okresowy', DATE '2026-11-27', DATE '2026-11-28', 18774, 850, NULL);
  serwis('KR 3FAB2', 'Wymiana opon', DATE '2026-11-16', DATE '2026-11-17', 32353, 400, NULL);
  serwis('WA 7I302', 'Wymiana opon', DATE '2026-12-04', DATE '2026-12-05', 41805, 400, NULL);
  stan('DW 1001W', 21399, 'RENTED');
  stan('DW 2002W', 18543, 'AVAILABLE');
  stan('DW 3003W', 35964, 'AVAILABLE');
  stan('DW 4004W', 31875, 'RENTED');
  stan('DW 5005W', 30434, 'AVAILABLE');
  stan('DW 6006W', 40775, 'AVAILABLE');
  stan('DW 7007W', 16615, 'AVAILABLE');
  stan('DW 8008W', 19242, 'AVAILABLE');
  stan('DW 9009W', 15646, 'MAINTENANCE');
  stan('DW 1010W', 34187, 'AVAILABLE');
  stan('PO 1001P', 12314, 'AVAILABLE');
  stan('PO 2002P', 36321, 'RENTED');
  stan('PO 3003P', 19496, 'AVAILABLE');
  stan('PO 4004P', 25464, 'AVAILABLE');
  stan('PO 5005P', 44655, 'AVAILABLE');
  stan('PO 6006P', 25448, 'RENTED');
  stan('PO 7007P', 11809, 'AVAILABLE');
  stan('PO 8008P', 13294, 'AVAILABLE');
  stan('PO 9009P', 10540, 'AVAILABLE');
  stan('PO 1010P', 35172, 'AVAILABLE');
  stan('RZ 4BMW3', 36171, 'RENTED');
  stan('RZ 5FAB1', 18774, 'AVAILABLE');
  stan('RZ 6I301', 20408, 'AVAILABLE');
  stan('KR 2KONA', 10454, 'AVAILABLE');
  stan('KR 3FAB2', 32353, 'AVAILABLE');
  stan('KR 4DUC1', 18302, 'AVAILABLE');
  stan('WA 6BMW2', 27522, 'RENTED');
  stan('WA 7I302', 41805, 'AVAILABLE');
  COMMIT;
END;
/

-- 7. Kontrola (wynik w SQL Commands):
--    SELECT branch_name, aut_dostepnych, aut_wypozyczonych, aut_w_serwisie FROM v_mapa_oddzialow;

