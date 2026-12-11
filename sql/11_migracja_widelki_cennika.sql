/* =====================================================================
   MIGRACJA: widełki cennika 50–1000 zł (ograniczenie CK_VTYPE_RATE)
   Dla bazy utworzonej wcześniejszą wersją 01_schemat_i_dane.sql.
   Nowa instalacja tego nie potrzebuje (01 ma już nową wersję ograniczenia).
   Skrypt można uruchamiać wielokrotnie; dane w tabelach zostają.

   Po migracji uruchom ponownie: 02_pkg_wypozyczenia.sql, 04_pkg_flota.sql,
   08_pkg_analityka.sql (w tej kolejności).
   ===================================================================== */
DECLARE
  l_ile  NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_ile
    FROM user_constraints
   WHERE table_name = 'VEHICLE_TYPES'
     AND constraint_name = 'CK_VTYPE_RATE';

  IF l_ile > 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE vehicle_types DROP CONSTRAINT ck_vtype_rate';
  END IF;

  EXECUTE IMMEDIATE
    'ALTER TABLE vehicle_types ADD CONSTRAINT ck_vtype_rate '
    || 'CHECK (daily_rate BETWEEN 50 AND 1000)';
END;
/
