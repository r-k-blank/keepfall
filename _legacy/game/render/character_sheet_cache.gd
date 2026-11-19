class_name PACharacterSheetCache
extends Resource
## Native Godot storage for offline atlas measurements and masked textures.
## The original PNGs remain source artwork; this generated resource avoids
## interpreting their pixels during mobile startup.
@export var data: Dictionary = {}
