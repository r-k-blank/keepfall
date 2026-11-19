# Minele uitate — 0.7

- [x] Generator v4 cu 2–3 camere de mină conectate, două scări și o cale de întoarcere la avanpost.
- [x] Opt configurații ale camerelor, selectate determinist după seed; aceeași sămânță reproduce aceeași lume.
- [x] Obiectivele opționale „Cercetează creasta” și „Găsește arhiva minerilor”, cu marcaje și progres EXP în HUD.
- [x] Progres salvat local; încărcare atomică și compatibilitate cu lumi vechi fără expediție.
- [x] Toate cele 20 de suite Godot trecute, inclusiv trasee fizice pe 128 de seed-uri și 3.300 verificări noi pentru 12 seed-uri.
- [x] 43 verificări de integrare pentru vizite, HUD, persistență, date corupte și resetarea progresului.
- [x] Capturi reale cu rendererul OpenGL, folosind personajele și resursele existente.
- [x] APK Android 0.7 exportat, semnătură validă și același certificat ca 0.6; versionCode 7, minSdk 24, ARMv7/ARM64.
- [ ] Performanță măsurată pe Galaxy J4+.

Deschide `Joaca.cmd`, alege clasa și generează o **lume nouă**, de exemplu cu seed-ul `MINELE-UITATE-2026`. Mina se află după turnuri, în partea dreaptă a lumii. Folosește scările pentru coborâre și întoarcere. Vizitarea marcajelor bifează automat obiectivele. Expediția rămâne disponibilă după recuperarea avanpostului.

Salvările vechi păstrează exact terenul lor. Pentru ele, jocul afișează misiunea originală; nu inventează camere sau obiective la încărcare. Hărțile și obiectivele funcționează offline și nu consumă cotă AI în timpul jocului.

Mecanismele cu apă, forturile, cele trei lăzi și cei trei apărători au fost păstrate. Harta rămâne la 144×48 celule. Generarea folosește șabloane de geometrie verificate și un selector pur, fără căutarea fizică grea în timpul generării pe telefon; traseele sunt verificate în teste cu corpul de 18×32, saltul și scările reale.

![Galeria și arhiva](../art/screenshots/v07-mine.png)

![Obiectivul de pe creastă](../art/screenshots/v07-ridge.png)

Integrarea locală a fost asistată prin agenți separați pentru geometrie, validarea salvărilor și controller. AILocal a executat o sarcină Antigravity reală pentru selectorul de variație: planificare, propunere de cod, teste, review și aplicare. Modelul gratuit a fost `gemini-3.8-flash-medium`, cu creditele suplimentare dezactivate. O cerere inițială mai mare a fost oprită când modelul a încercat un instrument interzis; permisiunile nu au fost relaxate.

Dovezi locale în `D:\AILocal\.ailocal`:

- Proiect inițial, toate cele 18 suite: `runtime-smoke/godot-checks/93e90129-dd1c-4f8b-9985-c8454d01d294.json`.
- Rulare AI reușită: `runs/352d5bbf-4639-40bb-8f41-d9d400291336/report.md`.
- Varianta 0.7, toate cele 20 de suite: `runtime-smoke/godot-checks/2a271e3d-b1d9-47f4-8cff-07d084638f62.json`.
- Copia de siguranță a surselor inițiale: `project-profiles/medieval/before-v07-8f65cfca-652e-453b-8a56-c1e74f0b24c6`.

Testele Godot au folosit execuție nativă autorizată, copii separate ale proiectului și directoare temporare pentru salvări. Ele nu sunt prezentate drept teste Podman. Capturile sunt din joc, nu imagini de concept.
