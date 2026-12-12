import random, datetime as dt
random.seed(2026)
D=dt.date
def q(s): return "'" + s.replace("'", "''") + "'"
def dd(d): return f"DATE '{d.isoformat()}'"

types = {  # (make, model) -> (year, cat, rate, seats, load, m3, fuel, trans)
 ('BMW','320i'):(2023,'CAR',329,5,None,None,'PETROL','AUTOMATIC'),
 ('Hyundai','i30'):(2023,'CAR',139,5,None,None,'PETROL','MANUAL'),
 ('Fiat','Ducato'):(2022,'TRUCK',289,3,1400,13.0,'DIESEL','MANUAL'),
 ('Skoda','Fabia'):(2023,'CAR',119,5,None,None,'PETROL','MANUAL'),
 ('Hyundai','Kona Electric'):(2024,'CAR',239,5,None,None,'ELECTRIC','AUTOMATIC'),
}
old_rates={('Toyota','Corolla'):159,('Skoda','Octavia'):179,('Volkswagen','Golf'):149,('Tesla','Model 3'):299,
 ('Toyota','RAV4'):249,('Ford','Transit'):279,('Renault','Master'):259,('Kia','Sportage'):219}
rates={**old_rates, **{k:v[2] for k,v in types.items()}}
wmi={'Toyota':'JTD','Skoda':'TMB','Volkswagen':'WVW','Tesla':'5YJ','Kia':'U5Y','Renault':'VF1','BMW':'WBA','Hyundai':'TMA','Fiat':'ZFA','Ford':'WF0'}
W='Wrocław Rynek'; P='Poznań Lotnisko'; R='Rzeszów Centrum'; K='Kraków Lotnisko'; WA='Warszawa Mokotów'
cars=[
 (W,'Toyota','Corolla','DW 1001W','Biały'),(W,'Skoda','Octavia','DW 2002W','Grafitowy'),(W,'Volkswagen','Golf','DW 3003W','Czerwony'),
 (W,'BMW','320i','DW 4004W','Czarny'),(W,'Hyundai','i30','DW 5005W','Srebrny'),(W,'Skoda','Fabia','DW 6006W','Niebieski'),
 (W,'Hyundai','Kona Electric','DW 7007W','Biały'),(W,'Kia','Sportage','DW 8008W','Szary'),(W,'Fiat','Ducato','DW 9009W','Biały'),
 (W,'Toyota','RAV4','DW 1010W','Zielony'),
 (P,'Tesla','Model 3','PO 1001P','Biały'),(P,'BMW','320i','PO 2002P','Niebieski'),(P,'Toyota','Corolla','PO 3003P','Srebrny'),
 (P,'Skoda','Fabia','PO 4004P','Czerwony'),(P,'Hyundai','i30','PO 5005P','Biały'),(P,'Toyota','RAV4','PO 6006P','Czarny'),
 (P,'Renault','Master','PO 7007P','Biały'),(P,'Volkswagen','Golf','PO 8008P','Szary'),(P,'Hyundai','Kona Electric','PO 9009P','Niebieski'),
 (P,'Kia','Sportage','PO 1010P','Grafitowy'),
 (R,'BMW','320i','RZ 4BMW3','Biały'),(R,'Skoda','Fabia','RZ 5FAB1','Srebrny'),(R,'Hyundai','i30','RZ 6I301','Czerwony'),
 (K,'Hyundai','Kona Electric','KR 2KONA','Szary'),(K,'Skoda','Fabia','KR 3FAB2','Biały'),(K,'Fiat','Ducato','KR 4DUC1','Biały'),
 (WA,'BMW','320i','WA 6BMW2','Czarny'),(WA,'Hyundai','i30','WA 7I302','Niebieski'),
]
emps=[('Barbara','Mazur','b.mazur@wypozyczalnia.pl','+48505100200',W,'MANAGER',9200,'86052312345',D(1986,5,23),'ul. Ruska 15','Wrocław','dolnośląskie','50-079',D(2026,5,4)),
 ('Łukasz','Sikora','l.sikora@wypozyczalnia.pl','+48505300400',W,'CLERK',6100,'94110867890',D(1994,11,8),'ul. Oławska 9','Wrocław','dolnośląskie','50-123',D(2026,5,11)),
 ('Monika','Baran','m.baran@wypozyczalnia.pl','+48505500600',P,'MANAGER',9100,'89021445678',D(1989,2,14),'ul. Święty Marcin 30','Poznań','wielkopolskie','61-806',D(2026,5,4)),
 ('Rafał','Kubiak','r.kubiak@wypozyczalnia.pl','+48505700800',P,'CLERK',6000,'96030398765',D(1996,3,3),'ul. Dąbrowskiego 77','Poznań','wielkopolskie','60-529',D(2026,5,18))]

def luhn_complete(prefix,length=16):
    num=prefix+''.join(str(random.randint(0,9)) for _ in range(length-len(prefix)-1))
    s=0
    for i,c in enumerate(reversed(num)):
        d=int(c)
        if i%2==0:
            d*=2
            if d>9:d-=9
        s+=d
    return num+str((10-s%10)%10)
def luhn_ok(n):
    s=0
    for i,c in enumerate(reversed(n)):
        d=int(c)
        if i%2==1:
            d*=2
            if d>9:d-=9
        s+=d
    return s%10==0
custs=[
 ('Jakub','Wróbel','jakub.wrobel@gmail.com','+48602100201','ul. Świdnicka 12','Wrocław','dolnośląskie','50-066',D(1991,3,12),'PL-20101/10',D(2010,6,1),W),
 ('Natalia','Kaczmarek','natalia.kaczmarek@wp.pl','+48602100202','ul. Półwiejska 8','Poznań','wielkopolskie','61-888',D(1994,7,5),'PL-20102/13',D(2013,9,10),P),
 ('Mateusz','Piotrowski','m.piotrowski@onet.pl','+48602100203','ul. Grabiszyńska 101','Wrocław','dolnośląskie','53-439',D(1988,11,30),'PL-20103/07',D(2007,4,2),W),
 ('Zuzanna','Grabowska','zuzanna.grabowska@gmail.com','+48602100204','ul. Głogowska 44','Poznań','wielkopolskie','60-736',D(1997,1,21),'PL-20104/16',D(2016,2,15),P),
 ('Kacper','Pawlak','kacper.pawlak@interia.pl','+48602100205','ul. Zwierzyniecka 5','Kraków','małopolskie','31-103',D(1990,9,9),'PL-20105/09',D(2009,10,20),K),
 ('Aleksandra','Michalska','ola.michalska@gmail.com','+48602100206','ul. Grójecka 30','Warszawa','mazowieckie','02-320',D(1985,5,17),'PL-20106/04',D(2004,8,8),WA),
 ('Szymon','Nowicki','szymon.nowicki@o2.pl','+48602100207','ul. Kościuszki 7','Rzeszów','podkarpackie','35-030',D(1993,12,1),'PL-20107/12',D(2012,7,3),R),
 ('Julia','Adamczyk','julia.adamczyk@gmail.com','+48602100208','ul. Kromera 15','Wrocław','dolnośląskie','51-163',D(1999,4,25),'PL-20108/18',D(2018,5,30),W),
 ('Wojciech','Dudek','w.dudek@wp.pl','+48602100209','ul. Garbary 50','Poznań','wielkopolskie','61-758',D(1982,8,14),'PL-20109/01',D(2001,3,12),P),
 ('Oliwia','Zając','oliwia.zajac@student.pl','+48602100210','pl. Grunwaldzki 2','Wrocław','dolnośląskie','50-384',D(2004,3,18),'PL-20110/22',D(2022,5,6),W),
 ('Dawid','Król','dawid.krol@gmail.com','+48602100211','ul. Długa 20','Gdańsk','pomorskie','80-827',D(1987,6,6),'PL-20111/06',D(2006,9,1),P),
 ('Maja','Wieczorek','maja.wieczorek@onet.pl','+48602100212','os. Bolesława Chrobrego 3','Poznań','wielkopolskie','60-681',D(1996,10,10),'PL-20112/15',D(2015,11,11),P),
 ('Filip','Jabłoński','filip.jablonski@gmail.com','+48602100213','ul. Piotrkowska 120','Łódź','łódzkie','90-006',D(1992,2,2),'PL-20113/11',D(2011,4,4),WA),
 ('Wiktoria','Majewska','w.majewska@interia.pl','+48602100214','ul. Floriańska 3','Kraków','małopolskie','31-019',D(1995,8,19),'PL-20114/14',D(2014,9,19),K),
 ('Adrian','Olszewski','adrian.olszewski@gmail.com','+48602100215','ul. Legnicka 60','Wrocław','dolnośląskie','54-204',D(1989,1,27),'PL-20115/08',D(2008,2,27),W),
]
asc={'ó':'O','ł':'L','ś':'S','ą':'A','ę':'E','ż':'Z','ź':'Z','ć':'C','ń':'N','Ł':'L','Ś':'S','Ż':'Z','Ź':'Z','Ć':'C'}
def ascii_up(s): return ''.join(asc.get(c,c) for c in s).upper()
cards={}
for i,c in enumerate(custs):
    if i in (4,12): continue          # dwóch klientów bez karty – płacą gotówką
    n=luhn_complete('4' if i%2==0 else '5'+str(1+i%5))
    assert luhn_ok(n)
    cards[c[2]]=(n, D(2027+i%4, 1+(i*5)%12, 1), ascii_up(c[0]+' '+c[1]))

# ---- historia ----
by_branch={}
for ci,c in enumerate(custs): by_branch.setdefault(c[11],[]).append(ci)
promos={'LATO26':(D(2026,6,1),D(2026,8,31),20),'JESIEN26':(D(2026,9,1),D(2026,11,30),10),'STUDENT':(D(2026,1,1),D(2026,12,31),15)}
TODAY=D(2026,12,12)
book=[]; veh_final={}; maint=[]
start_km_map={}
active_cars={'DW 1001W','DW 4004W','PO 2002P','PO 6006P','RZ 4BMW3','WA 6BMW2'}
open_srv_car='DW 9009W'
for ci,(br,mk,md,pl,col) in enumerate(cars):
    rate=rates[(mk,md)]
    km=random.randint(4000,42000) if md not in ('Kona Electric',) else random.randint(3000,15000)
    start_km_map[pl]=km
    d=D(2026,6,15)+dt.timedelta(days=random.randint(0,20))
    hist_end=D(2026,12,4) if pl in active_cars or pl==open_srv_car else D(2026,12,9)
    local=by_branch.get(br,[])
    pool=local*3+list(range(len(custs)))
    while True:
        days=random.randint(2,7)
        end=d+dt.timedelta(days=days)
        late=0
        if random.random()<0.08: late=random.randint(1,2)
        ret=end+dt.timedelta(days=late)
        if ret>hist_end: break
        cust=random.choice(pool)
        promo=None
        r=random.random()
        if promos['LATO26'][0]<=d<=promos['LATO26'][1] and r<0.3: promo='LATO26'
        elif promos['JESIEN26'][0]<=d<=promos['JESIEN26'][1] and r<0.25: promo='JESIEN26'
        elif cust==9 and r<0.8: promo='STUDENT'
        pct=promos[promo][2] if promo else 0
        base=round(days*rate,2); rab=round(base*pct/100,2); total=round(base-rab+late*rate,2)
        dist=days*random.randint(60,220)+late*100
        dmg=None
        x=random.random()
        if x<0.06: dmg=('Rysa na drzwiach','LOW',random.choice([150,200,250,300,350]),'Y')
        elif x<0.08: dmg=('Wgniecenie zderzaka','MEDIUM',random.choice([600,750,900,1100]),'Y')
        elif x<0.10: dmg=('Pęknięta szyba (kamień z drogi)','LOW',400,'N')
        method='CARD' if (custs[cust][2] in cards and random.random()<0.75) else random.choice(['CASH','TRANSFER'])
        book.append(dict(status='COMPLETED',cust=cust,plate=pl,promo=promo,od=d,do=end,ret=ret,km0=km,km1=km+dist,total=total,
                         created=d-dt.timedelta(days=random.randint(3,20)),dmg=dmg,method=method))
        km+=dist
        d=ret+dt.timedelta(days=random.randint(9,26))
    # serwis zakończony w przerwie (dla co trzeciego auta)
    if ci%3==0:
        last=[b for b in book if b['plate']==pl][-1]
        s=last['ret']+dt.timedelta(days=1)
        if s+dt.timedelta(days=2)<hist_end:
            typ=random.choice(['Wymiana oleju','Wymiana opon','Przegląd okresowy'])
            cost={'Wymiana oleju':350,'Wymiana opon':400,'Przegląd okresowy':850}[typ]
            maint.append(dict(plate=pl,typ=typ,od=s,do=s+dt.timedelta(days=1),km=km,cost=cost,opis=None))
    status='AVAILABLE'
    if pl in active_cars:
        od=D(2026,12,random.randint(7,11)); do=od+dt.timedelta(days=random.randint(4,9))
        cust=random.choice(pool)
        method='CARD' if custs[cust][2] in cards else 'CASH'
        book.append(dict(status='ACTIVE',cust=cust,plate=pl,promo=None,od=od,do=do,ret=None,km0=km,km1=None,total=None,
                         created=od-dt.timedelta(days=5),dmg=None,method=method))
        status='RENTED'
    elif pl==open_srv_car:
        maint.append(dict(plate=pl,typ='Naprawa blacharska',od=D(2026,12,9),do=None,km=km,cost=None,opis='Wymiana drzwi przesuwnych po kolizji parkingowej'))
        status='MAINTENANCE'
    # przyszła rezerwacja dla co drugiego auta
    if pl!=open_srv_car and ci%2==1:
        od=max(D(2026,12,random.randint(20,30)), [b for b in book if b['plate']==pl and b['status']=='ACTIVE'][0]['do']) if pl in active_cars else D(2026,12,random.randint(14,28))
        do=od+dt.timedelta(days=random.randint(2,6))
        cust=random.choice(pool)
        book.append(dict(status='RESERVED',cust=cust,plate=pl,promo=None,od=od,do=do,ret=None,km0=None,km1=None,total=None,
                         created=TODAY-dt.timedelta(days=random.randint(0,6)),dmg=None,method=None))
    veh_final[pl]=(km,status)

# ---- SQL ----
o=[]
w=o.append
w("""/* =====================================================================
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
""")
w("-- 1. Marki i modele")
for mk in ['BMW','Hyundai','Fiat']:
    w(f"INSERT INTO makes (make_name) SELECT {q(mk)} FROM dual WHERE NOT EXISTS (SELECT 1 FROM makes WHERE make_name = {q(mk)});")
for (mk,md),(yr,cat,rt,st,ld,m3,fu,tr) in types.items():
    w(f"""INSERT INTO vehicle_types (make_id, model_name, production_year, category, daily_rate, seating_capacity, max_load_kg, cargo_capacity_m3, fuel_type, transmission)
SELECT m.make_id, {q(md)}, {yr}, {q(cat)}, {rt}, {st}, {ld if ld else 'NULL'}, {m3 if m3 else 'NULL'}, {q(fu)}, {q(tr)}
  FROM makes m
 WHERE m.make_name = {q(mk)}
   AND NOT EXISTS (SELECT 1 FROM vehicle_types vt WHERE vt.make_id = m.make_id AND vt.model_name = {q(md)});""")
w("\n-- 2. Oddziały")
for (n,st,ci,reg,zp,ph,la,lo) in [(W,'Rynek 33','Wrocław','dolnośląskie','50-102','+48717004000',51.109700,17.031800),
                                    (P,'ul. Bukowska 285','Poznań','wielkopolskie','60-189','+48617005000',52.420950,16.826300)]:
    w(f"""INSERT INTO branches (branch_name, street, city, region, zip_code, country, phone_number, latitude, longitude)
SELECT {q(n)}, {q(st)}, {q(ci)}, {q(reg)}, {q(zp)}, 'Polska', {q(ph)}, {la}, {lo}
  FROM dual
 WHERE NOT EXISTS (SELECT 1 FROM branches WHERE branch_name = {q(n)});""")
w("COMMIT;\n")

w("""-- 3. Pracownicy nowych oddziałów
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
BEGIN""")
for e in emps:
    w(f"  pracownik({q(e[0])}, {q(e[1])}, {q(e[2])}, {q(e[3])}, {q(e[4])}, {q(e[5])}, {e[6]}, {q(e[7])}, {dd(e[8])}, {q(e[9])}, {q(e[10])}, {q(e[11])}, {q(e[12])}, {dd(e[13])});")
w("""  COMMIT;
END;
/
""")
w("""-- 4. Pojazdy (PKG_FLOTA.P_DODAJ_POJAZD: walidacja VIN, duplikatów i przebiegu)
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
BEGIN""")
for i,(br,mk,md,pl,col) in enumerate(cars):
    vin=wmi[mk]+'ZZZ26P'+f"{i+1:08d}"
    assert len(vin)==17 and not set('IOQ')&set(vin)
    w(f"  auto({q(br)}, {q(mk)}, {q(md)}, {q(pl)}, {q(vin)}, {q(col)}, {start_km_map[pl]});")
w("""  COMMIT;
END;
/
""")
w("""-- 5. Klienci (PKG_KLIENCI.P_ZAREJESTRUJ_KLIENTA) i karty (P_DODAJ_KARTE, algorytm Luhna)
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
BEGIN""")
for i,c in enumerate(custs):
    k=cards.get(c[2])
    reg=D(2026,4,1)+dt.timedelta(days=i*4)
    w(f"  klient({q(c[0])}, {q(c[1])}, {q(c[2])}, {q(c[3])}, {q(c[4])}, {q(c[5])}, {q(c[6])}, {q(c[7])}, {dd(c[8])}, {q(c[9])}, {dd(c[10])}, {dd(reg)}, "
      + (f"{q(k[0])}, {dd(k[1])}, {q(k[2])}" if k else "NULL, NULL, NULL") + ");")
w("""  COMMIT;
END;
/
""")
w("""-- 6. Historia wypożyczeń, serwisy i końcowy stan aut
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
""")
def n(x): return 'NULL' if x is None else (q(x) if isinstance(x,str) else (dd(x) if isinstance(x,D) else (f"{x:.2f}" if isinstance(x,float) else str(x))))
for b in sorted(book,key=lambda b:(b['od'],b['plate'])):
    c=custs[b['cust']]
    args=[q(c[2]),q(b['plate']),n(b['promo']),q(b['status']),dd(b['od']),dd(b['do']),n(b['ret']),n(b['km0']),n(b['km1']),
          n(float(b['total']) if b['total'] is not None else None),dd(b['created']),n(b['method'])]
    if b['dmg']:
        args+= [q(b['dmg'][0]),q(b['dmg'][1]),str(b['dmg'][2]),q(b['dmg'][3])]
    w("  wyp(" + ", ".join(args) + ");")
for m in maint:
    w(f"  serwis({q(m['plate'])}, {q(m['typ'])}, {dd(m['od'])}, {n(m['do'])}, {m['km']}, {n(m['cost'])}, {n(m['opis'])});")
for pl,(km,st) in veh_final.items():
    w(f"  stan({q(pl)}, {km}, {q(st)});")
w("""  COMMIT;
END;
/
""")
w("""-- 7. Kontrola (wynik w SQL Commands):
--    SELECT branch_name, aut_dostepnych, aut_wypozyczonych, aut_w_serwisie FROM v_mapa_oddzialow;
""")
open('/home/claude/car_rental_oracle/sql/14_rozszerzenie_danych.sql','w',encoding='utf8').write("\n".join(o)+"\n")
import collections
print('bookings',collections.Counter(b['status'] for b in book))
print('damages',sum(1 for b in book if b['dmg']),'maint',len(maint),'cards',len(cards))
print('final',collections.Counter(s for _,(k,s) in veh_final.items()))
# sanity: no overlaps per car
for pl in veh_final:
    bs=sorted([b for b in book if b['plate']==pl],key=lambda b:b['od'])
    for a,b2 in zip(bs,bs[1:]):
        ea=a['ret'] or a['do']
        assert b2['od']>=ea, (pl,a['od'],ea,b2['od'])
    ms=[m for m in maint if m['plate']==pl]
    for m in ms:
        for b2 in bs:
            e=b2['ret'] or b2['do']
            mend=m['do'] or D(2026,12,31)
            assert not (b2['od']<mend and m['od']<e) or (m['do'] is None and b2['status']=='COMPLETED' and e<=m['od']), (pl,m,b2['od'])
print('ok')

tr={}
for b in sorted(book,key=lambda b:b['od']):
    if b['status']!='COMPLETED': continue
    c=b['cust']; t=tr.setdefault(c,[0,0])
    late=(b['ret']-b['do']).days
    pen=0
    if late>0: pen+=5+2*min(late,10)
    if b['dmg'] and b['dmg'][3]=='Y': pen+={'LOW':10,'MEDIUM':20,'HIGH':35}[b['dmg'][1]]
    if pen==0: t[0]+=3
    t[1]+=pen
for c,(bonus,pen) in sorted(tr.items()):
    print(custs[c][1], 70+min(bonus,30)-pen)
