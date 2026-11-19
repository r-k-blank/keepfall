class_name KFIntent
extends RefCounted
## One tick of player input, independent of the device that produced it.
## The simulation only ever sees intents, which keeps it network-ready.

var move: Vector2 = Vector2.ZERO        ## x: run, y: ladder (-1 up) / drop (+1)
var jump_pressed: bool = false
var jump_held: bool = false
var use_held: bool = false              ## primary action held (dig / smart place)
var has_target: bool = false            ## an explicit cell was chosen (mouse / finger)
var target_cell: Vector2i = Vector2i.ZERO
var line_cells: Array[Vector2i] = []    ## cells newly crossed by a placement drag
var aim: Vector2 = Vector2.ZERO         ## direction for the smart cursor
var select_slot: int = -1
