extends RefCounted

# Only the worker touches this grid. Inputs are value types and obstacle
# snapshots that the main thread replaces wholesale on terrain changes.
var grid := AStarGrid2D.new()
var points := PackedVector2Array()
var breach := false
var revision := -1

func search(version: int,region: Rect2i,cell_size: int,blocks: Array[Rect2i],walls: Array[Vector2i],start: Vector2,goal: Vector2) -> void:
	if revision!=version:
		grid.region = region
		grid.cell_size = Vector2.ONE*cell_size
		grid.offset = grid.cell_size*0.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.jumping_enabled = true
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		grid.update()
		grid.fill_solid_region(region,false)
		for rect in blocks:
			grid.fill_solid_region(rect,true)
		revision = version
	var a := Vector2i((start/cell_size).floor())
	var b := Vector2i((goal/cell_size).floor())
	points = PackedVector2Array()
	breach = false
	if not region.has_point(a) or not region.has_point(b):
		return
	var solid_a := grid.is_point_solid(a)
	var solid_b := grid.is_point_solid(b)
	grid.set_point_solid(a,false)
	grid.set_point_solid(b,false)
	points = grid.get_point_path(b,a)
	if points.is_empty() and not walls.is_empty():
		breach = true
		for cell in walls:
			grid.set_point_solid(cell,false)
		points = grid.get_point_path(b,a)
		for cell in walls:
			grid.set_point_solid(cell)
	grid.set_point_solid(a,solid_a)
	grid.set_point_solid(b,solid_b)
	points.reverse()
	points = points.slice(1)
