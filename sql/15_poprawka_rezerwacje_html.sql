/* =====================================================================
   15_poprawka_rezerwacje_html.sql
   Poprawka ORA-06502 na stronie 7 (region „Rezerwacje”) po powiększeniu
   bazy: tabela HTML z kursora jest teraz dopisywana do CLOB-a przez
   DBMS_LOB.WRITEAPPEND, więc nie ma limitu 32 KB.
   Ta sama funkcja jest już poprawiona w skryptach 12 i 13.
   SQL Workshop -> SQL Scripts, UTF-8.
   ===================================================================== */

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
