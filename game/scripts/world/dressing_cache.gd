class_name DressingCache
extends RefCounted
## The street scatter uses a fixed seed and several large triangle queries.
## Keep its indexed surfaces between visits. Materials, lights, collision and
## movable objects always come from the current scene. No object deserialisation.

const FOLDER := "user://cache/scatter/"
const VERSION := 1
const INPUTS := [
	"res://assets/town/town.gltf",
	"res://assets/town/town.bin",
	"res://scripts/town.gd",
	"res://scripts/world/small_props.gd",
	"res://scripts/world/town_detail.gd",
	"res://scripts/world/road_detail.gd",
	"res://scripts/world/county_road.gd",
	"res://scripts/world/fallen_tree.gd",
	"res://scripts/world/mill_road_ground.gd",
	"res://scripts/world/world_pass.gd",
	"res://scripts/mill/mill_kit.gd",
]
const MAX_BYTES := 16000000

var _path: String
var _key: String
var _enabled := false


func _init(label: String, town: Node3D) -> void:
	_path = FOLDER + label + ".dat"
	# The geometry tools may call a builder on just one test lot.
	if not town.is_inside_tree() or "--no-gen-cache" in OS.get_cmdline_user_args():
		return
	_enabled = true
	var version := "%s/%d/%s" % [label, VERSION, Engine.get_version_info().hex]
	var sources := INPUTS.duplicate()
	if OS.has_feature("template"):
		var exe := OS.get_executable_path()
		sources = [exe, exe.get_basename() + ".pck"]
	for path: String in sources:
		if FileAccess.file_exists(path):
			version += "/%s" % FileAccess.get_modified_time(path)
	_key = version.md5_text()


func restore(kits: Dictionary) -> Dictionary:
	if not _enabled or not FileAccess.file_exists(_path):
		return {}
	var file := FileAccess.open(_path, FileAccess.READ)
	if not file or file.get_length() < 72 or file.get_length() > MAX_BYTES:
		return {}
	if file.get_buffer(32).get_string_from_ascii() != _key:
		return {}
	var digest := file.get_buffer(32)
	var size := file.get_32()
	var data := file.get_buffer(file.get_length() - file.get_position())
	if size < 1 or size > MAX_BYTES or _checksum(data) != digest:
		return {}
	var entry: Dictionary = bytes_to_var(data.decompress(size, FileAccess.COMPRESSION_ZSTD))
	for cell: Variant in entry.batches:
		var kit := MillKit.new()
		kit.indexed = entry.batches[cell]
		kits[cell] = kit
	return entry.stats


func save(kits: Dictionary, stats: Dictionary) -> void:
	if not _enabled or DirAccess.make_dir_recursive_absolute(FOLDER) != OK:
		return
	var batches := {}
	for cell: Variant in kits:
		var kit: MillKit = kits[cell]
		if not kit._shapes.is_empty():
			return
		batches[cell] = kit.indexed
	var plain := var_to_bytes({"stats": stats, "batches": batches})
	if plain.size() > MAX_BYTES:
		return
	var data := plain.compress(FileAccess.COMPRESSION_ZSTD)
	var temp := "%s.%d-%d" % [_path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return
	file.store_buffer(_key.to_ascii_buffer())
	file.store_buffer(_checksum(data))
	file.store_32(plain.size())
	file.store_buffer(data)
	file.close()
	if DirAccess.rename_absolute(temp, _path) != OK:
		DirAccess.remove_absolute(temp)


static func _checksum(data: PackedByteArray) -> PackedByteArray:
	var checksum := HashingContext.new()
	checksum.start(HashingContext.HASH_SHA256)
	checksum.update(data)
	return checksum.finish()
