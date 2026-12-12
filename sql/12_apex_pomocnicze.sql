/* =====================================================================
   12_apex_pomocnicze.sql
   Funkcja pomocnicza dla APEX: zwraca to, co procedura raportowa
   wypisała przez DBMS_OUTPUT, jako fragment HTML (<pre>).

   Użycie w regionie APEX typu Dynamic Content
   (PL/SQL Function Body returning a CLOB):

     DBMS_OUTPUT.ENABLE(NULL);
     pkg_flota.p_drukuj_raport_floty(TRUNC(SYSDATE, 'YYYY'), TRUNC(SYSDATE));
     RETURN f_dbms_output_html;

   Techniki: kolekcja VARRAY DBMSOUTPUT_LINESARRAY (BULK odczyt
   GET_LINES), pętla FOR po kolekcji, obsługa błędów.
   Druga funkcja, f_rezerwacje_html, odczytuje kursor SYS_REFCURSOR.
   Uruchom raz w SQL Workshop -> SQL Scripts (po skryptach 01-10).
   ===================================================================== */

CREATE OR REPLACE FUNCTION f_dbms_output_html RETURN CLOB IS
  l_linie   DBMSOUTPUT_LINESARRAY;
  l_ile     INTEGER := 100000;
  l_wynik   CLOB;
  l_linia   VARCHAR2(32767);
BEGIN
  DBMS_OUTPUT.GET_LINES(l_linie, l_ile);

  IF l_ile = 0 THEN
    RETURN '<p>Procedura nie wypisała żadnych danych.</p>';
  END IF;

  DBMS_LOB.CREATETEMPORARY(l_wynik, TRUE);
  DBMS_LOB.APPEND(l_wynik, TO_CLOB('<pre style="font-size:12px;line-height:1.35">'));

  FOR i IN 1 .. l_ile LOOP
    -- zamiana znaków specjalnych HTML (CHR(38) = ampersand)
    l_linia := REPLACE(l_linie(i), CHR(38), CHR(38) || 'amp;');
    l_linia := REPLACE(l_linia, '<', CHR(38) || 'lt;');
    l_linia := REPLACE(l_linia, '>', CHR(38) || 'gt;');
    DBMS_LOB.APPEND(l_wynik, TO_CLOB(l_linia || CHR(10)));
  END LOOP;

  DBMS_LOB.APPEND(l_wynik, TO_CLOB('</pre>'));
  RETURN l_wynik;
EXCEPTION
  WHEN OTHERS THEN
    p_loguj_blad('F_DBMS_OUTPUT_HTML', SQLCODE, SQLERRM, DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    RETURN '<p>Nie udało się odczytać raportu: ' || SQLERRM || '</p>';
END f_dbms_output_html;
/


/* ---------------------------------------------------------------------
   f_rezerwacje_html – konsument słabo typowanego kursora referencyjnego
   (SYS_REFCURSOR) zwracanego przez pkg_wypozyczenia.f_rezerwacje.
   APEX nie potrafi użyć kursora jako źródła raportu, więc odczytujemy go
   w pętli LOOP ... FETCH ... EXIT WHEN %NOTFOUND i budujemy tabelę HTML.

   Użycie w regionie Dynamic Content:
     RETURN f_rezerwacje_html(:P7_STATUS, NVL(:P7_SORT, 'DATA'));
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

  FUNCTION status_pl (p IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p WHEN 'RESERVED'  THEN 'zarezerwowana'
                  WHEN 'ACTIVE'    THEN 'w trakcie'
                  WHEN 'COMPLETED' THEN 'zakończona'
                  WHEN 'CANCELLED' THEN 'anulowana'
                  ELSE p END;
  END status_pl;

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
      || '<td class="t-Report-cell">' || status_pl(l_status) || '</td>'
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
