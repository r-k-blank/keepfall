# Asseturi vizuale v0.2

Create cu instrumentul integrat imagegen, folosind skillul imagegen. PNG-urile originale sunt păstrate în game/assets și folosite de joc. Atlasurile sunt împărțite în cadre la încărcare.

## hero_v2

```text
Use case: stylized-concept
Asset type: production transparent pixel-art sprite animation atlas for an original 2D medieval Android platform adventure.
Primary request: EXACTLY SIX COLUMNS and THREE ROWS of equal square animation cells, 18 full-body sprites total. Wide 2:1 canvas. Every cell contains the SAME compact adult medieval engineer-adventurer facing RIGHT in strict side view. Short deep-teal hooded cloak, leather tunic and belt, copper details, dark boots, visible warm face, small hammer in hand. Strong charming silhouette, clear head/hands/feet. Original design.
Grid layout: row 1 six successive frames of a complete RUN cycle (contact, down, passing, opposite contact, down, passing), clear alternating legs and arm swing. Row 2 cells 1-2 two subtle IDLE poses; cells 3-4 JUMP rising then FALLING; cells 5-6 landing compression and recovery. Row 3 cells 1-4 hammer ATTACK sequence anticipation, overhead windup, forward strike, follow-through; cells 5-6 working hammer swing.
Style: beautiful professional game-ready pixel art with consistent chunky pixel clusters, dark selective outlines, warm highlights, restrained palette and clear volume. Approximately a 48-pixel-tall character enlarged with nearest-neighbor appearance, NOT smooth illustration or tiny blurry pixels. Readable at phone scale.
Composition constraints: rigid invisible 6 by 3 grid, each sprite entirely inside its own cell with generous transparent padding. All sprites SAME scale, same feet baseline at 88% of cell height, same body center x=50% of cell. Whole character and weapon visible, no cropped limbs. Absolutely NO floor, shadows, background, grid lines, dividers, labels, letters, numbers, UI, logos or watermark. Actual alpha transparent background everywhere except character pixels. No Terraria or KAG characters. No overlapping neighboring cells.
```

## terrain_v2

```text
Use case: stylized-concept
Asset type: production 4-column by 4-row pixel-art texture and prop atlas for an original medieval 2D side-scrolling Android game.
Primary request: EXACTLY 16 equal square cells on a square image, invisible rigid 4x4 grid. Original professional cohesive pixel art, broad readable pixel clusters, gentle warm sunlight, warm limestone, rich brown soil, moss green, deep teal accents and aged copper. Consistent apparent 32x32 source-pixel density per tile/object, enlarged crisply.
Row 1, left to right: [1] full square soil block with a thick lush grassy top edge, no sky; [2] full square underground soil with small clustered embedded stones and gentle strata, no grass; [3] full square warm limestone masonry, irregular hand-hewn blocks, shaded mortar and occasional moss; [4] full square reinforced dark stone foundation with bronze rivets and a distinct engineered edge.
Row 2 left to right: [1] full square heavy timber construction block with visible beams and wood grain; [2] horizontal wooden platform occupying top quarter, supports below, remaining area transparent; [3] climbable wooden ladder full height, transparent between rungs and outside rails; [4] rough medieval timber barricade with diagonal stakes, transparent silhouette.
Row 3 left to right: [1] charming medieval timber-and-limestone millhouse facade with tiled roof and warm little window, a standalone full building in its cell on transparent background; [2] detailed large wooden water wheel front face with open spaces between spokes, transparent background; [3] limestone medieval watchtower with crenellations and a teal pennant, full object on transparency; [4] mature leafy oak tree with irregular clustered canopy and visible trunk, full object on transparency.
Row 4 left to right: [1] copper sluice valve wheel on a little stone support, transparency; [2] timber supply crate with metal straps, transparency; [3] stout closed wooden sluice gate framed in stone and copper, full object on transparency; [4] small varied clump of grasses, ferns and stones, transparency.
Constraints: Each cell precisely aligned, no object spans cells. Row 1 and wooden block are completely filled seamlessly to every cell edge; no borders, bevel buttons, gaps, frames or drop shadows. Isolated objects fill around 85% of their cell with generous clear padding. No grid lines, labels, text, icons, UI, watermark, copied game assets. Actual alpha transparency for cutout objects and unused parts of the sheet. Crisp pixel-art game assets, not photorealism or smooth 3D.
```

## background_v2

```text
Use case: stylized-concept
Asset type: production landscape background plate for an original pixel-art medieval 2D side-scrolling Android game.
Primary request: a lush and inviting river valley of pale limestone cliffs, old aqueduct arches, distant medieval towers and layered forest in warm late-afternoon light. An original memorable world for an engineering adventure about mills, canals and stone forts. A winding turquoise river far below, mossy ruins, soft cloud banks, distant copper roof accents. Quiet atmospheric depth.
Style: beautiful professional pixel art with coherent broad pixel clusters, controlled palette, crisp nearest-neighbor enlarged appearance, selective dithering, no fuzzy painterly brush strokes. Approximately 640x320 logical pixels enlarged 3x. Rich forest greens and teal shadows, cream-gold limestone, restrained amber sun highlights. Detailed enough to be inviting, grouped enough to read behind a player on a phone.
Composition: wide 2:1 seamless-feeling landscape, orthographic side-scroller background. Most detail in distant middle and lower bands; upper sky is calm. Mountains and towers recede across layers. No close foreground building or playable terrain. No characters, no UI, no controls, no lettering, no logo, no watermark. Do not copy Terraria or KAG assets or composition. Full opaque background.
```
