# Joc medieval pentru Android — cercetare și direcții propuse

Data documentului: 31 octombrie 2026.

Stare: cercetare inițială păstrată ca referință. Utilizatorul a ales B — Piatra și Apele, pixel art original și Samsung Galaxy J4+ pentru primul test. Planul curent este [PLAN_DEZVOLTARE_PIATRA_SI_APELE.md](PLAN_DEZVOLTARE_PIATRA_SI_APELE.md). Numele rămân de lucru.

## Intenția proiectului

Un joc propriu de acțiune 2D laterală, construcție și distrugere, conceput pentru Android în orientare orizontală. Prima versiune funcționează offline, pe un singur telefon, cu o minicampanie care introduce mecanicile prin joc. Multiplayerul urmează după validarea experienței locale.

Identitatea jocului trebuie să vină din obiective, mecanica principală, personaje, stil vizual, sunet și interfață. Grafica, hărțile, textele și codul vor fi create pentru proiect sau alese din resurse cu licență potrivită.

## Ce rezultă din cercetare

King Arthur’s Gold combină fortificații construite liber, medii destructibile și lupte medievale. Constructorul, cavalerul și arcașul oferă roluri complementare. Pentru proiectul nostru, ideea utilă este că jucătorul poate transforma terenul pentru a rezolva un conflict. [Prezentarea oficială KAG](https://kag2d.com/en/), [clasele din wiki-ul oficial](https://wiki.kag2d.com/wiki/Classes).

Pe Android trebuie verificate ritmul cadrelor, răspunsul comenzilor și comportamentul după încălzirea dispozitivului. Documentația Android explică efectele încălzirii și necesitatea măsurării performanței. În proiect, acestea devin criterii de acceptare pe telefoane reale. [Optimizarea jocurilor Android](https://developer.android.com/games/optimize).

Recomandările Android folosesc minimum 48 × 48 dp ca reper pentru suprafețele interactive din interfețe. Pentru comenzile principale ale jocului vom testa zone mai generoase și spațiere suficientă. [Accesibilitate Android](https://developer.android.com/guide/topics/ui/accessibility/views/apps-views).

Conceptele de mai jos sunt propuneri de design, nu concluzii ale surselor și nici afirmații că mecanicile lor nu au mai apărut în alte jocuri.

## A. Farurile de Frontieră — recomandarea inițială, înainte de alegere

**Fantezia jucătorului:** ești un apărător al ținutului și trebuie să transmiți avertizarea de la un sat izolat până la cetate.

**Mecanica principală:** construiești, repari și protejezi un lanț de turnuri de semnalizare. Turnurile trebuie să se poată vedea și să fie în raza semnalului. Un turn înalt poate acoperi o distanță mare, dar este vulnerabil; mai multe turnuri joase consumă materiale și creează o rută alternativă.

Regulile exacte de vizibilitate se vor valida în prototip. Interfața va arăta legăturile posibile înainte de plasare, astfel încât jucătorul să înțeleagă de ce funcționează o construcție.

**Bucla unei misiuni:** explorezi un sector mic → recuperezi materiale → construiești legăturile → respingi un atac → repari sau schimbi traseul → transmiți semnalul final. Ținta inițială de design este o misiune de aproximativ 6–8 minute, ajustată după testare.

**Exemplu de alegere tactică:** repari turnul de pe stâncă, expus arcașilor, sau construiești două turnuri în vale și aperi podul dintre ele. Dacă un suport este distrus, poți reconstrui sau muta traseul semnalului.

**Prima experiență offline:** un personaj versatil cu unealtă și armă simplă. Schimbarea echipamentului se introduce progresiv. Rolurile specializate se decid după ce comenzile de bază sunt confortabile.

**Pentru mai târziu:** cooperare pentru menținerea rețelei; ulterior, confruntare între două echipe cu obiective de sabotaj și restaurare. Regulile competitive se vor proiecta separat, după primele teste de rețea.

**Risc principal:** apărarea mai multor puncte poate deveni obositoare pentru un singur jucător. Începem cu două legături active, o hartă compactă și avertizări clare. Victoria cere menținerea semnalului pentru o perioadă limitată, nu patrulare fără sfârșit.

## B. Piatra și Apele

**Fantezia jucătorului:** câștigi asedii prin construcție, săpături și folosirea inteligentă a mediului.

**Mecanica principală:** rezervoarele și porțile de apă schimbă accesul la fortificații. Poți goli un șanț ca să deschizi un tunel sau umple o zonă pentru a închide o rută de atac. Construcția și lupta susțin aceste alegeri.

**Bucla:** observi fortul → alegi o abordare → sapi sau construiești → acționezi porțile → folosești ruta nouă → ocupi obiectivul.

**Tutorial exemplu:** repari un podeț, închizi alimentarea unui bazin și descoperi intrarea unei mine. Mai târziu trebuie să aperi mecanismul porții.

**Adaptare mobilă:** construcție pe grilă, previzualizare clară a nivelului apei și o acțiune contextuală lângă fiecare mecanism.

**Limitarea primei versiuni:** apă reprezentată prin bazine cu niveluri discrete și conexiuni definite. Simularea liberă a lichidelor, peste tot în teren, ar fi un proiect tehnic mult mai mare.

**Risc principal:** apa și modificarea terenului pot produce multe situații greu de explicat, testat și sincronizat. Recomand această direcție dacă prioritatea este ingineria și rezolvarea de probleme.

## C. Bastionul Călător

**Fantezia jucătorului:** protejezi o caravană care transportă oameni și un atelier mobil printr-un ținut ostil.

**Mecanica principală:** îți modifici apărarea între segmentele călătoriei. Materialele sunt limitate, iar traseul ales schimbă pericolele și oportunitățile de aprovizionare.

**Bucla:** alegi segmentul → pregătești apărarea → însoțești caravana → respingi ambuscada → recuperezi materiale → repari și continui.

**Tutorial exemplu:** montezi o baricadă, repari un pod și aperi prima oprire. O alegere ulterioară te pune între o scurtătură expusă și un drum mai lung cu resurse.

**Adaptare mobilă:** puncte mari de montaj pe caravană, cu piese alese dintr-o bară scurtă; construcția liberă se poate păstra în zonele de oprire.

**Limitarea primei versiuni:** caravana urmează trasee definite și folosește module de apărare. Un vehicul complet liber, construit bloc cu bloc pe teren destructibil, ar extinde considerabil proiectul.

**Risc principal:** mișcarea caravanei, camera, coliziunile și lupta simultană pot încărca ecranul și dezvoltarea. Este direcția potrivită dacă prioritatea este aventura și atașamentul față de baza mobilă.

## Compararea direcțiilor

| Criteriu | A — Farurile | B — Apele | C — Caravana |
| --- | --- | --- | --- |
| Accent | Construcție și luptă tactică | Inginerie și mediu | Aventură și apărare |
| Tutorial offline | Foarte potrivit | Potrivit pentru probleme ghidate | Potrivit pentru o călătorie narativă |
| Complexitate relativă | Moderată | Ridicată | Ridicată |
| Primul multiplayer propus | Co-op pe o hartă compactă | Co-op cu mecanisme limitate | Co-op pentru escortă |
| Motivul alegerii | Cel mai echilibrat început | Alegeri de mediu mai profunde | Bază mobilă memorabilă |

Evaluările sunt judecăți de proiectare, raportate la limitele propuse. Nu reprezintă estimări de cost sau durată.

## Interfață și aspect propuse

- Ecran orizontal, personaj și obstacole ușor de citit pe telefon.
- Joystick în stânga; în dreapta, săritură și acțiunea principală. Apărarea sau abilitatea suplimentară se adaugă numai dacă testele arată că rămân comode.
- Construcția are un mod explicit: alegi piesa, vezi previzualizarea deplasată deasupra degetului și confirmi. Plasarea este limitată de raza personajului și de materiale.
- Bara rapidă începe cu patru opțiuni. Construcția pe celule poate fi completată cu schițe pentru segmente simple de zid și pod.
- Viața și materialele ocupă un colț; obiectivul și avertizările, partea de sus. Centrul rămâne disponibil pentru citirea luptei.
- Poziția și mărimea comenzilor sunt ajustabile; starea unei construcții se arată și prin simboluri, nu numai prin culoare.
- În offline există pauză reală. Orice încetinire folosită pentru învățare va fi explicită și specifică modului local; multiplayerul va avea reguli de timp proprii.

**Aspect ales:** pixel art propriu, desenat la o scară suficient de mare pentru telefon, cu siluete expresive și materiale ușor de recunoscut. Referința generală de aventură 2D menționată de utilizator este Terraria; personajele, asseturile și interfața proiectului vor fi diferite. Aspectul se verifică întâi într-o singură scenă, inclusiv cu interfața activă.

## Motorul și fundația tehnică

Recomandarea provizorie este **Godot stabil + GDScript**. Godot are export Android oficial; documentația stabilă marchează încă suportul C# pentru Android ca experimental. Alegerea finală trebuie confirmată de o scenă exportată și măsurată pe telefonul țintă. [Export Android Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html).

Unity rămâne o alternativă potrivită dacă există deja experiență, cod sau instrumente importante în C#. Are suport Android și input multitouch documentate oficial. Acest document nu presupune că unul dintre motoare garantează singur un rezultat mai performant. [Configurare Android Unity](https://docs.unity.com/en-us/engine/6000.0/manual/platform-specific/android/getting-started/sdksetup), [touch în Unity Input System](https://docs.unity3d.com/Packages/com.unity.inputsystem@1.14/manual/Touch.html).

Pentru teren propun o grilă de date împărțită în zone și actualizarea porțiunilor modificate. Suportul construcțiilor folosește reguli explicite; numărul resturilor fizice active este limitat. TileMapLayer oferă instrumente utile, dar nu rezolvă automat simularea distrugerii sau comportamentul adversarilor. [TileMapLayer Godot](https://docs.godotengine.org/en/stable/classes/class_tilemaplayer.html).

De la început, comenzile, regulile și starea lumii trebuie separate de interfață. Acum, jocul local validează construirea, consumul de materiale și loviturile. Pentru multiplayer propun ca serverul să decidă rezultatele și să transmită modificările lumii. Godot oferă API-uri de rețea și rulare dedicată fără grafică; implementarea regulilor și sincronizării rămâne muncă a proiectului. [Multiplayer Godot](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html), [servere dedicate](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html).

Multiplayerul necesită ulterior lucrări proprii pentru întârziere, sincronizarea terenului, conectare și deconectare. Separarea logicii de la început reduce refacerea codului, fără să elimine această etapă.

## Etape orientative, după alegerea conceptului

| Etapă | Rezultat concret | Condiție de trecere |
| --- | --- | --- |
| 1. Definirea jocului | Concept ales, reguli de bază, schița interfeței și limitele primei versiuni | Putem explica o misiune completă și alegerile jucătorului |
| 2. Prototip Android | Personaj, comenzi touch, teren mic și mecanica principală | APK-ul rulează pe telefon; comenzile sunt comode; distrugerea este măsurată |
| 3. O misiune completă | Obiectiv, adversari, construcție, victorie, înfrângere și reluare | Misiunea este clară și plăcută, inclusiv când jucătorul schimbă terenul |
| 4. Minicampanie offline | Aproximativ 3–5 misiuni scurte, ajutor contextual și salvare locală | Poate fi terminată în modul avion; reluarea și salvarea funcționează |
| 5. Finisare | Artă și sunet coerente, setări, optimizare și remedierea problemelor | Comportament verificat pe dispozitive reprezentative, inclusiv în sesiuni prelungite |
| 6. Multiplayer experimental | Doi jucători, o hartă mică, reguli validate de server | Aceleași schimbări de teren și rezultate pentru ambii jucători, inclusiv cu întârziere simulată |

După etapa 6 putem evalua co-op mai mare și apoi PvP cu echipe mici. Numărul maxim de jucători și infrastructura se aleg după măsurători.

Pentru direcția A, primele lecții pot fi: mișcare și repararea farului; construcția unui pod și transmiterea semnalului; apărarea unui suport și alegerea unei rute alternative. După introducere, o misiune liberă verifică dacă jucătorul poate combina mecanicile fără indicații permanente.

## Criterii de calitate

- Tutorialul introduce o singură idee nouă odată și permite reluarea rapidă.
- Lupta, plasarea și distrugerea au semnale vizuale și sonore clare.
- Adversarii nu rămân blocați fără reacție după distrugerea unui pod sau închiderea unei rute.
- Salvarea păstrează progresul și modificările relevante ale lumii; trimiterea aplicației în fundal este verificată.
- După alegerea telefonului de referință, ținta provizorie este 30 FPS pe Galaxy J4+ și 60 FPS opțional pe dispozitive mai rapide. Sunt obiective de validat, nu rezultate deja demonstrate.
- Testele tehnice se concentrează pe riscuri reale: resurse, suporturi, salvare și schimbarea traseelor adversarilor. Confortul comenzilor se verifică prin joc pe telefon.

Ordinea sarcinilor și livrabilele sunt stabilite în [planul detaliat pentru Piatra și Apele](PLAN_DEZVOLTARE_PIATRA_SI_APELE.md). O estimare calendaristică utilă cere rezultatele primului prototip și timpul disponibil pentru implementare, artă și testare.
