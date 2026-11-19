# Versiunea 0.5 — animații pe cadre și coborâre

[APK Android](../builds/piatra-si-apele-v0.5.apk) · [Clip din joc](../builds/preview-v0.5.mp4) · [Detaliu al animațiilor](../builds/motion-detail-v0.5.mp4).

Închide jocul vechi și redeschide Joaca.cmd. **Poți continua salvarea actuală**: animațiile și coborârea se aplică lumii încărcate.

## Animații

Spadasinul și arcașul au acum atlasuri dedicate mișcării, fiecare cu 24 de cadre: opt pentru alergare, opt pentru mers cu arma ținută și opt pentru retragere. Corpul folosește poze desenate complet, cu o scară fixă și ancore pregătite la încărcare. Ciclul avansează după distanța parcursă. Constructorul păstrează atlasul său.

La atac în deplasare, picioarele rămân o imagine animată completă, iar trunchiul de atac este desenat separat. Pentru ochirea înclinată, masca păstrează arcul întreg lângă mâini și separă numai picioarele; vârful inferior al arcului nu rămâne în stratul picioarelor. Nu se mai rotesc separat coapsele, gambele și cizmele personajelor din joc.

Asseturile au fost create cu **imagegen integrat**, pornind de la personajele originale ale proiectului. PNG-urile finale sunt păstrate în workspace, fără rescrierea celor anterioare:

- [Spadasin — sword-motion-v5.png](../game/assets/sword-motion-v5.png).
- [Arcaș — archer-motion-v5.png](../game/assets/archer-motion-v5.png).
- [Prompturile exacte](../art/PROMPTURI_ANIMATII_V05.md).

În etapa de pregătire, rendererul detectează separatorii transparenți dintre rânduri ca să păstreze cizmele întregi și corectează orientarea rândului de retragere al spadasinului. PNG-urile sursă rămân intacte.

Pachetul livrat încarcă direct resursele native pregătite înaintea exportului: `builder-visual-v5.res`, `sword-visual-v5.res` și `archer-visual-v5.res`. Astfel, telefonul nu reanalizează pixelii personajelor la fiecare pornire. La schimbarea atlasurilor, regenerează aceste resurse cu motorul Godot 4.7.2, folosind `--headless --path . --script res://tools/bake_character_visuals.gd`. Scriptul [bake_character_visuals.gd](../tools/bake_character_visuals.gd) păstrează în resurse și amprentele SHA-256 ale surselor.

## Platforme și scări

- **PC:** S sau săgeata jos, când stai pe o platformă din lemn.
- **Telefon:** atinge **JOS**, afișat deasupra comenzilor din dreapta.
- Pe scară, ține JOS/S/↓ apăsat pentru coborâre; URCĂ/Spațiu/W/↑ urcă.

O comandă de coborâre traversează numai platforma curentă. Te poți opri pe următoarea și apăsa din nou. Blocurile solide, poarta și flotorul hidraulic păstrează coliziunea. Comanda este anulată la pauză, pierderea focusului, schimbarea clasei sau încărcare; o salvare efectuată imediat după începerea coborârii se reia fără agățare în platformă.

## Verificare

Cele trei suite dedicate trec **667 de verificări**: 422 pentru animații, 87 pentru coborârea prin platforme și 158 pentru HUD. Acoperă cadrele reale și orientarea lor, scara uniformă, măștile arcului, platforme la 16/32 px distanță, pași fizici de 30/60 Hz, suport mixt cu blocuri solide, izolarea celorlalte personaje, salvare/încărcare și anularea comenzilor. Butonul JOS este verificat la 1280 × 720 și 1480 × 720, pentru fiecare clasă și mod de lucru, fără suprapunere cu comenzile existente.

Suita pentru resursele native trece încă **957 de verificări**, inclusiv pixeli și geometrie identice după salvare/încărcare și confirmarea că încărcarea din cache nu apelează analiza pixelilor. `Teste.cmd` include toate cele patru suite noi.

Regresiile pentru mișcare, interacțiune, apă, luptă, salvare, teren și interfață trec. Generatorul v3 este păstrat; suita de relief verifică 128 de seed-uri, iar regresia reviziei anterioare verifică și traseele complete din patru lumi.

APK-ul final a fost instalat și rulat în emulator Android API 36 la 1480 × 720, cu GPU-ul gazdei. Două atingeri separate pe JOS au coborât personajul de pe acoperiș (y=352) pe balcon (y=400), apoi la parter (y=464); pozițiile sunt confirmate în salvările scrise de APK. Capturi: [acoperiș](../art/screenshots/android-v05-roof.png), [balcon](../art/screenshots/android-v05-balcony.png), [parter](../art/screenshots/android-v05-floor.png). Jurnalul confirmă folosirea resurselor pregătite pentru toate cele trei clase. Nu au apărut erori GDScript; la actualizare, cache-ul unui shader a fost recompilat automat.

Pachet: 72.991.585 bytes, cod 5, versiune `0.5-animatii-platforme`, Android minimum 24, țintă 36, ARMv7 și ARM64. Semnătura debug a fost verificată prin apksigner, schemele v2/v3. Manifestul nu cere INTERNET sau alte permisiuni. SHA-256: `31ca594ce81f57d234c81d1f1866d79084efa9087fa2d4e6f5fdb83441c82960`.

Clipurile sunt capturate din motor cu comenzi demonstrative. Personajul este mutat între zone pentru a prezenta mișcarea și coborârea de pe acoperiș pe balcon, apoi la parter. Performanța pe Galaxy J4+ rămâne de măsurat pe dispozitiv.
