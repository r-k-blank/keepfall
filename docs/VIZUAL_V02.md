# Versiunea 0.2 — grafică și mișcare

31 octombrie 2026.

## Asseturi integrate

Asseturile au fost create cu instrumentul integrat imagegen, folosind skillul imagegen, apoi integrate în rendererul jocului:

- [Personaj: atlas cu 18 cadre](../game/assets/hero-atlas-v2.png): alergare, repaus, urcare în salt, cădere, aterizare, atac și lucru.
- [Texturi și obiecte](../game/assets/terrain-props-v2.png): iarbă, pământ, calcar, fundație, lemn, podeț, scară, baricadă, moară, roată, avanpost, copac, vană și provizii.
- [Panorama văii](../game/assets/valley-backdrop-v2.png): fundal cu profunzime și deplasare discretă în paralaxă.
- [Prompturile exacte](../art/PROMPTURI_VIZUALE_V02.md).

PNG-urile originale sunt păstrate. La încărcare, jocul pregătește atlasul de teren și ancorele picioarelor pentru cadrele personajului. Coliziunile continuă să folosească grila lumii; arta nu devine geometrie de coliziune.

## Mișcare

- Ciclul de alergare avansează după distanța parcursă.
- Saltul are cadre diferite pentru urcare și coborâre; eliberarea butonului permite un salt scurt.
- Aterizarea include o compresie scurtă și praf. Picioarele ating exact suprafața de sprijin.
- Atacul are pregătire, impact întârziat și revenire. Reapăsarea nu poate reseta animația pentru a evita recuperarea.
- Construirea și săparea au animație de lucru și particule puține, plafonate.
- Flotorul se deplasează continuu spre nivelul indicat de apă; pasagerul urcă odată cu el.
- Camera folosește anticipare după viteză, amortizare dependentă de timp și o zonă verticală stabilă pentru salturi mici.
- Salvarea reține poziția fizică a flotorului în timpul urcării. Salvările anterioare rămân acceptate.

## Verificare

Suita `Teste.cmd` trece: 1.078 verificări pentru lume, 51 pentru apă, 57 pentru integrare, 15 pentru GUI tactil și 34 pentru mișcare: **1.235 verificări fără eșecuri**.

Testele noi acoperă salt scurt/complet, păstrarea obstacolului de 48 px, contactul cu podeaua, deplasarea lină a platformei, transportul pasagerului, camera, eliberarea degetului, salvarea în timpul urcării și momentul impactului.

Un clip de 8 secunde este capturat direct din motor, cu mișcare, salturi și atacuri: [preview-v0.2.mp4](../builds/preview-v0.2.mp4). Comenzile sunt conduse de un script de demonstrație; imaginile sunt randate de joc.

APK-ul 0.2 a fost instalat și rulat în emulatorul Android API 36 cu GPU-ul gazdei. Asseturile sunt afișate în joc; prin touch au fost generate lumea și un bloc de lemn. Salvarea a confirmat scăderea de la 60 la 56 de materiale și păstrarea noii poziții fizice a flotorului. Nu au apărut erori de script în proba efectuată. [Captură din APK](../art/screenshots/prototype-android-v02.png).

## Limite actuale

Gardienii folosesc momentan variante colorate ale atlasului personajului, cu arme diferite. Seturi proprii pentru adversari și animații suplimentare pot fi adăugate după evaluarea acestei direcții vizuale.

Nu folosim lumini sau umbre dinamice costisitoare. Efectele de particule sunt limitate la 36 simultan, iar fundalul animat se actualizează cel mult de zece ori pe secundă. Performanța pe Galaxy J4+ rămâne de măsurat pe dispozitiv; capturile de pe PC sau emulator nu sunt un benchmark al telefonului.
