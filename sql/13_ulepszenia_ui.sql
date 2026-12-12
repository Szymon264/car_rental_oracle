/* =====================================================================
   13_ulepszenia_ui.sql  –  obiekty dla ulepszeń interfejsu APEX
   ---------------------------------------------------------------------
   1. Współrzędne geograficzne oddziałów (BRANCHES.LATITUDE / LONGITUDE)
   2. Widok V_MAPA_ODDZIALOW   – źródło regionu Map (pinezki + stan floty)
   3. Widok V_HARMONOGRAM      – źródło regionu Calendar (rezerwacje + serwis)
   4. Funkcja F_PIGULKA        – kolorowa „pigułka” statusu do raportów
   5. Funkcja F_HARMONOGRAM_HTML – oś czasu (Gantt) floty w HTML/CSS
   6. Funkcja F_DOKUMENT_HTML  – potwierdzenie rezerwacji / protokół
                                 wydania / protokół zwrotu do druku (PDF)

   Skrypt można uruchamiać wielokrotnie (kolumny dodawane tylko raz,
   widoki i funkcje przez CREATE OR REPLACE). Nie zmienia istniejących
   tabel, ograniczeń ani pakietów. Wymaga skryptów 01-12.
   SQL Workshop -> SQL Scripts, kodowanie UTF-8.
   ===================================================================== */


/* ---------------------------------------------------------------------
   1. Współrzędne oddziałów
   --------------------------------------------------------------------- */
DECLARE
  l_ile NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_ile
    FROM user_tab_columns
   WHERE table_name = 'BRANCHES' AND column_name = 'LATITUDE';
  IF l_ile = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE branches ADD (latitude NUMBER(9,6), longitude NUMBER(9,6))';
  END IF;
END;
/

UPDATE branches
   SET latitude  = CASE branch_name
                     WHEN 'Rzeszów Centrum'  THEN 50.041190
                     WHEN 'Kraków Lotnisko'  THEN 50.077730
                     WHEN 'Warszawa Mokotów' THEN 52.188000
                   END,
       longitude = CASE branch_name
                     WHEN 'Rzeszów Centrum'  THEN 22.004690
                     WHEN 'Kraków Lotnisko'  THEN 19.784830
                     WHEN 'Warszawa Mokotów' THEN 21.022000
                   END
 WHERE branch_name IN ('Rzeszów Centrum', 'Kraków Lotnisko', 'Warszawa Mokotów');

COMMIT;


/* ---------------------------------------------------------------------
   2. Widok dla mapy: oddział + adres + liczba aut wg statusu
   --------------------------------------------------------------------- */
CREATE OR REPLACE VIEW v_mapa_oddzialow AS
SELECT b.branch_id,
       b.branch_name,
       b.street || ', ' || b.zip_code || ' ' || b.city AS adres,
       b.phone_number,
       b.latitude,
       b.longitude,
       (SELECT COUNT(*) FROM vehicles v
         WHERE v.branch_id = b.branch_id AND v.vehicle_status = 'AVAILABLE')   AS aut_dostepnych,
       (SELECT COUNT(*) FROM vehicles v
         WHERE v.branch_id = b.branch_id AND v.vehicle_status = 'RENTED')      AS aut_wypozyczonych,
       (SELECT COUNT(*) FROM vehicles v
         WHERE v.branch_id = b.branch_id AND v.vehicle_status = 'MAINTENANCE') AS aut_w_serwisie
  FROM branches b
 WHERE b.latitude IS NOT NULL
   AND b.longitude IS NOT NULL;


/* ---------------------------------------------------------------------
   3. Widok dla kalendarza: rezerwacje i pobyty w serwisie jako zdarzenia.
      DATA_DO jest wyłączna (dzień po ostatnim dniu zdarzenia).
   --------------------------------------------------------------------- */
CREATE OR REPLACE VIEW v_harmonogram AS
SELECT 'R' || b.booking_id                                   AS zdarzenie_id,
       v.vehicle_id,
       v.branch_id,
       v.license_plate                                       AS nr_rej,
       v.license_plate || ' – #' || b.booking_id || ' '
         || u.first_name || ' ' || u.last_name               AS tytul,
       TRUNC(b.start_date)                                   AS data_od,
       GREATEST(TRUNC(b.start_date) + 1,
                CASE b.booking_status
                  WHEN 'COMPLETED' THEN TRUNC(b.actual_return_date)
                  WHEN 'ACTIVE'    THEN GREATEST(TRUNC(b.planned_end_date), TRUNC(SYSDATE) + 1)
                  ELSE TRUNC(b.planned_end_date)
                END)                                         AS data_do,
       b.booking_status                                      AS status,
       CASE b.booking_status
         WHEN 'RESERVED'  THEN 'ev-res'
         WHEN 'ACTIVE'    THEN 'ev-act'
         ELSE 'ev-done'
       END                                                   AS klasa,
       'Rezerwacja #' || b.booking_id || ': ' || u.first_name || ' ' || u.last_name
         || ', ' || TO_CHAR(b.start_date, 'YYYY-MM-DD') || ' – '
         || TO_CHAR(NVL(b.actual_return_date, b.planned_end_date), 'YYYY-MM-DD')
         || ', status: ' || CASE b.booking_status
                              WHEN 'RESERVED'  THEN 'zarezerwowana'
                              WHEN 'ACTIVE'    THEN 'w trakcie'
                              ELSE 'zakończona' END          AS opis
  FROM bookings b
  JOIN vehicles v ON v.vehicle_id = b.vehicle_id
  JOIN users u    ON u.user_id    = b.customer_id
 WHERE b.booking_status IN ('RESERVED', 'ACTIVE', 'COMPLETED')
UNION ALL
SELECT 'S' || m.maintenance_id,
       v.vehicle_id,
       v.branch_id,
       v.license_plate,
       v.license_plate || ' – serwis: ' || t.type_name,
       TRUNC(m.start_date),
       GREATEST(TRUNC(m.start_date) + 1, NVL(TRUNC(m.end_date), TRUNC(SYSDATE)) + 1),
       CASE WHEN m.end_date IS NULL THEN 'SERWIS_W_TOKU' ELSE 'SERWIS' END,
       CASE WHEN m.end_date IS NULL THEN 'ev-srv-open' ELSE 'ev-srv' END,
       'Serwis #' || m.maintenance_id || ': ' || t.type_name || ', od '
         || TO_CHAR(m.start_date, 'YYYY-MM-DD')
         || CASE WHEN m.end_date IS NULL THEN ' (w toku)'
                 ELSE ' do ' || TO_CHAR(m.end_date, 'YYYY-MM-DD') END
         || NVL2(m.description, ' – ' || m.description, '')
  FROM maintenance m
  JOIN vehicles v          ON v.vehicle_id = m.vehicle_id
  JOIN maintenance_types t ON t.maintenance_type_id = m.maintenance_type_id;


/* ---------------------------------------------------------------------
   4. Kolorowa pigułka statusu. W raporcie APEX ustaw w kolumnie
      Security -> Escape special characters: No.
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION f_pigulka (p_kod IN VARCHAR2) RETURN VARCHAR2 IS
  l_klasa  VARCHAR2(20);
  l_tekst  VARCHAR2(40);
BEGIN
  CASE UPPER(TRIM(p_kod))
    WHEN 'AVAILABLE'   THEN l_klasa := 'green';  l_tekst := 'dostępne';
    WHEN 'RENTED'      THEN l_klasa := 'blue';   l_tekst := 'wypożyczone';
    WHEN 'MAINTENANCE' THEN l_klasa := 'orange'; l_tekst := 'w serwisie';
    WHEN 'RETIRED'     THEN l_klasa := 'gray';   l_tekst := 'wycofane';
    WHEN 'RESERVED'    THEN l_klasa := 'blue';   l_tekst := 'zarezerwowana';
    WHEN 'ACTIVE'      THEN l_klasa := 'green';  l_tekst := 'w trakcie';
    WHEN 'COMPLETED'   THEN l_klasa := 'gray';   l_tekst := 'zakończona';
    WHEN 'CANCELLED'   THEN l_klasa := 'red';    l_tekst := 'anulowana';
    WHEN 'STANDARD'    THEN l_klasa := 'steel';  l_tekst := 'Standard';
    WHEN 'SREBRNY'     THEN l_klasa := 'silver'; l_tekst := 'Srebrny';
    WHEN 'ZLOTY'       THEN l_klasa := 'gold';   l_tekst := 'Złoty';
    WHEN 'PLATYNOWY'   THEN l_klasa := 'plat';   l_tekst := 'Platynowy';
    ELSE                    l_klasa := 'gray';   l_tekst := NVL(p_kod, '–');
  END CASE;
  RETURN '<span class="u-pill u-pill--' || l_klasa || '">' || l_tekst || '</span>';
END f_pigulka;
/


/* ---------------------------------------------------------------------
   5. Oś czasu floty (wykres Gantta) jako tabela HTML.
      Wiersze = pojazdy, kolumny = dni. Kolejne dni tego samego zdarzenia
      są łączone w jeden pasek (COLSPAN). Szczegóły w dymku (atrybut title).
      Techniki: kursory FOR, rekord, tablica asocjacyjna INDEX BY PLS_INTEGER,
      pętle FOR / WHILE, obsługa błędów.
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION f_harmonogram_html (
  p_od         IN DATE        DEFAULT TRUNC(SYSDATE) - 7,
  p_dni        IN PLS_INTEGER DEFAULT 35,
  p_branch_id  IN NUMBER      DEFAULT NULL
) RETURN CLOB IS
  TYPE t_dzien IS RECORD (
    klucz     VARCHAR2(20),
    klasa     VARCHAR2(20),
    etykieta  VARCHAR2(20),
    opis      VARCHAR2(500)
  );
  TYPE t_dni IS TABLE OF t_dzien INDEX BY PLS_INTEGER;

  l_od     DATE := TRUNC(NVL(p_od, SYSDATE - 7));
  l_ile    PLS_INTEGER := LEAST(GREATEST(NVL(p_dni, 35), 7), 120);
  l_dni    t_dni;
  l_html   CLOB;
  l_i      PLS_INTEGER;
  l_span   PLS_INTEGER;
  l_aut    PLS_INTEGER := 0;
  l_kl     VARCHAR2(40);

  FUNCTION esc (p IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(REPLACE(REPLACE(REPLACE(p, CHR(38), CHR(38) || 'amp;'),
             '<', CHR(38) || 'lt;'), '>', CHR(38) || 'gt;'), '"', CHR(38) || 'quot;');
  END esc;

  PROCEDURE dopisz (p IN VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_html, LENGTH(p), p);
  END dopisz;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_html, TRUE);

  dopisz('<style>'
    || '.gantt-wrap{overflow-x:auto;border-radius:8px}'
    || '.gantt{border-collapse:collapse;font-size:11px;min-width:100%}'
    || '.gantt th,.gantt td{border:1px solid #E3E8EF;height:26px;padding:0;text-align:center}'
    || '.gantt th{background:#1E2A3A;color:#fff;font-weight:600;min-width:24px}'
    || '.gantt th.we{background:#2C3E55}'
    || '.gantt th.today{background:#F2A93B;color:#1E2A3A}'
    || '.gantt .g-car{position:sticky;left:0;background:#fff;text-align:left;padding:0 8px;'
    ||   'white-space:nowrap;font-weight:600;min-width:150px;z-index:1}'
    || '.gantt .g-car small{display:block;font-weight:400;color:#6B7280}'
    || '.gantt td.g-bar{color:#fff;font-weight:600;cursor:help;border-radius:4px}'
    || '.g-res{background:#3B82F6}.g-act{background:#10B981}.g-done{background:#9CA3AF}'
    || '.g-srv{background:#F59E0B}.g-srv-open{background:#EF4444}'
    || '.gantt td.today-col{background:#FFF7E6}'
    || '.g-legend span{display:inline-block;padding:2px 10px;margin:0 6px 8px 0;border-radius:10px;'
    ||   'color:#fff;font-size:12px}'
    || '</style>');

  dopisz('<div class="g-legend">'
    || '<span class="g-res">zarezerwowana</span><span class="g-act">w trakcie</span>'
    || '<span class="g-done">zakończona</span><span class="g-srv">serwis zakończony</span>'
    || '<span class="g-srv-open">serwis w toku</span></div>');

  -- nagłówek: dni
  dopisz('<div class="gantt-wrap"><table class="gantt"><tr><th class="g-car">Pojazd</th>');
  FOR d IN 0 .. l_ile - 1 LOOP
    l_kl := CASE
              WHEN l_od + d = TRUNC(SYSDATE) THEN 'today'
              WHEN TO_CHAR(l_od + d, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT', 'SUN') THEN 'we'
            END;
    dopisz('<th class="' || l_kl || '" title="' || TO_CHAR(l_od + d, 'YYYY-MM-DD') || '">'
      || TO_CHAR(l_od + d, 'DD') || '<br>' || TO_CHAR(l_od + d, 'MM') || '</th>');
  END LOOP;
  dopisz('</tr>');

  -- wiersze: pojazdy
  FOR r_auto IN (
    SELECT v.vehicle_id, v.license_plate,
           m.make_name || ' ' || vt.model_name AS model, b.branch_name
      FROM vehicles v
      JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
      JOIN makes m          ON m.make_id = vt.make_id
      JOIN branches b       ON b.branch_id = v.branch_id
     WHERE v.vehicle_status <> 'RETIRED'
       AND (p_branch_id IS NULL OR v.branch_id = p_branch_id)
     ORDER BY b.branch_name, v.license_plate
  ) LOOP
    l_aut := l_aut + 1;
    l_dni.DELETE;

    -- zdarzenia pojazdu nachodzące na okno [l_od, l_od + l_ile)
    FOR r_zd IN (
      SELECT zdarzenie_id, data_od, data_do, klasa, opis
        FROM v_harmonogram
       WHERE vehicle_id = r_auto.vehicle_id
         AND data_od < l_od + l_ile
         AND data_do > l_od
       ORDER BY CASE WHEN zdarzenie_id LIKE 'S%' THEN 2 ELSE 1 END, data_od
    ) LOOP
      FOR d IN GREATEST(0, r_zd.data_od - l_od) .. LEAST(l_ile, r_zd.data_do - l_od) - 1 LOOP
        l_dni(d).klucz    := r_zd.zdarzenie_id;
        l_dni(d).klasa    := REPLACE(r_zd.klasa, 'ev-', 'g-');
        l_dni(d).etykieta := CASE WHEN r_zd.zdarzenie_id LIKE 'R%'
                                  THEN '#' || SUBSTR(r_zd.zdarzenie_id, 2) ELSE 'S' END;
        l_dni(d).opis     := r_zd.opis;
      END LOOP;
    END LOOP;

    dopisz('<tr><td class="g-car">' || esc(r_auto.license_plate)
      || '<small>' || esc(r_auto.model) || ' · ' || esc(r_auto.branch_name) || '</small></td>');

    l_i := 0;
    WHILE l_i < l_ile LOOP
      IF l_dni.EXISTS(l_i) THEN
        l_span := 1;
        WHILE l_i + l_span < l_ile
          AND l_dni.EXISTS(l_i + l_span)
          AND l_dni(l_i + l_span).klucz = l_dni(l_i).klucz LOOP
          l_span := l_span + 1;
        END LOOP;
        dopisz('<td colspan="' || l_span || '" class="g-bar ' || l_dni(l_i).klasa
          || '" title="' || esc(l_dni(l_i).opis) || '">'
          || CASE WHEN l_span >= 2 THEN esc(l_dni(l_i).etykieta) END || '</td>');
        l_i := l_i + l_span;
      ELSE
        dopisz('<td' || CASE WHEN l_od + l_i = TRUNC(SYSDATE) THEN ' class="today-col"' END
          || '></td>');
        l_i := l_i + 1;
      END IF;
    END LOOP;
    dopisz('</tr>');
  END LOOP;

  dopisz('</table></div>');

  IF l_aut = 0 THEN
    RETURN '<p>Brak pojazdów w wybranym oddziale.</p>';
  END IF;
  RETURN l_html;
EXCEPTION
  WHEN OTHERS THEN
    p_loguj_blad('F_HARMONOGRAM_HTML', SQLCODE, SQLERRM, DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    RAISE;
END f_harmonogram_html;
/


/* ---------------------------------------------------------------------
   6. Dokument do druku / zapisu jako PDF.
      p_typ: POTWIERDZENIE (rezerwacji), WYDANIE, ZWROT.
      Klient (rola CUSTOMER) może wydrukować tylko własną rezerwację.
      Błędy: -20040 brak dostępu, -20041 dokument niedostępny dla statusu.
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION f_dokument_html (
  p_booking_id  IN NUMBER,
  p_typ         IN VARCHAR2,
  p_user_id     IN NUMBER,
  p_rola        IN VARCHAR2
) RETURN CLOB IS
  CURSOR c_dane IS
    SELECT b.*,
           u.first_name || ' ' || u.last_name             AS klient,
           u.email, u.phone_number,
           u.street || ', ' || u.zip_code || ' ' || u.city AS adres_klienta,
           c.drivers_license_no,
           v.license_plate, v.vin, v.color,
           mk.make_name || ' ' || vt.model_name || ' (' || vt.production_year || ')' AS model,
           vt.daily_rate,
           br.branch_name,
           br.street || ', ' || br.zip_code || ' ' || br.city AS adres_oddzialu,
           br.phone_number AS tel_oddzialu,
           pu.first_name || ' ' || pu.last_name           AS pracownik,
           pr.promo_code
      FROM bookings b
      JOIN users u          ON u.user_id = b.customer_id
      JOIN customers c      ON c.user_id = b.customer_id
      JOIN vehicles v       ON v.vehicle_id = b.vehicle_id
      JOIN vehicle_types vt ON vt.vehicle_type_id = v.vehicle_type_id
      JOIN makes mk         ON mk.make_id = vt.make_id
      JOIN branches br      ON br.branch_id = v.branch_id
      LEFT JOIN users pu    ON pu.user_id = b.employee_id
      LEFT JOIN promotions pr ON pr.promotion_id = b.promotion_id
     WHERE b.booking_id = p_booking_id;

  r          c_dane%ROWTYPE;
  l_typ      VARCHAR2(20) := UPPER(TRIM(p_typ));
  l_tytul    VARCHAR2(100);
  l_html     CLOB;
  l_koszt    t_koszt;
  l_kaucja   NUMBER;
  l_dep      NUMBER;
  l_ref      NUMBER;
  l_fee      NUMBER;
  l_pay      NUMBER;
  l_ile      PLS_INTEGER;

  FUNCTION esc (p IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(REPLACE(REPLACE(p, CHR(38), CHR(38) || 'amp;'),
             '<', CHR(38) || 'lt;'), '>', CHR(38) || 'gt;');
  END esc;

  FUNCTION zl (p IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p IS NULL THEN '–' ELSE TO_CHAR(p, 'FM999G990D00', 'NLS_NUMERIC_CHARACTERS='', ''') || ' zł' END;
  END zl;

  FUNCTION d (p IN DATE) RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(TO_CHAR(p, 'YYYY-MM-DD'), '–');
  END d;

  PROCEDURE dopisz (p IN VARCHAR2) IS
  BEGIN
    IF p IS NOT NULL THEN
      DBMS_LOB.WRITEAPPEND(l_html, LENGTH(p), p);
    END IF;
  END dopisz;

  PROCEDURE wiersz (p_etykieta IN VARCHAR2, p_wartosc IN VARCHAR2) IS
  BEGIN
    dopisz('<tr><th>' || p_etykieta || '</th><td>' || p_wartosc || '</td></tr>');
  END wiersz;
BEGIN
  IF l_typ NOT IN ('POTWIERDZENIE', 'WYDANIE', 'ZWROT') OR l_typ IS NULL THEN
    RAISE_APPLICATION_ERROR(-20041, 'Nieznany rodzaj dokumentu.');
  END IF;

  OPEN c_dane;
  FETCH c_dane INTO r;
  IF c_dane%NOTFOUND THEN
    CLOSE c_dane;
    RAISE_APPLICATION_ERROR(-20006, 'Nie znaleziono rezerwacji nr ' || p_booking_id || '.');
  END IF;
  CLOSE c_dane;

  IF p_rola IS NULL OR (p_rola = 'CUSTOMER' AND r.customer_id <> p_user_id) THEN
    RAISE_APPLICATION_ERROR(-20040, 'Brak dostępu do tego dokumentu.');
  END IF;

  IF l_typ = 'WYDANIE' AND r.booking_status NOT IN ('ACTIVE', 'COMPLETED') THEN
    RAISE_APPLICATION_ERROR(-20041, 'Protokół wydania jest dostępny dopiero po wydaniu auta.');
  ELSIF l_typ = 'ZWROT' AND r.booking_status <> 'COMPLETED' THEN
    RAISE_APPLICATION_ERROR(-20041, 'Protokół zwrotu jest dostępny dopiero po przyjęciu zwrotu.');
  ELSIF l_typ = 'POTWIERDZENIE' AND r.booking_status = 'CANCELLED' THEN
    RAISE_APPLICATION_ERROR(-20041, 'Rezerwacja została anulowana.');
  END IF;

  l_tytul := CASE l_typ
               WHEN 'POTWIERDZENIE' THEN 'Potwierdzenie rezerwacji'
               WHEN 'WYDANIE'       THEN 'Protokół wydania pojazdu'
               ELSE                      'Protokół zwrotu pojazdu'
             END;

  -- sumy transakcji wg typu
  SELECT NVL(SUM(CASE WHEN transaction_type = 'DEPOSIT'    THEN amount END), 0),
         NVL(SUM(CASE WHEN transaction_type = 'REFUND'     THEN amount END), 0),
         NVL(SUM(CASE WHEN transaction_type = 'DAMAGE_FEE' THEN amount END), 0),
         NVL(SUM(CASE WHEN transaction_type = 'PAYMENT'    THEN amount END), 0)
    INTO l_dep, l_ref, l_fee, l_pay
    FROM transactions
   WHERE booking_id = p_booking_id;

  DBMS_LOB.CREATETEMPORARY(l_html, TRUE);

  dopisz('<style>'
    || '.doc{max-width:820px;margin:0 auto;background:#fff;padding:32px 40px;font-family:Arial,Helvetica,sans-serif;'
    ||   'color:#1F2933;box-shadow:0 2px 12px rgba(0,0,0,.08);border-radius:8px;'
    ||   '-webkit-print-color-adjust:exact;print-color-adjust:exact}'
    || '.doc-head{display:flex;justify-content:space-between;align-items:flex-start;'
    ||   'border-bottom:4px solid #F2A93B;padding-bottom:14px;margin-bottom:18px}'
    || '.doc-logo{font-size:22px;font-weight:700;color:#1E2A3A}'
    || '.doc-logo span{display:inline-block;background:#1E2A3A;color:#F2A93B;border-radius:6px;'
    ||   'padding:2px 8px;margin-right:8px}'
    || '.doc-firma{font-size:12px;color:#52606D;text-align:right;line-height:1.5}'
    || '.doc h1{font-size:20px;margin:6px 0 2px;color:#1E2A3A}'
    || '.doc .nr{color:#52606D;font-size:13px;margin-bottom:16px}'
    || '.doc h2{font-size:14px;text-transform:uppercase;letter-spacing:.5px;color:#1E2A3A;'
    ||   'border-bottom:1px solid #D9E2EC;padding-bottom:4px;margin:22px 0 8px}'
    || '.doc table{width:100%;border-collapse:collapse;font-size:13px}'
    || '.doc .kv th{width:38%;text-align:left;font-weight:600;color:#52606D;padding:4px 0}'
    || '.doc .kv td{padding:4px 0}'
    || '.doc .lista th{background:#1E2A3A;color:#fff;text-align:left;padding:6px}'
    || '.doc .lista td{border-bottom:1px solid #E4E7EB;padding:6px}'
    || '.doc .suma td{font-weight:700;border-top:2px solid #1E2A3A}'
    || '.doc .kolumny{display:flex;gap:28px}.doc .kolumny>div{flex:1}'
    || '.doc .podpisy{display:flex;justify-content:space-between;margin-top:56px}'
    || '.doc .podpisy div{width:42%;border-top:1px solid #1F2933;text-align:center;padding-top:6px;font-size:12px}'
    || '.doc .uwagi{font-size:11px;color:#52606D;margin-top:24px;line-height:1.5}'
    || '.doc .linia{border-bottom:1px dotted #9AA5B1;height:22px}'
    || '.doc-akcje{text-align:center;margin:16px 0}'
    || '.doc-akcje button{background:#F2A93B;color:#1E2A3A;border:0;border-radius:6px;padding:10px 22px;'
    ||   'font-weight:700;cursor:pointer;margin:0 6px}'
    || '@media print{'
    ||   '.t-Header,.t-Body-nav,.t-Body-title,.t-Footer,.t-Breadcrumb-region,.doc-akcje,.no-print,'
    ||   '#apexDevToolbar,.a-DevToolbar{display:none!important}'
    ||   'body,.t-Body,.t-Body-main,.t-Body-content,.t-Region{background:#fff!important;box-shadow:none!important;border:0!important}'
    ||   '.t-Body-contentInner,.t-Region-body{padding:0!important}'
    ||   '.doc{box-shadow:none;max-width:none;padding:0}'
    ||   '@page{size:A4;margin:15mm}}'
    || '</style>');

  dopisz('<div class="doc-akcje"><button type="button" onclick="window.print()">Drukuj / zapisz jako PDF</button>'
    || '<button type="button" onclick="history.back()">Wróć</button></div>');

  dopisz('<div class="doc"><div class="doc-head"><div class="doc-logo"><span>WS</span>Wypożyczalnia samochodów</div>'
    || '<div class="doc-firma">Oddział: <b>' || esc(r.branch_name) || '</b><br>' || esc(r.adres_oddzialu)
    || '<br>tel. ' || esc(r.tel_oddzialu) || '</div></div>');

  dopisz('<h1>' || l_tytul || '</h1><div class="nr">Rezerwacja nr <b>' || r.booking_id
    || '/' || TO_CHAR(r.created_at, 'YYYY') || '</b> · wystawiono ' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI')
    || '</div>');

  -- klient i pojazd obok siebie
  dopisz('<div class="kolumny"><div><h2>Klient</h2><table class="kv">');
  wiersz('Imię i nazwisko', esc(r.klient));
  wiersz('Adres', esc(r.adres_klienta));
  wiersz('E-mail', esc(r.email));
  wiersz('Telefon', esc(r.phone_number));
  wiersz('Nr prawa jazdy', esc(r.drivers_license_no));
  dopisz('</table></div><div><h2>Pojazd</h2><table class="kv">');
  wiersz('Model', esc(r.model));
  wiersz('Nr rejestracyjny', esc(r.license_plate));
  wiersz('VIN', esc(r.vin));
  wiersz('Kolor', esc(NVL(r.color, '–')));
  wiersz('Stawka dzienna', zl(r.daily_rate));
  dopisz('</table></div></div>');

  -- termin i przebieg
  dopisz('<h2>Termin i przebieg</h2><table class="kv">');
  wiersz('Odbiór', d(r.start_date));
  wiersz('Planowany zwrot', d(r.planned_end_date));
  IF l_typ = 'ZWROT' THEN
    wiersz('Faktyczny zwrot', d(r.actual_return_date)
      || CASE WHEN TRUNC(r.actual_return_date) > TRUNC(r.planned_end_date)
              THEN ' (spóźnienie: ' || (TRUNC(r.actual_return_date) - TRUNC(r.planned_end_date)) || ' dni)' END);
  END IF;
  IF l_typ IN ('WYDANIE', 'ZWROT') THEN
    wiersz('Przebieg przy wydaniu', NVL(TO_CHAR(r.start_mileage), '–') || ' km');
  END IF;
  IF l_typ = 'ZWROT' THEN
    wiersz('Przebieg przy zwrocie', NVL(TO_CHAR(r.end_mileage), '–') || ' km');
    wiersz('Przejechano', NVL(TO_CHAR(r.end_mileage - r.start_mileage), '–') || ' km');
  END IF;
  wiersz('Obsługa', esc(NVL(r.pracownik, '–')));
  dopisz('</table>');

  -- potwierdzenie: szacunek kosztu i kaucja
  IF l_typ = 'POTWIERDZENIE' THEN
    BEGIN
      l_koszt := pkg_wypozyczenia.f_oblicz_koszt(r.vehicle_id, r.start_date, r.planned_end_date, r.promo_code);
    EXCEPTION
      WHEN OTHERS THEN
        l_koszt := pkg_wypozyczenia.f_oblicz_koszt(r.vehicle_id, r.start_date, r.planned_end_date, NULL);
    END;
    BEGIN
      l_kaucja := pkg_wypozyczenia.f_kaucja_klienta(r.customer_id);
    EXCEPTION
      WHEN OTHERS THEN
        l_kaucja := NULL;
    END;
    dopisz('<h2>Koszt wynajmu (szacunek)</h2><table class="kv">');
    wiersz('Liczba dni', TO_CHAR(l_koszt.liczba_dni));
    wiersz('Kwota bazowa', zl(l_koszt.kwota_bazowa));
    IF l_koszt.rabat_proc > 0 THEN
      wiersz('Rabat (' || esc(r.promo_code) || ')', l_koszt.rabat_proc || '% = ' || zl(l_koszt.kwota_rabatu));
    END IF;
    wiersz('<b>Do zapłaty przy zwrocie</b>', '<b>' || zl(l_koszt.suma) || '</b>');
    wiersz('Kaucja pobierana przy odbiorze',
           CASE WHEN l_kaucja IS NULL THEN 'brak – wynajem zablokowany' ELSE zl(l_kaucja) END);
    dopisz('</table>');
  END IF;

  -- szkody (protokół zwrotu)
  IF l_typ = 'ZWROT' THEN
    dopisz('<h2>Stwierdzone szkody</h2>');
    l_ile := 0;
    FOR s IN (SELECT description, severity, repair_cost, charged_to_customer
                FROM damages WHERE booking_id = p_booking_id ORDER BY damage_id) LOOP
      IF l_ile = 0 THEN
        dopisz('<table class="lista"><tr><th>Opis</th><th>Stopień</th><th>Koszt naprawy</th><th>Z winy klienta</th></tr>');
      END IF;
      l_ile := l_ile + 1;
      dopisz('<tr><td>' || esc(s.description) || '</td><td>'
        || CASE s.severity WHEN 'LOW' THEN 'lekka' WHEN 'MEDIUM' THEN 'średnia' ELSE 'poważna' END
        || '</td><td>' || zl(s.repair_cost) || '</td><td>'
        || CASE s.charged_to_customer WHEN 'Y' THEN 'tak' ELSE 'nie' END || '</td></tr>');
    END LOOP;
    IF l_ile = 0 THEN
      dopisz('<p>Pojazd zwrócono bez uszkodzeń.</p>');
    ELSE
      dopisz('</table>');
    END IF;
  END IF;

  -- rozliczenie (wydanie i zwrot)
  IF l_typ IN ('WYDANIE', 'ZWROT') THEN
    dopisz('<h2>Rozliczenie</h2><table class="lista"><tr><th>Data</th><th>Operacja</th><th>Metoda</th>'
      || '<th style="text-align:right">Kwota</th></tr>');
    FOR t IN (SELECT transaction_date, transaction_type, payment_method, amount
                FROM transactions WHERE booking_id = p_booking_id
                 AND (l_typ = 'ZWROT' OR transaction_type = 'DEPOSIT')
               ORDER BY transaction_id) LOOP
      dopisz('<tr><td>' || d(t.transaction_date) || '</td><td>'
        || CASE t.transaction_type WHEN 'DEPOSIT' THEN 'kaucja' WHEN 'PAYMENT' THEN 'opłata za najem'
                                   WHEN 'REFUND' THEN 'zwrot kaucji' WHEN 'DAMAGE_FEE' THEN 'opłata za szkody'
                                   ELSE t.transaction_type END
        || '</td><td>' || CASE t.payment_method WHEN 'CARD' THEN 'karta' WHEN 'CASH' THEN 'gotówka'
                                                WHEN 'TRANSFER' THEN 'przelew' ELSE t.payment_method END
        || '</td><td style="text-align:right">' || zl(t.amount) || '</td></tr>');
    END LOOP;
    IF l_typ = 'WYDANIE' THEN
      dopisz('<tr class="suma"><td colspan="3">Kaucja pobrana</td><td style="text-align:right">' || zl(l_dep) || '</td></tr>');
    ELSE
      dopisz('<tr class="suma"><td colspan="3">Koszt wynajmu</td><td style="text-align:right">' || zl(r.total_cost) || '</td></tr>'
        || '<tr><td colspan="3">Opłaty za szkody ponad kaucję</td><td style="text-align:right">' || zl(l_fee) || '</td></tr>'
        || '<tr><td colspan="3">Kaucja: pobrana / zwrócona</td><td style="text-align:right">'
        || zl(l_dep) || ' / ' || zl(l_ref) || '</td></tr>'
        || '<tr class="suma"><td colspan="3">Łącznie zapłacono (najem + szkody + zatrzymana kaucja)</td>'
        || '<td style="text-align:right">' || zl(l_pay + l_fee + l_dep - l_ref) || '</td></tr>');
    END IF;
    dopisz('</table>');
  END IF;

  -- stan przy wydaniu (do uzupełnienia ręcznie)
  IF l_typ = 'WYDANIE' THEN
    dopisz('<h2>Stan pojazdu przy wydaniu</h2><table class="kv">'
      || '<tr><th>Poziom paliwa / baterii</th><td class="linia"></td></tr>'
      || '<tr><th>Dokumenty i kluczyki</th><td class="linia"></td></tr>'
      || '<tr><th>Widoczne uszkodzenia</th><td class="linia"></td></tr></table>');
  END IF;

  dopisz('<div class="podpisy"><div>' || CASE l_typ WHEN 'POTWIERDZENIE' THEN 'Pracownik wypożyczalni'
                                                    WHEN 'WYDANIE' THEN 'Wydający (pracownik)'
                                                    ELSE 'Przyjmujący (pracownik)' END
    || '</div><div>Klient</div></div>');

  dopisz('<div class="uwagi">'
    || CASE l_typ
         WHEN 'POTWIERDZENIE' THEN
           'Przy odbiorze należy okazać prawo jazdy i dowód osobisty. Kaucja jest pobierana przy wydaniu '
           || 'pojazdu i zwracana po rozliczeniu zwrotu. Wysokość kaucji zależy od wskaźnika zaufania klienta. '
           || 'Opłata za najem dotyczy całego zarezerwowanego okresu.'
         WHEN 'WYDANIE' THEN
           'Klient potwierdza odbiór pojazdu w stanie opisanym powyżej oraz zapoznanie się z regulaminem.'
         ELSE
           'Koszty napraw szkód z winy klienta są potrącane z kaucji; nadwyżka jest pobierana jako opłata za szkody.'
       END || '</div></div>');

  RETURN l_html;
EXCEPTION
  WHEN OTHERS THEN
    IF c_dane%ISOPEN THEN
      CLOSE c_dane;
    END IF;
    p_loguj_blad('F_DOKUMENT_HTML', SQLCODE, SQLERRM, DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    RAISE;
END f_dokument_html;
/


/* ---------------------------------------------------------------------
   6a. F_REZERWACJE_HTML w wersji z kolorowymi pigułkami statusów
       (nadpisuje wersję ze skryptu 12; logika kursora bez zmian).
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION f_rezerwacje_html (
  p_status  IN VARCHAR2 DEFAULT NULL,
  p_sortuj  IN VARCHAR2 DEFAULT 'DATA'
) RETURN CLOB IS
  l_cur      SYS_REFCURSOR;
  l_id       NUMBER;
  l_klient   VARCHAR2(110);
  l_nr_rej   VARCHAR2(10);
  l_od       DATE;
  l_do       DATE;
  l_status   VARCHAR2(20);
  l_koszt    NUMBER;
  l_html     CLOB;
  l_wiersz   VARCHAR2(4000);
  l_ile      PLS_INTEGER;

  -- dopisywanie do CLOB-a: wynik nie jest ograniczony do 32 KB
  PROCEDURE dopisz (p IN VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_html, LENGTH(p), p);
  END dopisz;

  FUNCTION esc (p IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(REPLACE(REPLACE(p, CHR(38), CHR(38) || 'amp;'),
                   '<', CHR(38) || 'lt;'), '>', CHR(38) || 'gt;');
  END esc;
BEGIN
  l_cur := pkg_wypozyczenia.f_rezerwacje(p_status, NVL(p_sortuj, 'DATA'));

  DBMS_LOB.CREATETEMPORARY(l_html, TRUE);
  dopisz('<table class="t-Report-report" style="width:100%"><tr>'
      || '<th class="t-Report-colHead">Nr</th>'
      || '<th class="t-Report-colHead">Klient</th>'
      || '<th class="t-Report-colHead">Nr rej.</th>'
      || '<th class="t-Report-colHead">Od</th>'
      || '<th class="t-Report-colHead">Do</th>'
      || '<th class="t-Report-colHead">Status</th>'
      || '<th class="t-Report-colHead">Koszt</th></tr>');

  LOOP
    FETCH l_cur INTO l_id, l_klient, l_nr_rej, l_od, l_do, l_status, l_koszt;
    EXIT WHEN l_cur%NOTFOUND;

    l_wiersz := '<tr><td class="t-Report-cell">' || l_id || '</td>'
      || '<td class="t-Report-cell">' || esc(l_klient) || '</td>'
      || '<td class="t-Report-cell">' || esc(l_nr_rej) || '</td>'
      || '<td class="t-Report-cell">' || TO_CHAR(l_od, 'YYYY-MM-DD') || '</td>'
      || '<td class="t-Report-cell">' || TO_CHAR(l_do, 'YYYY-MM-DD') || '</td>'
      || '<td class="t-Report-cell">' || f_pigulka(l_status) || '</td>'
      || '<td class="t-Report-cell" style="text-align:right">'
      || CASE WHEN l_koszt IS NULL THEN '–'
              ELSE TO_CHAR(l_koszt, 'FM9999990.00') || ' zł' END
      || '</td></tr>';
    dopisz(l_wiersz);
  END LOOP;
  l_ile := l_cur%ROWCOUNT;
  CLOSE l_cur;

  IF l_ile = 0 THEN
    RETURN '<p>Brak rezerwacji o wybranym statusie.</p>';
  END IF;

  dopisz('</table><p>Liczba rezerwacji: ' || l_ile || '</p>');
  RETURN l_html;
EXCEPTION
  WHEN OTHERS THEN
    IF l_cur%ISOPEN THEN
      CLOSE l_cur;
    END IF;
    RAISE;
END f_rezerwacje_html;
/


/* ---------------------------------------------------------------------
   7. Ponowna kompilacja obiektów unieważnionych przez ALTER TABLE BRANCHES
      (pakiety korzystające z tabeli BRANCHES).
   --------------------------------------------------------------------- */
ALTER PACKAGE pkg_wypozyczenia COMPILE;
ALTER PACKAGE pkg_flota COMPILE;
ALTER PACKAGE pkg_analityka COMPILE;
ALTER PACKAGE pkg_klienci COMPILE;
