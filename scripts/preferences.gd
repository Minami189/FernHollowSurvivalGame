extends RefCounted

const PATH := "user://preferences.cfg"
const BUSES := ["Music","Game"]
static var levels := [100,100]
static var skip := false

static func load_settings() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	skip = file.get_value("play","skip",false)
	for i in 2:
		if AudioServer.get_bus_index(BUSES[i])<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,BUSES[i])
		adjust(i,file.get_value("audio",BUSES[i],100))

static func adjust(i: int,value: int) -> void:
	levels[i] = clampi(value,0,150)
	var bus := AudioServer.get_bus_index(BUSES[i])
	AudioServer.set_bus_mute(bus,levels[i]==0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxi(1,levels[i])/100.0))

static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("play","skip",skip)
	for i in 2:
		file.set_value("audio",BUSES[i],levels[i])
	if file.save(PATH)!=OK:
		push_warning("Could not save preferences")
