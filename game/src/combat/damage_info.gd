class_name DamageInfo
extends RefCounted
## One hit. Amounts are in quarter-hearts (4 = one heart).

enum Kind { MELEE, PROJECTILE, FALL, ELEMENT, ENVIRONMENT, DROWN }

const LETHAL: int = 1 << 20

var amount: int = 0
var kind: Kind = Kind.MELEE
var element: Elements.Type = Elements.Type.NONE
var source: Node = null
var knockback: Vector3 = Vector3.ZERO


static func create(p_amount: int, p_kind: Kind, p_element: Elements.Type = Elements.Type.NONE,
		p_source: Node = null, p_knockback: Vector3 = Vector3.ZERO) -> DamageInfo:
	var d := DamageInfo.new()
	d.amount = p_amount
	d.kind = p_kind
	d.element = p_element
	d.source = p_source
	d.knockback = p_knockback
	return d
