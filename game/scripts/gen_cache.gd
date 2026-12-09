class_name GenCache
extends RefCounted
## Pictures the game paints for itself while it loads (tyre marks, the soft-
## edged copies of the photos) take a second or more of work each time. The
## first time, each is kept on disk (user://cache/gen/); after that it is read
## back in a few milliseconds. A picture is made again when the files it
## depends on change (their modified times are its key), or after VERSION.

const DIR := "user://cache/gen/"
const VERSION := 2


## The image `id`, from the cache if `depends` (res:// files: the script that
## paints it, the photo it starts from) have not changed since, else made by
## `make` (returns an Image) and kept.
static func image(id: String, depends: Array, make: Callable) -> Image:
	var key := _key(id, depends)
	var path := DIR + id.validate_filename() + ".res"
	if ResourceLoader.exists(path) and not "--no-gen-cache" in OS.get_cmdline_user_args():
		var kept := ResourceLoader.load(path, "Image", ResourceLoader.CACHE_MODE_IGNORE) as Image
		if kept and kept.get_meta("key", "") == key:
			return kept
	var img: Image = make.call()
	if img != null and DirAccess.make_dir_recursive_absolute(DIR) == OK:
		img.set_meta("key", key)
		# A second game instance can read or build the same entry. Publish the
		# whole file at once so another reader never sees a partial resource.
		var temp := "%s.%d-%d.res" % [path, OS.get_process_id(), Time.get_ticks_usec()]
		if ResourceSaver.save(img, temp, ResourceSaver.FLAG_COMPRESS) != OK \
				or DirAccess.rename_absolute(temp, path) != OK:
			if FileAccess.file_exists(temp):
				DirAccess.remove_absolute(temp)
	return img


static func _key(id: String, depends: Array) -> String:
	var key := "%s|%d" % [id, VERSION]
	for file: String in depends:
		key += "|%s:%d" % [file, FileAccess.get_modified_time(file) if FileAccess.file_exists(file) else -1]
	return key.md5_text()
