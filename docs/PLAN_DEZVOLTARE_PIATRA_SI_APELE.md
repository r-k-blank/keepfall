# Piatra și Apele — plan de dezvoltare

Progres: prototipul v0.6 adaugă câte 12 cadre dedicate alergării arcașului și constructorului, cu picioare alternate, trunchi aliniat și brațe libere. Ritmul urmărește deplasarea reală; un zid sau mișcarea în aer nu consumă cadre de alergare. Animațiile spadasinului și cele cu arma ținută rămân cele din 0.5. Platformele permit coborâre controlată cu S/↓ sau JOS pe telefon, iar scările permit și coborâre prin atingere ținută. Turnurile din blocuri, cele trei clase, apa, construirea și salvarea rămân integrate. Vezi [actualizarea 0.6 și clipul](ALERGARE_V06.md). Etapele de mai jos rămân ținta dezvoltării; testarea pe Galaxy J4+ nu este încă efectuată.

Actualizat: 1 noiembrie 2026.

Direcție aleasă de utilizator: B — Piatra și Apele. Aspect ales: pixel art original, creat pentru proiect, cu personaje lizibile pe telefon. Telefonul inițial de test: Samsung Galaxy J4+. Prima versiune este single-player, complet offline; multiplayerul urmează după aceasta.

Acesta este planul de implementare. Dezvoltarea prototipului Godot a început: interfața, datele lumii, generarea din seed și simularea hidraulică sunt construite separat și apoi integrate. Funcționalitățile și rezultatele verificărilor sunt raportate după validare; existența codului nu înseamnă că un APK a fost deja verificat pe Galaxy J4+.

## 1. Jocul pe care îl construim

Un joc de acțiune și inginerie medievală, 2D lateral, în care dirijezi apa pentru a deschide drumuri, apoi construiești, sapi și lupți ca să cucerești un avanpost.

Lumea: o vale cu cetăți de calcar, mori, canale vechi și bresle care controlează stăvilarele. Personajul este un meșter-apărător care recuperează trecătorile și mecanismele văii. Povestea apare prin mediul de joc și replici scurte, fără introduceri lungi.

**Promisiunea principală:** aceeași problemă poate avea o rezolvare prin luptă și construcție sau prin schimbarea traseului apei și folosirea terenului.

**Bucla:** observi locul → identifici ce controlează apa → aduni materiale → alegi o rută → modifici apa și terenul → depășești apărarea → recuperezi mecanismul sau avanpostul.

Calitatea se sprijină pe patru lucruri:

1. Apa are un efect concret asupra traseelor și mecanismelor.
2. Orice acțiune importantă este comodă cu două degete.
3. Construcția și distrugerea sunt lizibile și previzibile.
4. Fiecare misiune oferă alegeri într-un spațiu compact.

Numele și detaliile narative rămân de lucru. KAG și Terraria sunt referințe generale pentru libertatea de acțiune și aventura într-o lume 2D; asseturile, hărțile, personajele și interfața vor fi proprii.

## 2. Limitele primei versiuni

Primul APK jucabil conține **o misiune completă**, nu întreaga campanie. După testarea ei, versiunea offline se extinde la patru misiuni și o a cincea misiune finală, dacă primele sunt deja bine finisate.

| Sistem | Conținut inițial |
| --- | --- |
| Personaje | Constructor, spadasin și arcaș; rolul se schimbă din HUD sau cu Tab în prototipul solo |
| Construcție | Bloc de lemn, platformă, scară și baricadă; reparare și demontare |
| Resurse | Lemn și piatră; stocuri mici și costuri vizibile |
| Teren | Pământ săpabil, piatră obișnuită, lemn și fundații hidraulice distincte |
| Lume din seed | Hartă finită, cu variație procedurală controlată în jurul unei structuri de misiune proiectate |
| Apă | Bazine definite în hartă, vane deschis/închis, sursă și evacuare |
| Mecanisme | Poartă acționată de roată și platformă cu flotor |
| Adversari | Spadasin care anunță atacul, arcaș cu linie de vedere și constructor cu provizii proprii limitate |
| Salvare | Progresul campaniei, checkpointul misiunii și setările |
| Replay | Traseu alternativ și provocare opțională de eficiență a materialelor |

Înotul, presiunea și pompele, apa care invadează orice tunel, incendiile, lumile infinite generate liber și economia de sat rămân în afara acestei versiuni. Cele trei clase cerute sunt incluse în prototipul 0.3. Generarea procedurală controlată este inclusă: seed-ul schimbă relieful, resursele și decorul, iar geometria mecanismelor și drumul critic sunt protejate. Un sistem general care inventează dinamic misiuni noi rămâne o etapă ulterioară.

### Cele trei clase și comenzile lor

| Clasă | Acțiune principală | Acțiune secundară | Rol în trecerea misiunii |
| --- | --- | --- | --- |
| Constructor | Ciocan, construire sau săpare după modul ales | Repară piesa selectată, consumând lemn | Pregătește scări, podețe și rute prin teren |
| Spadasin | Sabie cu pregătire, impact și recuperare | Scut frontal, consum de rezistență la impact și mers încetinit | Deschide drumul prin apărarea avanpostului |
| Arcaș | Ține, țintește și eliberează; încărcarea crește viteza și puterea săgeții | Țintire prin glisarea degetului de atac sau cursor | Atacă de la distanță; muniția se completează din lăzi |

În prima probă solo, schimbarea rolului este liberă și păstrează viața, proviziile și lumea. Toate clasele pot folosi vanele și colecta lăzile. Numai constructorul modifică terenul cu uneltele. Celelalte clase pot distruge piese de lemn prin luptă. Pentru multiplayer vom evalua schimbarea clasei la un avanpost; această restricție nu este implementată acum.

Interfața afișează uneltele de construcție numai constructorului, scutul și rezistența spadasinului, respectiv încărcarea și muniția arcașului. Joystickul, săritura și interacțiunea contextuală păstrează aceleași poziții. Anularea unei atingeri, pauza și schimbarea clasei anulează arcul fără să consume o săgeată.

Generatorul v3 din prototipul 0.4 are o rută peste creastă și una prin galeria uscată cu provizii. Validarea ține cont de corp, salt și urcarea scărilor. Forturile folosesc celule reale de piatră, lemn, platformă și scară, cu fundații și încăperi; fundalul discret al camerelor nu are coliziune. Constructorul advers ridică cel mult două baricade din 18 lemn propriu. Capturarea cere două secunde lângă obiectiv, fără apărători în apropiere. Salvările vechi păstrează terenul lor; generarea unei lumi noi folosește turnurile actualizate.

Săparea are rază de 40 pixeli ai lumii (2½ blocuri), distinctă de raza de construire. Blocul țintă trebuie să fie expus; nu se poate săpa prin alt bloc. Previzualizarea și confirmarea folosesc aceeași validare. Scara conectează șinele vertical între celule, baricada leagă armăturile între vecini. Lângă o scară, SARI devine URCĂ și se ține apăsat; PC-ul permite și coborâre cu S/săgeata jos.

În mers, spadasinul și arcașul folosesc cicluri de câte opt cadre desenate pentru corpul întreg. Rânduri separate acoperă alergarea, apărarea/ochirea și mersul înapoi cu fața spre țintă. La lovitura în deplasare, trunchiul de atac se suprapune peste picioarele desenate în cadre; rotația procedurală a coapselor și gambelor a fost înlocuită. Arcul întreg urmează înclinarea trunchiului. În timpul loviturii cu sabia, scutul lasă o fereastră de expunere și revine după recuperare dacă este încă ținut.

Platformele de lemn permit trecerea în sus prin salt și în jos printr-o comandă deliberată. S/↓ pe PC sau JOS pe telefon ignoră numai nivelul de sprijin curent; platformele de dedesubt și terenul solid păstrează coliziunea. Pe scară, JOS se ține apăsat pentru coborâre. Poarta și flotorul hidraulic își păstrează regulile proprii de coliziune.

## 3. Reguli hidraulice clare

### Ce poate modifica jucătorul

Apa circulă în bazine și canale cu fundații de piatră ranforsată. Aceste fundații nu se sparg și au o textură proprie: blocuri mari, margini metalice și racorduri vizibile. Pământul și construcțiile obișnuite din jur sunt destructibile.

Jucătorul schimbă alimentarea prin vane și, după tutorial, poate monta un jgheab într-un racord marcat. Construcția defensivă este liberă pe grilă, în raza personajului; conectarea apei respectă racordurile existente.

O gaură săpată într-un zid obișnuit nu creează automat un nou bazin. Această limită este vizibilă în materiale și introdusă prin prima lecție de construcție.

### Cum funcționează apa

- Fiecare bazin păstrează un volum întreg, o capacitate și o înălțime calculată a suprafeței. Indicatorul folosește câteva trepte ușor de citit.
- Vanele au două stări. O conexiune permite curgerea numai conform diferenței de nivel și geometriei definite în hartă; apa nu urcă fără mecanism dedicat.
- Cantitatea transferată este limitată de debit, apa disponibilă și spațiul liber la destinație. Numai sursele și evacuările declarate pot crea sau elimina apă.
- O roată se mișcă atunci când primește debit prin conexiunea sa. O platformă cu flotor urmărește nivelul bazinului și are limite de cursă clare.
- În prima misiune, poarta acționată de roată se fixează cu un zăvor după alimentarea suficientă și rămâne deschisă până la resetarea misiunii. Platforma cu flotor urmărește nivelul, iar comanda de recuperare este accesibilă de pe ambele maluri. Jucătorul nu poate rămâne captiv după mutarea alimentării.
- Simularea actualizează volumele la aproximativ 5 Hz; animația suprafeței și a jeturilor este separată. Frecvența exactă se confirmă în prototip.
- Un izvor reumple lent rezervorul principal. Vanele importante sunt reversibile, iar porțile de acces au o cale de recuperare. Risipirea apei poate costa timp, fără blocarea definitivă a misiunii.

În prima misiune, apa este în canale protejate sau sub traseele personajului. O zonă drenată poate deveni traversabilă în misiunile ulterioare. Apa adâncă este tratată inițial ca pericol de mediu cu revenire la checkpoint, fără sistem separat de înot; această interacțiune se introduce numai după validarea bazinelor și a comenzilor.

### Cum înțelege jucătorul rezultatul

Lângă vana selectată apar sensul curgerii și mecanismul alimentat. Un simbol indică un bazin plin sau o conexiune închisă. Confirmarea acțiunii vine prin mișcarea vanei, sunetul apei și schimbarea mecanismului. Culorile sunt completate de forme și pictograme.

Nu afișăm o predicție completă a lumii în prima versiune. Evidențiem legătura imediată, ca jucătorul să învețe regula și să poată deduce restul.

## 4. Prima misiune: Poarta Morii

**Obiectiv:** recuperezi roata de comandă a avanpostului și redeschizi drumul satului.

Țintă de design: 6–8 minute la prima parcurgere, cu checkpoint înainte de alegerea traseului. Durata se ajustează după observarea jucătorilor.

1. **Mișcare:** parcurgi două platforme joase și o săritură sigură. Indiciile dispar după executarea acțiunii.
2. **Prima vană:** deschizi alimentarea unei roți mici; vezi cum se ridică o poartă. Nu există adversari în acest exercițiu.
3. **Construire:** repari un segment de podeț cu materiale aflate lângă el. Previzualizarea arată costul și suportul.
4. **Alegere:** descoperi o ramificație a canalului. Poți alimenta poarta principală sau platforma laterală.
5. **Rezolvare:** ajungi la mecanismul avanpostului prin traseul ales și îl recuperezi. Finalul arată pe scurt ce ai deschis și ce resurse ai folosit.

**Traseul direct:** alimentezi roata mare, deschizi poarta și folosești construcțiile și cele trei clase pentru a depăși apărarea avanpostului.

**Traseul meșterului:** alimentezi bazinul cu flotor, urci pe platformă, sapi printr-un mal uscat și construiești un podeț scurt peste zona păzită.

Ambele soluții folosesc apa și modificarea locului. Jocul prezintă mediul și conexiunile; nu cere alegerea unui traseu într-un meniu. Revenirea la checkpoint reface integral starea salvată a lumii și a resurselor.

## 5. Minicampania offline

| Misiune | Ideea nouă | Situație memorabilă |
| --- | --- | --- |
| 1. Poarta Morii | Vane, nivel, construcție simplă | Aceeași sursă deschide poarta sau ridică ruta laterală |
| 2. Podul Rupt | Flotor și refolosirea apei | Folosești apa pentru traversare, apoi o redirecționezi spre următorul mecanism |
| 3. Drumul de sub Zid | Săpături și suporturi | Deschizi o rută uscată și alegi între demolarea unei apărări de lemn și ocolirea ei |
| 4. Două Porți, un Izvor | Prioritizarea alimentării | Pregătești accesul, apoi muți debitul pentru apărarea poziției |
| 5. Asediul Digului | Combinarea mecanicilor | Pregătești terenul și pornești atacul când ești gata; două faze cu checkpoint |

Ținta este aproximativ 25–40 de minute de conținut pentru prima campanie, fără repetări. Misiunile 4 și 5 pot fi scurtate sau amânate dacă rafinarea primelor trei este mai valoroasă.

Tutorialul învață o regulă nouă într-o zonă sigură, apoi o pune într-o situație cu alegere. Ajutorul reapare după dificultăți repetate și poate fi dezactivat. Nu condiționăm progresul de un cronometru în lecțiile inițiale.

### Lumi single-player din seed

Generarea pornește de la **un șablon de misiune cu reguli**, apoi introduce variație. Seed-ul permite rejucarea și distribuirea aceleiași lumi. Lumea este finită și are limite explicite, potrivite telefonului de referință.

Ordinea generatorului:

1. Normalizează textul seed-ului și îl combină cu versiunea generatorului și identificatorul șablonului.
2. Așază punctul de pornire, obiectivul, drumul critic și structura hidraulică proiectată.
3. Rezervă carcasele bazinelor, mecanismele, spațiile pentru interacțiune și zonele sigure ale lecțiilor.
4. Variază terenul săpabil, cavitățile secundare, resursele și decorul în zonele permise.
5. Verifică punctele critice, accesul la comenzi, resursele obligatorii și existența unei soluții.
6. Repară numai zonele nevalide prin reguli determinate. Dacă șablonul tot nu trece verificarea, folosește varianta sa sigură și înregistrează motivul, fără regenerări nelimitate.

**Reproductibilitate:** salvarea reține seed-ul normalizat, `generator_version` și `template_id`. Folosim un hash și un generator pseudoaleator propriu, cu operații întregi definite, în loc să presupunem că implementarea internă a motorului va rămâne identică între versiuni. Schimbarea algoritmului cere o nouă versiune; o salvare existentă păstrează și starea efectivă a lumii, nu este recreată orbește cu ultimul generator.

**Fluxuri separate:** configurația finală va folosi fluxuri distincte pentru teren, resurse, decor și selecția obiectivelor. Adăugarea unei flori nu trebuie să mute o resursă obligatorie sau să schimbe misiunea. În generatorul v1 al prototipului, variația terenului și a resurselor este într-un flux, iar decorul într-altul; șablonul hidraulic și obiectivele de bază sunt fixe. Separarea resurselor și selecția de obiective apar când există suficiente șabloane validate.

**Limita curentă:** prototipul în dezvoltare variază o hartă de 144 × 48 de celule în jurul unor ancore fixe pentru poartă, vane și avanpost. Seed-uri diferite oferă variație de explorare și materiale în aceeași structură de misiune. Nu prezentăm acest pas drept lumi infinite sau un generator general de campanii.

### Obiective și reguli de compunere a misiunilor

Fiecare obiectiv are un identificator stabil, tip, parametri, condiții de activare și o condiție verificabilă de finalizare. Misiunea păstrează un graf al dependențelor: de exemplu, acces la vană → alimentarea unui mecanism → deschiderea unei rute → atingerea avanpostului. Construcția unei piese poate fi un obiectiv opțional, fără să blocheze o rezolvare validă prin alt traseu.

| Tip de obiectiv | Condiții înainte de activare | Condiție de finalizare |
| --- | --- | --- |
| Ajungi la un punct | Punctul este accesibil și are loc pentru personaj | Personajul intră în zona indicată |
| Alimentezi un mecanism | Există o sursă, o comandă accesibilă și o conexiune funcțională | Debitul sau nivelul cerut este atins |
| Construiești o trecere | Există suporturi și materiale suficiente înainte de obstacol | Construcția creează accesul cerut |
| Recuperezi o piesă | Piesa este plasată într-o zonă accesibilă prin cel puțin o soluție | Interacțiunea confirmă recuperarea |
| Aperi o poziție | Există spațiu de pregătire și o rută de retragere | Condiția de apărare definită de misiune este îndeplinită |

Primele două tipuri și un obiectiv opțional de construire formează structura inițială a prototipului. Recuperarea obiectelor și apărarea cu valuri sunt extensii ale sistemului, după integrarea mecanicilor necesare.

Într-o versiune cu misiuni compuse, generatorul selectează numai reguli ale căror condiții sunt satisfăcute. Nu așază materialul obligatoriu dincolo de poarta pentru care este necesar acel material și nu cere o abilitate încă neînvățată. Pentru fiecare drum critic se rezervă un buget minim de materiale, o marjă pentru greșeli și acces la mecanismul de recuperare. Verificarea geometriei singure nu demonstrează că un puzzle poate fi rezolvat; trebuie verificate și stările mecanismelor și dependențele obiectivelor.

La început, aceste verificări se aplică unei structuri cunoscute, iar testele parcurg multe seed-uri. Extinderea la alte șabloane cere teste de acces, resurse și recuperare pentru fiecare regulă nouă. Salvarea reține obiectivele active/finalizate și identificatorii lor, astfel încât încărcarea să nu ofere recompense repetate.

## 6. Luptă, construcție și interfață

### Controlul personajului

Joystick în stânga; atac și săritură în dreapta. Atacul urmează direcția privirii și arată clar raza. Apărarea cu scut se testează ca îmbunătățire ulterioară a aceleiași misiuni; o păstrăm doar dacă nu aglomerează comenzile.

Unealta acționează asupra țintei marcate în modul de lucru. Un buton contextual apare lângă vane și mecanisme. Prioritatea țintei este vizibilă înainte de apăsare, astfel încât acțiunea să nu lovească accidental un mecanism.

Spadasinul anunță lovitura prin animație și are o pauză de recuperare. Arcașul păzește un punct, se retrage de la apropiere și trage numai când vede ținta; zidurile opresc săgețile. Constructorul advers repară lemnul deteriorat sau ridică baricade din provizii proprii finite. Puterea adversarilor se reglează astfel încât construcția unei bariere sau folosirea rutei alternative să fie opțiuni utile.

### Construire și distrugere

Modul de lucru deschide patru piese mari. Alegi piesa, miști previzualizarea pe grilă și confirmi prin butonul de acțiune. Previzualizarea apare deplasată față de deget. O pictogramă arată motivul unei plasări invalide: distanță, lipsă de suport sau materiale insuficiente.

### Fiecare componentă a plasării pe touch

Interfața de concept este o direcție vizuală. Poziția și comportamentul fiecărei componente se verifică în prototip prin acțiunile de mai jos.

| Componentă | Comportament | Ce trebuie verificat |
| --- | --- | --- |
| Mod de lucru | Trei moduri explicite: explorare, construire și săpare | Butonul principal arată mereu acțiunea curentă |
| Selecția piesei | Patru opțiuni mari, vizibile numai în modul construire | Alegerea unei piese nu plasează nimic în lume |
| Ținta în lume | Atingerea sau glisarea selectează o celulă; indicatorul se fixează pe grilă | Ținta rămâne stabilă la ridicarea degetului |
| Previzualizare | Contur pe celula exactă; pentru telefon se testează și o mostră mărită deasupra degetului | Personajul, celula și condițiile de plasare pot fi citite fără acoperire |
| Confirmare | Buton separat în zona degetului mare aplică operația asupra țintei selectate | Ridicarea degetului de pe hartă nu construiește accidental |
| Motivul invalidării | Mesaj scurt și simbol pentru distanță, suport, ocupare, materiale sau zonă protejată | Starea nu este comunicată numai prin roșu/verde |
| Joystick și săritură | Degetele de control sunt urmărite separat de degetul care alege ținta | Mișcarea și confirmarea pot fi folosite simultan |
| Bară și meniu | Atingerile începute pe controale aparțin interfeței până la eliberare | Un tap pe meniu, pauză sau piesă nu ajunge la teren |

Coordonatele atingerii sunt transformate prin cameră în coordonate de lume înainte de fixarea pe grila de 16 pixeli. Previzualizarea vizuală poate fi deplasată pentru lizibilitate, dar conturul celulei și ținta operației trebuie să coincidă. Confirmarea revalidează ținta în starea curentă: personajul poate să se fi deplasat sau resursele să se fi schimbat între selecție și apăsare.

Prima implementare folosește piese care ocupă câte o celulă. Datele unei viitoare porți sau mese de lucru includ un `footprint` cu mai multe celule și o ancoră de plasare. Rotirea, dacă este permisă obiectului, transformă întregul footprint. Toate celulele sunt verificate înainte de consumul resurselor; obiectul se plasează integral sau operația este respinsă.

Ordinea validării este: tip de piesă → limitele lumii → distanța față de personaj → celule rezervate și carcase hidraulice → celule ocupate → intersecție cu personajul și obiectele mobile → suport → materiale. Raza inițială este de cel mult șase celule și se ajustează după testarea pe telefon. Previzualizarea nu modifică lumea sau inventarul; numai confirmarea validă consumă materialele o singură dată.

Săparea folosește aceeași țintire și confirmare. Fundațiile și mecanismele protejate nu pot fi eliminate. Materialul obținut apare numai după o eliminare reușită; o a doua apăsare asupra unei celule deja goale nu poate acorda din nou resurse. Auto-plasarea prin ținerea apăsată și trasarea unor segmente mari se amână până când operația individuală este comodă și sigură.

Plasarea consumă resurse numai după validare. Zona ocupată de personaj, o platformă în mișcare sau un mecanism nu permite construirea în interiorul ei. Demontarea intenționată poate recupera o parte din material, iar distrugerea de către adversar poate pierde o parte; procentele sunt parametri de echilibrare.

Prima regulă de suport se aplică podurilor, platformelor și apărărilor din lemn. Materialele fără suport sunt eliminate în loturi, cu un număr mic de resturi vizuale. Nu simulăm fiecare bloc ca obiect fizic. Fundațiile hidraulice și fortificațiile de piatră ale hărții folosesc reguli explicite separate.

### Interfața proprie

- Sus: sănătate, lemn, piatră și un obiectiv scurt.
- Lângă mecanismul selectat: stare, sensul apei și nivelul relevant.
- Jos: comenzile tactile și bara de construcție numai când este necesară.
- Pauză explicită în single-player, reluare checkpoint și setări de sunet, vibrație, mărime și poziție a comenzilor.
- Interfața se adaptează raportului ecranului și zonelor ocupate de decupaje. Informațiile esențiale rămân lizibile pe J4+.

Construirea se desfășoară în timp real. Pauza este o funcție separată a modului local, astfel încât regulile de bază să poată fi folosite ulterior în rețea.

## 7. Pixel art original

Direcția vizuală: calcar cald, lemn închis, cupru pentru mecanisme, apă turcoaz și vegetație discretă. Constructorul poartă șapcă și șorț, spadasinul coif și scut, arcașul glugă și tolbă. Siluetele și culorile disting rolurile. Fundațiile, terenul săpabil și obiectele interactive se disting din formă și textură.

Specificații inițiale, de verificat într-o scenă pe telefon:

- Celulă de teren: 16 × 16 pixeli sursă.
- Personaj: cadru de aproximativ 32 × 48 pixeli, cu siluetă lizibilă în interior.
- Animații inițiale: repaus, mers, săritură/cădere, lucru, atac și lovire. Numărul cadrelor se stabilește după prima probă de animație.
- Paletă restrânsă și dimensiune constantă a pixelului; filtrare nearest pentru lumea de joc.
- Referință de randare: 640 × 360, cu lățime adaptată raportului ecranului și scalare întreagă unde este posibil. Interfața se desenează separat pentru claritate.
- Un singur decor de producție la început: moară și fortificație pe calcar. Variația vine din arhitectură și puzzle-uri.

Imaginea de concept este [piatra-si-apele-concept-v1.png](../art/concepts/piatra-si-apele-concept-v1.png). Este o referință de atmosferă și compoziție, nu un screenshot din joc și nici un atlas gata de import. HUD-ul și detaliile din imagine nu fixează comenzile sau regulile finale.

Imagine generată cu instrumentul integrat `imagegen`, aplicând skillul [imagegen](C:/Users/rkbla/.codex/skills/.system/imagegen/SKILL.md). Promptul exact este salvat în [piatra-si-apele-concept-v1.prompt.txt](../art/concepts/piatra-si-apele-concept-v1.prompt.txt). În producție, sprite-urile vor fi pregătite pe grilă și validate pentru aliniere, transparență și animație.

## 8. Baza tehnică și telefonul de referință

Motor candidat: Godot stabil, GDScript, renderer Compatibility. Fixăm versiunea exactă în proiect după primul export reușit. Alegerea nu este confirmată de teste hardware în această etapă.

Samsung listează Galaxy J4+ cu Snapdragon 425, patru nuclee la 1,4 GHz și variante de 2/3 GB RAM. Folosim varianta de 2 GB ca ipoteză conservatoare. Specificațiile diferă între piețe. [Samsung](https://news.samsung.com/uk/samsung-introduces-the-new-galaxy-j6-and-j4-smartphones).

Documentația Godot stabilă indică Android 7.0 și OpenGL ES 3.0 pentru exporturile Compatibility. Proiectele simple descrise de documentație nu garantează performanța acestui joc. Exporterul oferă armeabi-v7a și arm64-v8a; verificăm ABI-urile acceptate de sistemul telefonului, nu le deducem numai din procesor. [Cerințe Godot](https://docs.godotengine.org/en/stable/about/system_requirements.html), [exporter Android](https://docs.godotengine.org/en/stable/classes/class_editorexportplatformandroid.html).

Ținta de acoperire este Android 7+ cu suportul grafic și memoria necesare, după verificări. „Cât mai multe telefoane” devine o listă de dispozitive și configurații testate. Nu există încă o confirmare de funcționare pe J4+ sau pe alt telefon.

### Bugete inițiale ale proiectului

Toate valorile următoare sunt obiective proprii de măsurat și ajustat, nu rezultate obținute și nici specificații oficiale.

| Element | Buget pentru primul prototip |
| --- | --- |
| Ritm de afișare | 30 FPS pe J4+; 60 FPS opțional pe dispozitive mai rapide |
| Hartă | 144 × 48 de celule pentru șablonul inițial din seed; extindere numai după profilare |
| Apă | Cel mult 4 bazine, 6 vane și 4 mecanisme pe prima hartă |
| Adversari | Până la 4 activi simultan; prima confruntare are 2 |
| Resturi fizice | Maximum 12 simultan; restul efecte scurte |
| Particule decorative | Maximum aproximativ 80 pe profilul Low |
| Memorie | Obiectiv orientativ PSS de cel mult 250 MB, vârf sub 350 MB |
| Grafică Low | Atlasuri, puține transparențe, fără umbre și lumini dinamice costisitoare |
| Sesiune de validare | Minimum 20 de minute, inclusiv situațiile cele mai încărcate |

Calitatea grafică poate reduce efectele și rezoluția. Regulile de apă, luptă și obiectivele rămân aceleași între profiluri. Un mod de 60 FPS nu accelerează simularea față de cel de 30 FPS.

## 9. Arhitectura pregătită pentru extindere

Separăm următoarele componente:

| Componentă | Responsabilitate |
| --- | --- |
| Starea lumii | Celule, materiale, integritate, volume de apă și starea mecanismelor |
| Comenzi | Mișcare, atac, lucru, construire și acționarea vanelor |
| Reguli | Validarea razei, costurilor, coliziunilor, loviturilor și progresului |
| Prezentare | Sprite-uri, animații, sunete, cameră și interfață |
| Misiune | Obiective, lecții, checkpointuri și condiții de final |
| Salvare | Format versionat, setări, progres și starea checkpointului |

### Contracte de date pentru componente

| Entitate | Date și responsabilitate |
| --- | --- |
| Lume | Dimensiuni, grilă de materiale, inventar și metadate; expune verificarea și aplicarea comenzilor fără dependență de HUD |
| Definiție de piesă | ID, cost, footprint, ancoră, reguli de suport, coliziune și opțiuni de demontare |
| Cerere de construire | Piesă, celulă-ancoră și starea personajului; produce valid/invalid, motiv și cost fără efecte până la confirmare |
| Generator | Seed normalizat, versiune și șablon; produce grilă, puncte critice, zone rezervate și datele misiunii |
| Bazin și conexiune | ID, capacitate, volum și geometrie; conexiunea păstrează capetele, debitul și starea vanei |
| Obiectiv | ID stabil, tip, parametri, dependențe și stare; progresul este calculat din evenimente validate |
| Salvare | Versiune de format, configurația generatorului, starea efectivă a lumii, apă, personaj și progresul obiectivelor |

Contractele cu footprint variabil și graf general de misiune descriu extensia planificată. Prototipul începe cu piese de o celulă, trei bazine și obiectivele unui singur șablon. Datele nevalide la încărcare sunt respinse înainte de înlocuirea stării active; o salvare parțial citită nu trebuie să distrugă lumea curentă.

Terenul se actualizează în zonele modificate. Recalcularea suporturilor și a traseelor adversarilor are bugete pe cadru. Adversarii au puține tipuri de deplasare și pot lovi o baricadă slabă sau schimba ruta când drumul este blocat; nu refac toată harta la fiecare cadru.

Simularea folosește un pas fix, ales în prototip. Grafica poate interpola. Apa, adversarii și interfața nu sunt legate de frecvența randării. Nu presupunem că fizica va produce rezultate identice pe dispozitive diferite.

Acum, comenzile sunt validate local. În multiplayer, autoritatea serverului validează și publică rezultatele, inclusiv volumele de apă și celulele schimbate. Reutilizarea logicii este intenționată, dar integrarea rețelei rămâne o etapă separată.

## 10. Ordinea de implementare și criteriile de trecere

| Etapă | Lucrări | Criteriu de finalizare |
| --- | --- | --- |
| P0 — probă tehnică | Proiect Godot, export Compatibility, o scenă cu personaj, grilă, două atingeri simultane și protecția atingerilor din meniu | Prototip pornit și verificat pe PC; proba Android trece după instalarea pe J4+, fără erori de randare sau input, cu modelul, OS, ABI și GLES înregistrate |
| P0a — seed și traseu sigur | Șablon finit, generator versionat, variație controlată și validarea punctelor critice | Aceeași versiune și același seed produc aceeași lume; multe seed-uri trec verificările de acces și geometrie, iar seed-uri diferite schimbă zonele permise |
| P1 — apă | Două bazine, vană, sursă, evacuare și un mecanism | Niveluri coerente, conservarea volumului și acționare reversibilă, fără blocarea progresului |
| P2 — construcție și stres tehnic | Patru piese, două resurse, selecție touch și confirmare separată, săpare, suporturi, reparare și o scenă brută de stres cu patru agenți provizorii, vane și demolări | Costuri și validări corecte; niciun tap din HUD nu schimbă terenul; ținta poate fi aleasă în timp ce personajul se mișcă; prima profilare pe J4+ corectează bugetele înaintea producției misiunii și artei |
| P3 — misiune | Poarta Morii, obiective cu ID și dependențe, două trasee, trei clase de adversari, checkpoint și capturarea steagului | Ambele trasee pot fi terminate și reluate; obiectivele rămân coerente la salvare și încărcare, iar regulile sunt înțelese prin joc |
| P4 — identitate vizuală | Atlas original, animații, HUD și sunetele principale | O singură scenă completă rămâne lizibilă pe telefon în luptă și construcție |
| P5 — finisarea primului APK | Optimizare, reglaje de control, salvare și rezolvarea problemelor | Sesiunea de 20 minute respectă ținta de performanță și nu pierde progresul |
| P6 — campanie | Misiunile 2–4; misiunea 5 după evaluarea calității | Parcurgere offline completă, lecții clare și recuperare după greșeli |
| P7 — rețea experimentală | Server și doi clienți, o hartă mică, modificări de teren și apă sincronizate | Rezultate comune, inclusiv la întârziere, conectare târzie și deconectare |

Proba vizuală se poate pregăti în paralel cu P1–P2, dar producția întregii campanii începe după validarea P3–P5. Dacă P0 nu funcționează satisfăcător, rezolvăm compatibilitatea înainte să investim în conținut.

Nu fixăm un termen calendaristic înaintea primului prototip. După P0–P3 putem estima pe baza lucrului real, a numărului de revizii și a timpului disponibil pentru artă și testare.

## 11. Teste relevante și definiția calității

**Reguli verificate automat:** transferul apei între bazine goale/pline și prin vane închise; lipsa volumelor negative; costul exact al construirii; validarea plasării; suportul unui pod; restaurarea checkpointului. Izvoarele și evacuările sunt contabilizate separat în verificarea volumului.

**Generare și obiective:** reproductibilitate pentru aceeași versiune și același seed; variație reală între seed-uri; pornire și obiectiv fără obstacole nepermise; carcase hidraulice intacte; acces la vane; resurse suficiente pentru drumul critic; revenire la o variantă sigură atunci când validarea eșuează. Testele inițiale folosesc cel puțin 100 de seed-uri. Compoziția unor misiuni noi se adaugă numai împreună cu verificarea condițiilor și a soluțiilor lor.

**Testare prin joc:** mișcare și atac simultan, alegerea unei ținte în timp ce joystickul este ținut, confirmarea separată a construirii, anularea atingerii și revenirea din fundal fără mișcare blocată, schimbarea țintei lângă o vană, construire fără obturarea celulei de către deget, lipsa atingerilor care trec din meniu în lume, claritatea obiectivelor, recuperarea după folosirea greșită a materialelor și ambele trasee ale misiunii.

**Testare Android:** export release pe J4+, sesiune de minimum 20 minute, construiri și demolări repetate, deschiderea simultană a vanelor și patru adversari. Înregistrăm timpii cadrelor, memoria, încălzirea și erorile. Verificăm minimizare, blocarea ecranului, relansare și mod avion. Confirmarea finală include cel puțin un alt GPU și un Android modern.

Pragul propus pentru evaluarea modului de 30 FPS este ca minimum 95% dintre cadrele măsurate în gameplay, după încărcare, să se încadreze în aproximativ 33,3 ms. Raportăm separat vârfurile și sacadările repetate, nu numai media FPS. Pragul se ajustează dacă metoda de măsurare impune o toleranță explicită.

Jocul poate fi prezentat drept primul APK offline verificat numai după ce:

- rulează în modul avion și prima misiune poate fi terminată;
- comenzile răspund corect la atingere simultană;
- ambele soluții și checkpointul funcționează;
- regulile apei nu permit blocarea definitivă a progresului;
- performanța și memoria sunt măsurate pe telefonul de referință;
- imaginea, animațiile și sunetul explică acțiunile importante.

Documentația Android despre încălzire, latență și ritmul cadrelor susține necesitatea acestor măsurători; țintele numerice de mai sus sunt ale proiectului. [Optimizare Android](https://developer.android.com/games/optimize).

## 12. Multiplayerul de după versiunea offline

Prima etapă de rețea este co-op pentru doi jucători în Poarta Morii. Serverul gestionează loviturile, resursele, construcțiile, apa și mecanismele; clienții trimit intenții și afișează rezultatele.

Trebuie proiectate separat conectarea, modificările hărții, actualizările de stare, răspunsul la întârziere și pierderea conexiunii. Conectarea târzie transmite întâi starea actuală a terenului și bazinelor. Pauza solo nu se aplică unui meci comun.

După co-op stabil, evaluăm PvP cu echipe mici: două echipe încearcă să controleze mecanismele unui stăvilar central, cu rute și resurse echilibrate. Acesta este un concept ulterior, nu conținut promis în primul APK. Serverele, matchmakingul și eventualele costuri de găzduire se decid după prototipul de rețea.

[API multiplayer Godot](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html), [export dedicat](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html).

## 13. Riscuri și decizii de control

| Risc | Decizie inițială | Ce verificăm |
| --- | --- | --- |
| Telefon modest | Compatibility, 30 FPS, puțini boți și efecte plafonate | Performanță după încălzire, nu numai imediat după lansare |
| Apă prea complexă | Bazine și racorduri definite, volume în locul particulelor fizice | Claritate, conservare și recuperarea după greșeli |
| AI blocat de construcție | Puține tipuri de adversari și trasee reconstruite local | Pod rupt, scară nouă și baricadă pe ruta principală |
| Comenzi aglomerate | Două acțiuni principale și interacțiune contextuală | Confort pe ecranul J4+ și apăsări accidentale |
| Plasare imprecisă pe touch | Alegerea țintei și confirmarea sunt separate; fiecare atingere are un proprietar | Ținta vizibilă corespunde celulei modificate și niciun tap din HUD nu modifică lumea |
| Seed fără soluție | Structură de misiune protejată, validare și variantă sigură | Accesul la mecanisme și materialele necesare preced obstacolele care le cer |
| Schimbarea lumii între versiuni | Generator și format de salvare versionate, stare efectivă salvată | O actualizare nu regenerează diferit o lume deja modificată de jucător |
| Artă prea mică sau încărcată | Siluete mari, culori grupate, un singur decor inițial | Citirea personajului și a materialelor în mișcare |
| Extindere prematură | O misiune completă înainte de campanie | Interes și claritate în aceeași scenă, după revizii |
| Refacere pentru rețea | Reguli separate de prezentare, autoritate explicită | Aceleași acțiuni validate local și ulterior pe server |

Primul livrabil de implementare este prototipul cu lume finită din seed, mișcare, selecție și confirmare pentru construcție, apoi bazinele și vanele. Proba Android din P0 rămâne o verificare separată pe telefon. Prima țintă de joc complet este Poarta Morii cu două soluții și progres salvat.
