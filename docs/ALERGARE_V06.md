# Versiunea 0.6 — alergarea arcașului și constructorului

Arcașul și constructorul primesc câte un ciclu dedicat alergării, cu **12 cadre desenate**, în două rânduri de câte șase. Cadrul complet al personajului este animat, iar ritmul urmărește distanța parcursă în joc. Resursele originale sunt [archer-run-v6.png](../game/assets/archer-run-v6.png) și [builder-run-v6.png](../game/assets/builder-run-v6.png).

Alergarea nouă se folosește la deplasarea normală pe sol. Mersul arcașului cu arcul întins, retragerea și celelalte acțiuni păstrează animațiile lor dedicate.

În alergare, arcul este prins pe spate, iar ciocanul la centură: ambele brațe pot face o mișcare opusă pașilor. Cadrele se citesc consecutiv peste ambele rânduri, cu piciorul apropiat și cel îndepărtat diferențiate prin lumină. O singură scară a imaginii și alinierea taliei evită schimbarea mărimii și salturile laterale. Există o mică ridicare a tălpilor în faza de zbor; personajul nu este lipit artificial de sol în fiecare cadru.

Controlerul acumulează numai distanța parcursă pe sol după coliziuni. Împingerea într-un zid și deplasarea în aer nu avansează ciclul. Schimbarea clasei resetează ciclul propriu. Această informație este doar pentru prezentare și nu schimbă viteza, coliziunile sau formatul salvărilor. Resursele pregătite offline păstrează pornirea fără analizarea pixelilor pe telefon.

PNG-urile au fost create cu imagegen integrat. [Prompturile exacte și ghidul de poziții](../art/PROMPTURI_ALERGARE_V06.md) documentează sursele acceptate.

## Demonstrație

[Clipul din joc](../builds/preview-v0.6.mp4) are 14 secunde, 1280 × 720 și 30 de cadre pe secundă. Scriptul [capture_v06.gd](../.tools/capture_v06.gd) folosește comenzile reale ale controlerului și culoarul plat al lumii `MOARA-2026`:

- **0–5,8 s:** arcașul aleargă spre dreapta și stânga, se oprește și pornește din nou.
- **5,8–11,7 s:** constructorul repetă traseul și pornirile/opririle.
- **11,7–14 s:** arcașul se deplasează cu arcul întins și se retrage.

Poziția este resetată numai între cele trei demonstrații. Deplasarea din fiecare secvență rezultă din accelerația, coliziunile și comenzile jocului. Captura folosește separat `visual-preview-v06.json`, fără să suprascrie salvarea jucătorului.

Capturile pregătite sunt `v06-archer-run.png`, `v06-archer-run-left.png`, `v06-archer-stop.png`, `v06-builder-run.png`, `v06-builder-run-left.png`, `v06-idle-transition.png`, `v06-archer-aim.png` și `v06-archer-retreat.png`, în `art/screenshots/`.

## Verificare și livrare

Au trecut 14 suite, cu **2.874 verificări**: animația nouă 356, cache 1.125, mișcarea pe cadre 0.5 422, animații generale 148, mișcarea controlerului 41, integrare 60, luptă 76, platforme 87, HUD coborâre 158, salvare 209, regresii 0.4 77, clase/HUD 49, touch 15 și hidraulică 51. Cache-ul reîncărcat este identic cu geometria pregătită din surse și nu analizează pixeli la pornire. Testele controlerului includ deplasare, coliziune cu zid și săritură cu deplasare orizontală.

Captura reală acoperă ambele orientări, oprirea, repornirea și mersul cu arcul întins. [Teste.cmd](../Teste.cmd) include și noua suită. Lumile generate și salvările anterioare rămân utilizabile; nu este necesară o lume nouă pentru animații.

[APK Android 0.6](../builds/piatra-si-apele-v0.6.apk): pachet `org.piatrasiaapele.prototype`, cod 6, Android 7.0+, ARMv7 și ARM64, 77.199.035 octeți. Semnăturile v2/v3 sunt verificate. SHA-256: `6afb9be07c730dc73bfc32ff9341c52c3a865d8e5edb7199162ea96f0ead965d`.

Pachetul final a fost instalat în emulator Android API 36, la 1480 × 720, cu randare OpenGL ES. Pornirea confirmă `Visual cache: 3/3 classes ready`. Salvarea de probă a fost reluată, joystickul a deplasat arcașul de la x=784 la x≈914 pe sol, iar schimbarea clasei și deplasarea constructorului au funcționat. Capturile surprind [arcașul în alergare](../art/screenshots/v06-android-archer-running.png) și [constructorul în alergare](../art/screenshots/v06-android-builder-moving.png). Jurnalul nu conține erori GDScript; la prima pornire după instalare, emulatorul a recompilat un shader din cache. Această probă verifică funcționarea pachetului, iar performanța pe Galaxy J4+ rămâne de măsurat pe dispozitiv.
