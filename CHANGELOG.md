# Changelog

## 0.7.0 — Gata pentru testeri (25.11.2026)

- **Antrenament ghidat** (butonul TRAINING din meniu, pentru clasa aleasă):
  - lecții comune: mers, săritură, scară, săritura de pe perete;
  - Knight: tăietură pe manechin, lovitură încărcată prin lemn, blocarea săgeților, bombă pe poartă;
  - Archer: tras la țintă, urcat în copac, frânghie pe stâncă, pumnal;
  - Builder: săpat, pod peste groapă, turn din plan, catapultă care sparge un zid.
  - Textele se schimbă după dispozitiv (tastatură sau ecran tactil), iar o săgeată arată ținta. Butonul TRAINING pulsează până îl termini o dată.
- **Raport de test** (butonul REPORT din meniu): versiune, telefon, procesor, placă grafică, ecran, calitate, FPS mediu și cea mai slabă secundă din ultimul meci, meciuri, victorii, de câte ori s-a apăsat PLAY AGAIN și antrenamentele făcute. Testerul face o captură și ți-o trimite.
- **Grafică: HIGH / LOW** în meniul de pauză (LOW: 30 FPS, mai puține particule și vreme).
- Laboratorul măsoară cât de departe ajung purtătorii de steag.
- **Teste:** 2267 de verificări.

## 0.6.1 — Muzică de studio (22.11.2026)

- **Șase piese noi** generate cu ElevenLabs (v2.5) și masterizate de noi: meniu, construcție, bătălie, asediu, victorie, înfrângere. Bucle tăiate pe măsură, nivel egal, frecvențe potrivite pentru difuzorul telefonului.
- **Siege are tema lui**, iar piesele trec lin una în alta.
- Muzica sintetizată prin cod rămâne ca rezervă în proiect (nu intră în APK).
- Personajele căzute se așază pe pantă în loc să pară suspendate.

## 0.6.0 — Lumea vie: păduri, mine, mașini de asediu, animații noi (22.11.2026)

- **Hărți mult mai variate:**
  - cinci biomuri (Greenvale, Emberwood, Frostpeak, Sunscar, Gloomfen), fiecare cu paleta, copacii, vremea și decorul lui;
  - șase forme de relief (dealuri, vale, munți, platou, canion cu arc de piatră, terase) și cinci momente ale zilei;
  - ruine în fundal, mine cu scări, grinzi și torțe, caverne cu cristale.
- **Copaci înalți** (până la 15 blocuri, șase specii):
  - arcașii se urcă pe trunchi și stau pe frunze; ascunși în coroană, dușmanii nu-i văd până nu trag;
  - toate clasele pot tăia copaci; copacul se prăbușește în direcția opusă și lovește ce prinde sub el;
  - lemnul adunat de Knight și Archer ajunge în tezaurul echipei, din care construiesc Builderii.
- **Minereuri și obiecte noi:** cărbune, fier, cristale; zid de fier, țepi de echipă, torțe care luminează cald, butoaie cu pulbere care explodează în lanț.
- **Mașini de asediu:** catapultă, balistă și berbec. Builderul le construiește, orice coechipier le poate lua (R pe PC, butonul cu mâna pe telefon), împinge și folosi. Se pot strica și repara. În Siege, atacatorii pornesc cu o catapultă și un berbec, iar apărătorii cu o balistă.
- **Personaje redesenate** cu un schelet animat: alergare pe 8 cadre, aterizare, cățărare, pregătire și urmare la fiecare lovitură, pelerină și pană care se mișcă, lovit, moarte, ciocan, aruncare, împingerea mașinilor.
- **Impact:** flash alb, pauză scurtă la lovitură, cifre de daune, praf la alergare și aterizare.
- **Grafică:** rocă și pământ cu textură mare, frunziș stufos care se mișcă în vânt, iarbă care se apleacă, vreme (ninsoare, frunze, praf, polen, licurici), păsări, lumină caldă de torțe.
- **Muzică nouă, compusă și sintetizată prin cod:** temă de meniu (vals), dans de construcție, marș de bătălie, fanfare de victorie și înfrângere. Instrumente: lăută, fluier, vioară, violoncel, corn, cor, tobe de război, cu ecou de sală.
- **Interfață:** bara de unelte are două pagini, arată numele și prețul obiectului ales, iar resursele noi apar în HUD.
- **Boții** taie copaci, urcă în copaci ca lunetiști, construiesc, împing și trag cu mașinile și le distrug pe ale inamicului.
- **Performanță:** exploziile calculează structura o singură dată (Siege: de la 1,37 la 0,6 ms pe pas), terenul se încarcă de 4 ori mai repede.
- **Teste:** 2091 de verificări.

## 0.5.0 — Interfață și grafică noi (20.11.2026)

- **Kit de interfață desenat în Pixel Forge:**
  - rame și butoane cu relief, cu stările normal, evidențiat, selectat și apăsat;
  - un font mare 5x7 pentru titluri, butoane și anunțuri;
  - logo KEEPFALL auriu, în relief.
- **Meniul nou:**
  - alegi clasa și modul (fiecare mod are o descriere scurtă), apoi apeși butonul mare PLAY;
  - jocul ține minte ultima clasă, ultimul mod și nivelul boților;
  - profilul și misiunile zilnice stau într-o ramă, cu bare de progres.
- **Ecranele de pauză, ajutor și rezultate** au ramă și titluri mari. La final, cel mai bun jucător primește o coroană.
- **HUD:**
  - scorul și cronometrul au plăcuțele lor, deci nu se mai pierd peste nori;
  - inimile și resursele au fundal;
  - anunțurile apar pe o bandă, iar kill feed-ul pe plăcuțe;
  - în Siege, starea Tronului se vede ca o bară.
- **Fundal nou:**
  - cer în degrade fin, cu soare;
  - nori pe două straturi, care se mișcă încet;
  - două lanțuri de munți și o pădure în depărtare, cu un castel.
- **Decorațiuni pe sol:** iarbă, flori, ciuperci și pietricele; în Frostpeak, smocuri de zăpadă și cristale de gheață. Dispar când sapi sau construiești peste ele.
- **Tranziție de la negru** la fiecare schimbare de ecran. Butoanele tactile au un aspect nou.
- **Teste:** 1752 de verificări. Cele noi confirmă că butoanele din meniu încap și nu se suprapun pe cinci formate de ecran.

## 0.4.0 — Modurile Siege și Duel (20.11.2026)

- **Siege:**
  - Echipa ta atacă un castel albastru gata construit (turn-poartă, poartă de piatră, zid) și trebuie să-i distrugă **Tronul**.
  - Tronul cedează la bombe, la târnăcop și la lovituri încărcate de sabie.
  - Atacatorii au 18 reapariții în comun. Apărătorii au 2 minute de construcție și câștigă dacă rezistă până expiră timpul.
- **Duel 1v1:**
  - Doi Knight într-o arenă mică, cel mai bun din 3 runde de câte 60 s (la expirarea timpului câștigă cine are mai multă viață).
  - Un meci durează cam 2 minute.
- **Meniul** are acum CONQUEST, SIEGE și DUEL 1V1.
- **Teste:** 947 de verificări, inclusiv regulile noilor moduri.

**De știut:** între boți, apărătorii câștigă de obicei Siege (5 meciuri din 6), chiar dacă atacatorii strică mult din tron. Un jucător atacă mai eficient decât un bot.

## 0.3.3 — Impact și clipuri (20.11.2026)

- **Impactul luptei:**
  - arcuri vizibile la fiecare lovitură de sabie, rotire și pumnal;
  - scântei la lovituri și blocări, nori de praf la prăbușiri și explozii;
  - margini roșii pe ecran când ești lovit și un puls când ai viață puțină.
- **Textul se desenează de 2,5 ori mai ieftin** (contur pregătit în atlas), pentru FPS mai bun pe telefoanele slabe.
- **Clipuri pentru prezentare:** cameră fixă pe un punct al hărții și zoom (`tools\make_clip.cmd`). Primul clip cu un asediu și o prăbușire de turn e în `builds/keepfall_clip.mp4`.

## 0.3.2 — Frostpeak și gamepad (20.11.2026)

- **Al doilea bioam, Frostpeak:** zăpadă, pini cu brumă și cer rece. Seed-ul hărții alege între Greenvale și Frostpeak.
- **Gamepad Bluetooth:** stick pentru mișcare, stickul drept pentru ochire, A săritură, X atac, B scut, Y abilitatea specială, LB/RB schimbă unealta.

## 0.3.1 — Performanță pentru telefoane slabe (20.11.2026)

- **Galaxy J4+ măsurat la 22 FPS.** Am refăcut ce costa cel mai mult:
  - **Simularea rulează la 30 de pași pe secundă** (cum prevede planul), iar afișarea interpolează mișcarea, ca să rămână lină.
  - **Fizica nouă (integrare exactă)** păstrează înălțimea săriturilor și traiectoria săgeților identice.
  - **Boții** își caută drumul în bucăți mici, câte una pe tick. Cel mai lent pas al lor a scăzut de la 28 la 7 ms pe PC, iar media simulării de la 0,76 la 0,51 ms pe pas.
  - **Telefoanele care trec sub 45 FPS** în primele secunde de meci se fixează automat la 30 FPS stabili, cu mai puține particule. Setarea rămâne salvată.
- **Faza 2:**
  - săgeți la marginea ecranului către steagurile care nu se văd, cu distanța în blocuri;
  - personajele învinse cad și dispar;
  - ecranul HOW TO PLAY;
  - modul LEFT-HANDED (din pauză);
  - înregistrare de clipuri (`tools\make_clip.cmd`, primul clip e în `builds/keepfall_clip.mp4`).

## 0.3.0 — Multiplayer local, sunet și progresie (20.11.2026)

- **Multiplayer în rețeaua locală (Faza 1b), fără servere și fără cost:**
  - **HOST LAN:** pornește un meci la care prietenii de pe același Wi-Fi intră cu **JOIN LAN** (găsit automat) sau cu **JOIN IP** (adresă scrisă). Fiecare preia locul unui bot, iar la plecare botul revine.
  - **Gazda e autoritară.** Clienții trimit intenții redundante, primesc stări de 30 de ori pe secundă și își prezic mișcarea proprie.
  - **Server dedicat:** `Server.cmd` rulează fără ecran meciuri continue de boți, la care se poate intra și de pe internet (cu portul UDP 24750 deschis în router).
- **Sunet desenat prin cod (Sound Forge):** 27 de efecte (sabie, scut, arc, săgeți, bombe, săpat pe materiale, construcție, prăbușiri, steaguri, corn de război, interfață) și două teme muzicale în buclă (meniu și luptă), compuse și sintetizate în Python. Butonul SOUND pornește sau oprește sunetul.
- **Progresie offline:**
  - nivel și XP, titluri deblocate pe niveluri (RECRUIT → LEGEND OF THE KEEP) și măiestrie pe clase;
  - 3 misiuni zilnice, aceleași pentru toți în aceeași zi;
  - recompensele apar detaliat la finalul meciului;
  - toate se salvează pe telefon.
- **Sfaturi pentru primele meciuri**, câte unul o singură dată: cum încarci lovitura, cum tragi cu arcul, cum ridici un plan, cum duci steagul.
- **Meniul** se adaptează la ecrane mai joase.
- **Teste:** 904 verificări în 12 suite (inclusiv protocolul de rețea și profilul).

**De știut:** multiplayerul a fost verificat cu două procese pe același PC și cu serverul dedicat. Între telefoane reale (Wi-Fi, broadcast) încă nu e testat. Sunetul n-a fost ascultat de un om: cerem părerea la primul test.

## 0.2.0 — Faza 1: „Jucăria” (20.11.2026)

- **Conquest 3v3 offline contra boților:** hartă simetrică generată din seed (160×64), faza de construcție de 90 s cu barieră la mijloc, apoi război de 6,5 min. Câștigă cine aduce de 3 ori steagul inamic acasă; la egalitate decid eliminările.
- **Trei clase.**
  - **Knight:** 5 inimi. Sabia are lovitură rapidă, încărcată sau rotire. Scutul blochează din față. Are o bombă și Shield Rush.
  - **Archer:** 3 inimi. Arcul are 3 trepte de încărcare, ochire automată la atingere scurtă și glisare pentru ochire manuală, cu traiectoria afișată. Are pumnal și Rope Arrow.
  - **Builder:** 3 inimi. Construiește și sapă, repară cu ciocanul și are Scaffold.
- **Construcție nouă:** uși de echipă (solide doar pentru inamici) și planuri ridicate bloc cu bloc: turn, poartă, zid jos. Fantoma planului cade singură pe sol.
- **Mișcare:** săritura de pe perete urcă 3 blocuri, dar nu 4.
- **Boți:**
  - Navigare A* pe grilă: mers, salt, cădere, scări, platforme, spargerea construcțiilor inamice.
  - Atacă în valuri, își escortează Knight-ul și ridică scutul la săgeți.
  - Builder-ii își ridică singuri castelul.
  - Trei dificultăți: Easy, Normal, Hard.
- **Laborator de simulare** (`Lab.cmd`): meciuri bot contra bot în masă, cu rezultate, steaguri luate, matricea eliminărilor pe clase, boți blocați și costul pe tick.
- **Artă nouă din Pixel Forge:** Knight, Archer, arcul rotit spre țintă, uși, frânghie, schelă, piatra steagului, steaguri care flutură, corturi, săgeți, bombe, inimi și iconițe.
- **Interfață:**
  - Meniu principal peste un meci real de boți, alegerea clasei la reapariție, pauză cu „STUCK? RESPAWN” și ecran final cu MVP.
  - HUD cu inimi, scor, cronometru, jurnal de eliminări și anunțuri.
  - Butoane touch pentru scut sau pumnal și pentru abilitatea specială, cu cooldown vizibil.
- **Teste:** 800 de verificări în 10 suite. Simularea merge de ~35 de ori mai repede decât timpul real, cu 6 boți.

**De știut:** în laborator, între boți, steagul e luat des, dar rar adus acasă (purtătorul moare pe drum). Arcașul e cea mai puternică clasă între boți (K/D ~3,5). Le reglăm după testele cu oameni. Neverificat: performanța pe J4+ și cât de distractiv e pentru oameni (poarta fazei).

## 0.1.0 — Faza 0: fundația (20.11.2026)

- Pivot de la „Piatra și Apele” la **Keepfall**. Prototipul v0.7 e arhivat (`_legacy/`, tag `arhiva-piatra-si-apele-v0.7`).
- **Pixel Forge:** toată arta e desenată prin cod (plăci de 8×8 cu autotile, Builder modular cu 15 cadre în două culori de echipă, UI, fundaluri parallax, iconița aplicației).
- **Simulare separată de grafică** (`game/sim/`): grilă de blocuri, generare deterministă din seed, mișcare pe grilă, integritate structurală cu bucăți care cad, reguli de construcție și săpat, copaci care cad.
- **Grafică:** randare pixel-perfect cu scalare întreagă, autotile, lumină în subteran cu actualizare locală, particule, tremur de cameră.
- **Controale:** touch cu proprietar unic pe fiecare deget (joystick plutitor, săritură, acțiune, bară, țintă pe hartă cu linie de construcție), tastatură și mouse pe PC.
- **Teste:** 584 de verificări în 6 suite, descoperite automat.
- **Android:** APK 57,7 MB, target API 36, minim Android 7.0, aliniere la paginile de 16 KB verificată, rulat pe emulator Android 16 la 60 FPS, cu săpat și construcție prin touch.

**Neverificat încă:** performanța pe Galaxy J4+, CI pe GitHub (lipsește contul), compatibilitatea pluginurilor de plată și reclame. Pe emulator, prima pornire imediat după boot a fost întreruptă de o recreare a activității Android. A doua pornire a mers. De verificat pe telefon.
