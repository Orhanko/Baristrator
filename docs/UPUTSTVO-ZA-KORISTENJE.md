# Baristrator — Uputstvo za korištenje

**Verzija dokumenta:** nacrt 1.0 · **Odnosi se na aplikaciju:** Baristrator 1.0
**Obuhvata:** uputstvo za **zaposlenike** (konobare) i **menadžere / vlasnike**

Baristrator je mobilna aplikacija za kontrolu zaliha i smjena u ugostiteljskim objektima. Ovo uputstvo vodi vas kroz svakodnevni rad: od prve prijave, preko vođenja zaliha i smjena, do obračuna i zapisnika.

---

## Sadržaj

1. [Početak rada (svi korisnici)](#1-početak-rada-svi-korisnici)
2. [Pregled i vođenje zaliha (svi korisnici)](#2-pregled-i-vođenje-zaliha-svi-korisnici)
3. [Uputstvo za zaposlenika](#3-uputstvo-za-zaposlenika)
4. [Uputstvo za menadžera / vlasnika](#4-uputstvo-za-menadžera--vlasnika)
5. [Česta pitanja i napomene](#5-česta-pitanja-i-napomene)

---

## 1. Početak rada (svi korisnici)

### 1.1. Prijava

Prijavite se **email adresom i lozinkom** koje ste dobili od svog menadžera (odnosno, za menadžere, od administratora sistema).

- Ako ste zaboravili lozinku, dodirnite **„Zaboravili ste lozinku?"** na ekranu za prijavu, unesite email i dodirnite **„Pošalji poveznicu"**. Na email stiže link za postavljanje nove lozinke (najmanje 6 znakova).

### 1.2. Prva prijava — obavezna promjena lozinke

Nalozi koje otvara menadžer dolaze s privremenom lozinkom. Pri **prvoj prijavi** aplikacija traži da postavite vlastitu novu lozinku — bez toga nije moguće nastaviti. Ovo štiti i vas i objekat.

### 1.3. Snalaženje u aplikaciji

Na dnu ekrana nalazi se traka s karticama (tabovima):

| Kartica | Zaposlenik | Menadžer | Šta se tu radi |
|---|---|---|---|
| **Početna** | ✔ | ✔ | dnevni rad sa zalihama (šank i skladište) |
| **Total** | — | ✔ | zbirno stanje svakog artikla (šank + skladište) |
| **Smjene** | ✔ | ✔ | otvaranje, vođenje i zatvaranje smjena |
| **Zapisnici** | ✔ (samo svoji) | ✔ (svi) | evidencija svih radnji nad zalihama |
| **Postavke** | ✔ | ✔ | lični podaci, tema; kod menadžera i upravljanje objektom |

**Zelena tačka** na ikoni **Smjene** znači da je smjena trenutno otvorena.

Svi podaci se osvježavaju **u realnom vremenu** — promjena koju kolega unese odmah je vidljiva i vama. Listu možete osvježiti i povlačenjem prsta prema dolje.

### 1.4. Lični podaci i tema

U **Postavke → Lični podaci** možete promijeniti svoje ime i lozinku (za promjenu lozinke potrebno je unijeti i trenutnu). U Postavkama birate i **svijetlu/tamnu temu** ili praćenje postavki telefona.

---

## 2. Pregled i vođenje zaliha (svi korisnici)

### 2.1. Ekran „Početna"

![Početna — pregled šanka](uputstvo-slike/01-pocetna-sank.png)

- Na vrhu birate lokaciju: **Šank** ili **Skladište**.
- Ispod birate vrstu artikala: **Za prodaju** (artikli s cijenom) ili **Materijal** (potrošni materijal bez prodajne cijene).
- **Pretraga** (ikona lupe) traži artikal po nazivu; kroz meni za sortiranje i filtere možete suziti prikaz po kategoriji (Topli napitci, Gazirano piće, Negazirano piće, Žestoko piće, Alkoholno piće, Ostalo) i promijeniti redoslijed (po nazivu A→Ž / Ž→A, po kategoriji).
- Svaka kartica artikla prikazuje naziv, cijenu, trenutnu količinu i mjernu jedinicu.

### 2.2. Evidentiranje promjene — dugme „Promjena"

Svaka promjena količine unosi se **isključivo kroz aplikaciju**. Dodirnite **„Promjena"** na kartici artikla — otvara se prozor **„Šta se desilo?"** s trenutnim stanjem na obje lokacije i četiri mogućnosti:

![Šta se desilo — izbor radnje](uputstvo-slike/02-promjena-artikla.png)

| Radnja | Kada je koristite | Efekat |
|---|---|---|
| **Stigla je roba** | dostava / nabavka | povećava stanje na odabranoj lokaciji |
| **Prodano** | prodaja artikla gostu | umanjuje šank i **ubraja se u prodaju aktivne smjene** |
| **Premjesti u skladište / u šank** | prebacivanje robe između lokacija | ukupno stanje ostaje isto; prije potvrde vidite pregled obje strane |
| **Ispravi stanje** | uneseno je pogrešno stanje | ispravka koja se **ne računa kao prodaja** (vidi 2.3) |

**Artikli koji se toče (jedinica L):** kod prodaje prvo birate **opciju serviranja** (npr. 0.05 L), a aplikacija sama umanjuje ukupnu količinu i obračunava cijenu tog serviranja.

**Materijal** nema cijenu, pa se njegovo uklanjanje ne računa kao prodaja (npr. lom, otpis, potrošnja).

### 2.3. „Ispravi stanje" — vrste ispravki

Otvara izbor tri odvojene ispravke:

1. **pogrešno evidentirana nabavka** — višak unesen kod „Stigla je roba" se poništava,
2. **pogrešno evidentirana prodaja** — *samo menadžer*; vraća količinu i umanjuje prodaju smjene,
3. **pogrešna početna količina smjene** — *samo menadžer*; ispravlja početno stanje zabilježeno pri otvaranju smjene.

Nijedna ispravka se ne evidentira kao prodaja — obračun smjene ostaje tačan.

---

## 3. Uputstvo za zaposlenika

Zaposlenik ima četiri kartice: **Početna**, **Smjene**, **Zapisnici**, **Postavke**.

### 3.1. Otvaranje smjene

1. Otvorite karticu **Smjene**.
2. Dodirnite **„Započni smjenu"**.
3. Prebrojite novac u kasi i unesite **početni novac (KM)**.
4. Aplikacija automatski bilježi **početno stanje svih artikala** — vi ne prebrojavate ništa.

Nakon otvaranja, kartica smjene prikazuje datum, vrijeme početka, trajanje, ko je otvorio smjenu i početni novac.

![Aktivna smjena](uputstvo-slike/04-aktivna-smjena.png)

### 3.2. Tokom smjene

- **Prodaja s lager liste:** na **Početnoj**, preko dugmeta „Promjena" → **„Prodano"** (tačka 2.2).
- **Priprema po narudžbi:** artikli koji se pripremaju (kafa, cappuccino…) i nemaju praćene zalihe evidentiraju se na kartici **Smjene** — dugmićima **+ / −** uz svaki artikal. Njihova vrijednost ulazi u prodaju smjene.
- **Troškovi smjene:** dodirnite „Troškovi smjene" i unesite trošak kao **„Povlačenje iz kase"** (npr. plaćanje dostavljaču iz kase) ili **„Neplaćena konzumacija"**. Troškove možete uređivati i brisati; obračun se svaki put ponovo izračuna.
- **„Promijeni početni novac"** — ako ste pogriješili pri unosu početnog novca.
- **„Tko može zatvoriti smjenu?"** — podrazumijevano **„Samo ja"**; po potrebi odaberite kolegu (ispomoć) koji također smije zatvoriti vašu smjenu.

### 3.3. Zatvaranje smjene

1. Dodirnite **„Završi smjenu"** (vrh ekrana Smjene).
2. Aplikacija prikazuje početni novac i evidentirane troškove.
3. Prebrojite novac u kasi i unesite **stvarni iznos**.
4. Potvrdite. Prikazuje se poruka: *„Obratite se Vašem nadređenom za pregled rezultata smjene."*

**Napomene:**

- Smjenu može zatvoriti **samo osoba koja ju je otvorila** ili odabrana ispomoć — ostalima je dugme onemogućeno („Onemogućeno").
- Rezultat obračuna (višak/manjak) zaposleniku se **ne prikazuje** — dostupan je menadžeru.
- Početni novac može biti prikazan kao **„Sakriveno"**, ovisno o postavkama smjene.

### 3.4. Moji zapisnici

Kartica **Zapisnici** prikazuje **vaše** radnje: dodavanja, uklanjanja, premještanja i ispravke, s artiklom, količinom, lokacijom i vremenom. Historijske zapise ne možete mijenjati.

### 3.5. Šta zaposlenik ne može

- ne vidi rezultat obračuna smjene (višak/manjak),
- ne može ispravljati tuđu prodaju ni početne količine smjene (to radi menadžer),
- ne može mijenjati niti brisati historijske zapise,
- ne vidi zapisnike drugih zaposlenika,
- nema pristup karticama Total i upravljačkim postavkama.

---

## 4. Uputstvo za menadžera / vlasnika

Menadžer ima pet kartica: **Početna**, **Total**, **Smjene**, **Zapisnici**, **Postavke** — i sve mogućnosti zaposlenika, plus upravljanje objektom.

### 4.1. Prvo postavljanje objekta

Sve se nalazi u kartici **Postavke**:

![Postavke — dodavanje artikala](uputstvo-slike/07-postavke-1.png)
![Postavke — upravljanje](uputstvo-slike/08-postavke-2.png)

**Korak 1 — Roba i materijal.** Za svaki artikal odredite:

- **tip**: *Za prodaju* (s cijenom u KM) ili *Materijal* (bez cijene),
- **kategoriju**, **naziv** i **mjernu jedinicu**,
- **početne količine** za šank i skladište (odvojeno),
- za pića koja se toče (jedinica **L**): **opcije serviranja** — veličinu u litrima i cijenu svakog serviranja (npr. 0.05 L — 4.50 KM).

**Korak 2 — Priprema po narudžbi.** Artikli koji se pripremaju i prodaju bez praćenja zaliha (kafa, čaj…) — obavezna je samo cijena.

**Korak 3 — Upozorenja za zalihe.** Za svaki artikal postavite **Kritični prag** i **Niski prag**; aplikacija vizuelno ističe artikle ispod praga.

**Korak 4 — Upravljanje zaposlenicima.** Dodajte zaposlenika (ime i prezime, email, početna lozinka) ili drugog menadžera. Zaposlenik pri prvoj prijavi obavezno mijenja lozinku (tačka 1.2).

### 4.2. Svakodnevni pregled

- **Početna** — sve iz tačke 2, plus: **promjena redoslijeda artikala** (povucite karticu na novo mjesto; izmjene potvrđujete s „Potvrdi promjene" ili odbacujete s „Odustani").
- **Total („Ukupno stanje")** — zbirno stanje svakog artikla s razdvojenim prikazom šanka i skladišta, uz pretragu, filter po kategoriji i sortiranje po nazivu ili količini.

![Ukupno stanje](uputstvo-slike/03-ukupno-stanje.png)

### 4.3. Smjene i obračun

Vođenje smjene identično je kao kod zaposlenika (tačke 3.1–3.3), s razlikom da menadžer **vidi rezultat obračuna odmah po zatvaranju**.

**Nedavne smjene** (ikona historije na kartici Smjene) prikazuje završene smjene sa statusom **Smjena u redu / Višak / Manjak**. Otvaranjem smjene vidite potpun obračun:

![Obračun završene smjene](uputstvo-slike/05-obracun-smjene.png)

- vrijeme početka i završetka, ko je otvorio smjenu i ispomoć,
- **Početni novac + Bruto iznos (prodaja) − Trošak (rashod) = Izračunati iznos**,
- **Stvarna gotovina** (prebrojano pri zatvaranju) i **Razlika**.

Iz istog ekrana menadžer može naknadno:

- **dodati zaboravljenu prodaju** („Dodaj prodaju"),
- primijeniti **„Ispravka prodaje (menadžer)"** za pogrešno evidentiranu prodaju,
- dodati, urediti ili obrisati **troškove**,
- ispraviti **početni** ili **ukupni novac** smjene,
- **obrisati** završenu smjenu.

Svaka izmjena odmah ponovo izračunava obračun.

### 4.4. Zapisnici

![Zapisnici](uputstvo-slike/06-zapisnici.png)

Kartica **Zapisnici** prikazuje sve radnje u objektu, grupisane po danima: dodavanja, uklanjanja, premještanja, ispravke zaliha i promjene gotovine smjene — svaka s artiklom, količinom, lokacijom, zaposlenikom i vremenom.

Filteri (na vrhu ekrana): po **zaposleniku**, po **vrsti radnje**, po **periodu** (Danas / Zadnjih 7 dana / Ovaj mjesec) i redoslijedu (Najnoviji/Najstariji prvo). Pojedinačni zapis moguće je obrisati uz potvrdu.

> **Važno:** zapisnici i historija smjena čuvaju se **7 dana**, nakon čega se automatski brišu. Preglede koje želite trajno sačuvati pregledajte i zabilježite unutar tog perioda.

### 4.5. Upravljanje zaposlenicima — napomene

- Brisanje zaposlenika **nije moguće dok mu je smjena aktivna** — smjena se prvo mora zatvoriti.
- Brisanjem zaposlenika ili menadžera briše se i njegov nalog za prijavu; osoba se automatski odjavljuje sa svih uređaja.

---

## 5. Česta pitanja i napomene

**Ne vidim dugme za zatvaranje smjene / piše „Onemogućeno".**
Smjenu zatvara samo osoba koja ju je otvorila ili odabrana ispomoć. Provjerite „Tko može zatvoriti smjenu?" na kartici Smjene.

**Prodao/la sam artikal, a smjena nije bila otvorena.**
Prodaja se vezuje za aktivnu smjenu — otvorite smjenu prije početka rada. Menadžer naknadno može dodati zaboravljenu prodaju u završenu smjenu.

**Pogrešno sam unio/unijela količinu.**
Koristite **„Ispravi stanje"** na artiklu (tačka 2.3) — ispravka se ne računa kao prodaja. Ispravke prodaje i početnog stanja smjene radi menadžer.

**Koliko dugo se čuvaju podaci?**
Trenutna stanja artikala čuvaju se stalno. **Zapisnici aktivnosti i historija smjena čuvaju se 7 dana**, zatim se automatski brišu.

**Zašto kolega odmah vidi moje izmjene?**
Aplikacija radi u realnom vremenu — svi korisnici objekta vide isto, ažurno stanje.

**Odjavljen/a sam iz aplikacije bez razloga.**
Nalog je obrisan ili je objekat deaktiviran — obratite se svom menadžeru, odnosno administratoru.

**Aplikacija ne prati lokaciju, nema reklama ni analitike.**
Baristrator evidentira samo ono što unesete: zalihe, smjene i s njima povezane radnje. Detalji su opisani u Politici privatnosti.

---

*Napomena uz nacrt: dokument je pripremljen prema stvarnom ponašanju aplikacije (verzija 1.0). Slike ekrana nalaze se u `docs/uputstvo-slike/`. Prije distribucije korisnicima preporučuje se dopuna snimkama ekrana za zaposlenički prikaz smjene i ekrane dodavanja artikala.*
