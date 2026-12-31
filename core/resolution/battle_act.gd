class_name BattleAct
extends RefCounted


enum Type {
	PLAYER_VS_DEALER,
	PLAYER_VS_PLAYER,
	MUSTACHE_SWEEP,
	CHAINSAW_SWEEP
}


enum Outcome {
	WIN,
	TIE,
	LOSS
}


var type: Type = Type.PLAYER_VS_DEALER

var attacker: CardInstance
var defender: CardInstance

var attacker_owner_id: int = 0
var defender_owner_id: int = 0

var attacker_slot_id: int = -1
var defender_slot_id: int = -1
var dealer_slot_id: int = -1
var dealer_attack_type: int = \
	CardBehavior.DealerAttackType.NORMAL

var is_first_dealer_sweep_act: bool = false
var attacker_outcome: Outcome = Outcome.TIE
var defender_outcome: Outcome = Outcome.TIE

# True only if a Hero shield converted a losing RPS outcome into a tie.
var attacker_shield_blocked: bool = false
var defender_shield_blocked: bool = false

var attacker_points: int = 0
var defender_points: int = 0

# Hero combat metadata is calculated with the BattleAct so presentation order
# cannot change gameplay. "Landed" includes hits absorbed by Hero shields.
var attacker_landed_hits: int = 0
var defender_landed_hits: int = 0
var attacker_unshielded_hero_hits: int = 0
var defender_unshielded_hero_hits: int = 0

# The resolver reserves shields while evaluating successive matchups.
# Commit each reserved block at contact, once, even on a skipped animation.
var shield_target: CardInstance
var reserved_blocks := 0
var contacts := 0
var modifiers_applied := false

var resolved: bool = false
