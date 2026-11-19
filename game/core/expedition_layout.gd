class_name PAExpeditionLayout
extends RefCounted
## Pure seeded selector for the eight geometry templates vetted by the builder.

const VARIANT_COUNT: int = 8


static func pick(seed_text: String) -> Dictionary:
	var clean: String = seed_text.strip_edges()
	if clean.is_empty():
		clean = "PIATRA-001"
	clean = clean.substr(0, 64)

	var hash_val: int = 2166136261
	var bytes: PackedByteArray = clean.to_utf8_buffer()
	for byte: int in bytes:
		hash_val = (hash_val ^ byte) & 0xFFFFFFFF
		hash_val = (hash_val * 16777619) & 0xFFFFFFFF

	return {"variant": hash_val % VARIANT_COUNT}
