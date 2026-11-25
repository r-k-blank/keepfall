# Keepfall — planul total de dezvoltare (v2)

Data: 19 noiembrie 2026. Status: **direcție confirmată**. Înlocuiește „Piatra și Apele” (puzzle hidraulic single-player). Documentele vechi rămân în `docs/` ca arhivă.

**Progres (20.11.2026):**

- **Faza 0 e gata** (v0.1.0).
- **Conținutul Fazei 1 e construit** (v0.2.0):
  - Conquest 3v3 offline contra boților.
  - Knight, Archer, Builder, planuri și uși de echipă.
  - Laboratorul de simulare.
- **Poarta Fazei 1 rămâne deschisă:** 10 testeri și 30 FPS pe J4+. Detalii în [CHANGELOG](../CHANGELOG.md). Pentru ea există din v0.7.0 antrenamentul ghidat și raportul de test (FPS, telefon, câți au vrut încă un meci), trimis de testeri prin captură de ecran.
- **Faza 1b e construită** (v0.3.0): multiplayer LAN cu gazdă autoritară, predicție, descoperire automată, plus server dedicat. Netestată încă între telefoane reale.
- **Modurile Duel și Siege** (din §5, planificate pentru soft launch) sunt construite (v0.4.0), jucabile offline contra boților.
- **Construit în avans, gratuit:**
  - la cererea proprietarului (v0.6.0): cinci biomuri și șase forme de relief, copaci înalți (cățărare, tăiere, prăbușire), mine și minereuri noi, mașini de asediu (catapultă, balistă, berbec), personaje animate cu schelet și muzică nouă compusă prin cod;
  - din Faza 2, la cererea proprietarului, înainte de jocul online (v0.5.0):
    - kitul de interfață (rame, butoane, font mare, logo);
    - meniul cu alegerea modului și HUD-ul nou;
    - fundalul cu soare, nori care se mișcă, munți și pădure;
    - decorațiunile de pe sol;
  - din Faza 2: efecte sonore și muzică prin cod;
  - din Faza 4: progresia offline (nivel, titluri, misiuni zilnice) și sfaturile pentru primele meciuri.
- **Faza 0, actualizare:**
  - testul pe Galaxy J4+ a dat 22 FPS pe v0.3.0, așa că în v0.3.2 am optimizat (simulare la 30 Hz, boți mai ieftini, limită automată la 30 FPS); rezultatul pe telefon e de remăsurat;
  - depozitul privat GitHub (r-k-blank/keepfall) și CI-ul cu teste și laborator sunt făcute;
  - pluginurile de plată rămân pentru Faza 3.

**Decizia „cost zero” (20.11.2026):** proprietarul a cerut ca toate fazele să continue fără cheltuieli, cu deciziile luate de Claude. Consecințe:

| Ce | Varianta gratuită |
| --- | --- |
| Distribuție până la Play | APK pe itch.io și GitHub Releases |
| Pagina de confidențialitate | GitHub Pages |
| Servere online (Faza 3) | Mai întâi gazdă pe telefon sau PC (rețea locală). Apoi o mașină virtuală gratuită (Oracle Cloud Always Free) cu Nakama în Docker |
| Crash-uri | Nivelul gratuit Sentry sau loguri proprii |

Singurul cost inevitabil rămâne taxa unică Google Play Console (25 $). O cerem doar când jocul e gata de testare închisă pe Play.

**Deciziile proprietarului (19.11.2026):** pivot confirmat, numele îl alege Claude, Claude desenează arta, Claude face toată dezvoltarea, iar lumea trebuie să fie interesantă la nivel mondial (fără temă românească).

![Cadru de referință desenat prin cod](../art/concepts/keepfall-mockup-v1.png)

*Cadrul de mai sus e un mockup, nu o captură din joc. E desenat integral prin cod ([sursa](../art/concepts/keepfall-mockup-v1.py)) și verifică fluxul de artă propus: plăci de 8×8, personaje de 16×24 cu contur automat, culori de echipă, lumină în subteran, HUD cu icoane.*

---

## Ce s-a schimbat la verificarea v1 → v2

| # | Problemă găsită în v1 | Corectură în v2 |
| --- | --- | --- |
| 1 | Prea multe moduri la lansare (4) pentru un singur dezvoltator. În plus, fragmentau jucătorii în cozi separate | La lansare: **Conquest + Training + Private Match**. Duel și Siege intră în playlistul rotativ din soft launch. Night Raid (PvE) vine după lansare |
| 2 | Boții erau esențiali, dar nu aveau niciun design | Secțiunea nouă **§9 Boții**: navigare, comportamente pe clase, construcție pe planuri, dificultăți, laborator de simulare |
| 3 | Reluările „din logul de comenzi” presupuneau o simulare deterministă, care nu e garantată cu float-uri între dispozitive | Reluările înregistrează **snapshot-urile serverului**. Kill-cam-ul folosește bufferul clientului |
| 4 | Nu exista un flux de artă realizabil fără artist | **§12 Pixel Forge**: artă scrisă ca text și cod, păpuși modulare, schimbare de paletă. Dovedit prin mockup |
| 5 | Cosmeticele ar fi fost scumpe de produs | Cosmetice construite pe straturi (cască, armură, mantie, armă, paletă), deci sute de combinații din puține piese |
| 6 | Arhitectura serverelor era complicată (un proces pe meci) | Simularea proprie permite **mai multe meciuri într-un proces**. Flota devine mai simplă și mai ieftină |
| 7 | Lipsea ce poate face numai proprietarul | §21: conturi, plăți, identitate, teste pe telefon, testeri, aprobări |
| 8 | Lipseau obligații legale | Statutul de comerciant DSA (adresa devine publică), verificarea contului Play, AAB, target API, pagini de memorie de 16 KB |
| 9 | Folclor românesc | O lume proprie de fantezie medievală, cu arhetipuri înțelese oriunde (§3) |
| 10 | Numele din joc erau în română | Termenii din joc sunt **în engleză** (limba de bază), cu traduceri. Documentul rămâne în română |
| 11 | Nu exista un criteriu de oprire sau pivot | Fiecare poartă are o regulă clară pentru cazul în care nu trece (§22) |
| 12 | Calendarul presupunea un om plus un artist | Recalculat pentru Claude full-time. Calendarul e limitat de testare, nu de cod (§22) |
| 13 | Lipsea fluxul audio | §13.5: SFX sintetizate prin cod, muzică generată, plus surse CC0 de rezervă |
| 14 | Lipsea tonul jocului | Ton jucăuș, cu fizică slapstick (§3.3) |

---

## 0. Pe scurt

**Keepfall** e un joc de asediu medieval 2D pentru telefon. Meciurile PvP durează 6–8 minute: construiești un castel bloc cu bloc, îl aperi și dărâmi castelul inamic. Spectacolul sunt prăbușirile. Ca spirit e un King Arthur's Gold de mobil, cu aspect pixel art apropiat de Terraria, dar cu nume, artă, reguli și sisteme proprii.

Titlul în store: **„Keepfall: Castle Siege PvP”**.

1. **Nucleul e PvP-ul pe echipe** (4v4). Boții umplu meciurile de la prima zi, iar jocul e jucabil și offline.
2. **Controale gândite pentru touch.** Obiectul selectat în bară decide acțiunea. Zidurile se construiesc trăgând cu degetul, iar țintirea folosește o glisare cu asistență.
3. **Pixel art de 8×8** (densitatea din KAG și Terraria), personaje de 16×24, lumină în subteran, HUD cu icoane care ocupă sub 10% din ecran. Totul e desenat de Claude prin cod.
4. **Progresia aduce varietate și stil, nu putere.** Fără pay-to-win.
5. **Monetizare:** cosmetice, Battle Pass sezonier, pachete directe, reclame recompensate opționale. Nu vindem nimic aleatoriu.
6. **Identitatea noastră:** Planurile (castele desenate acasă și ridicate în meci), elementele (foc, apă, piatră), stemele personalizabile, clipurile cu prăbușiri.
7. **Lansare:** Android întâi, cu soft launch. Sezon nou la 6–8 săptămâni. După lansare vin Hold (bază persistentă de tip Terraria cu raiduri asincrone), Night Raid și Delves (PvE).
8. **Lucru:** Claude face codul, arta, sunetul, testele și build-urile. Proprietarul se ocupă de conturi, plăți, testarea pe telefon, testeri și aprobări.

---

## 1. Diagnosticul proiectului vechi (v0.7), pe scurt

| Zonă | Problemă |
| --- | --- |
| Interfață | Panouri turcoaz rotunjite, font implicit, butoane-text cu indicații de PC, bara de sus ocupă 12–19% din ecran, 3–4 atingeri pentru un bloc, salvare manuală. Arată ca o aplicație web |
| Artă | Fundal pictat AI de rezoluție mare amestecat cu plăci de 16 px și atlase AI micșorate. Personaj de ~1/15 din ecran. Teren fără margini, fără lumină în subteran. Atlasele au fost regenerate de 4 ori |
| Concept | Puzzle single-player: campanie de 25–40 de minute, fără motiv să revii, fără parte socială, fără monetizare |
| Proces | Fără git, `main.gd` de 1.687 de linii, animații lustruite înainte să existe un joc distractiv, zero playtesteri, performanța pe J4+ nemăsurată |

**Ce păstrăm:** Godot 4.7.2 cu exportul Android configurat, ideea grilei de date și ordinea validării construirii, generatorul determinist din seed cu validare, hidraulica (pentru morile din Hold, mai târziu) și conceptul celor trei roluri. Restul se arhivează cu un tag git.

---

## 2. Numele: Keepfall

- **Keep** înseamnă donjon (turnul central al castelului), iar **fall** înseamnă prăbușire. Numele spune exact pilonul principal: castelele cad.
- E scurt (2 silabe), ușor de pronunțat în orice limbă, ușor de scris și de memorat. Merge ca icoană (un turn care se înclină) și ca hashtag.
- Căutarea din 19.11.2026 n-a găsit niciun joc cu acest nume. Cel mai apropiat e „Keep Falling”, un joc arcade diferit. **Înainte de publicare trebuie verificate EUIPO, USPTO și domeniul.** Rezervele, în ordine: Stonebanner, Siegeborn.

---

## 3. Lumea, tonul și publicul

### 3.1 Lumea (originală, de înțeles oriunde)
**The Sundered Crown.** Coroana Înaltului Rege s-a spart în cioburi (*Crownshards*). Casele nobiliare (echipele și clanurile jucătorilor) își ridică stindardele și se luptă pentru castelele care păstrează cioburile. Noaptea, din ruinele de sub pământ ies **Nightborn**: schelete-soldați, ghouli, vârcolaci, goblini sapatori, troli, vrăjitoarea mlaștinii. Ei atacă pe toată lumea, ceea ce dă pretextul pentru modul PvE Night Raid.

Boși (după lansare): *Troll King*, *Bog Witch*, *Bone Lich*, *Ashen Dragon* (boss de raid săptămânal).

Toate sunt arhetipuri de fantezie medievală, înțelese de jucători din orice țară. Designul vizual și numele sunt ale noastre.

### 3.2 Publicul
- 13–30 de ani, jucători mid-core pe mobil: fani Brawl Stars, Mini Militia, Terraria, Clash of Clans, Minecraft.
- Global, Android întâi. Piețe cu cotă mare Android: America Latină, Asia de Sud-Est, Europa de Est, India, Turcia. Apoi piețele vestice.
- Clasificare țintă 12+: violență în stil desen animat, fără sânge realist.

### 3.3 Tonul
Jucăuș și ușor comic, ca o comedie medievală. Fizica e slapstick (personaje lansate cu catapulta, ziduri care cad peste cine nu trebuie), replicile sunt scurte și amuzante, animațiile de victorie sunt exagerate. Umorul fizic funcționează în orice cultură și nu cere traducere.

---

## 4. Pilonii și buclele de joc

### 4.1 Pilonii
1. **Construiește → Asediază → Prăbușește.** În fiecare meci cade cel puțin un castel.
2. **Scurt și intens.** Meciuri de 6–8 minute, 3–4 pe sesiune.
3. **PvP corect.** Câștigă îndemânarea, nu portofelul.
4. **Lizibil pe ecran mic.** Siluete mari, comenzi puține, interfață minimă.
5. **Elemente emergente.** Focul arde lemnul, apa stinge și inundă, piatra rezistă dar cade fără sprijin.

### 4.2 Buclele
```
 30 SECUNDE   te miști → sapi / lupți / construiești → feedback imediat
              (bloc cade, lovitură, kill) → resurse sau poziție → repeți
 MECI 6–8 min alegi clasa → BUILD (90 s) → WAR → obiectiv → prăbușiri →
              MVP + clipul meciului → recompense
 META         recompense → XP, aur, Pass → deblocare (clasă, armă, plan,
              cosmetic) → următorul obiectiv mereu vizibil → încă un meci
              + misiuni zilnice, clan, sezon, clasament
```

### 4.3 Ce luăm ca inspirație și ce e al nostru
| Din KAG (idei, nu asseturi) | Din Terraria (idei, nu asseturi) | Al nostru |
| --- | --- | --- |
| Trei roluri complementare, faza de construcție, blocuri cu integritate structurală, uși de echipă, mașini de asediu, capturarea steagului | Pixel art cu plăci mici, lumină în peșteri, minerit și crafting, bara rapidă, inimi, boși, NPC-uri (pentru Hold) | Planuri, elemente (șanțuri cu stăvilar, inundarea tunelurilor), steme, comenzi native de mobil, meciuri scurte, clipuri cu prăbușiri, lumea Sundered Crown |

**Regula IP:** nu copiem nume, personaje, sprite-uri, sunete, hărți, cod sau interfață. Mecanicile generice nu sunt protejate. Execuția și identitatea trebuie să fie ale noastre.

---

## 5. Modurile de joc

Toate modurile intră într-un **singur playlist rotativ** (modul zilei sau al orei), ca să nu împărțim jucătorii în cozi separate cât timp sunt puțini.

| Mod | Când | Format | Descriere |
| --- | --- | --- | --- |
| **Conquest** | Lansare | 4v4, boți la nevoie, max. 8 min | Fiecare echipă are un steag în castel. Aduci steagul inamic la al tău. Câștigă prima echipă cu 3 capturi sau cea care conduce la final |
| **Training** | Lansare | Solo vs boți, **offline** | Orice hartă, dificultate la alegere. Conținutul offline al jocului |
| **Private Match** | Lansare | Cod de invitație | Cu prietenii, reguli personalizate, boți opționali |
| **Duel** | Soft launch | 1v1 Knight, 3 runde, ~2 min | Arenă mică, numai îndemânare |
| **Siege** | Soft launch | 4v4, max. 7 min | Apărătorii au un castel pregenerat și 120 s de construcție. Atacatorii au reapariții limitate și trebuie să distrugă Tronul |
| **Night Raid** | S2 | 1–4 jucători sau boți, offline | 10 valuri de Nightborn. Aperi vatra și construiești între valuri. Provocare zilnică pe un seed comun, cu clasament |
| **Ranked** | S2, doar dacă există destui jucători simultan | 4v4 | Ligi și sezoane (§14) |
| Moduri de weekend | S2+ | variabil | Catapult Chaos, Archers Only, Pitch Black Night |

---

## 6. Clasele

Valorile sunt de pornire și se ajustează în playtest și în laboratorul de simulare. Fiecare clasă are o acțiune principală, una secundară, o abilitate specială cu cooldown și un slot de armă alternativă (deblocat prin măiestrie). Clasa se schimbă numai în bază sau la un cort de echipă.

### Knight — linia frontului
- **Viață:** 5 inimi. **Viteză:** medie.
- **Principală:** sabie. Atingere = tăietură rapidă (1 inimă). Ținut = lovitură încărcată (2 inimi, avarie mare la lemn). Dublu-încărcat = rotire.
- **Secundară:** scut, blochează frontal și încetinește mersul.
- **Specială (12 s):** *Shield Rush*, o fandare care împinge inamicii și sparge ușile de lemn.
- **Consumabile:** 1 bombă la reapariție. Altele se cumpără cu aur în meci.
- **Arme alternative:** Axe (dublu contra lemnului, rază mai mică), Mace (amețire scurtă, mai lent), Longsword (rază mai mare, încărcare mai lentă).

### Archer — controlul distanței
- **Viață:** 3 inimi. **Viteză:** mare.
- **Principală:** arc. Ții ca să încarci (3 trepte), glisezi ca să țintești (cu arc de traiectorie), eliberezi ca să tragi. O atingere scurtă trage spre cel mai apropiat inamic vizibil.
- **Secundară:** pumnal, de aproape.
- **Specială (15 s):** *Rope Arrow*, o frânghie temporară pe care se poate urca.
- **Săgeți speciale** (aur din meci): Fire (aprinde lemnul), Water (stinge focul), Bomb (rare).
- **Arme alternative:** Crossbow (lentă, străpunge), Longbow (rază mare).

### Builder — construiește, sapă, repară
- **Viață:** 3 inimi. **Viteză:** medie.
- **Principală:** unealta din bară. Pickaxe sapă și taie copaci. Un bloc selectat se plasează prin atingere, o linie prin glisare.
- **Secundară:** ciocan, lovitură slabă. Ținut pe un bloc avariat îl repară.
- **Specială (20 s):** *Scaffold*, un pod instant de 5 blocuri care dispare după 20 s.
- **Construiește:** blocuri, uși de echipă, capcane, **Workshop** (unde se cumpără mașinile de asediu) și **Tent** (schimbarea clasei pe front). Folosește Planuri.
- **Arme alternative:** Iron Pickaxe (sapă repede, construiește încet), Sledgehammer (repară dublu).

### Clase după lansare
**Sapper** (S2: tuneluri, butoaie cu praf, prăbușiri provocate), **Cleric** (S3: vindecare, stindarde care întăresc zona), **Pikeman** (S4: ține poziția), **Alchemist** (S5+: fum, foc, gheață).

---

## 7. Construcție, distrugere și elemente

### 7.1 Blocuri la lansare (~20)
| Categorie | Blocuri |
| --- | --- |
| Naturale | Pământ, iarbă, piatră, rocă dură (indestructibilă), nisip (cade), minereu de aur, copac, apă |
| Construite | Lemn (ieftin, rapid, arde), piatră (rezistentă, lentă), ziduri de fundal din lemn și piatră, uși de echipă din lemn și piatră, platformă (într-un sens), scară, pod-capcană, țepi, torță |
| Speciale | Tron, steag, Workshop, Tent, stăvilar |

Fiecare bloc are viață, material, greutate, putere de susținere și **3 stadii vizibile de crăpare**.

### 7.2 Integritatea structurală
- Fiecare bloc construit are nevoie de un drum de sprijin până la sol. Lemnul ține ~6 blocuri în consolă, piatra ~10 (parametri de echilibrare).
- Când sprijinul dispare, blocurile nesusținute se desprind ca **o bucată** care cade ca un corp rigid simplu, se sparge la impact și rănește în funcție de masă.
- Recalcularea e incrementală, cu buget pe tick. Limite: 6 bucăți în cădere simultan, 40 de resturi vizuale.

### 7.3 Elementele
- **Foc:** săgețile de foc și torțele aprind lemnul. Focul se propagă la vecini cu o anumită probabilitate. Piatra nu arde.
- **Apă:** șanțuri cu stăvilar. Inundarea încetinește atacatorii, stinge focul și inundă tunelurile. Simularea e celulară, limitată la zone desemnate.
- **Vreme (eveniment):** ploaia reduce focul, ceața reduce vizibilitatea.

### 7.4 Planurile (sistemul nostru distinctiv)
- Structuri de maximum 8×8 blocuri: turn de arcași, poartă cu pod-capcană, zid crenelat.
- **Costă exact cât blocurile din ele.** Avantajul e viteza, nu puterea.
- Primele se deblochează prin progres. Editorul propriu și partajarea prin cod vin în S4.
- În meci, fantoma planului se plasează cu degetul, iar Builder-ul îl ridică bloc cu bloc (~0,15 s/bloc). Inamicii pot dărâma planul în timp ce se ridică.
- **Boții construiesc tot cu planuri** (§9). Asta face IA-ul de construcție realizabil.

### 7.5 Mașinile de asediu (aur din meci, cumpărate la Workshop)
Powder Keg (explozie mare), Catapult (pietre sau un coechipier lansat), Ballista (străpunge lemnul), Battering Ram (contra ușilor). Siege Tower vine în S3.

---

## 8. Economia din meci și hărțile

| Resursă | Sursă | Folosire |
| --- | --- | --- |
| Lemn | Copaci, demontare, livrare periodică la bază | Blocuri, uși, platforme, scări |
| Piatră | Săpat | Blocuri și uși de piatră |
| Aur (din meci) | Kill-uri, asistențe, obiective, filoane de aur în centrul hărții | Bombe, săgeți speciale, mașini de asediu |

Resursele sunt personale. Materialele scăpate la moarte pot fi ridicate de oricine. Aurul din meci nu are legătură cu aurul din cont.

**Hărți:** șabloane proiectate plus variație din seed (refolosim generatorul v0.7), **simetrice** stânga-dreapta, ~220×70 de plăci pentru 4v4 (reglat în playtest), validate automat pe sute de seed-uri. Biomi la lansare: *Greenvale* (pajiști) și *Frostpeak* (zăpadă). Apoi *Mirefen* (mlaștină, S3), *Cliffhold* (S4), *Sunscar* (deșert, S6). Există o hartă a zilei, comună pentru toți.

---

## 9. Boții (dependență critică, nouă în v2)

| Componentă | Design |
| --- | --- |
| **Navigare** | Graf pe grila de plăci: mers, salt (arcuri precalculate pentru corpul real), cădere, scară, platformă. Se reconstruiește **local**, doar în chunk-ul modificat. Drumul se caută cu A* și buget pe tick |
| **Decizie** | Utility AI simplu pe clasă (scor pe acțiuni: atacă, retrage-te, apără steagul, construiește, adună resurse), reevaluat de 4 ori pe secundă |
| **Knight** | Apropiere, ritm de atac și blocare cu întârzieri umane, retragere când are puțină viață |
| **Archer** | Poziție înaltă, verificare a liniei de vedere, eroare de țintire reglabilă |
| **Builder** | În faza de construcție alege un set de **planuri** pentru castelul echipei. În război repară, astupă breșele și sapă spre sprijinul zidurilor inamice |
| **Dificultate** | Easy (FTUE), Normal, Hard. Diferențele sunt timpul de reacție, precizia și „inteligența” deciziilor, nu statistici mai mari |
| **Umplere** | După 10–15 s de așteptare în coadă, locurile libere se completează cu boți. Jucătorii noi primesc mai mulți boți ușori în primele meciuri |
| **Transparență** | În meciurile cu boți, ecranul final marchează boții |
| **Laborator de simulare** | Meciuri bot contra bot rulate headless, în masă: detectează boți blocați, balansul pe clase (rate de victorie), performanța și erorile. Rulează în CI la fiecare build |

---

## 10. Controalele pe telefon

```
┌──────────────────────────────────────────────────────────────────┐
│ ♥♥♥♥♡   🪵 120  🪨 45  🪙 30       ⚑ 2 : 1   ⏱ 4:12   [map] [⏸]  │
│                                                                  │
│                         LUMEA DE JOC                             │
│                    (centrul rămâne curat)                        │
│                                                       ( ✦ )      │
│                                                     specială     │
│   (  joystick  )        [1][2][3][4][5][6]       ( 🛡 )  ( ⚔ )    │
│    plutitor              bara rapidă                     ( ⤒ )    │
└──────────────────────────────────────────────────────────────────┘
```

- **Joystick plutitor** în stânga. Sus urcă pe scări, jos coboară prin platforme. Nu mai există butoane URCĂ și JOS.
- **Săritura** are un buton separat, ca să nu apară salturi accidentale.
- **Atacul:** atingere = acțiune rapidă, ținut = încărcare, glisare din buton = direcția de țintire, cu linie sau arc de traiectorie. Asistența la țintire se reglează (oprită, slabă, medie).
- **Builder fără moduri:**
  - Pickaxe: ții Atacul și sapă blocul din fața personajului (cursor inteligent), sau atingi un bloc din rază.
  - Bloc: atingere = plasare instant, glisare = linie, plus **anulare în 2 s** cu restituirea resurselor.
  - Plan: fantoma urmează degetul, iar ridicarea degetului confirmă.
- **Atingerile pe interfață nu ajung niciodată în lume.**
- **Butoanele stau mereu în aceleași poziții.** Doar icoana se schimbă după clasă.
- **Setări:** editor de layout, mod stângaci, vibrații, sensibilitate, zoom. **Gamepad Bluetooth** suportat.

---

## 11. Direcția vizuală

### 11.1 Ghidul de stil
| Regulă | Valoare |
| --- | --- |
| Placă | 8×8 px de artă |
| Personaj | 16×24 px pe o pânză de 32×32 (armele ies din corp) |
| Înălțimea vizibilă | ~200–240 px de artă, cu scalare întreagă: 3× pe 720p, 5× pe 1080p |
| Personajul pe ecran | ~1/10 din înălțime (în v0.7 era ~1/15) |
| Paletă | Una singură, 48–64 de culori, impusă automat de Pixel Forge |
| Contur | Întunecat, 1 px, separat pe fiecare strat (personaje, obiecte). Terenul are margini și colțuri rotunjite automat |
| Echipe | Shader de înlocuire a paletei roșu/albastru, plus variantă pentru daltonism (portocaliu/albastru cu modele) |
| Filtrare | Nearest, fără scalări neîntregi la sprite-uri |

### 11.2 Lumea și impactul
- **Autotile**, iarbă pe vârf, variații aleatorii.
- **Lumină:** suprafața are ciclu zi/seară, subteranul e întunecat și luminat de torțe, lavă și cristale (grilă de lumină pe plăci, netezită și cuantizată în trepte; mockup-ul verifică metoda).
- **Fundal:** 3–4 straturi parallax, mai puțin contrastante decât prim-planul.
- **Senzație de impact:** tremur de cameră, pauză de 40–60 ms la lovituri grele, resturi pe material, praf, scântei, kill-cam.

### 11.3 Interfața
- Rame 9-slice din lemn și piatră, pergament pentru meniuri, icoane de 16×16.
- **Font pixel cu licență OFL sau CC0**, care acoperă latin extins și chirilic (candidați: Fusion Pixel Font, Pixel Operator; verificat în Faza 0). CJK vine mai târziu.
- **HUD:** inimi, resurse cu icoane, scor și timp compacte, mini-hartă, transparență ~70%, respectă zonele sigure (notch).
- **Lobby:**
```
┌──────────────────────────────────────────────────────────────────┐
│ [stemă] Nume  Lv 12 ▓▓▓▓░░          🪙 2.340   👑 120   [⚙]      │
│ [Shop]             ┌────────────────────────┐        [Pass ▓▓░]  │
│ [Quests 2/3]       │  curtea castelului tău │        [Spoils ✦]  │
│ [Clan]             │  personajul tău animat │      ┌───────────┐ │
│                    │  + echipa (party)      │      │ CONQUEST  │ │
│                    └────────────────────────┘      │ ▶  PLAY   │ │
│ [Armory] [Blueprints] [Glory Road] [Friends]       └───────────┘ │
└──────────────────────────────────────────────────────────────────┘
```

---

## 12. Pixel Forge: cum desenează Claude arta (nou în v2)

### 12.1 Opțiunile evaluate (căutare din 19.11.2026)
| Opțiune | Ce e | Verdict |
| --- | --- | --- |
| **Pixel Forge propriu** (Python + Pillow, **deja instalate**) | Sprite-urile sunt grile de text sau cod în repo, randate în PNG și foi de sprite | **Ales.** Gratuit, deja funcțional (mockup-ul e făcut așa), versionabil în git, paleta impusă automat, contur automat, previzualizări mărite pe care Claude le poate vedea și critica |
| Servere MCP pentru Aseprite (diivi/aseprite-mcp, willibrandon/pixel-mcp, rkdfx/aseprite-mcp) | Leagă editorul Aseprite de Claude | Cer Aseprite (plătit, ~20 $, sau compilat din surse). Nu aduc nimic ce Pillow nu face deja în lot. Utile doar dacă se alătură un artist uman care lucrează în `.aseprite` |
| MCP-uri mici (pxcli-mcp, pixscii) | Desen pixel prin MCP | Proiecte foarte noi, cu adopție aproape zero. Risc fără câștig |
| LibreSprite MCP (container) | Editor gratuit, rulat în Docker | Cere Docker, complexitate fără câștig |
| Imagini generate de AI (ca în v0.7) | Atlase pictate | **Respins.** Stil inconsistent, nu se pot anima curat. A fost problema principală a versiunii vechi |
| Servere MCP pentru Godot (de ex. godot-mcp-runtime) | Rulează jocul, fac capturi, simulează input | Nu desenează, dar pot ajuta la testarea vizuală. **Evaluăm în Faza 1.** Până atunci, Claude face capturi prin scripturi Godot headless |

### 12.2 Fluxul de lucru
```
art/src/                 sursele (text și cod Python), versionate în git
  palette.py             paleta unică și rampele de umbrire
  tiles/*.py             plăci + reguli de autotile
  chars/<class>/*.txt    păpuși modulare: corp, cap, cască, armură, mantie, armă
  anim/*.py              cadre compuse din părți (offset, poze)
  ui/*.txt               icoane, rame, font (dacă e nevoie de glife lipsă)
tools/pixelforge/        renderer: grilă → PNG, contur pe strat, impunerea paletei,
                         foi de sprite + SpriteFrames (.tres) pentru Godot
art/preview/             foi de contact mărite 8× pentru revizuire (ignorate în export)
```

- **Personaje modulare:** fiecare animație e definită o singură dată, pe straturi. Un skin nou înseamnă o cască, o mantie, o armă sau o paletă nouă, nu o animație nouă. Asta face realizabile ~30 de cosmetice pe sezon.
- **Animațiile** (idle, alergare, săritură, cădere, atac în 3 faze, blocare, lucru, urcare, lovit, moarte) se fac cu cadre-cheie pe părți plus ajustări manuale pe pixel.
- **Revizuire:** Claude randează previzualizări și le inspectează vizual, iar proprietarul primește capturi pentru aprobare la fiecare etapă de artă.
- **Opțional pentru proprietar:** Pixelorama (gratuit, open-source) poate deschide și modifica PNG-urile manual.

---

## 13. Sunetul (nou în v2)

| Element | Cum se face | Rezervă |
| --- | --- | --- |
| SFX (lovituri, blocuri pe material, prăbușiri, arc, foc, apă, UI) | Sintetizate prin cod (tehnici de tip sfxr și Karplus-Strong), convertite în OGG cu **ffmpeg (deja instalat)** | Pachete CC0 (de ex. Kenney) |
| Muzică adaptivă (construcție calmă → tobe la război → final intens) | Compusă de Claude ca note (MIDI), randată cu un sintetizator gratuit (FluidSynth + soundfont cu licență liberă) sau cu un sintetizator propriu (lăută Karplus-Strong, flaut, tobe) | Muzică CC0, sau un compozitor plătit din venituri |
| Exclamații ale personajelor | Mormăieli sintetizate sau fără voce | — |

**Riscul onest:** muzica e punctul cel mai slab al producției făcute de AI. Prioritatea e un SFX excelent, pentru că el dă senzația de impact. Muzica trebuie să fie „bună și discretă”.

---

## 14. Progresia

| Sistem | Ce face | Putere în PvP |
| --- | --- | --- |
| **Account Level** (1–100+) | Deblochează treptat moduri și funcții (Duel la nivelul 4, Clan la 8, Ranked la 15) | Niciuna |
| **Glory Road** | Trofee din victorii, cu recompense pe drum (aur, Spoils, planuri, arme alternative, cosmetice, clasa nouă la 1.000 de trofee) | Doar varietate |
| **Mastery** (1–30 pe clasă) | Arme alternative orizontale, titluri, rame | Doar sidegrade echilibrate |
| **Blueprints** | Colecție, apoi editor propriu (S4) | Viteză, nu putere |
| **Coat of Arms** | Editor de stemă (culori, câmpuri, simboluri), afișată pe stindarde și scut | Niciuna |
| **Ranked** (S2) | Ligile Wood → Stone → Iron → Bronze → Silver → Gold → Diamond → Royal, cu resetare sezonieră | Niciuna |
| **Achievements** | Google Play Games | Niciuna |

**Spoils** e o recompensă aleatorie **gratuită**, câștigată din primele victorii ale zilei și din Pass, cu animație de dezvăluire a rarității. **Nu se vinde niciodată pe bani.**

---

## 15. Ce îi face pe jucători să revină

| Ritm | Mecanisme |
| --- | --- |
| În meci | Prăbușiri spectaculoase, kill-cam, MVP, clipul meciului |
| Zilnic | 3 misiuni (o reînnoire gratuită), bonusul primei victorii, Spoils, calendar de 7 zile, un obiect gratuit în magazin, harta zilei |
| Săptămânal | Misiuni mari, mod de weekend, război de clan (S3) |
| Sezonier (6–8 săpt.) | Pass nou, hartă, mod sau clasă, eveniment cu poveste |
| Social | Party cu prieteni (cel mai puternic factor de retenție), clan, invitații cu recompensă |
| Expresie | Castelul, planurile, stema, skinurile |
| Măiestrie | Plafon de îndemânare ridicat, statistici, reluări |
| Revenire | Recompense de întoarcere după 7 zile, notificări opt-in (max. 1 pe zi) |

### Primele 10 minute
| Minut | Ce se întâmplă |
| --- | --- |
| 0:00 | Fără meniuri și fără cont: o scenă de asediu nocturn. Ca Knight, înveți mișcarea și atacul în context |
| 1:00 | Ca Builder, astupi o breșă trăgând o linie de blocuri, apoi sapi sprijinul unui turn inamic și **turnul cade peste Nightborn**. Ăsta e momentul „WOW” |
| 2:30 | Ca Archer, o săgeată de foc aprinde o palisadă |
| 3:30 | Victorie. Alegi numele și o stemă simplă, intri în lobby cu o recompensă |
| 4:00 | Primul meci Conquest 3v3 cu boți Easy |
| ~10:00 | Recompense, misiuni zilnice, următoarea deblocare vizibilă |

**Limite pe care le respectăm:** fără pay-to-win, fără cronometre false, fără conținut aleatoriu plătit, fără energie care blochează jocul, notificări rare și opționale.

---

## 16. Social

- Prieteni (cod de invitație și Google Play Games), party de până la 4, camere private.
- **Clanuri (S3):** 30 de membri, roluri, stemă de clan, chat cu filtru, război săptămânal.
- În meci, numai mesaje rapide și emote, fără chat liber.
- Raportare, blocare, ascunderea unui jucător.
- Reluările ultimelor 10 meciuri (snapshot-uri de la server) și clipuri distribuibile cu prăbușirile mari (după lansare).

---

## 17. Monetizarea

### 17.1 Monede
| Monedă | Sursă | Folosire |
| --- | --- | --- |
| **Gold** (soft) | Meciuri, misiuni, Glory Road, Spoils | Arme alternative, planuri, cosmetice de bază |
| **Crowns** (premium) | IAP, plus mici cantități gratuite | Skinuri, Pass, teme de castel, simboluri de stemă |
| **Glory** | Ranked | Cosmetice de ligă |
| **Season XP** | Joc și misiuni | Progres în Pass |

### 17.2 Produse (prețuri orientative, ajustate local în Play Console)
| Produs | Preț |
| --- | --- |
| Starter Pack (o singură dată, în prima săptămână; fără cronometru fals) | 1,99 € |
| Pachete de Crowns | 0,99 / 4,99 / 9,99 / 19,99 / 49,99 / 99,99 € |
| **Season Chronicle** (Battle Pass, 50 de trepte; pista gratuită are ~20 de recompense) | 4,99 € |
| Chronicle+ (+20 de trepte, cosmetic exclusiv) | 9,99 € |
| Skinuri pe straturi (cască, armură, mantie, armă, paletă) | 150–1.500 Crowns |
| **Teme de castel** (skinuri de blocuri, vizibile tuturor) | 500–1.200 Crowns |
| Emote, poze de victorie, efecte de moarte, simboluri de stemă | 50–400 Crowns |
| Royal Patronage (abonament, după lansare) | 2,99–4,99 €/lună |

### 17.3 Reclame
Numai recompensate și opționale: dublarea recompenselor după meci (max. 5 pe zi), un Spoils în plus, reînnoirea unei misiuni. **Fără reclame forțate în bucla PvP.** Consimțământ UMP în SEE și UK.

### 17.4 Formula de venit (pentru planificare, nu e o promisiune)
`Venit lunar ≈ DAU × ARPDAU × 30`. Exemplu: 10.000 de jucători activi zilnic × 0,08 $ ≈ 24.000 $/lună brut, înainte de taxa Google (15% pe primul 1 milion $/an, de reverificat).

### 17.5 Conformitate
- Google Play Billing, cu validarea chitanțelor pe server.
- Data safety, politică de confidențialitate (GDPR), clasificare IARC, audiență 13+.
- **Statut de comerciant DSA:** pentru aplicații monetizate în UE, Google Play afișează public datele de contact ale dezvoltatorului. Un cont personal expune adresa, deci **recomand PFA sau SRL înainte de Faza 4** (de discutat cu un contabil).

---

## 18. După lansare

### 18.1 The Hold (S4): partea „Terraria”
- Lume personală persistentă (~400×150 de plăci): minerit, crafting la stații (inclusiv moara de apă, unde revine hidraulica), castelul tău.
- NPC-uri care se mută în casele construite și oferă servicii.
- Echipament pe niveluri folosit **numai în PvE și în Hold**, niciodată în PvP.
- **Raiduri asincrone:** atacatorul joacă live contra gărzilor IA și capcanelor din castelul tău. Fură un procent din resursele neprotejate. Tu primești reluarea și poți răspunde cu răzbunare, iar după raid ai un scut temporar. **Nu e nevoie de jucători conectați simultan.**

### 18.2 Delves (S5): partea de aventură
Peșteri și temnițe procedurale (din generatorul de mine v0.7), co-op pentru 1–4 jucători, Nightborn, boși, pradă pentru Hold și cosmetice rare.

### 18.3 Calendarul sezoanelor
| Sezon | Temă | Conținut |
| --- | --- | --- |
| S1 | The Sundered Crown | Nucleul: 3 clase, Conquest, Training, Private, apoi Duel și Siege, 4 hărți, Pass |
| S2 | Nightfall | Night Raid, Sapper, Frostpeak, Ranked (dacă există destui jucători) |
| S3 | Banners | Clanuri și războaie de clan, Cleric, Mirefen, Siege Tower |
| S4 | The Hold | Lumea personală, raiduri asincrone, editorul de planuri |
| S5 | Into the Deep | Delves, boși, co-op PvE |
| S6 | Black Tide | Bărci și asedii pe apă, Sunscar |

---

## 19. Arhitectura tehnică

### 19.1 Motorul
Godot 4.7 cu GDScript (deja configurat, exportă pentru Android și Linux headless). Părțile foarte solicitante (lumina, integritatea structurală) se mută în C++ prin GDExtension doar dacă profilarea o cere.

### 19.2 Structura
```
game/
  sim/           simulare pură: grila pe chunk-uri, coliziuni pe plăci, entități,
                 luptă, construcție, integritate, foc/apă, boți; tick fix de 30 Hz
  content/       definiții .tres: blocuri, clase, arme, planuri, hărți, prețuri
  net/           protocol, predicție, interpolare, compensare lag, lobby
  presentation/  plăci pe chunk-uri, lumină, personaje, particule, cameră, audio
  ui/            temă, HUD, meniuri
  meta/          profil, progres, misiuni, magazin, Pass (date de la server)
  platform/      Android: plăți, reclame, analytics, notificări, autentificare
  tests/         teste pe regulile din sim/ + laboratorul de simulare
art/src/         sursele artei (Pixel Forge)
tools/           pixelforge/, generatoare, utilitare de build
server/          Nakama (Docker), alocatorul de meciuri
_legacy/         v0.7 (ignorată de Godot), ștearsă după Faza 1
```
**Regula de aur:** `sim/` nu depinde de `presentation/` sau `ui/`. Același cod rulează offline (Training), pe server și în laboratorul de simulare.

### 19.3 Rețeaua
- Server autoritar, tick de 30 Hz, protocol propriu peste ENet.
- **Mișcarea proprie e prezisă local**, ceilalți jucători sunt interpolați (~100 ms), loviturile de aproape au compensare de lag.
- Modificările de teren pleacă ca evenimente sigure și numerotate. Conectarea târzie primește un snapshot RLE al hărții (câțiva KB).
- **Reluări și kill-cam din snapshot-uri**, nu din re-simulare deterministă (float-urile nu sunt garantat identice între dispozitive).
- Ținte: sub 20 KB/s pe client, joc acceptabil la 150 ms.

### 19.4 Backend și servere
- **Nakama** (open-source, SDK oficial pentru Godot): conturi (dispozitiv și Google Play Games), stocare, **portofel autoritar**, validarea chitanțelor, clasamente, prieteni, grupuri, chat, matchmaking, notificări, configurare la distanță.
- **Servere de joc:** Godot headless pe Linux. Simularea proprie nu folosește fizica motorului, deci **un proces poate rula mai multe meciuri** (ținta e de măsurat în Faza 3). Un alocator mic pornește și umple camerele. La început un VPS în UE, apoi alte regiuni după cerere.
- **Analytics și crash-uri:** evenimente proprii în Nakama, plus Firebase sau GameAnalytics, plus Sentry (SDK pentru Godot). **Compatibilitatea fiecărui plugin cu Godot 4.7 se verifică în Faza 0.**
- **Android:** pluginurile Google Play Billing, Play Games Services și AdMob cu UMP. Exportul trece pe **Gradle și AAB**, cu target API la nivelul cerut de Play și **suport pentru pagini de memorie de 16 KB** (cerință Play pentru target Android 15+; de verificat cu Godot 4.7 în Faza 0).

### 19.5 Anti-cheat
Serverul decide loviturile, resursele, construcțiile și scorul. Monedele trăiesc numai pe server. Chitanțele se validează pe server. Comenzile au limită de frecvență, iar cele imposibile sunt ignorate.

### 19.6 Bugete de performanță (de măsurat)
| Element | Țintă |
| --- | --- |
| FPS | 30 stabil pe J4+ (profil Low), 60 pe mid-range |
| Memorie | sub 300 MB PSS pe J4+ |
| Pachet inițial | sub 150 MB |
| Entități | 8 jucători, 40 de proiectile, 6 bucăți în cădere, 40 de resturi, ~100 de particule (Low) |
| Încărcarea meciului | sub 5 s |
| Stabilitate | crash-free > 99,5%, ANR < 0,47% (pragul Play) |

---

## 20. Instrumentele

### 20.1 Deja instalate (verificat)
Godot 4.7.2 (portabil), Android SDK cu emulator și adb, JDK 21, git 2.56, Python 3.11 cu Pillow 13, Node 24, ffmpeg, winget, Terraria (referință vizuală).

### 20.2 De adăugat
| Instrument | De ce | Cost | Cine | Când |
| --- | --- | --- | --- | --- |
| Cont GitHub + repo privat (+ `gh` CLI) | Backup, CI, backlog | Gratuit | Proprietarul creează contul, Claude instalează `gh` | Faza 0 |
| FluidSynth + soundfont liber | Randarea muzicii | Gratuit | Claude | Faza 2 |
| Pluginuri Godot (Billing, Play Games, AdMob, Sentry) | Monetizare, conturi, crash-uri | Gratuit | Claude | Fazele 3–4 |
| Telefon Android modern (opțional) | Test pe ecran 20:9 și Android recent | dacă există | Proprietarul | Faza 1 |
| Cont Google Play Console | Testare și publicare | 25 $ o singură dată | Proprietarul | Faza 3 |
| VPS (de ex. Hetzner) | Nakama + servere de joc | ~10–40 €/lună | Proprietarul plătește, Claude configurează | Faza 3 |
| Domeniu + pagină cu politica de confidențialitate | Obligatorii în store | ~15 €/an | Proprietarul plătește, Claude face pagina | Faza 3 |
| Server de Discord | Testeri și comunitate | Gratuit | Proprietarul creează, Claude pregătește structura | Faza 1 |
| Pixelorama (opțional) | Modificarea manuală a sprite-urilor | Gratuit | Proprietarul, dacă vrea | oricând |

**Costuri până la soft launch:** ~25 $ + ~15 €/an + VPS din Faza 3 (~10–40 €/lună). Opțional, un test de marketing de 500–1.000 € în Faza 5.

---

## 21. Cine ce face

| Claude (tot ce ține de producție) | Proprietarul (ce nu se poate delega) |
| --- | --- |
| Cod, arhitectură, teste, laboratorul de simulare | Crearea conturilor (GitHub, Google Play, Discord) și plățile |
| Toată arta (Pixel Forge), animațiile, UI-ul | Verificarea identității în Play Console. PFA/SRL și datele DSA |
| SFX, muzică, integrarea audio | **Jocul pe telefon** la fiecare build săptămânal (sau telefonul conectat prin USB cu depanare activă, ca Claude să instaleze și să citească logurile) |
| Build-uri APK/AAB, CI, servere, backend | Recrutarea testerilor (prieteni, Discord; Play cere minimum 12 pentru testarea închisă) |
| Textele din store, traducerile, trailerele (capturi din joc cu ffmpeg) | Aprobarea acțiunilor publice: publicare, postări, cheltuieli |
| Documentația, changelog-ul, backlog-ul | Feedback la fiecare etapă: „e distractiv?”, „arată bine?” |

**Ritmul:** Claude lucrează în sesiuni pornite de proprietar. Fiecare sesiune pornește din backlog și se încheie cu un rezultat verificabil (build, capturi, teste trecute).

---

## 22. Roadmap-ul

Calendarul e limitat de **testarea cu oameni, aprobări și procesele Google**, nu de viteza de scriere a codului. Fiecare fază se închide **numai** la poarta ei.

| Faza | Durată calendaristică | Conținut | Poarta | Dacă nu trece |
| --- | --- | --- | --- | --- |
| **0. Fundație** | ~1 săpt. | Git și arhivare, structura nouă, Pixel Forge v1, viewport pixel-perfect, cameră, input touch, chunk-uri cu săpat și plasare, CI cu APK, verificarea pluginurilor, a target API-ului și a paginilor de 16 KB | APK automat, scenă clară și 30 FPS pe J4+ | Rezolvăm compatibilitatea înainte de orice conținut |
| **1. „Jucăria”** | 3–5 săpt. | Mișcare cu senzație bună, Knight, Builder (bară, glisare, planuri), integritate și prăbușiri, Archer, o hartă, boți v1, Conquest 3v3 offline, laborator de simulare v1 | **10 testeri, cel puțin 7 vor încă un meci.** Fără blocaje, 30 FPS pe J4+ | Max. 2 iterații de reglaj. Dacă tot nu trece, revedem mecanica de bază înainte de artă |
| **1b. Probă de rețea** | 1–2 săpt. (în paralel) | 2 clienți + server: mișcare prezisă, blocuri sincronizate | Jucabil la 150 ms, fără desincronizări de teren | Simplificăm (meciuri mai mici, tick mai mic) înainte de Faza 3 |
| **2. Vertical slice** | 3–4 săpt. | Arta finală pentru 3 clase și Greenvale, lumină, UI kit, HUD, lobby, SFX, muzică, impact | Un clip de 30 s „de postat”. Un străin înțelege jocul în 10 s | Încă o iterație de stil pe baza feedbackului |
| **3. Online** | 4–6 săpt. | Nakama, conturi, matchmaking cu boți, servere, prieteni și party, camere private, reconectare | Alpha închisă pe Discord (30–100 de oameni), sub 2% meciuri cu probleme | Remediere înainte de meta |
| **4. Meta și monetizare** | 4–6 săpt. | Nivel, Glory Road, Mastery, misiuni, Spoils, magazin, Pass, IAP, reclame, analytics, notificări, FTUE, 4 hărți, EN + 8 limbi | Testare închisă pe Play (cerința curentă: 12 testeri × 14 zile), funnel măsurat cap-coadă | — |
| **5. Soft launch** | 6–8 săpt. | 2–3 țări, iterații pe retenție, balans, Duel și Siege în rotație | D1 ≥ 35%, D7 ≥ 12%, crash-free ≥ 99,5%, coadă sub 30 s | Iterăm pe FTUE și pe bucla de bază. Nu lansăm global sub praguri |
| **6. Global + live ops** | continuu | Sezoane de 6–8 săptămâni (§18.3), iOS după S2 | KPI-uri stabile, venit peste costuri | — |

**Total:** ~**5–7 luni până la soft launch**, ~7–9 luni până la lansarea globală, presupunând că proprietarul testează și răspunde săptămânal. Estimarea se recalculează după Faza 1.

---

## 23. Metrici

**Evenimente:** `install`, `tutorial_step`, `tutorial_complete`, `session_start/end`, `match_start/end` (mod, durată, rezultat, clasă, kill-uri, blocuri, boți), `queue_time`, `disconnect`, `level_up`, `unlock`, `quest_complete`, `store_view`, `purchase`, `ad_rewarded`, `pass_tier`, `fps_bucket`, `crash`.

| Metrică | Țintă (repere mid-core, nu garanții) |
| --- | --- |
| Tutorial completat | > 80% |
| Retenție D1 / D7 / D30 | ≥ 35% / ≥ 12% / ≥ 5% |
| Sesiune / sesiuni pe zi | 8–15 min / 3+ |
| Rata de plătitori | 2–4% |
| ARPDAU | 0,05–0,15 $ (variază mult pe piețe) |
| Crash-free / ANR | > 99,5% / < 0,47% |
| Timp în coadă | < 20 s |

---

## 24. Lansarea și marketingul

- **Dezvoltare în public din Faza 1.** Claude produce clipuri scurte cu prăbușiri din capturile jocului (Godot + ffmpeg). Proprietarul le postează pe TikTok, Shorts și Reels de 2–3 ori pe săptămână.
- **Comunitate:** Discord, Reddit (r/IndieGaming, r/AndroidGaming, r/godot), creatori de conținut pentru jocuri mobile.
- **Store:** icoană testată A/B, capturi cu text, trailer de 30 s cu o prăbușire în primele 3 secunde, pagina tradusă în toate limbile.
- **Cuvinte-cheie:** castle, siege, medieval, pvp, build, knights, sandbox, multiplayer.
- **Pre-înregistrare** cu un skin exclusiv.
- **Soft launch:** Filipine și Malaezia (engleză, costuri mici de achiziție) plus o țară din America Latină (portugheză sau spaniolă). Apoi Canada sau Australia ca indicator de monetizare.
- **Achiziție plătită** doar după ce retenția trece pragurile. Un test mic măsoară costul per instalare, iar scalarea are loc doar dacă valoarea pe viață a unui jucător depășește acest cost.
- **Limbi la lansare:** EN, ES, PT-BR, RU, ID, TR, DE, FR, RO. CJK și AR vin mai târziu.

---

## 25. Riscuri

| Risc | Prob. | Măsură |
| --- | --- | --- |
| Rețeaua cu teren distructibil | Mare | Probă devreme (1b), meciuri mici, protocol propriu, simulare separată |
| Prea puțini jucători online | Mare | Boți, playlist unic, Training offline, apoi PvE și raiduri asincrone |
| Boți slabi sau blocați | Mare | Planuri pentru construcție, navigare locală, laborator de simulare în CI |
| Comenzi touch imprecise | Mare | Playtest săptămânal, asistență la țintire, cursor inteligent, editor de layout |
| Calitatea artei făcute de AI | Medie | Stil de 8 px (cel mai potrivit pentru autor prin cod), ghid de stil, aprobare la fiecare etapă. Mockup-ul arată deja un nivel acceptabil |
| Muzică slabă | Medie | Accent pe SFX, muzică discretă, rezervă CC0 |
| Extinderea scopului | Mare | Porți pe faze, Hold și Delves după lansare |
| Percepție de pay-to-win | Medie | PvP neutru ca putere |
| Costuri de servere | Mică | Mai multe meciuri pe proces, scalare cu venitul |
| Performanță pe J4+ | Medie | Profiluri Low/High, măsurare din Faza 0 |
| Trișori | Medie | Server autoritar, portofel pe server |
| Politici Play (target API, 16 KB, testare, DSA) | Medie | Verificare la Faza 0 și anual |
| Disponibilitatea proprietarului pentru teste | Medie | Telefon conectat prin USB, laborator de simulare, testeri pe Discord |

---

## 26. Primii pași (Faza 0)

1. `git init`, commit cu starea actuală, tag `arhiva-piatra-si-apele-v0.7`, mutarea codului vechi în `_legacy/`, curățarea `.tools/`.
2. Instalarea `gh` și conectarea la un repo privat (după ce proprietarul creează contul GitHub).
3. Structura nouă (§19.2) și setările pixel-perfect: viewport de ~216–240 px cu scalare întreagă, interfața la rezoluție nativă.
4. **Pixel Forge v1:** paletă, plăci cu autotile, Knight modular cu idle și alergare, import automat în Godot.
5. Input touch: joystick plutitor, butoane fixe, proprietarul fiecărei atingeri, mod de test pe PC.
6. Lume pe chunk-uri, săpat și plasat din bară, plasare prin glisare, integritate v1 cu bucăți care cad.
7. CI (teste + APK). Verificarea target API-ului, a paginilor de 16 KB și a pluginurilor Android cu Godot 4.7.
8. Primul APK pe J4+ și o scurtă notă despre ce s-a verificat.
