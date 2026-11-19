# Prototip v0.1 — Piatra și Apele

31 octombrie 2026. Motor: Godot 4.7.2, GDScript, Compatibility.

## Ce este implementat

- Meniu cu seed text sau numeric și reluarea salvării.
- Lume finită de 144 × 48 celule; hash și generator proprii, versionate. Același seed reproduce starea inițială în generatorul v1. Decorul și terenul subteran variază; coridorul misiunii și mecanismele au amplasamente controlate.
- Personaj cu mișcare, săritură, ciocan pentru luptă și lucru, sănătate și revenire la tabără.
- Construire pe grilă: bloc, podeț, scară și baricadă. Previzualizare, rază, verificarea suportului alăturat, ocupării, materialelor și zonelor protejate. Selectarea țintei nu consumă materiale; confirmarea execută acțiunea.
- Săpare și recuperarea unei părți din materialele construcțiilor. Fundațiile hidraulice sunt protejate.
- Trei bazine logice, două vane, debit controlat, o poartă cu zăvor și o platformă care urmărește nivelul apei. Volumele se actualizează la 5 Hz, independent de randare.
- Un luptător apropiat și un arcaș, cu comportament inițial simplu.
- Obiectivul Poarta Morii: descoperi vanele, alimentezi un mecanism și ajungi la avanpost. Construirea este un obiectiv opțional; este posibilă și o trecere prin săpături.
- Lăzi cu materiale, salvare locală a terenului și mecanismelor, restaurare verificată înainte de schimbarea lumii active.
- HUD cu proprietar separat pentru fiecare atingere: joystickul, confirmarea și țintirea pot folosi degete diferite. Profilul mobil mărește comenzile și folosește două rânduri pentru construire.

## Cum încerci cele două rute

Urmează drumul spre moară. Lângă cele două roți de cupru apare interacțiunea. Vana apropiată este selectată automat; pe PC, Q acționează și vana flotorului când ești suficient de aproape.

1. Alimentarea roții deschide poarta după acumularea debitului necesar. Poarta rămâne deschisă și dacă alimentarea este oprită.
2. Alimentarea flotorului ridică platforma din apropierea porții. Urcă pe ea și folosește saltul sau construcția pentru a trece deasupra obstacolului. Platforma coboară treptat când alimentarea este oprită.

Joystickul sau A/D deplasează personajul. Folosește SARI/Spațiu pentru salt. În apropierea unei scări poți urca prin salturi repetate; pe PC poți ține W/săgeata sus.

În Construire/Săpare, atinge sau apasă o celulă din lume, verifică previzualizarea, apoi folosește butonul mare/F/clic dreapta pentru confirmare. Întoarcerea în Explorare schimbă acțiunea principală în atac.

## Ce rămâne de dezvoltat

Acesta este un prototip al sistemelor, cu artă funcțională și animații simple. Nu este campania finală sau nivelul de detaliu al imaginii de concept.

Generatorul actual păstrează aceeași structură principală de misiune. Gramatica de misiuni, amplasamente hidraulice variate, biomi și obiecte cu amprente multiple sunt etape ulterioare. Hărțile nu sunt infinite.

Suportul se verifică la plasare; prăbușirea completă în cascadă a structurilor nu este încă implementată. Apa rămâne în bazine și conexiuni definite; nu există inundare liberă a oricărui tunel, înot, foc sau presiune.

Paznicii folosesc AI simplu; navigația avansată după modificări ample ale terenului trebuie rafinată. Nu există încă sunet de producție, campanie completă sau multiplayer.

Salvarea păstrează starea curentă. Revenirea după pierderea sănătății te trimite la tabără fără resetarea întregii lumi; checkpointurile narative complete din plan urmează ulterior.

## Verificări

Testele native se află în `game/tests` și pot fi rulate cu `Teste.cmd`. Ele verifică mai multe seed-uri, regulile de construire și resurse, protejarea mecanismelor, conservarea apei, salvarea, acțiunile controlerului, trecerea prin poartă și pe platformă și separarea atingerilor.

APK-ul este un build de dezvoltare, semnat pentru test. Pachetul include ARMv7 și ARM64, cere Android 7.0 și OpenGL ES 3.0 și nu solicită permisiunea INTERNET. Ținta de 30 FPS pe Galaxy J4+ trebuie măsurată pe telefon; rularea pe PC sau emulator nu dovedește performanța acestuia.

Proba în emulator a verificat generarea prin touch, construirea, scăderea unică a costului și păstrarea stării după oprire/relansare. [Raportul de verificare](VERIFICARE_V01.md) include rezultatele automate și limitele probei.

Exportul Android folosește `export_presets.cfg`. Pentru refacere sunt necesare Godot 4.7.2, template-ul Android corespunzător, JDK și Android SDK configurate în editor. `Joaca.cmd` pornește direct proiectul cu motorul portabil local; template-urile Windows nu sunt necesare pentru acest mod de rulare.
