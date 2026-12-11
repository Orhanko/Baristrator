# site/ — ono što ide na hosting

Sadržaj **ovog foldera** je cijela stranica. Nema build koraka, nema
zavisnosti, nema instalacije: kopiraj sve iz `site/` u korijen (web root)
hostinga i stranica radi.

```
site/
  index.html                      početna (hero + 5 sekcija + kontakt dijalog)
  o-proizvodu/index.html          impresum
  politika-privatnosti/index.html
  uslovi-koristenja/index.html
  dokument.css                    zajednički izgled za tri stranice iznad
  robots.txt                      dozvola za indeksiranje + put do sitemapa
  sitemap.xml                     spisak četiri adrese za pretraživače
  favicon.ico                     16/32/48, mora stajati u korijenu
  assets/                         12 slika koje stranice koriste
```

Znak u kartici preglednika i u Google rezultatima stoji na dva mjesta, i oba
su potrebna: `assets/favicon-192.png` (192×192, na njega pokazuju stranice) i
`favicon.ico` u korijenu (tu ga Google traži sam, bez obzira na to šta stranica
prijavljuje). Google traži kvadrat čija je stranica višekratnik 48 piksela —
zato 192 i 48; `favicon.ico` uz 48 nosi i 16 i 32, koje preglednik uzima za
karticu. Sva tri unosa u `.ico` su PNG zapisi, ne stari BMP.

Oba dolaze iz `app/baristrator/assets/logo/app_icon_light.png` — svijetle, ne
tamne varijante znaka. Rezultati pretrage i kartice preglednika stoje na
bijeloj podlozi, a tamna varijanta je tamo blijed obris koji se jedva vidi;
svijetla je pun, neproziran kvadrat boje 252,249,239 i čita se i na bijeloj i
na tamnoj podlozi. Tamna varijanta ostaje ono što stranica pokazuje u svom
sadržaju (`marka-znak`, `znak-kraj`, `og:image`, `apple-touch-icon`), jer tamo
podloga jeste tamna.

Ako se znak mijenja, oba se prave iz izvornih 1024×1024:

```
sips -z 192 192 app_icon_light.png --out site/assets/favicon-192.png
```

a `favicon.ico` je spoj 16/32/48 PNG-ova u ICO omotaču (ICONDIR + tri
ICONDIRENTRY, pa sadržaj) — `sips` ne piše `.ico`, pa se pakuje ručno.

Jedina mjesta gdje domena stoji napisana u cijelosti su `sitemap.xml`,
`robots.txt` i `<link rel="canonical">` u četiri stranice — pretraživači tu ne
priznaju relativne putanje. Sve ostalo je i dalje relativno. Ako se domena
mijenja, mijenja se na tim mjestima i nigdje više.

Svaka prateća stranica ima svoj folder da bi adresa bila čista — bez `.html`:

```
example.com/o-proizvodu
example.com/politika-privatnosti
example.com/uslovi-koristenja
```

Sve putanje su relativne, pa stranica radi i u korijenu (`example.com/`) i u
podfolderu (`example.com/baristrator/`), bez ijedne izmjene.

**Pregled s diska radi i bez servera.** Dvoklik na `index.html` otvara
početnu, a veze rade jer na kraju svake stranice stoji nekoliko redova koji
se pale samo pod `file://` i vezama ka folderu dopišu `index.html`. Na
hostingu je taj blok mrtav i adrese ostaju čiste.

Ako ipak želiš pregled preko servera (bliže stvarnom hostingu):

```
cd site && python3 -m http.server 8000
```

pa otvoriti `http://localhost:8000`.

## Stanje

Podaci o Operateru su popunjeni — Orhan Pojskic, Sarajevska 63, Zenica,
info@baristrator.ba, telefon +387 61 400 529, datum stupanja na snagu
09.08.2026, Supabase regija EU (Frankfurt), nadležni sud u Zenici. Isti podaci
stoje i u izvorima `docs/POLITIKA-PRIVATNOSTI.md` i
`docs/USLOVI-KORISTENJA.md`; ako se mijenjaju, mijenjaj ih na oba mjesta.

**Jedna kontakt adresa, `info@baristrator.ba`.** Stranice su neko vrijeme
navodile i `kontakt@baristrator.ba`, koji u izvornim dokumentima nikad nije
stajao; uklonjen je da stranica i izvor govore isto.

## Prije nego ode uživo

1. **Pravni pregled.** Oba dokumenta su pisana prema stvarnom ponašanju
   sistema, ali nisu pravni savjet. Vrijedi ih dati pravniku na pregled —
   posebno tačku 12 Uslova (Apple kao korisnik trećeg lica), koja nosi
   obaveze vezane za stvarno objavljivanje na App Storeu.
2. **Email adresa mora raditi.** `info@baristrator.ba` stoji kao jedini
   kontakt u pravnim dokumentima; ako domena još nema poštu, treba je
   postaviti prije objave.
3. **Značke prodavnica ne vode nigdje** — aplikacija još nije objavljena.
   Kad bude, treba im dodati poveznice.
4. **Slike su nesmanjene** (~3,3 MB ukupno). Prije objave ih vrijedi
   propustiti kroz pngquant ili prebaciti u WebP/AVIF.

## Odakle je došlo

Stranica je nastala kao koncept Y u galeriji koncepata `landing-v2/variants/`.
Ta galerija i stariji `landing/` više ne stoje u radnom stablu — obrisani su
kad je izbor pao na ovaj folder. Ostali su u historiji: koncepti se vraćaju s

```
git checkout d8f1881 -- landing-v2/
```

Slike u `site/assets/` bile su kopije onih iz `landing-v2/assets/`. Sada su
jedini original — ako mijenjaš snimak, mijenjaj ga ovdje, jer se odavde
objavljuje i nema više drugog mjesta odakle bi se prepisao.
