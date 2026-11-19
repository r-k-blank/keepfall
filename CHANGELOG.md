# Changelog

## 0.1.0 — Faza 0: fundația (20.11.2026)

- Pivot de la „Piatra și Apele” la **Keepfall**. Prototipul v0.7 e arhivat (`_legacy/`, tag `arhiva-piatra-si-apele-v0.7`).
- **Pixel Forge:** toată arta e desenată prin cod (plăci de 8×8 cu autotile, Builder modular cu 15 cadre în două culori de echipă, UI, fundaluri parallax, iconița aplicației).
- **Simulare separată de grafică** (`game/sim/`): grilă de blocuri, generare deterministă din seed, mișcare pe grilă, integritate structurală cu bucăți care cad, reguli de construcție și săpat, copaci care cad.
- **Grafică:** randare pixel-perfect cu scalare întreagă, autotile, lumină în subteran cu actualizare locală, particule, tremur de cameră.
- **Controale:** touch cu proprietar unic pe fiecare deget (joystick plutitor, săritură, acțiune, bară, țintă pe hartă cu linie de construcție), tastatură și mouse pe PC.
- **Teste:** 584 de verificări în 6 suite, descoperite automat.
- **Android:** APK 57,7 MB, target API 36, minim Android 7.0, aliniere la paginile de 16 KB verificată, rulat pe emulator Android 16 la 60 FPS, cu săpat și construcție prin touch.

**Neverificat încă:** performanța pe Galaxy J4+, CI pe GitHub (lipsește contul), compatibilitatea pluginurilor de plată și reclame. Pe emulator, prima pornire imediat după boot a fost întreruptă de o recreare a activității Android. A doua pornire a mers. De verificat pe telefon.
