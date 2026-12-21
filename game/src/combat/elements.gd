class_name Elements
extends RefCounted
## Element ids shared by damage, abilities and the world reaction system.

enum Type { NONE, FIRE, LIGHTNING, ICE, WIND }

const COLORS: Dictionary = {
	Type.FIRE: Color("#E8623A"),
	Type.LIGHTNING: Color("#F2D45C"),
	Type.ICE: Color("#7FD3E6"),
	Type.WIND: Color("#B8E6A8"),
}
