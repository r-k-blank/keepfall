# Keepfall

Joc de asediu medieval 2D pentru telefon: construiești un castel bloc cu bloc, îl aperi și dărâmi castelul inamic. Spiritul e cel al lui King Arthur's Gold, aspectul e pixel art apropiat de Terraria, iar numele, arta și sistemele sunt proprii.

**Planul complet:** [docs/PLAN_TOTAL_DEZVOLTARE.md](docs/PLAN_TOTAL_DEZVOLTARE.md). **Ce s-a schimbat:** [CHANGELOG.md](CHANGELOG.md).

## Starea actuală: Faza 0 (fundația), versiunea 0.1.0

![Joc pe Android](art/screenshots/faza0-android-touch.png)

Ce se poate face acum, într-o lume de test generată din seed:

- **Mișcare:** alergare, săritură (peste 2 blocuri, nu peste 3), urcare automată pe o treaptă de un bloc, scări, platforme din lemn prin care sari în sus și cobori ținând jos.
- **Săpat** cu târnăcopul: blocurile se crapă vizibil și dau resurse (piatră, aur, lemn din copaci). Un copac tăiat de la bază cade cu totul.
- **Construcție:** lemn, piatră, platformă, scară, cu cost și validare (rază, ocupat, sprijin, resurse). Pe telefon atingi celula, iar glisând construiești o linie.
- **Integritate structurală:** ce nu mai are sprijin cade ca o bucată și se sparge în resturi. Încearcă să sapi baza turnului de lemn de lângă spawn.
- **Lumină în subteran:** lumina cerului coboară prin puțurile săpate.

Toată arta e desenată prin cod cu [Pixel Forge](tools/pixelforge/). Nu există imagini generate de AI în joc.

## Cum încerci

- **Android:** instalează `builds/keepfall-0.1.0.apk` (Android 7+). Controale: joystick stânga-jos (sus/jos pentru scări și coborâre), săritură, butonul mare pentru acțiune (sapă sau construiește automat în față), atingere pe hartă pentru o țintă precisă, bara de jos pentru unelte.
- **PC:** [Joaca.cmd](Joaca.cmd). A/D aleargă, W/S scări și coborâre, Spațiu sare, mouse-ul țintește și folosește unealta (glisează ca să construiești o linie), F pentru acțiunea automată, 1–5 sau rotița pentru unelte.

## Pentru dezvoltare

| Comandă | Ce face |
| --- | --- |
| `Teste.cmd` | Rulează toate testele (`game/tests/test_*.gd`, descoperite automat). `Teste.cmd --only=structure` rulează o suită |
| `python tools/pixelforge/build.py` | Regenerează toată arta în `game/assets/generated/` (previzualizări mărite în `art/preview/`) |
| `tools\build_android.cmd` | Artă → import → teste → APK semnat de depanare |
| `Godot_console --path . -- --demo=collapse --capture=x.png --frames=44` | Captură automată (demo-uri: `collapse`, `dig`, `build`; plus `--touch-ui`, `--seed=`, `--teleport=X,Y`) |

Prototipul vechi „Piatra și Apele” (v0.7) e arhivat în `_legacy/` și în tag-ul git `arhiva-piatra-si-apele-v0.7`.
