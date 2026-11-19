# Animații pe cadre v0.5

Generate cu instrumentul integrat imagegen, folosind skillul imagegen. Imaginile de referință sunt atlasurile originale ale proiectului. PNG-urile finale sunt salvate în game/assets; sprite-urile sunt pregătite la încărcare, fără rescrierea imaginilor.

## sword

```text
Use case: stylized-concept
Asset type: production pixel-art character animation sprite sheet, transparent PNG.
Reference image role: character design and palette only. Make a NEW animation sheet, not the old poses.
Composition: EXACTLY 8 columns and 3 rows, 24 equal square cells, a strict invisible regular grid. Canvas wide 8:3 ratio. One COMPLETE FULL BODY character in each cell, every character faces RIGHT. Keep the helmet/hood, shoulders, hip center, proportions and pixel scale consistent in every cell. Feet baseline at 90% cell height. Transparent padding on every cell; no sprite may cross its cell boundary. Anatomically believable natural gait with ordinary heel-to-toe foot roll and knees bending forward. No detached limbs, no bent rubber legs, no exaggerated high knees, no long lunges, no crouch running. Torso nearly upright. Arms respond to held equipment. Modest natural vertical motion, same hip anchor, no resizing between frames. Crisp professionally drawn pixel clusters with texture matching the reference, readable at a 40-pixel character height.
ROW 1: eight consecutive frames of ONE COMPLETE RUN CYCLE: right heel contact, right compression, left leg passing, flight, LEFT heel contact, left compression, right leg passing, flight. Right and left legs must visibly alternate, not repeat the same leading leg. Ground contact is horizontal with weight over the supporting foot; rear heel lifts naturally. No floor, no cast shadow, no dust.
ROW 2: eight consecutive frames of ONE COMPLETE CAREFUL WALK CYCLE with the upper-body held-action pose specified below. Alternating steps with low foot clearance, modest step length, no skating, no frozen legs.
ROW 3: eight consecutive frames of ONE COMPLETE BACKWARD WALK CYCLE: body and weapon still face RIGHT, feet carefully step toward LEFT. Upper body keeps the same held-action pose as row 2; look right. Natural backward stepping, modest steps.
No labels, no text, no numbers, no visible grid, no UI, no background. Genuine alpha outside sprites. This is functional game animation, not concept pose variations.
Character: the SAME steel-helmeted medieval swordsman as reference, blue short tabard and chainmail, brown boots, straight steel sword in right hand, compact round wooden-and-steel shield in left. Row 1 RUN: sword held low and forward, shield close to body, natural relaxed brisk run. Rows 2 and 3 HELD ACTION: shield raised steadily in front of chest and face, sword ready beside it. The eight frames must show actual leg animation while defending, not eight static shield poses. Preserve the face, colors, armor and original art style.
```

## archer

```text
Use case: stylized-concept
Asset type: production pixel-art character animation sprite sheet, transparent PNG.
Reference image role: character design and palette only. Make a NEW animation sheet, not the old poses.
Composition: EXACTLY 8 columns and 3 rows, 24 equal square cells, a strict invisible regular grid. Canvas wide 8:3 ratio. One COMPLETE FULL BODY character in each cell, every character faces RIGHT. Keep the helmet/hood, shoulders, hip center, proportions and pixel scale consistent in every cell. Feet baseline at 90% cell height. Transparent padding on every cell; no sprite may cross its cell boundary. Anatomically believable natural gait with ordinary heel-to-toe foot roll and knees bending forward. No detached limbs, no bent rubber legs, no exaggerated high knees, no long lunges, no crouch running. Torso nearly upright. Arms respond to held equipment. Modest natural vertical motion, same hip anchor, no resizing between frames. Crisp professionally drawn pixel clusters with texture matching the reference, readable at a 40-pixel character height.
ROW 1: eight consecutive frames of ONE COMPLETE RUN CYCLE: right heel contact, right compression, left leg passing, flight, LEFT heel contact, left compression, right leg passing, flight. Right and left legs must visibly alternate, not repeat the same leading leg. Ground contact is horizontal with weight over the supporting foot; rear heel lifts naturally. No floor, no cast shadow, no dust.
ROW 2: eight consecutive frames of ONE COMPLETE CAREFUL WALK CYCLE with the upper-body held-action pose specified below. Alternating steps with low foot clearance, modest step length, no skating, no frozen legs.
ROW 3: eight consecutive frames of ONE COMPLETE BACKWARD WALK CYCLE: body and weapon still face RIGHT, feet carefully step toward LEFT. Upper body keeps the same held-action pose as row 2; look right. Natural backward stepping, modest steps.
No labels, no text, no numbers, no visible grid, no UI, no background. Genuine alpha outside sprites. This is functional game animation, not concept pose variations.
Character: the SAME maroon-hooded medieval archer as reference, green leather tunic, gray-brown trousers, brown boots, quiver and wooden longbow. Row 1 RUN: bow carried lowered, natural relaxed brisk run. Rows 2 and 3 HELD ACTION: bow FULLY DRAWN aiming RIGHT horizontally, front arm extended, rear hand at cheek, one arrow nocked, stable relaxed shoulders. The eight frames must show actual leg animation while aiming, not eight static firing poses. Preserve the face, colors, outfit and original art style.
```

