class_name Store
extends RefCounted
## Keeps the shop between visits. In a browser user:// is the browser's own storage.

static var path := "user://pasal_save.json"
static var _picked: Variant  ## kept alive while the browser's file window is open


static func save(sim: GameSim) -> bool:
	if not sim.can_save():
		return false
	# Write beside the old save and swap, so a crash never leaves half a file.
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(sim.to_data()))
	f.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK


## The saved shop, or {} when there is none that can be read.
static func read() -> Dictionary:
	return parse(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}


static func parse(text: String) -> Dictionary:
	var j := JSON.new()
	return j.data if j.parse(text) == OK and j.data is Dictionary else {}


static func in_browser() -> bool:
	return OS.has_feature("web")


static func will_last() -> bool:
	return OS.is_userfs_persistent()


static func download() -> void:
	JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(path), "pasal-save.json", "application/json")


## Lets the player pick a save file. got receives its contents as {}.
static func pick_file(got: Callable) -> void:
	_picked = JavaScriptBridge.create_callback(func(args: Array) -> void: got.call(parse(str(args[0]))))
	JavaScriptBridge.get_interface("window").pasalPicked = _picked
	JavaScriptBridge.eval("""(() => { const i = document.createElement('input'); i.type = 'file'; i.accept = '.json';
		i.onchange = () => i.files[0] && i.files[0].size < 5e6 && i.files[0].text().then(t => window.pasalPicked(t)); i.click(); })()""", true)
