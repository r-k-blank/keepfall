# Piatra și Apele

Proiect de joc medieval 2D pentru Android: dirijezi apa prin vane și bazine, construiești, sapi și lupți pentru a deschide rute prin fortificații.

Direcția a fost aleasă pe 31 octombrie 2026. Prima experiență este single-player, complet offline, cu tutorial integrat. Multiplayerul este o etapă ulterioară.

## Starea proiectului

Prototip Godot 4.7.2, versiunea 0.7: **Minele uitate**, cu 2–3 camere conectate, opt configurații ale minei selectate după seed, două intrări pe scări și întoarcere la avanpost. Două obiective opționale — cercetarea crestei și arhiva minerilor — au marcaje în lume, progres în HUD și salvare locală. Hărțile și obiectivele sunt generate local, offline.

Păstrează constructorul, spadasinul și arcașul, animațiile 0.6, construirea, săparea, lupta și mecanismele cu apă. Platformele din lemn permit coborârea cu S/↓ sau JOS pe telefon. Turnurile au interior și scări accesibile. Galaxy J4+ rămâne telefonul de referință; performanța pe acest dispozitiv nu a fost încă măsurată.

## Încearcă prototipul

- Android: copiază [APK-ul 0.7](builds/piatra-si-apele-v0.7.apk) pe telefon și deschide-l pentru instalare. Aplicația funcționează offline; Android 7.0+, OpenGL ES 3.0 și ARMv7/ARM64 sunt cerințele pachetului.
- PC: deschide [Joaca.cmd](Joaca.cmd). Folosește motorul portabil descărcat în `.tools/godot`. Alternativ, importă [project.godot](project.godot) în Godot 4.7.2 și rulează scena principală.
- În meniu alegi clasa și seed-ul, apoi „Generează lumea”. Încearcă `MINELE-UITATE-2026`. Mina este după fortificații, spre dreapta; cele două scări leagă suprafața de galerii. Marcajele CREASTĂ și ARHIVĂ arată obiectivele, iar `EXP 0/2` din HUD urmărește vizitele. La apropiere, obiectivul se bifează automat. Poți termina expediția și după recuperarea avanpostului.

Închide instanța veche și redeschide [Joaca.cmd](Joaca.cmd). **Generează o lume nouă pentru minele și obiectivele 0.7.** Salvările vechi rămân încărcabile cu terenul lor original; nu sunt regenerate automat.

Pe touch: joystick, SARI și acțiune în dreapta. Lângă o scară, butonul devine URCĂ: ține-l pentru urcare. **JOS** apare pe platforme din lemn și pe scări: o atingere coboară prin platforma curentă; pe scară, ține apăsat pentru coborâre. Butonul clasei din partea de sus schimbă rolul. Constructorul alege celula și confirmă construirea/săparea separat; săparea ajunge la cel mult 2½ blocuri și cere o țintă expusă. REPARĂ repară ținta din lemn. Spadasinul are SABIE și SCUT. Arcașul ține ARC, glisează pentru țintire și eliberează ca să tragă.

Pe PC: A/D, Spațiu, S/↓ pentru coborâre, Tab pentru clasă, F pentru atac/acțiune; arcașul ține și eliberează F, țintind cu mouse-ul. Shift sau clic dreapta ține scutul spadasinului; Shift repară la constructor. E interacționează, Q acționează vana flotorului, B/X schimbă uneltele constructorului, 1–4 piesele, Esc pauză, F5/F9 salvare/încărcare.

## Verificare

[Expediții 0.7](docs/EXPEDITII_V07.md): schimbări, capturi și verificări.

[Teste.cmd](Teste.cmd) rulează verificările de generare, reguli, apă și integrare cu motorul portabil. [Ghidul prototipului](docs/PROTOTIP_V01.md) descrie funcțiile actuale și limitele lor.

[Alergare 0.6](docs/ALERGARE_V06.md): schimbări și verificări. [Clip 0.6 din joc](builds/preview-v0.6.mp4). Rapoartele [0.5](docs/ANIMATII_SI_PLATFORME_V05.md), [0.4](docs/CONSTRUCTII_SI_MISCARE_V04.md), [0.3](docs/CLASE_SI_LUME_V03.md), [0.2](docs/VIZUAL_V02.md) și [0.1](docs/VERIFICARE_V01.md) păstrează verificările versiunilor anterioare.

## Documente și concept

- [Planul detaliat](docs/PLAN_DEZVOLTARE_PIATRA_SI_APELE.md): reguli, prima misiune, campanie, interfață, pixel art, bugete tehnice, etape și verificări.
- [Cercetarea inițială și cele trei direcții](docs/DIRECTII_JOC_ANDROID.md).
- [Imaginea de concept](art/concepts/piatra-si-apele-concept-v1.png), creată cu instrumentul integrat imagegen; este o referință vizuală, nu un screenshot din joc.
- [Promptul exact al imaginii](art/concepts/piatra-si-apele-concept-v1.prompt.txt).

Versiunea 0.3 adaugă trei atlasuri originale de clasă peste texturile și panorama văii. [Prompturile exacte](art/PROMPTURI_CLASE_V03.md) documentează generarea asseturilor. Urmează evaluarea pe telefon, reglarea luptei și extinderea misiunilor după verificarea acestei probe.
