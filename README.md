# Keepfall

Joc de asediu medieval 2D pentru telefon: construiești un castel bloc cu bloc, îl aperi și dărâmi castelul inamic. Spiritul e cel al lui King Arthur's Gold, aspectul e pixel art apropiat de Terraria, iar numele, arta și sistemele sunt proprii.

**Planul complet:** [docs/PLAN_TOTAL_DEZVOLTARE.md](docs/PLAN_TOTAL_DEZVOLTARE.md). **Ce s-a schimbat:** [CHANGELOG.md](CHANGELOG.md).

## Starea actuală: versiunea 0.7.0

Trei moduri contra boților, pe care le alegi din meniu înainte de PLAY: **Conquest 3v3** (steaguri), **Siege** (distrugi Tronul unui castel gata construit) și **Duel 1v1** (doi Knight, 3 runde). În Conquest, tu și doi boți joci contra trei boți. Se poate juca și **cu prietenii în rețeaua locală**: unul apasă HOST LAN, ceilalți JOIN LAN, iar fiecare preia locul unui bot. Există sunet și muzică, nivel, titluri și misiuni zilnice.

1. **Faza de construcție (90 s):** o barieră ține echipele separate. Builder-ii ridică turnul-poartă și zidul.
2. **Războiul (6,5 min):** aduci steagul inamic la steagul tău, cât timp al tău e acasă. Prima echipă cu 3 capturi câștigă. La final, la egalitate, decid eliminările.

| Clasă | Viață | Acțiune | Secundar | Specială |
| --- | --- | --- | --- | --- |
| **Knight** | 5 inimi | Sabie: atingere = tăietură, ținut = lovitură încărcată (sparge lemn), mai mult = rotire. Bomba din bară | Scut (blochează din față) | Shield Rush: fandare care împinge și sparge uși |
| **Archer** | 3 inimi | Arc: ții ca să încarci, glisezi ca să țintești. Atingerea scurtă ochește singură | Pumnal | Rope Arrow: frânghie pe care te cațeri |
| **Builder** | 3 inimi | Târnăcop, blocuri, uși de echipă, planuri (turn, poartă, zid) | Ciocan (repară) | Scaffold: pod temporar de 5 blocuri |

Mai sunt uși de echipă (doar ai tăi trec), săritura de pe perete (urcă 3 blocuri), integritate structurală și turnuri care se prăbușesc.

- **Copacii:** oricine îi poate tăia și cad peste ce e sub ei. Arcașii se urcă în ei și se ascund în frunze. Lemnul tăiat de Knight și Archer ajunge la Builderii echipei.
- **Minele:** scările de sub capacele de scânduri duc la fier, cărbune, aur și cristale.
- **Mașinile de asediu** (pagina a doua din bara Builderului): catapultă (40 lemn, 8 fier), balistă (25 lemn, 6 fier), berbec (35 lemn, 4 fier). Orice coechipier le folosește.
- **Obiecte:** zid de fier, țepi, torțe, butoaie cu pulbere.

**Pentru testeri:** butonul **TRAINING** te învață clasa aleasă în câteva minute; butonul **REPORT** arată un raport (telefon, FPS, câte meciuri și dacă ai vrut încă unul) de trimis prin captură de ecran.

## Cum încerci

- **Android:** instalează `builds/keepfall.apk` (Android 7+).
  - **Stânga:** joystick (sus/jos pentru scări și coborâre).
  - **Dreapta:** butonul mare face acțiunea (glisează din el ca să țintești), butonul de deasupra săriturii e scutul, pumnalul sau ciocanul, iar butonul mic de sus e abilitatea specială.
  - **Pe hartă:** atingerea ochește (Archer) sau alege blocul (Builder).
- **PC:** [Joaca.cmd](Joaca.cmd).

  | Comandă | Tastă |
  | --- | --- |
  | Mișcare | A/D |
  | Scări și coborâre | W/S |
  | Săritură | Spațiu |
  | Acțiune principală (ochire cu mouse-ul) | Click stânga |
  | Acțiune secundară | Click dreapta |
  | Abilitatea specială | E sau Q |
  | Unelte | 1–8 sau rotița; Tab schimbă pagina |
  | Mașini de asediu | R urcă sau coboară; ții click ca să încarci, ochești cu mouse-ul, dai drumul |
  | Pauză | Esc |

## Pentru dezvoltare

| Comandă | Ce face |
| --- | --- |
| `Teste.cmd` | Toate testele de reguli (`game/tests/test_*.gd`). `Teste.cmd --only=combat` rulează o suită |
| `Server.cmd` | Server dedicat fără ecran: meciuri continue la care se intră cu JOIN LAN sau JOIN IP (port UDP 24750) |
| `Lab.cmd --matches=10` | Laboratorul de simulare: meciuri bot contra bot, echilibru pe clase, boți blocați, cost pe tick (`--strict` pentru CI) |
| `python tools/pixelforge/build.py` | Regenerează toată arta, sunetele și muzica în `game/assets/generated/` |
| `python tools/pixelforge/eleven.py status` | Opțional: verifică cheia ElevenLabs din `.env` (fișier local, exclus din git) |
| `tools\build_android.cmd` | Artă → import → teste → APK semnat de depanare |
| `Godot_console --path . -- --spectate --capture=x.png --frames=3000` | Captură automată. Opțiuni: `--match --class=archer`, `--siege`, `--duel`, `--sandbox`, `--demo=collapse`, `--touch-ui`, `--seed=`, `--screen=pause` sau `--screen=help` |

Prototipul vechi „Piatra și Apele” (v0.7) e arhivat în `_legacy/` și în tag-ul git `arhiva-piatra-si-apele-v0.7`.
