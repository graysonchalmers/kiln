extends RefCounted
## The transition styles the shader knows (the index is the shader's `style` uniform).
## flip: bricks flip row by row, glowing edges. plane: the same plus one faint translucent plane. sparks: flip plus
## sparks along the band. scatter: bricks drift apart and drift in. implode: the reverse-particle one, new bricks fly in
## from far away and assemble while the old ones burst outward. dissolve: bricks flip at random moments in a wide zone.
## house: the house spawn look (the default): bricks fly in from above, big and clear, shrink and fade in, tinted blue until landed;
## finer levels refine in place keyed on the parent cell; the replaced level shrinks and fades out with per-brick jitter.

const NAMES := ["flip", "plane", "sparks", "scatter", "implode", "dissolve", "house"]
const HOUSE_INDEX := 6

## House style tuning, all in one place. Source of truth: Tool-GameKit engines/spawn-fx.json section "build" (+ glow.color);
## the look spec is _agent-commons/reference/spawn-vfx-standard.md. Times are seconds on the transition clock.
const HOUSE := {
	"fly": 0.6,          # level 0 start height above its spot, in bricks (refine levels use 0 = in place)
	"lead": 0.6,         # level 0 fly-in time before landing
	"refine_lead": 0.15, # refine levels: fly-in lead (their own zoom time is max(xfade, 0.08), as in the reference)
	"grow": 1.8,         # spec-fx "start_size": brick size when it appears; above 1 it shrinks onto its spot
	"fade": 1.0,         # arriving bricks dither in from clear
	"xfade": 0.25,       # the replaced level shrinks (0.96 -> 0.35) and fades over this long
	"xjit": 0.15,        # random per-brick delay on that fade
	"glow": 0.8,         # blue tint and emission strength
	"glow_color": Color(0.3, 0.9, 1.0),
	"sweep": 0.8,        # seconds the top-down front takes to cross the box (a level lands within this window plus the fly-in)
}

## Seconds the house transition runs from the front's start until every brick has settled and the old level is gone.
static func house_duration() -> float:
	var h: Dictionary = HOUSE
	return float(h["sweep"]) + 0.8 * float(h["xfade"]) + 0.3 * float(h["xjit"]) + float(h["xfade"]) + float(h["xjit"]) + 0.05


## Index of a style given by name (any case) or by number; 0 (flip) for anything unknown.
static func index_of(s: String) -> int:
	var low := s.strip_edges().to_lower()
	if NAMES.has(low):
		return NAMES.find(low)
	if low.is_valid_int() and low.to_int() >= 0 and low.to_int() < NAMES.size():
		return low.to_int()
	return 0


static func next_index(i: int) -> int:
	return (i + 1) % NAMES.size()
