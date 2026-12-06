extends Node3D

const T := preload("res://scripts/combat/tuning.gd")
const G := preload("res://scripts/combat/geometry.gd")
const Parts := preload("res://scripts/combat/parts.gd")
const VIEWS := {
	"player": preload("res://assets/projectiles/p2_c/player.tscn"),
	"y": preload("res://assets/projectiles/p2_c/y.tscn"),
	"n": preload("res://assets/projectiles/p2_c/n.tscn")
}

signal resolved(event: Dictionary)

var shots := {}
var targets := {}
var walls: Array = []
var hp := T.BASE_HP
var failed := false
var failed_at := -1.0
var protected_until := -INF
# Optional independently timed immunity. P3-C supplies this only in fixtures.
var immunity_intervals: Array[Vector2] = []
var last_checks := 0
var last_step_usec := 0
var _next_id := 1
var _start := 0.0
var _duration := 0.0
var _queue: Array[Dictionary] = []


func set_room_walls(room: Node3D) -> void:
	walls = G.wall_shapes(room)


func spawn_paid_player(origin: Vector3, direction: Vector3, born: float, permit: Callable) -> int:
	if failed or not _valid_origin(origin, direction, born) or not permit.is_valid() or not permit.call():
		return 0
	return _spawn("player", origin, direction, born, T.PLAYER_SPEED, 1, T.PLAYER_LIFE)


func spawn_shot(kind: String, origin: Vector3, direction: Vector3, born: float,
		speed: float = -1.0, damage: int = 1, lifetime: float = -1.0) -> int:
	if kind != "y" and kind != "n":
		return 0
	return _spawn(kind, origin, direction, born, T.ENEMY_SPEED if speed == -1.0 else speed,
			damage, T.ENEMY_LIFE if lifetime == -1.0 else lifetime)


func _valid_origin(origin: Vector3, direction: Vector3, born: float) -> bool:
	return origin.is_finite() and direction.is_finite() and is_finite(born) and _xz(direction).length_squared() > 1e-12


func _spawn(kind: String, origin: Vector3, direction: Vector3, born: float,
		speed: float, damage: int, lifetime: float) -> int:
	if failed or not _valid_origin(origin, direction, born) or damage <= 0 or not is_finite(speed) or not is_finite(lifetime) or speed < 0 or lifetime <= 0:
		return 0
	var id := _next_id
	_next_id += 1
	direction.y = 0
	direction = direction.normalized()
	var view: Node3D = VIEWS[kind].instantiate()
	add_child(view)
	view.position = origin
	view.rotation.y = atan2(-direction.x, -direction.z)
	var shot := {"id":id, "kind":kind, "faction":"player" if kind == "player" else "enemy",
			"interceptable":kind == "y", "origin":origin, "born":born, "pos":origin,
			"dir":direction, "speed":speed, "damage":damage, "expires":born+lifetime, "view":view}
	shots[id] = shot
	_emit("shot", born, {"id":id,"kind":kind,"position":origin,"direction":direction,"speed":speed,
			"damage":damage,"faction":shot.faction,"interceptable":shot.interceptable,"expires":shot.expires})
	return id


func add_target(key: String, point: Vector3, radius: float, health: int, contact_damage: int = 0) -> void:
	var pose := Transform3D(Basis.IDENTITY, point)
	targets[key] = {"point":point,"pose":pose,"next_pose":pose,"hp":health,"radius":radius,
			"contact_damage":contact_damage,"parts":{},"policy":"","protector":"","protection":""}


func add_parts_target(key: String, parts: Dictionary, pose: Transform3D, health: int,
		policy: String = "white", contact_radius: float = 0.0, contact_damage: int = 0) -> void:
	add_target(key, pose.origin, contact_radius, health, contact_damage)
	targets[key].merge({"pose":pose,"next_pose":pose,"parts":parts,"policy":policy}, true)


func clear_combat(reason: String, time: float) -> void:
	# The owner closes this clock: no further input can arrive at its end.
	_settle()
	for id: int in shots.keys():
		_exit(id, time, reason)
	targets.clear()
	_queue.clear()
	immunity_intervals.clear()


func _emit(kind: String, time: float, fields: Dictionary) -> void:
	fields.type = kind
	fields.time = time
	resolved.emit(fields)


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)


static func _position(s: Dictionary, t: float) -> Vector3:
	return s.origin + s.dir * (s.speed * maxf(0, t - s.born))


func _exit(id: int, time: float, reason: String) -> void:
	if not shots.has(id):
		return
	var s: Dictionary = shots[id]
	time = maxf(time,s.born)
	shots.erase(id)
	s.view.free()
	_emit("exit", time, {"id":id,"kind":s.kind,"position":_position(s,time),"reason":reason})


# Every candidate is scheduled at its earliest swept contact in absolute seconds.
# Inactive interval endpoints (birth, expiry and protection end) are explicit.
func step(start: float, dt: float, player_path: Array) -> void:
	if failed or dt <= 0:
		return
	var timer := Time.get_ticks_usec()
	_start = start
	_duration = dt
	# The previous tick may have left its right-boundary contact group here.
	last_checks = 0
	var allies: Array[Dictionary] = []
	var interceptable: Array[Dictionary] = []
	for s: Dictionary in shots.values():
		var begin := maxf(start, s.born)
		var end := minf(start + dt, s.expires)
		if end < begin:
			continue
		var p := _xz(_position(s,begin))
		var d := _xz(_position(s,end)) - p
		var facing := _xz(s.dir)
		for wall: Dictionary in walls:
			if wall.has("bounds") and not _near_bounds(p,d,wall.bounds,0.45):
				continue
			last_checks += 1
			var hit := G.wall_entry(p,d,facing,wall,s.kind)
			if hit >= 0:
				_schedule("wall",lerpf(begin,end,hit),{"id":s.id,"target":wall.id,"polygon":wall.polygon,
						"initial_overlap_or_touch":hit==0})
		if s.kind == "player":
			allies.append(s)
			_target_contacts(s, begin, end)
		else:
			if s.interceptable:
				interceptable.append(s)
			_path_danger(s.id, "", s.damage, s.origin, s.dir*s.speed, s.born,
					T.ENEMY_RADIUS, begin, end, player_path)
		if s.expires <= start + dt:
			_schedule("expiry",s.expires,{"id":s.id})
	for ally: Dictionary in allies:
		for enemy: Dictionary in interceptable:
			_intercept(ally,enemy)
	for key: String in targets:
		var target: Dictionary = targets[key]
		if target.hp > 0 and target.contact_damage > 0:
			_path_danger(0,key,target.contact_damage,target.point,
					(target.next_pose.origin-target.point)/dt,start,target.radius,start,start+dt,player_path)
	_settle(start + dt)
	for s: Dictionary in shots.values():
		s.pos = _position(s,start+dt)
		s.view.position = s.pos
	for target: Dictionary in targets.values():
		if failed:
			var fraction := clampf((failed_at-start)/dt,0,1)
			target.next_pose = target.pose.interpolate_with(target.next_pose,fraction)
		target.pose = target.next_pose
		target.point = target.pose.origin
	last_step_usec = Time.get_ticks_usec() - timer


static func _near_bounds(p: Vector2, d: Vector2, bounds: Rect2, margin: float) -> bool:
	return bounds.grow(margin).intersects(Rect2(p,Vector2.ZERO).expand(p+d),true)


func _schedule(kind: String, at: float, data: Dictionary) -> void:
	data.kind = kind
	data.at = at
	_queue.append(data)


func _target_contacts(s: Dictionary, begin: float, end: float) -> void:
	var p := _xz(_position(s,begin))
	var d := _xz(_position(s,end))-p
	for key: String in targets:
		var a: Dictionary = targets[key]
		if a.hp <= 0:
			continue
		var first: Transform3D = a.pose.interpolate_with(a.next_pose,(begin-_start)/_duration)
		var last: Transform3D = a.pose.interpolate_with(a.next_pose,(end-_start)/_duration)
		var contact_time := INF
		var parts: Array = []
		var witnesses := {}
		var born_inside := false
		last_checks += 1
		if a.parts.is_empty():
			var entry := G.box_circle_entry(p,d,_xz(s.dir),_xz(first.origin),_xz(last.origin-first.origin),a.radius)
			if entry >= 0:
				contact_time = lerpf(begin,end,entry)
				parts = ["black"]
		else:
			var hits := Parts.contacts(a.parts,first,last,p,d,_xz(s.dir),s.origin.y)
			for hit: Dictionary in hits:
				contact_time = minf(contact_time,lerpf(begin,end,hit.t))
			for hit: Dictionary in hits:
				if lerpf(begin,end,hit.t) <= contact_time + T.TIME_EPS:
					parts.append(hit.part)
					witnesses[hit.part] = hit.witness
					if begin == s.born and hit.initial and hit.center_inside:
						born_inside = true
			if begin == s.born and parts.size() == 2 and hits.all(func(h): return h.initial and h.center_on_edge):
				born_inside = true
		if not parts.is_empty():
			_schedule("target",contact_time,{"id":s.id,"target":key,"parts":parts,
					"witnesses":witnesses,"born_inside":born_inside,"initial_overlap_or_touch":contact_time==begin,
					"pose":a.pose.interpolate_with(a.next_pose,(contact_time-_start)/_duration),
					"linear_velocity":(a.next_pose.origin-a.pose.origin)/_duration,
					"angular_velocity":Vector3.UP*a.pose.basis.z.signed_angle_to(a.next_pose.basis.z,Vector3.UP)/_duration})


func _intercept(a: Dictionary, b: Dictionary) -> void:
	var begin := maxf(_start,maxf(a.born,b.born))
	var end := minf(_start+_duration,minf(a.expires,b.expires))
	if begin > end:
		return
	var p := _xz(_position(a,begin))
	var q := _xz(_position(b,begin))
	var ad: Vector2 = _xz(a.dir)*a.speed*(end-begin)
	var bd: Vector2 = _xz(b.dir)*b.speed*(end-begin)
	if not _near_bounds(p-q,ad-bd,Rect2(Vector2.ZERO,Vector2.ZERO),0.74):
		return
	last_checks += 1
	var f := G.box_circle_entry(p,ad,_xz(a.dir),q,bd,T.ENEMY_RADIUS)
	if f >= 0:
		_schedule("cancel",lerpf(begin,end,f),{"id":a.id,"other":b.id,"initial_overlap_or_touch":f==0})


# Obtain both entry and exit of each convex overlap. A transition out of immunity
# can make a contact effective inside that interval, without another crossing.
func _path_danger(id: int, target: String, amount: int, origin: Vector3, velocity: Vector3,
		born: float, radius: float, begin: float, end: float, path: Array) -> void:
	for seg: Dictionary in path:
		var lo := maxf(begin,_start+seg.t0*_duration)
		var hi := minf(end,_start+seg.t1*_duration)
		if hi < lo or seg.t1 <= seg.t0:
			continue
		var pv: Vector3 = (seg.to-seg.from)/((seg.t1-seg.t0)*_duration)
		var player: Vector3 = seg.from+pv*(lo-(_start+seg.t0*_duration))
		var p := _xz(origin+velocity*(lo-born)-player)
		var v := velocity-pv
		var d := _xz(v)*(hi-lo)
		var r := radius+T.HURT_RADIUS
		if not _near_bounds(p,d,Rect2(Vector2.ZERO,Vector2.ZERO),r+0.00001):
			continue
		last_checks += 1
		var entry := G.circle_entry(p,d,r)
		if entry < 0:
			continue
		var leave := G.circle_entry(p+d,-d,r)
		var t := lerpf(lo,hi,entry)
		_schedule("danger",t,{"id":id,"target":target,"amount":amount,"end":lerpf(hi,lo,maxf(0,leave)),
				"relative_velocity":v,"player_position":player+pv*(t-lo),"player_velocity":pv,
				"source_center":origin+velocity*(t-born),"source_velocity":velocity,"initial_overlap_or_touch":entry==0})


static func _box_witness(s: Dictionary, point: Vector3, time: float) -> Vector2:
	var center := _xz(_position(s,time))
	var forward := _xz(s.dir)
	var side := forward.orthogonal()
	var offset := _xz(point)-center
	return center + forward*clampf(offset.dot(forward),-G.HALF_LENGTH,G.HALF_LENGTH) + side*clampf(offset.dot(side),-G.HALF_WIDTH,G.HALF_WIDTH)


static func _orb_wall_witness(center: Vector2, poly: PackedVector2Array) -> Vector2:
	if Geometry2D.is_point_in_polygon(center,poly):
		return center
	var best := poly[0]
	for i in poly.size():
		var near := Geometry2D.get_closest_point_to_segment(center,poly[i],poly[(i+1)%poly.size()])
		if near.distance_squared_to(center) < best.distance_squared_to(center):
			best = near
	return best


func _settle(open_end: float = INF) -> void:
	_queue.sort_custom(func(a,b): return a.at < b.at)
	while not _queue.is_empty() and not failed:
		var time: float = _queue.front().at
		# Only the next tick can supply all births at this very instant. Anchor
		# each group at its earliest TOI: close neighbours cannot chain a
		# future contact into an earlier group. Keep unsnapped absolute times.
		if time + T.TIME_EPS >= open_end:
			break
		var group: Array[Dictionary] = []
		while not _queue.is_empty() and _queue.front().at <= time + T.TIME_EPS:
			group.append(_queue.pop_front())
		group = _unique_contacts(group)
		# Stable identity breaks geometrically equivalent contests, never node order.
		group.sort_custom(_identity_order)
		for e: Dictionary in group:
			if e.kind == "cancel" and shots.has(e.id) and shots.has(e.other):
				var a: Dictionary = shots[e.id]
				var b: Dictionary = shots[e.other]
				var at: float = e.at
				_emit("cancel",at,{"id":a.id,"other":b.id,"position":_position(a,at),
						"other_position":_position(b,at),"relative_velocity":a.dir*a.speed-b.dir*b.speed,
						"initial_overlap_or_touch":e.initial_overlap_or_touch,"witness_xz":_box_witness(a,_position(b,at),at)})
				_exit(a.id,at,"cancel")
				_exit(b.id,at,"cancel")
		for e: Dictionary in group:
			if e.kind == "wall" and shots.has(e.id):
				var s: Dictionary = shots[e.id]
				var at: float = e.at
				var point := _xz(_position(s,at))
				var witness := G.witness(G.shot_polygon(point,_xz(s.dir)),e.polygon) if s.kind=="player" else _orb_wall_witness(point,e.polygon)
				_emit("contact",at,{"id":s.id,"target":e.target,"position":_position(s,at),
						"part":"barrier","relative_velocity":s.dir*s.speed,"witness_xz":witness,
						"initial_overlap_or_touch":e.initial_overlap_or_touch})
				_exit(e.id,at,"wall")
		_settle_targets(group)
		_settle_danger(group,time+T.TIME_EPS)
		for e: Dictionary in group:
			if e.kind == "expiry":
				_exit(e.id,e.at,"lifetime")
	if failed:
		_queue.clear()


# Adjacent sweeps can both report the same boundary. Prefer the older entry
# record, merge simultaneous target parts, and retain a danger interval's
# longest continuation so protection expiry can be tested after the seam.
static func _unique_contacts(group: Array[Dictionary]) -> Array[Dictionary]:
	var by_identity := {}
	var result: Array[Dictionary] = []
	for e in group:
		var key := [e.kind,e.id,e.get("target",""),e.get("other",0)]
		if not by_identity.has(key):
			by_identity[key] = result.size()
			result.append(e)
			continue
		var i: int = by_identity[key]
		var old := result[i]
		if e.kind == "danger" and e.end > old.end:
			old.end = e.end
			old.continuation = e
		elif e.kind == "target":
			for part in e.parts:
				if not old.parts.has(part):
					old.parts.append(part)
					old.witnesses[part] = e.witnesses[part]
			old.born_inside = old.born_inside or e.born_inside
	return result


static func _identity_order(a: Dictionary,b: Dictionary) -> bool:
	if a.id != b.id:
		return a.id < b.id
	if a.get("other",0) != b.get("other",0):
		return a.get("other",0) < b.get("other",0)
	return a.get("target","") < b.get("target","")


func _settle_targets(group: Array[Dictionary]) -> void:
	# Snapshot living recipients so two simultaneous hits both meet a body even
	# when one is lethal. DEC-055 breaks ordinary protection at this instant;
	# DEC-064 consults the protection source's state at the start of the instant.
	var live := {}
	for e: Dictionary in group:
		if e.kind == "target" and targets.has(e.target):
			live[e.target] = targets[e.target].hp > 0
			var source: String = targets[e.target].protector
			if targets.has(source):
				live[source] = targets[source].hp > 0
	for protected_recipient: bool in [false,true]:
		for e: Dictionary in group:
			if e.kind != "target" or not shots.has(e.id) or not live.get(e.target,false):
				continue
			var a: Dictionary = targets[e.target]
			if (a.protector != "") != protected_recipient:
				continue
			var s: Dictionary = shots[e.id]
			var time: float = e.at
			var part := ""
			if e.born_inside and a.policy == "reject_birth":
				part = "birth_rejected"
			elif not (e.born_inside and a.policy == ""):
				if e.parts.size() == 1:
					part = e.parts[0]
				elif a.policy in ["white","black"]:
					part = a.policy
			var blocked := false
			if protected_recipient and targets.has(a.protector):
				blocked = live[a.protector] if a.protection == "boss" else targets[a.protector].hp > 0
			var amount: int = s.damage if part == "black" and not blocked else 0
			var alive: bool = a.hp > 0
			a.hp = maxi(0,a.hp-amount)
			var pose: Transform3D = e.pose
			var witnesses := {}
			var relative_by_part := {}
			var root_relative: Vector3 = s.dir*s.speed-e.linear_velocity
			for hit_part: String in e.parts:
				witnesses[hit_part] = _box_witness(s,pose.origin,time) if a.parts.is_empty() else _xz(e.witnesses[hit_part])
				var w: Vector2 = witnesses[hit_part]
				var arm := Vector3(w.x-pose.origin.x,0,w.y-pose.origin.z)
				relative_by_part[hit_part] = root_relative-e.angular_velocity.cross(arm)
			var fields := {"id":s.id,"target":e.target,"parts":e.parts,"part":part,"hp":a.hp,
					"amount":amount,"position":_position(s,time),"protected":blocked,
					"root_relative_velocity":root_relative,"target_angular_velocity":e.angular_velocity,
					"relative_velocity_by_part":relative_by_part,
					"target_pose":pose,"witness_xz_by_part":witnesses,"born_inside":e.born_inside,
					"initial_overlap_or_touch":e.initial_overlap_or_touch}
			if not e.witnesses.is_empty():
				fields.witness_xyz_by_part = e.witnesses
			_emit("part_pending" if part.is_empty() else "target_hit",time,fields)
			_exit(s.id,time,"part_pending" if part.is_empty() else ("protected" if blocked else part))
			if alive and a.hp == 0:
				_emit("target_death",time,{"target":e.target})


func _next_vulnerable(time: float) -> float:
	var next := maxf(time,protected_until)
	# Traverse even unsorted overlapping or adjacent independent intervals.
	while true:
		var before := next
		for w: Vector2 in immunity_intervals:
			if next >= w.x and next < w.y:
				next = w.y
		if before == next:
			return next
	return next


func _settle_danger(group: Array[Dictionary], group_end: float) -> void:
	var candidates: Array[Dictionary] = []
	var pending := group.duplicate()
	while not pending.is_empty():
		var e: Dictionary = pending.pop_front()
		if e.kind != "danger":
			continue
		if e.id != 0 and not shots.has(e.id):
			continue
		if e.id == 0 and (not targets.has(e.target) or targets[e.target].hp <= 0):
			continue
		var at: float = e.at
		var next := _next_vulnerable(at)
		var center := _xz(e.player_position)
		var offset := _xz(e.source_center)-center
		var fields := {"id":e.id,"target":e.target,"amount":e.amount,"position":e.player_position,
				"relative_velocity":e.relative_velocity,"part":"player_hurt","source_center":e.source_center,
				"witness_xz":center+offset.limit_length(T.HURT_RADIUS),"initial_overlap_or_touch":e.initial_overlap_or_touch}
		if e.id != 0:
			fields.shot_position = _position(shots[e.id],at)
		_emit("contact",at,fields.duplicate())
		if next > at:
			_emit("immune",at,fields)
			var follow := _resume_contact(e,next)
			if not follow.is_empty():
				if next <= group_end:
					pending.append(follow)
				else:
					_insert_contact(follow)
		else:
			candidates.append(e)
	if candidates.is_empty():
		return
	var amount := 0
	var time := -INF
	var sources := []
	for e: Dictionary in candidates:
		amount = maxi(amount,e.amount)
		time = maxf(time,e.at)
		sources.append({"shot":e.id,"target":e.target,"damage":e.amount})
	hp = maxi(hp-amount,0)
	if hp == 0:
		failed = true
		failed_at = time
	else:
		protected_until = time+T.HURT_PROTECTION
	_emit("damage",time,{"hp":hp,"amount":amount,"sources":sources})
	for e: Dictionary in candidates:
		if e.id != 0:
			_exit(e.id,time,"player_hit")
		elif hp > 0:
			var follow := _resume_contact(e,time+T.HURT_PROTECTION)
			if not follow.is_empty():
				_insert_contact(follow)
	if hp == 0:
		_emit("death",time,{"hp":0})
		for id: int in shots.keys():
			_exit(id,time,"failure")


func _resume_contact(e: Dictionary, at: float) -> Dictionary:
	if at > e.end or at <= e.at:
		return {}
	if e.has("continuation") and at >= e.continuation.at:
		e = e.continuation
	var follow := e.duplicate()
	follow.player_position += e.player_velocity*(at-e.at)
	follow.source_center += e.source_velocity*(at-e.at)
	follow.at = at
	return follow


func _insert_contact(follow: Dictionary) -> void:
	_queue.insert(_queue.bsearch_custom(follow,func(a,b): return a.at < b.at),follow)
