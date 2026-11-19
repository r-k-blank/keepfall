# Alergare v0.6 — prompturi și surse

Asseturi finale create cu instrumentul imagegen integrat, pe baza unui ghid de poziții desenat în Godot. Ghidul fixează ordinea pașilor și diferențiază piciorul apropiat de cel îndepărtat; figurile finale au câte 12 cadre, pe o grilă 6 × 2. Primele două variante au fost respinse: repetau prea mult poziția picioarelor și schimbau mâna uneltei.

Surse finale: [archer-run-v6.png](../game/assets/archer-run-v6.png) și [builder-run-v6.png](../game/assets/builder-run-v6.png). [Ghidul de poziții](concepts/run-pose-guide-v06.png) este o referință tehnică, nu un asset afișat în joc. Arcul este prins pe spate, iar ciocanul la centură în alergare; acțiunile folosesc cadrele lor cu unealta în mână.

## archer

```text
Use case: sketch-to-render.
Repaint the provided 12-pose animation layout as finished game pixel art on TRUE TRANSPARENT background. It is a 6-column 2-row run cycle, ordered top row left-to-right then bottom row. Preserve the 12 different limb positions EXACTLY; this is animation, not 12 independent running illustrations. Blue skeleton leg is the NEAR leg in the foreground; red leg is FAR behind. Render NEAR leg light gray-brown, FAR leg very dark brown. Thus TOP LEFT has light leg forward / dark leg folded behind, while BOTTOM LEFT has DARK leg forward / LIGHT leg folded behind. At top and bottom cell3 the supporting foot is directly BELOW the hip; follow that pose. Both legs must keep their identities through the full cycle.
Costume and style: original 2D medieval side-scrolling game, textured pixel art, crisp dark outline, readable simple clusters at 40 logical pixels tall. Adult human proportions like reference, NOT chibi. Stable torso and head registration. All figures face RIGHT. Repaint gray torso/head and bones completely. Remove all guide labels, lines, dots, ground, grid, background and colors. No floor or shadow. Keep exactly the 6x2 square-cell layout and leave 20px transparent margin in each cell. Whole body fully visible, scale consistent.
Arms counter-swing freely in natural running. No object held in either hand; hands stay empty in all12 frames. This removes tool discontinuities.
Character: adult medieval male archer, maroon hood around head, calm serious face, olive green belted leather tunic, gray-brown trousers and brown leather boots. A quiver of pale arrows and the wooden bow are SECURELY STRAPPED TO HIS BACK in all frames, bow does not swing. Keep free arms compact with bent elbows. Do not aim a bow.
```

## builder

```text
Use case: sketch-to-render.
Repaint the provided 12-pose animation layout as finished game pixel art on TRUE TRANSPARENT background. It is a 6-column 2-row run cycle, ordered top row left-to-right then bottom row. Preserve the 12 different limb positions EXACTLY; this is animation, not 12 independent running illustrations. Blue skeleton leg is the NEAR leg in the foreground; red leg is FAR behind. Render NEAR leg light gray-brown, FAR leg very dark brown. Thus TOP LEFT has light leg forward / dark leg folded behind, while BOTTOM LEFT has DARK leg forward / LIGHT leg folded behind. At top and bottom cell3 the supporting foot is directly BELOW the hip; follow that pose. Both legs must keep their identities through the full cycle.
Costume and style: original 2D medieval side-scrolling game, textured pixel art, crisp dark outline, readable simple clusters at 40 logical pixels tall. Adult human proportions like reference, NOT chibi. Stable torso and head registration. All figures face RIGHT. Repaint gray torso/head and bones completely. Remove all guide labels, lines, dots, ground, grid, background and colors. No floor or shadow. Keep exactly the 6x2 square-cell layout and leave 20px transparent margin in each cell. Whole body fully visible, scale consistent.
Arms counter-swing freely in natural running. No object held in either hand; hands stay empty in all12 frames. This removes tool discontinuities.
Character: sturdy adult medieval male builder, short brown hair, beard, off-white linen cap, mustard yellow shirt with rolled sleeves, dark brown leather apron and belt pouches, gray-brown trousers and brown boots. A SMALL HAMMER is SECURELY TUCKED INTO HIS BELT at the rear hip in ALL12 frames, never in the hands. Natural easy running with free counter-swinging arms, no high exaggerated knees.
```

