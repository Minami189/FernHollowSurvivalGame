extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Art = preload("res://scripts/hud_art.gd")
const LENGTH := 120.0
const CAPACITY := 120.0
const SECONDS := 60.0
var points := {}
var start := Vector2.INF

static func cost(a: Vector2,b: Vector2) -> int:
	return ceili(a.distance_to(b)/LENGTH)

func valid(a: Vector2,b: Vector2) -> bool:
	if not points.has(a) or not points.has(b) or points[b].kind!="post" or points[b].wire_from.is_finite():
		return false
	# A disconnected chain may be reattached, but never to one of its descendants.
	for i in points.size():
		if a==b:
			return false
		a = points[a].wire_from
		if not points.has(a):
			return true
	return false

func link(g,a: Vector2,b: Vector2,bag: Pack) -> bool:
	if not valid(a,b) or not bag.spend("light_wire",cost(a,b)):
		return false
	points[b].wire_from = a
	g.queue_redraw()
	return true

func unplug(g,b: Vector2) -> void:
	if not points.has(b) or not points[b].wire_from.is_finite():
		return
	var count := cost(points[b].wire_from,b)
	points[b].wire_from = Vector2.INF
	while count>0:
		var amount := mini(count,Pack.CATALOG.light_wire.stack_limit)
		g.field.spawn_drop(Pack.make("light_wire",amount),b)
		count -= amount
	g.queue_redraw()

func detach(g,p: Vector2) -> void:
	if not points.has(p):
		return
	for b in points:
		if b==p or points[b].wire_from==p:
			unplug(g,b)

func refuel(g) -> void:
	if g.field.guest():
		return
	var children := {}
	for post in points.values():
		var source: Vector2 = post.wire_from
		if source.is_finite():
			if not children.has(source):
				children[source] = []
			children[source].append(post)
	for box in g.plant_boxes:
		if not children.has(box.position) or (g.arena.coop!=null and g.arena.coop.editors.has(box.chest_id)):
			continue
		var stock: Pack = g.field.storage.get(box.chest_id)
		if not stock or not stock.total("glow"):
			continue
		# Breadth first. Each post has a single input, so rooted runs cannot cycle.
		var order: Array = children[box.position].duplicate()
		var missing := 0.0
		var i := 0
		while i<order.size():
			var post = order[i]
			missing += maxf(0,CAPACITY-post.fuel)
			if children.has(post.position):
				order.append_array(children[post.position])
			i += 1
		# Split a whole fuel unit between adjacent posts without wasting the excess.
		var units := mini(stock.total("glow"),floori(missing/SECONDS))
		if units>0 and stock.spend("glow",units):
			var left := units*SECONDS
			for post in order:
				var fill := minf(left,maxf(0,CAPACITY-post.fuel))
				post.fuel += fill
				left -= fill
				post.queue_redraw()
				if left<=0:
					break

func nearest(p: Vector2) -> Vector2:
	var best := Vector2.INF
	var radius := 32.0
	for site in points:
		var distance := p.distance_to(site+Vector2.UP*(19 if points[site].kind=="post" else 10))
		if distance<radius:
			radius = distance
			best = site
	return best

func click(g,p: Vector2,right: bool) -> void:
	var target := nearest(p)
	var f = g.field
	if right and start.is_finite():
		start = Vector2.INF
		return
	if not target.is_finite() or target.distance_to(g.player.position)>200:
		f.tell("Move closer to a Plant Box or light post")
		return
	if right:
		if f.guest():
			g.arena.coop.request("unplug","",target)
		else:
			unplug(g,target)
	elif not points.has(start):
		start = target
		f.tell("Right-click a light post to connect")
	elif not valid(start,target):
		f.tell("Choose an unwired post outside this chain")
	elif f.bag.total("light_wire")<cost(start,target):
		f.tell("Need %d Light Wire"%cost(start,target))
	else:
		if f.guest():
			g.arena.coop.request_wire(start,target)
		else:
			link(g,start,target,f.bag)
			f.tell("Light Wire placed")
		start = Vector2.INF

func anchor(p: Vector2) -> Vector2:
	return p+Vector2.UP*(22 if points[p].kind=="post" else 9)

func cable(g,a: Vector2,b: Vector2,tint: Color) -> void:
	g.draw_line(a,b,Color("492a23"),4)
	g.draw_line(a,b,tint,1.8)
	for p in [a,b]:
		g.draw_rect(Rect2(p-Vector2.ONE*3,Vector2.ONE*6),Color("643821"))
		g.draw_rect(Rect2(p-Vector2.ONE*2,Vector2.ONE*4),tint)

func draw(g) -> void:
	for post in points.values():
		if points.has(post.wire_from):
			cable(g,anchor(post.wire_from),anchor(post.position),Color("f6ba54"))
	if not points.has(start):
		return
	var p: Vector2 = g.get_canvas_transform().affine_inverse()*g.pointer
	var b := nearest(p)
	var amount := cost(start,b if b.is_finite() else p)
	var ok: bool = valid(start,b) and g.player.position.distance_to(b)<=200 and g.field.bag.total("light_wire")>=amount
	var tint := Color("aff585") if ok else Color("ff9972")
	cable(g,anchor(start),anchor(b) if b.is_finite() else p,tint)
	var screen: Vector2 = g.get_viewport_rect().size
	var label_at: Vector2 = (g.pointer+Vector2.UP*46).clamp(Vector2(75,18),screen-Vector2(75,18))
	Art.label(g,g.get_canvas_transform().affine_inverse()*label_at,"%d / %d wire"%[amount,g.field.bag.total("light_wire")],tint)

