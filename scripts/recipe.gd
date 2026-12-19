extends Resource

@export var id: String
@export var title: String
@export_enum("Pack","Workbench","Deconstructor") var station: String
@export var costs: Dictionary
@export var output: String
@export var amount := 1
@export var deconstruct := false
@export var refill := false

func matches(materials: Dictionary) -> bool:
	return materials.has_all(costs.keys()) and (not refill or materials.has(output))
