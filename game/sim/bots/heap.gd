class_name KFHeap
extends RefCounted
## Binary min-heap of (priority, int value) pairs for path search.

var _prio: PackedFloat32Array = PackedFloat32Array()
var _vals: PackedInt32Array = PackedInt32Array()


func is_empty() -> bool:
	return _vals.is_empty()


func size() -> int:
	return _vals.size()


func push(priority: float, value: int) -> void:
	_prio.append(priority)
	_vals.append(value)
	var i: int = _vals.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if _prio[parent] <= _prio[i]:
			break
		_swap(i, parent)
		i = parent


func pop() -> int:
	var top: int = _vals[0]
	var last: int = _vals.size() - 1
	_prio[0] = _prio[last]
	_vals[0] = _vals[last]
	_prio.resize(last)
	_vals.resize(last)
	var i: int = 0
	var n: int = last
	while true:
		var l: int = 2 * i + 1
		var r: int = l + 1
		var smallest: int = i
		if l < n and _prio[l] < _prio[smallest]:
			smallest = l
		if r < n and _prio[r] < _prio[smallest]:
			smallest = r
		if smallest == i:
			break
		_swap(i, smallest)
		i = smallest
	return top


func _swap(a: int, b: int) -> void:
	var tp: float = _prio[a]
	_prio[a] = _prio[b]
	_prio[b] = tp
	var tv: int = _vals[a]
	_vals[a] = _vals[b]
	_vals[b] = tv
