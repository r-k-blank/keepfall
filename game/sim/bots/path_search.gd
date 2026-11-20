class_name KFPathSearch
extends RefCounted
## One A* search that can run in slices: step() expands a bounded number of
## nodes, so a long search is spread over several ticks instead of freezing
## one frame on a slow phone. When the node budget runs out, the result is
## the path to the explored node closest to the goal.

var nav: KFNav
var goal: Vector2i
var done: bool = false
var _w: int = 0
var _g: Dictionary = {}
var _came: Dictionary = {}
var _closed: Dictionary = {}
var _heap: KFHeap = KFHeap.new()
var _best_key: int = 0
var _best_h: float = INF
var _expanded: int = 0
var _limit: int = 0


func start(source: KFNav, from: Vector2i, to: Vector2i, limit: int) -> void:
	nav = source
	goal = to
	_limit = limit
	nav.clear_cache()
	_w = nav.world.width
	var s: Vector2i = nav.landing(from)
	var key: int = s.y * _w + s.x
	_g = {key: 0.0}
	_best_key = key
	_best_h = nav.heuristic(s, to)
	_heap.push(_best_h, key)
	done = false


## Expands up to `budget` nodes. Returns true when the search is finished.
func step(budget: int) -> bool:
	var n: int = 0
	while not done and n < budget:
		if _heap.is_empty() or _expanded >= _limit:
			done = true
			break
		var key: int = _heap.pop()
		if _closed.has(key):
			continue
		_closed[key] = true
		_expanded += 1
		n += 1
		var node: Vector2i = Vector2i(key % _w, key / _w)
		var h: float = nav.heuristic(node, goal)
		if h < _best_h:
			_best_h = h
			_best_key = key
		if node == goal:
			_best_key = key
			done = true
			break
		var base_g: float = _g[key]
		for edge: Array in nav.neighbors(node.x, node.y):
			var nk: int = int(edge[1]) * _w + int(edge[0])
			if _closed.has(nk):
				continue
			var ng: float = base_g + float(edge[3])
			if ng < float(_g.get(nk, INF)):
				_g[nk] = ng
				_came[nk] = [key, int(edge[2])]
				_heap.push(ng + nav.heuristic(Vector2i(edge[0], edge[1]), goal), nk)
	return done


func result() -> Array[Vector3i]:
	var path: Array[Vector3i] = []
	var cur: int = _best_key
	while _came.has(cur):
		var info: Array = _came[cur]
		path.push_front(Vector3i(cur % _w, cur / _w, int(info[1])))
		cur = int(info[0])
	return path
