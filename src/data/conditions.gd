extends RefCounted
## Injuries and illnesses. Each: name, has (the name after "someone has"), sick (an illness rather than an
## injury), desc (what it does, for the player), effects (as in traits.gd), harm (health lost at once), start
## (severity 0..1 to begin with, up to `spread` more), days (to heal from the worst while up and about; a bed
## and a medical bay are far quicker).
##
## From SERIOUS on a condition does not heal by itself, and drains health until they rest.

const SERIOUS := 0.6

const ALL := {
	"sprained_ankle": {"name": "Sprained ankle", "has": "a sprained ankle", "sick": false, "desc": "Limps: walks 30% slower.",
		"effects": {"pace": 0.7}, "harm": 0.15, "start": 0.45, "spread": 0.25, "days": 3.0},
	"bruised_ribs": {"name": "Bruised ribs", "has": "bruised ribs", "sick": false, "desc": "In pain: walks and works 20% slower.",
		"effects": {"pace": 0.8, "work": 0.8}, "harm": 0.4, "start": 0.75, "spread": 0.2, "days": 4.0},
	"strained_back": {"name": "Strained back", "has": "a strained back", "sick": false, "desc": "Carries 2 items fewer at a time.",
		"effects": {"carry": -2}, "harm": 0.15, "start": 0.5, "spread": 0.2, "days": 3.0},
	"stomach_bug": {"name": "Stomach bug", "has": "a stomach bug", "sick": true, "desc": "Works 25% slower and gets thirsty faster.",
		"effects": {"work": 0.75, "water": 1.3}, "harm": 0.1, "start": 0.4, "spread": 0.3, "days": 2.0},
	"frostnip": {"name": "Frostnip", "has": "frostnip", "sick": true, "desc": "Numb fingers: builds 30% slower. Gets worse in the cold.",
		"effects": {"build": 0.7}, "harm": 0.1, "start": 0.35, "spread": 0.0, "days": 2.0},
}


static func serious(c: Dictionary) -> bool:
	return float(c["severity"]) >= SERIOUS
