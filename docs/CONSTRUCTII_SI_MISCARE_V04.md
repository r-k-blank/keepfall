# Versiunea 0.4 — construcții și mișcare

[APK Android](../builds/piatra-si-apele-v0.4.apk) · [Clip din joc, 15 secunde](../builds/preview-v0.4.mp4).

Închide instanța veche și redeschide Joaca.cmd. Pentru turnurile din blocuri, alege **Generează lumea**. Salvările existente își păstrează terenul; comenzile și animațiile actualizate se aplică și lor.

## Schimbări

- Săparea ajunge la 40 px ai lumii, adică 2½ celule, în loc de șase. Ținta trebuie să fie expusă. Conturul și confirmarea folosesc aceeași validare, iar cercul discret indică raza.
- Scările au două șine continue și traverse legate; variantele pentru capete se aleg după vecinii reali. Baricadele sunt plăci solide, cu armătură în X și benzi metalice continue.
- Spadasinul și arcașul folosesc un trunchi separat de cele două picioare articulate. Texturile provin din atlasurile originale, pregătite o singură dată la încărcare. Nu sunt înlocuite PNG-urile. Tălpile au faze de sprijin și revenire, iar pasul avansează după deplasarea efectivă.
- Scutul și arcul păstrează poziția trunchiului în mers. Pasul este mai scurt la apărare/ochire; mersul înapoi nu întoarce arma în direcția deplasării. Țintirea arcului înclină stratul superior, păstrând picioarele pe sol. Lovitura cu sabia expune apărătorul până la terminarea recuperării.
- Turnul arcașului și avanpostul sunt construcții din blocuri reale: fundații, ziduri, încăperi, podețe, scări și metereze. Acoperișurile sunt accesibile, iar zidurile pot fi săpate. Fundalul încăperilor este decorativ și mai întunecat decât piatra solidă.
- Ține URCĂ pe telefon, respectiv Spațiu/W/săgeata sus pe PC, pentru urcarea unei scări. S/săgeata jos permite coborârea pe PC. Platformele pot fi traversate vertical în timpul cățărării.

Generatorul are versiunea 3. Mecanismele hidraulice păstrează ancorele existente. Vechile imagini de turn nu mai sunt desenate peste teren.

## Verificare

Suita nouă trece **291 de verificări**: raza și vizibilitatea săpării, refuzul fără consum, îmbinarea scărilor, variantele atlasului, tălpile sprijinite în mers înainte/înapoi, lungimile picioarelor, ancorele trunchiului, fereastra de expunere a scutului, urcarea reală în turn, încadrarea acoperișului sub HUD, săparea zidului și salvarea geometriei. Camera lasă mai mult spațiu deasupra terenului pentru citirea turnurilor de la intrare.

Cele 13 suite din Teste.cmd însumează **17.353 de verificări trecute**, fără eșecuri. Validarea completă a rutelor trece pe 128 de seed-uri; verificarea reliefului produce 61 de profiluri distincte, cu turnurile și mecanismele păstrate în poziții controlate.

APK-ul final a fost instalat și rulat în emulator Android API 36, GLES prin GPU-ul gazdei, la 1480 × 720. O salvare de test creată de controler a plasat personajul la baza scării: apăsarea ținută pe URCĂ a dus personajul de la y=464 la y=352, pe acoperiș; rezultatul a fost verificat în salvarea scrisă de APK. [Intrarea în turn](../art/screenshots/android-v04-tower.png) și [acoperișul](../art/screenshots/android-v04-roof.png) sunt capturi din pachet. Nu au apărut erori GDScript. La reinstalare, un shader din cache a fost recompilat automat.

Pachetul are 67.182.581 bytes, cod 4, versiune `0.4-constructii-miscare`, Android minimum 24, țintă 36, ARMv7 și ARM64. Semnătura debug este verificată prin apksigner, schemele v2/v3. Manifestul nu cere INTERNET sau alte permisiuni. SHA-256: `0aeed0cee5dbd358b169d256479354fc36b4cc66cf5d5d48431642bdb9ec9674`.

Capturi: [alergare](../art/screenshots/v04-run.png), [mers cu scutul](../art/screenshots/v04-guard.png), [arc în mers](../art/screenshots/v04-bow.png), [turnuri din blocuri](../art/screenshots/v04-fort.png), [scară și baricade](../art/screenshots/v04-pieces.png).

Clipul folosește comenzi demonstrative și mută personajul între zone. Construirea pieselor trece prin comenzile reale ale jocului. Nu reprezintă o parcurgere completă a misiunii.

Performanța pe Galaxy J4+ rămâne de măsurat pe telefon. Verificarea rezoluției în emulator nu simulează viteza sau GPU-ul dispozitivului.
