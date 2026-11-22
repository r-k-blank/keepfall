class_name KFIntent
extends RefCounted
## One tick of player input, independent of the device that produced it.
## The simulation only ever sees intents, which keeps it network-ready.
## Bots produce intents too.

var move: Vector2 = Vector2.ZERO        ## x: run, y: ladder (-1 up) / drop (+1)
var jump_pressed: bool = false
var jump_held: bool = false
var use_held: bool = false              ## primary action held (dig, place, sword charge, bow draw)
var secondary_held: bool = false        ## shield / dagger / hammer
var special_pressed: bool = false       ## class special (Shield Rush, Rope Arrow, Scaffold)
var has_target: bool = false            ## an explicit cell was chosen (mouse / finger)
var target_cell: Vector2i = Vector2i.ZERO
var line_cells: Array[Vector2i] = []    ## cells newly crossed by a placement drag
var aim: Vector2 = Vector2.ZERO         ## aim direction (bow, bomb) or smart-cursor hint
var select_slot: int = -1
var place_blueprint: bool = false       ## confirm the selected blueprint at blueprint_cell
var blueprint_cell: Vector2i = Vector2i.ZERO
var choose_class: int = -1              ## class for the next spawn (applies now inside the own base)
var interact: bool = false              ## take or leave the crew seat of a siege engine
var respawn_request: bool = false       ## stuck: give up this life and respawn (no kill credit)
