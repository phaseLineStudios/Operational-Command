class_name SupplySystem
extends SimSystem
## Resupply: a supply unit standing next to a stationary unit hands over ammunition and fuel at
## its transfer rate until the receiver is full, someone moves off, or the stock runs out.
##
## A supplier's "fuel" stock refuels. A stock entry named after an ammunition type ("TANK_GUN")
## holds rounds of that type only; any other entry is rounds of any type. Ammunition moves by
## weight: [member UnitData.supply_transfer_rate] is kilograms per second
## ([method Ammo.round_kg]), so a tank's 105 mm rounds take longer than a rifleman's cartridges.
## Fuel moves at [member UnitData.fuel_transfer_rate].

## Key of the fuel entry in [member UnitData.throughput].
const FUEL_KEY := "fuel"
## Refuelling starts below this fuel fraction (idle burn would otherwise restart it constantly)
## and goes on until the tank is full.
const REFUEL_BELOW := 0.95
## Most unused ammunition budget (kg) kept between ticks, unless the receiver carries something
## heavier (a bridge), which then takes as long as its weight needs.
const MAX_CARRY_KG := 50.0


## One transfer in progress.
class Link:
	extends RefCounted
	var supplier: SimUnit
	var receiver: SimUnit
	var fuel: bool
	## Unused budget (kg, or fuel) carried between ticks.
	var carry: float = 0.0


## Transfers in progress.
var links: Array[Link] = []


func tick(world: SimWorld, dt: float) -> void:
	for l: Link in links.duplicate():
		if not _can_link(l.supplier, l.receiver, l.fuel):
			_finish(world, l)
			continue
		var t := l.supplier.template
		var budget := (t.fuel_transfer_rate if l.fuel else t.supply_transfer_rate) * dt + l.carry
		var given := _give_fuel(l, budget) if l.fuel else _give_ammo(world, l, budget)
		l.carry = minf(budget - given, _carry_cap(l.receiver)) if not l.fuel else 0.0
		if not _stock_left(l.supplier, l.fuel):
			world.events.supplier_exhausted.emit(l.supplier, l.fuel)
			_finish(world, l)
		elif not needs(l.receiver, l.fuel):
			_finish(world, l)
	for receiver in world.units:
		for fuel: bool in [false, true]:
			if _wants(receiver, fuel) and not _linked(receiver, fuel):
				_try_start(world, receiver, fuel)


## Add [param delta] rounds of [param t] to [param u] (negative to use them), within 0 and the
## cap, announcing threshold crossings. Returns the rounds actually added or used.
static func change_ammo(world: SimWorld, u: SimUnit, t: Ammo.Type, delta: int) -> int:
	var cap: int = u.ammo_caps.get(t, 0)
	var have: int = u.ammo.get(t, 0)
	var after := clampi(have + delta, 0, maxi(cap, have))
	if after == have:
		return 0
	var before := u.ammo_level(t)
	after = have + signi(after - have) * Loadout.change_rounds(u, t, after - have)
	if u.ammo_level(t) != before:
		world.events.ammo_level_changed.emit(u, t, u.ammo_level(t))
	return absi(after - have)


## End every transfer to or from [param u], as it leaves the mission.
func forget(world: SimWorld, u: SimUnit) -> void:
	for l: Link in links.duplicate():
		if l.supplier == u or l.receiver == u:
			_finish(world, l)


func _try_start(world: SimWorld, receiver: SimUnit, fuel: bool) -> void:
	var best: SimUnit = null
	for s in world.units:
		if s != receiver and s.side == receiver.side and _can_link(s, receiver, fuel):
			if best == null or _dist(s, receiver) < _dist(best, receiver):
				best = s
	if best:
		var l := Link.new()
		l.supplier = best
		l.receiver = receiver
		l.fuel = fuel
		links.append(l)
		world.events.resupply_started.emit(best, receiver, fuel)


func _finish(world: SimWorld, l: Link) -> void:
	links.erase(l)
	world.events.resupply_finished.emit(l.supplier, l.receiver, l.fuel)


func _can_link(s: SimUnit, r: SimUnit, fuel: bool) -> bool:
	return (
		s.is_active()
		and r.is_active()
		and not s.is_moving()
		and not r.is_moving()
		and _dist(s, r) <= s.template.supply_transfer_radius_m
		and _has_for(s, r, fuel)
	)


# [param s] still holds fuel, or rounds of a type [param r] is short of.
static func _has_for(s: SimUnit, r: SimUnit, fuel: bool) -> bool:
	if fuel or not _stock_left(s, false):
		return _stock_left(s, fuel)
	var have := r.ammo
	var caps := r.ammo_caps
	for k: String in s.stock:
		var t := Ammo.from_name(k)
		if k == FUEL_KEY or s.stock[k] < 1.0:
			continue
		if t == Ammo.Type.NONE:
			return true  # stock of no particular type serves any round
		if have.get(t, 0) < caps.get(t, 0):
			return true
	return false


func _linked(receiver: SimUnit, fuel: bool) -> bool:
	for l in links:
		if l.receiver == receiver and l.fuel == fuel:
			return true
	return false


# Below the level at which a new transfer starts.
static func _wants(u: SimUnit, fuel: bool) -> bool:
	if fuel:
		return needs(u, true) and u.fuel < SimUnit.FUEL_CAPACITY * REFUEL_BELOW
	return needs(u, false)


## [param u] is short of fuel ([param fuel]) or of any ammunition it carries.
static func needs(u: SimUnit, fuel: bool) -> bool:
	if not u.is_active():
		return false
	if fuel:
		return u.uses_fuel() and u.fuel < SimUnit.FUEL_CAPACITY - 0.01
	var have := u.ammo
	var caps := u.ammo_caps
	for t: Ammo.Type in caps:
		if have.get(t, 0) < caps[t]:
			return true
	return false


static func _stock_left(u: SimUnit, fuel: bool) -> bool:
	for k: String in u.stock:
		if (k == FUEL_KEY) == fuel and u.stock[k] >= (0.01 if fuel else 1.0):
			return true
	return false


static func _give_fuel(l: Link, budget: float) -> float:
	var r := l.receiver
	var stock: float = l.supplier.stock.get(FUEL_KEY, 0.0)
	var n := minf(minf(budget, SimUnit.FUEL_CAPACITY - r.fuel), stock)
	r.fuel += n
	l.supplier.stock[FUEL_KEY] -= n
	return n


# Hands over up to [param budget] kg; returns the kg given. Rounds come from the stock entry of
# their own type first, then from stock of no particular type; never from another type's stock.
static func _give_ammo(world: SimWorld, l: Link, budget: float) -> float:
	var given := 0.0
	var r := l.receiver
	var any_type: Array[String] = []
	for k: String in l.supplier.stock:
		if k != FUEL_KEY and Ammo.from_name(k) == Ammo.Type.NONE:
			any_type.append(k)
	var have := r.ammo
	var caps := r.ammo_caps
	for t: Ammo.Type in caps:
		var need: int = caps[t] - have.get(t, 0)
		var kg := Ammo.round_kg(t)
		var keys: Array[String] = [Ammo.type_name(t)]
		keys.append_array(any_type)
		for k in keys:
			var stock: float = l.supplier.stock.get(k, 0.0)
			var n := mini(mini(need, floori((budget - given) / kg)), floori(stock))
			if n > 0:
				var moved := change_ammo(world, r, t, n)  # the stock pays only for what fits
				l.supplier.stock[k] -= moved
				given += moved * kg
				need -= moved
	return given


static func _carry_cap(u: SimUnit) -> float:
	var cap := MAX_CARRY_KG
	for t: Ammo.Type in u.ammo_caps:
		cap = maxf(cap, Ammo.round_kg(t))
	return cap


static func _dist(a: SimUnit, b: SimUnit) -> float:
	return a.position_m.distance_to(b.position_m)
