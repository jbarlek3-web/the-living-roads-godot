extends RefCounted
# Pure slope / route-cost model (GeoAI-informed, fictional terrain).
# Principles applied: slope from a metric heightfield gradient (terrain-hydrology:
# state units, horizontal and vertical both in metres); network-true road distance
# rather than crow-flies (network-accessibility); weighted cost with explicit
# factors and a hard slope constraint kept separate from soft factors
# (mcda-suitability: constraints are masks, not heavy weights).
# All numbers are gameplay estimates on invented terrain, not surveyed data.

const MAX_GRADIENT := 0.70 # hard constraint (~35 deg): steeper uphill blocks
const MAX_UPHILL_GRADE := 0.65
const BASE_WALK_SPEED := 7.0 # m/s
const BASE_SPRINT_SPEED := 11.0 # m/s

# Gradient (dh/dx, dh/dz) -> slope angle in degrees. Units: m rise per m run.
static func slope_degrees(gradient: Vector2) -> float:
	return rad_to_deg(atan(gradient.length()))

# Signed grade along a unit move direction: +uphill, -downhill (m/m).
static func grade_along(gradient: Vector2, dir_xz: Vector2) -> float:
	if dir_xz.length() < 0.001:
		return 0.0
	return gradient.dot(dir_xz.normalized())

# Soft speed factor (asymmetric Tobler-style exponential, design spec).
static func speed_factor(grade: float) -> float:
	if grade >= 0.0:
		return clampf(exp(-2.6 * grade), 0.30, 1.0)
	if grade >= -0.08:
		return 1.0 + 0.6 * absf(grade)
	return 1.048 * exp(-1.1 * (absf(grade) - 0.08))

# Hard constraint, separate from the soft factor above.
static func is_blocked(gradient: Vector2, dir_xz: Vector2) -> bool:
	var g := grade_along(gradient, dir_xz)
	return g > 0.0 and (gradient.length() > MAX_GRADIENT or g > MAX_UPHILL_GRADE)

static func move_speed(gradient: Vector2, dir_xz: Vector2, sprinting: bool) -> float:
	if is_blocked(gradient, dir_xz):
		return 0.0
	var base := BASE_SPRINT_SPEED if sprinting else BASE_WALK_SPEED
	return base * speed_factor(grade_along(gradient, dir_xz))

# Stamina drain per second while sprinting; uphill sprinting costs much more.
# Stamina gates sprint only; walking drains only on a real climb.
static func stamina_drain(grade: float, sprinting: bool) -> float:
	if sprinting:
		return 9.0 * (1.0 + 2.5 * maxf(grade, 0.0))
	if grade > 0.12:
		return 22.0 * (grade - 0.12)
	return 0.0

# Fatigue points per second of sustained exertion (sprint or steep climb).
static func fatigue_rate(grade: float, sprinting: bool) -> float:
	var rate := 0.0
	if sprinting:
		rate += 0.055
	if grade > 0.18:
		rate += (grade - 0.18) * 0.35
	return rate

# Route-cost readout (network-accessibility + mcda): road-true distance,
# climb/descent integrated along the baked road, weather multiplier; a
# blocked route is a binary constraint handled by the core, never a weight.
# Fictional-terrain estimate only — not surveyed data.
static func weather_factor(weather: String) -> float:
	match weather:
		"rain": return 1.15
		"storm": return 1.35
		"snow": return 1.25
		"blocked": return 2.0
		_: return 1.0

static func route_cost(distance_m: float, climb_m: float, descent_m: float,
		weather: String, season: String = "dry") -> Dictionary:
	var wf := weather_factor(weather)
	if season == "wet":
		wf += 0.05
	var cost := (distance_m / 50.0 + climb_m * 0.35 + descent_m * 0.05) * wf
	var effort_m := distance_m + 8.0 * climb_m # Naismith-style flat equivalent
	return {
		"distance_m": distance_m, "climb_m": climb_m, "descent_m": descent_m,
		"weather_factor": wf, "cost": cost, "effort_m": effort_m,
		"walk_minutes": effort_m / (BASE_WALK_SPEED * 60.0),
	}

# --- Weather gameplay (v2): free-roam factors consistent with route cost ---
# Route-cost multipliers above (rain 1.15 / storm 1.35 / snow 1.25) are the
# inverse of roughly these speed factors, so readout and legs agree.
static func weather_speed_factor(weather: String, effects_on := true) -> float:
	if not effects_on:
		return 1.0
	match weather:
		"rain": return 0.93
		"storm": return 0.86
		"snow": return 0.89
		"blocked": return 0.71
		_: return 1.0

static func weather_stamina_factor(weather: String, effects_on := true) -> float:
	if not effects_on:
		return 1.0
	match weather:
		"rain": return 1.15
		"storm": return 1.35
		"snow": return 1.25
		"blocked": return 1.5
		_: return 1.0

# Storm gusts: horizontal push acceleration (m/s^2), 0 in other weather.
static func gust_strength(weather: String) -> float:
	return 0.6 if weather == "storm" else 0.0 # m/s lateral push, sprint/airborne only

static func is_bad_weather(weather: String) -> bool:
	return weather in ["rain", "storm", "snow", "blocked"]

# Extra fatigue recovered resting sheltered (campfire/tent) in bad weather.
static func shelter_rest_bonus(weather: String) -> int:
	return 3 if is_bad_weather(weather) else 0 # total rest -9 sheltered

# Deterministic weather cycle, mirroring TravelSimulation._advance_conditions
# (phase = tick % 16; snow only materialises at the Andean hub).
static func weather_at_tick(tick: int, location_id: String) -> String:
	var phase := tick % 16
	if phase in [5, 6]:
		return "rain"
	if phase == 11:
		return "storm"
	if phase == 14 and location_id == "andean_roads":
		return "snow"
	return "clear"

# Forecast: first different weather within the next `horizon` ticks.
# Returns {"weather": String, "in_ticks": int} or {} if steady.
static func forecast(tick: int, location_id: String, horizon := 8) -> Dictionary:
	var now := weather_at_tick(tick, location_id)
	for i in range(1, horizon + 1):
		var w := weather_at_tick(tick + i, location_id)
		if w != now:
			return {"weather": w, "in_ticks": i}
	return {}

static func forecast_text(tick: int, location_id: String) -> String:
	var f := forecast(tick, location_id)
	if f.is_empty():
		return "Forecast: %s holding." % weather_at_tick(tick, location_id)
	if f.weather == "clear":
		return "Forecast: clearing soon."
	return "Forecast: %s expected soon." % f.weather
