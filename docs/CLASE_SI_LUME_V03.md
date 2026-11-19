# Versiunea 0.3 — clase, alergare și hartă

31 octombrie 2026. [APK Android](../builds/piatra-si-apele-v0.3.apk) · [Clip real din motor, 13 secunde](../builds/preview-v0.3.mp4).

Închide jocul vechi, redeschide Joaca.cmd și alege **Generează lumea**. Salvările 0.1/0.2 rămân compatibile și păstrează terenul vechi; generarea folosește relieful nou.

## Cele trei personaje

| Clasă | Acțiuni | Reguli actuale |
| --- | --- | --- |
| Constructor | Ciocan, construire, săpare, reparare | Patru piese; țintă selectată separat; reparația consumă un lemn pentru un punct de rezistență |
| Spadasin | Sabie și scut | Sabia provoacă două puncte; scutul apără frontal, consumă rezistență la lovitură și încetinește mersul |
| Arcaș | Arc cu încărcare și țintire | 16 săgeți inițial, încă opt dintr-o ladă; eliberarea trage o singură săgeată, care se oprește în teren |

Clasele se aleg din meniu, apoi din butonul superior sau cu Tab. Schimbarea este liberă în proba solo și păstrează sănătatea și proviziile. Toate pot colecta și folosi mecanismele. Construcția și săparea apar numai constructorului.

Pe PC: F pentru acțiune, Shift pentru scut/reparare. Arcașul ține F, țintește cu cursorul și eliberează. Pe telefon, ține ARC și glisează degetul pentru direcție; cercul indică încărcarea, iar punctele arată traiectoria estimată. Pauza, schimbarea clasei, pierderea focusului și atingerea anulată opresc încărcarea fără consum.

## Alergare și identitate

Fiecare clasă are un atlas propriu cu 24 de cadre: opt pentru alergare, opt pentru repaus/salt/aterizare și opt pentru atac/lucru/apărare sau ochire. Atlasurile au fost create cu imagegen; [prompturile exacte](../art/PROMPTURI_CLASE_V03.md) sunt păstrate.

Ciclul avansează după distanța parcursă. Animatorul păstrează înălțimea și ancora trunchiului, urmărește tălpile fără să includă arma și evită alternarea alergării cu poza ghemuită de aterizare. Fazele de contact și zbor au ancore diferite. Poziția jucătorului este interpolată între pașii fizicii.

## Lume și adversari

Generatorul v2 păstrează lumea finită de 144 × 48 celule. Seed-ul schimbă profilul crestei, minereurile grupate și decorul. Podurile, galeria cu provizii, ruinele și terasa avanpostului oferă repere și schimbări de nivel. Zona hidraulică păstrează geometria verificată. Fundalul galeriei folosește piatră desaturată, straturi și felinare statice, fără coliziune sau lumini dinamice.

Adversarii folosesc coliziunea reală cu terenul. Spadasinul urmărește și anunță atacul înainte de impact; arcașul ține distanța și trage când vede ținta; constructorul repară sau ridică cel mult două baricade, având 18 lemn propriu. Lemnul deteriorat are un mic indicator de rezistență. Capturarea steagului cere două secunde fără apărători în apropiere.

Salvarea păstrează clasa, muniția, rezistența scutului, starea pieselor deteriorate, proviziile inamicilor, patrulele și punctele lor de întoarcere. Datele nevalide sunt respinse înainte de înlocuirea stării active.

## Verificări

[Teste.cmd](../Teste.cmd) include **17.870 verificări trecute**, fără eșecuri:

| Suită | Verificări |
| --- | ---: |
| Lume și 128 de trasee generate | 1.078 |
| Relief, decor și rute alternative | 15.969 |
| Metadata și compatibilitate | 165 |
| Hidraulică | 51 |
| Integrare și capturarea obiectivului | 60 |
| Mișcare | 34 |
| Animație pe cele trei atlasuri reale | 148 |
| GUI tactil și HUD de clase | 64 |
| Luptă și AI | 76 |
| Salvare pentru clase, structuri și patrule | 209 |
| Fundalul galeriei | 16 |

Cele 128 de seed-uri ale suitei de relief produc 94 de profiluri de suprafață distincte. Validatorul de traseu ține cont de corpul personajului, podea și saltul balistic, inclusiv limitele obstacolelor hidraulice.

APK-ul final a fost instalat și rulat într-un emulator Android API 36, cu GLES prin GPU-ul gazdei. Prin touch au fost verificate alegerea arcașului, generarea lumii v2, încărcarea/eliberarea arcului, schimbarea celor trei clase, construirea și salvarea. Două trageri intenționate au schimbat muniția 16 → 15 → 14; construirea unui bloc a schimbat lemnul 60 → 56, iar celula salvată a devenit lemn. Încărcarea a păstrat muniția și lumea. Nu au apărut erori GDScript; după actualizarea APK, cache-ul unui shader a fost recompilat automat.

Capturi din pachet: [meniu](../art/screenshots/android-v03-menu.png), [constructor](../art/screenshots/android-v03-builder.png), [arcaș](../art/screenshots/android-v03-archer.png), [spadasin](../art/screenshots/android-v03-sword.png). Capturile PC arată [galeria](../art/screenshots/v03-cave.png) și [avanpostul](../art/screenshots/v03-enemies.png).

Pachetul are 67.161.928 bytes, versiune `0.3-clase` / cod 3, Android minimum 24, țintă 36, ARMv7 și ARM64. Semnătura debug a fost verificată prin apksigner, schemele v2 și v3; manifestul nu cere permisiuni, inclusiv INTERNET. SHA-256: `257e006312d2ef25474acbe05b6f5cb3828f68bb76aa3ec5d843d9d1a16d02c6`.

Clipul este capturat din joc cu un script demonstrativ: clasele se schimbă și camera sare între zone pentru a prezenta harta. Nu reprezintă o parcurgere completă a misiunii.

## Limite

AI-ul folosește stări și probe locale, fără căutare generală de drum prin orice construcție. Echilibrul luptei și confortul comenzilor cer joc efectiv. Nu există încă multiplayer, campanie completă sau sunet. Proba PC și emulatorul nu stabilesc performanța pe Galaxy J4+.
