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
