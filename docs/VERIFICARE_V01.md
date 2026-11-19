# Verificarea prototipului v0.1

31 octombrie 2026. Godot 4.7.2 stable, renderer Compatibility.

## Teste native

Rulate cu `Teste.cmd`:

| Suită | Rezultat |
| --- | --- |
| Lume și generator | 1.078 verificări, inclusiv 128 de seed-uri |
| Hidraulică | 51 verificări |
| Integrarea scenei | 57 verificări |
| Interfață GUI pe touch | 15 verificări |
| Total | 1.201 verificări, 0 eșecuri |

Verificările acoperă reproducerea lumii, integritatea coridorului de misiune, costurile și protecțiile construirii, spațiul de deplasare al flotorului, conservarea apei, zăvorul porții, revenirea stării din salvare și respingerea datelor invalide. Integrarea exercită controlerul real, cele două treceri ale obstacolului și proprietatea atingerilor.

Sunt verificări automate ale unor reguli și fluxuri; confortul comenzilor și interesul jocului trebuie evaluate și prin sesiuni cu jucători.

## Desktop

Scena rulează cu OpenGL Compatibility pe PC. Au fost capturate imagini din joc, inclusiv profilul mobil al HUD-ului. Layoutul a fost verificat suplimentar la 1280 × 720 și 1480 × 720, pentru profilurile desktop și touch.

## Pachet Android

Pachet exportat și semnătură verificată:

- `org.piatrasiaapele.prototype`, versiunea `0.1-prototype`, cod 1.
- Android minim 7.0 / API 24; target API 36.
- ARMv7 și ARM64; OpenGL ES 3.0; landscape.
- Fără permisiuni solicitate, inclusiv fără INTERNET.
- Semnătură de dezvoltare, scheme APK v2 și v3.

Aceste verificări confirmă structura pachetului, nu performanța pe Galaxy J4+.

## Emulator și driver

Prima probă Android pe SwiftShader a produs eroarea de compilare `GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` în shaderul canvas al motorului. Problema este documentată în [Godot #109550](https://github.com/godotengine/godot/issues/109550). Se verifică separat folosind GPU-ul gazdei, conform [opțiunilor oficiale de accelerare Android](https://developer.android.com/studio/run/emulator-acceleration#accel-graphics).

Nu este introdusă o modificare presupusă a regulilor jocului pentru această eroare de driver. Proba pe telefonul fizic și sesiunea de 20 de minute pentru ținta de 30 FPS rămân necesare.

Repetarea cu GPU-ul gazdei a afișat corect meniul, folosind OpenGL ES 3.1 prin translatorul NVIDIA. Proba a depistat separat lipsa punții touch–mouse pentru butoanele GUI standard. Setarea a fost activată, iar suprimarea evenimentelor duplicate păstrează acum evenimentele destinate meniului și barelor de opțiuni. Suita GUI verifică generarea prin buton, schimbarea modului și a piesei, confirmarea unică și costul exact al construirii.

## Probă Android după corecție

APK-ul final a fost reinstalat pe emulatorul Android API 36, folosind GPU-ul gazdei și suportul ARM64 al emulatorului. Prin evenimente tactile Android au fost executate:

1. Generarea lumii din meniul cu seed.
2. Alegerea modului Construire.
3. Selectarea celulei (10, 29) și confirmarea separată.
4. Salvarea din butonul interfeței.
5. Oprirea procesului aplicației, relansarea și alegerea Continuă salvarea.

Starea salvată a confirmat celula de tip WOOD și scăderea lemnului de la 60 la 56, o singură dată. După relansare, celula și inventarul au rămas identice; mesajul de încărcare a apărut în joc. Captura de ecran este [prototype-android-v01.png](../art/screenshots/prototype-android-v01.png).

Aceasta este o probă de funcționare, nu un benchmark pe un telefon modest. Galaxy J4+ și ținta de 30 FPS susținute rămân neverificate pe hardware real.
