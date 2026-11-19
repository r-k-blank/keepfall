# Asseturi pentru clase v0.3

Generate cu instrumentul integrat imagegen. PNG-uri: game/assets/sword-atlas-v3.png, archer-atlas-v3.png, builder-atlas-v3.png.

## sword_v3

```text
Use case: stylized-concept
Asset type: production transparent pixel-art animation sprite atlas for an original 2D side-scrolling medieval Android game.
Canvas: wide 8:3 aspect ratio, EXACTLY 8 COLUMNS and 3 ROWS, 24 equal square cells, invisible rigid grid. Every sprite faces RIGHT in strict side-on orthographic view, same scale.
Animation row 1: EIGHT sequential frames of one coherent complete RUN cycle: right contact, recoil, passing, flight, left contact, recoil, passing, flight. Upright relaxed torso with controlled forward lean, natural alternating legs, arms respond to equipment. Do not repeat the same leading leg. Head, shoulders, hips stay nearly at the same horizontal anchor and body height throughout the run. No crouch-running, no exaggerated lunging or bouncing.
Animation row 2: cells1-2 IDLE, cell3 JUMP RISE, cell4 FALL, cells5-6 very subtle LAND/RECOVER, cells7-8 relaxed READY poses.
Animation row 3: cells1-4 the role-specific attack: anticipation, preparation, impact/release, recovery. cells5-6 role-specific work/recovery; cells7-8 role-specific guard/aim poses.
Art: original charming professional pixel art, clear 40-48 pixel logical character height enlarged crisply, moderate detail and broad color clusters, dark selective outlines, restrained highlights. Practical medieval silhouette easy to read on a phone. Match a limestone-and-forest medieval engineering adventure, do not copy characters from other games.
Alignment CRITICAL: identical scale in all cells, hip center at x50%, head center about x54%, foot ground line at y88% of each cell for grounded poses. Invisible fixed frame boxes with transparent padding; all limbs and equipment fully inside each cell, never touching neighbors. Preserve the exact same outfit, body proportions and face across all24frames.
No labels, grid lines, captions, letters, UI, watermarks, floor, cast shadow or background. Genuine alpha transparency outside sprite pixels.

Character: a sturdy adult medieval swordsman wearing a short slate-blue tabard over steel chainmail, leather boots and belt, a small open-faced steel helmet. His RIGHT hand holds a straight one-handed steel SWORD; his other arm has a compact wooden-and-steel round SHIELD. No hammer, no axe, no bow, no flowing long cape. Strong distinct silhouette.
Row3 attackcells1-4: sword windup, raised blade, decisive forward slash, recovery. Workcells5-6: recovering stance and alert stance. Guardcells7-8: shield raised in front, then braced shield block. Shield stays readable, sword stays attached correctly to hand.
```

## archer_v3

```text
Use case: stylized-concept
Asset type: production transparent pixel-art animation sprite atlas for an original 2D side-scrolling medieval Android game.
Canvas: wide 8:3 aspect ratio, EXACTLY 8 COLUMNS and 3 ROWS, 24 equal square cells, invisible rigid grid. Every sprite faces RIGHT in strict side-on orthographic view, same scale.
Animation row 1: EIGHT sequential frames of one coherent complete RUN cycle: right contact, recoil, passing, flight, left contact, recoil, passing, flight. Upright relaxed torso with controlled forward lean, natural alternating legs, arms respond to equipment. Do not repeat the same leading leg. Head, shoulders, hips stay nearly at the same horizontal anchor and body height throughout the run. No crouch-running, no exaggerated lunging or bouncing.
Animation row 2: cells1-2 IDLE, cell3 JUMP RISE, cell4 FALL, cells5-6 very subtle LAND/RECOVER, cells7-8 relaxed READY poses.
Animation row 3: cells1-4 the role-specific attack: anticipation, preparation, impact/release, recovery. cells5-6 role-specific work/recovery; cells7-8 role-specific guard/aim poses.
Art: original charming professional pixel art, clear 40-48 pixel logical character height enlarged crisply, moderate detail and broad color clusters, dark selective outlines, restrained highlights. Practical medieval silhouette easy to read on a phone. Match a limestone-and-forest medieval engineering adventure, do not copy characters from other games.
Alignment CRITICAL: identical scale in all cells, hip center at x50%, head center about x54%, foot ground line at y88% of each cell for grounded poses. Invisible fixed frame boxes with transparent padding; all limbs and equipment fully inside each cell, never touching neighbors. Preserve the exact same outfit, body proportions and face across all24frames.
No labels, grid lines, captions, letters, UI, watermarks, floor, cast shadow or background. Genuine alpha transparency outside sprite pixels.

Character: a lean adult medieval archer in a short dark burgundy hood and moss-green light leather tunic, brown boots, quiver on the back. Holds a curved wooden BOW and arrows; no hammer, no sword, no shield. No big flying cloak. Distinct light mobile silhouette.
Row3 attackcells1-4: nock arrow, draw bow toward right, RELEASE arrow with bow arm extended, bow lowers in recovery. Workcells5-6: nocking another arrow and ready stance. Aimcells7-8: bow raised toward RIGHT with light draw, then FULL DRAW aimed toward RIGHT. Bow has a coherent curved wooden limb and visible string in each pose. No free-floating arrows outside frame.
```

## builder_v3

```text
Use case: stylized-concept
Asset type: production transparent pixel-art animation sprite atlas for an original 2D side-scrolling medieval Android game.
Canvas: wide 8:3 aspect ratio, EXACTLY 8 COLUMNS and 3 ROWS, 24 equal square cells, invisible rigid grid. Every sprite faces RIGHT in strict side-on orthographic view, same scale.
Animation row 1: EIGHT sequential frames of one coherent complete RUN cycle: right contact, recoil, passing, flight, left contact, recoil, passing, flight. Upright relaxed torso with controlled forward lean, natural alternating legs, arms respond to equipment. Do not repeat the same leading leg. Head, shoulders, hips stay nearly at the same horizontal anchor and body height throughout the run. No crouch-running, no exaggerated lunging or bouncing.
Animation row 2: cells1-2 IDLE, cell3 JUMP RISE, cell4 FALL, cells5-6 very subtle LAND/RECOVER, cells7-8 relaxed READY poses.
Animation row 3: cells1-4 the role-specific attack: anticipation, preparation, impact/release, recovery. cells5-6 role-specific work/recovery; cells7-8 role-specific guard/aim poses.
Art: original charming professional pixel art, clear 40-48 pixel logical character height enlarged crisply, moderate detail and broad color clusters, dark selective outlines, restrained highlights. Practical medieval silhouette easy to read on a phone. Match a limestone-and-forest medieval engineering adventure, do not copy characters from other games.
Alignment CRITICAL: identical scale in all cells, hip center at x50%, head center about x54%, foot ground line at y88% of each cell for grounded poses. Invisible fixed frame boxes with transparent padding; all limbs and equipment fully inside each cell, never touching neighbors. Preserve the exact same outfit, body proportions and face across all24frames.
No labels, grid lines, captions, letters, UI, watermarks, floor, cast shadow or background. Genuine alpha transparency outside sprite pixels.

Character: an adult medieval builder wearing an ochre-yellow short work tunic, dark leather apron, brown boots, cloth cap, toolbelt with a little pouch and gloves. Holds a modest carpenter's HAMMER, not a giant fantasy weapon. No sword, no bow, no shield, no long flapping cloak. Practical sturdy distinct silhouette.
Row3 attackcells1-4: hammer pulls back, raised hammer, forward hammer impact, recovery. Workcells5-6: controlled downward building/repair hammer strokes. Readycells7-8: inspecting a small wooden plan and holding a tool ready. Hammer size and head/hip anchors remain consistent.
```

## Finisarea transparenței constructorului

```text
Use case: background-extraction
Edit target: the attached 8-column by 3-row builder animation sprite atlas.
Change ONLY the background: remove ALL brown/gold mottled backdrop and halos. Make every pixel outside the 24 builder silhouettes genuinely fully transparent alpha=0, including all gutters between frames. Preserve the characters, weapons, clothing, frame positions, 8x3 grid, exact canvas dimensions and ALL individual poses. Character pixels must stay fully opaque with clean hard pixel-art edges. Do not repaint, resize, rearrange, relight or redraw the sprites. No shadows or new backdrop. This is a game sprite sheet and must composite cleanly over arbitrary scenery.
```
