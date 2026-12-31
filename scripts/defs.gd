class_name Defs
extends RefCounted
## Every unit, structure and power with its numbers. Balance the game from this file.

const MAP_W := 72
const MAP_D := 44
const ZONE := 9.0            ## players deploy behind x = -9 and x = +9
const BATTLE_TIME := 180.0
const TUNNEL_MAX := 26.0
const TICK := 0.1

enum Order { HOLD, ATTACK, FLANK_LEFT, FLANK_RIGHT, PATROL, SNEAK }
const ORDER_NAMES := ["Hold", "Attack", "Flank left", "Flank right", "Patrol", "Sneak"]

## spd: units per second, rng: reach, acc: hit chance up close, cd: seconds between shots, r: base radius
const UNITS := {
	"rifle": {name = "Rifleman", group = "Infantry", cost = 10, hp = 100, spd = 1.55, rng = 17.0, dmg = 55, acc = .34, cd = 2.3, r = .55, order = 1, rank = "Pvt.", blurb = "Cheap and steady. The backbone of any push."},
	"grenadier": {name = "Grenadier", group = "Infantry", cost = 20, hp = 105, spd = 1.6, rng = 12.0, dmg = 88, acc = 1.0, cd = 4.6, r = .55, order = 1, lob = true, rank = "Pvt.", blurb = "Rifle grenades drop straight into trenches."},
	"raider": {name = "Trench raider", group = "Infantry", cost = 18, hp = 115, spd = 2.3, rng = 8.5, dmg = 26, acc = .42, cd = .5, r = .55, order = 1, grenade = true, rank = "Cpl.", blurb = "Fast. Clears trenches with bombs, clubs and a submachine gun."},
	"lmg": {name = "Light gunner", group = "Infantry", cost = 26, hp = 110, spd = 1.35, rng = 15.0, dmg = 18, acc = .19, cd = .2, r = .6, order = 1, supp = .08, rank = "Gnr.", blurb = "A machine gun light enough to go over the top."},
	"mg": {name = "Machine gun crew", group = "Infantry", cost = 40, hp = 140, spd = .7, rng = 20.0, dmg = 23, acc = .2, cd = .16, r = .75, order = 0, supp = .11, rank = "Gnr.", blurb = "Pins and shreds anything in the open. Leave it dug in."},
	"scout": {name = "Scout", group = "Specialists", cost = 14, hp = 75, spd = 2.5, rng = 9.0, dmg = 35, acc = .3, cd = 1.6, r = .55, order = 5, stealth = .5, sight = 11.0, rank = "L/Cpl.", blurb = "Sneaks behind enemy lines at night and reports what is there."},
	"sniper": {name = "Sniper", group = "Specialists", cost = 30, hp = 70, spd = 1.5, rng = 27.0, dmg = 115, acc = .82, cd = 4.4, r = .55, order = 0, stealth = .75, sight = 7.0, rank = "L/Cpl.", blurb = "Longest reach. Can sneak in and pick off officers and gunners."},
	"engineer": {name = "Engineer", group = "Specialists", cost = 16, hp = 105, spd = 1.7, rng = 12.0, dmg = 40, acc = .28, cd = 2.4, r = .55, order = 1, cuts = true, rank = "Spr.", blurb = "Cuts wire and defuses traps ahead of the attack."},
	"flamer": {name = "Flamethrower", group = "Specialists", cost = 30, hp = 130, spd = 1.6, rng = 4.6, dmg = 17, acc = 1.0, cd = .16, r = .6, order = 1, flame = true, rank = "Pvt.", blurb = "Ignores cover up close. Bursts when killed."},
	"antitank": {name = "Anti-tank rifle", group = "Specialists", cost = 24, hp = 105, spd = 1.2, rng = 19.0, dmg = 170, acc = .55, cd = 4.0, r = .6, order = 0, at = true, rank = "Gnr.", blurb = "One huge rifle, made for punching through tanks."},
	"medic": {name = "Medic", group = "Support", cost = 20, hp = 90, spd = 2.1, rng = 0.0, dmg = 0, acc = 0.0, cd = 1.0, r = .55, order = 1, heal = 15.0, rank = "Orderly", blurb = "Follows the line and patches up the wounded."},
	"officer": {name = "Officer", group = "Support", cost = 32, hp = 100, spd = 1.6, rng = 9.0, dmg = 40, acc = .4, cd = 1.2, r = .55, order = 1, rank = "Capt.", blurb = "Troops nearby shoot straighter and hold their nerve."},
	"cavalry": {name = "Cavalry", group = "Heavy", cost = 28, hp = 150, spd = 4.3, rng = 1.9, dmg = 95, acc = .85, cd = .9, r = .85, order = 1, mounted = true, rank = "Tpr.", blurb = "Crosses the field in seconds. Wire stops it dead."},
	"lighttank": {name = "Light tank", group = "Heavy", cost = 80, hp = 480, spd = 1.6, rng = 13.0, dmg = 75, acc = .7, cd = 2.6, r = 1.25, order = 1, armor = true, vehicle = true, rank = "Crew of", blurb = "Quick little turret tank. Crushes wire."},
	"tank": {name = "Heavy tank", group = "Heavy", cost = 130, hp = 950, spd = .95, rng = 16.0, dmg = 120, acc = .75, cd = 3.4, r = 1.7, order = 1, armor = true, vehicle = true, rank = "Crew of", blurb = "Rolls over wire and trenches and shrugs off bullets."},
	"mortar": {name = "Trench mortar", group = "Guns", cost = 35, hp = 130, spd = 0.0, rng = 27.0, minr = 5.0, dmg = 95, cd = 5.2, r = .8, order = 0, gun = true, blast = 2.0, flight = 1.7, arc = 9.0, rank = "Bdr.", blurb = "Quick, short-range shells. Fits behind the front trench."},
	"fieldgun": {name = "Field gun", group = "Guns", cost = 50, hp = 170, spd = 0.0, rng = 45.0, minr = 7.0, dmg = 105, cd = 4.6, r = 1.15, order = 0, gun = true, blast = 1.9, flight = .9, arc = 2.6, rank = "Bdr.", blurb = "Fast and flat. The best gun against tanks."},
	"howitzer": {name = "Howitzer", group = "Guns", cost = 70, hp = 190, spd = 0.0, rng = 72.0, minr = 10.0, dmg = 155, cd = 8.5, r = 1.25, order = 0, gun = true, blast = 3.1, flight = 2.4, arc = 11.0, rank = "Sgt.", blurb = "Huge shells that reach the whole table."},
}
const TROOPS := ["rifle", "grenadier", "raider", "lmg", "mg", "scout", "sniper", "engineer", "flamer", "antitank", "medic", "officer", "cavalry", "lighttank", "tank"]
const GUNS := ["mortar", "fieldgun", "howitzer"]

const STRUCTS := {
	"hq": {name = "Command post", cost = 0, hp = 600, r = 1.5, blurb = "Lose it and you lose the battle. Moving it is free."},
}
const WORKS := {
	"trench": {name = "Trench", cost = 1, per = " per step", blurb = "Drag to dig. The best cover on the field."},
	"tunnel": {name = "Tunnel", cost = 3, per = " per step", blurb = "Drag from your side into no man's land. Attackers near the entrance use it unseen."},
	"wire": {name = "Barbed wire", cost = 3, per = " per coil", blurb = "Drag to lay. Holds infantry in the open and stops horses."},
	"sandbag": {name = "Sandbags", cost = 2, per = " per stack", blurb = "Drag to stack. Good cover where you can't dig."},
	"mine": {name = "Land mine", cost = 6, per = "", blurb = "Goes off under the first enemy to step on it."},
	"pit": {name = "Spike pit", cost = 6, per = "", blurb = "Hidden under leaves. Swallows two soldiers or one horse."},
}
const POWERS := {
	"smoke": {name = "Smoke", cost = 20, r = 5.5, blurb = "Hides an advance for 16 seconds"},
	"rally": {name = "Rally", cost = 25, r = 6.5, blurb = "Heals your troops and steels their nerve"},
	"wrath": {name = "Wrath", cost = 65, r = 2.8, blurb = "Lightning, straight from your hand"},
}
const SIDES := [
	{name = "Green Army", short = "Green", color = Color("86ad52"), ui = Color("9ed164")},
	{name = "Tan Army", short = "Tan", color = Color("e0c390"), ui = Color("f0c585")},
]
const FIRST := ["Alfie", "Bert", "Cecil", "Dot", "Ernie", "Florrie", "George", "Hattie", "Ivor", "Jack", "Kit", "Len", "Mabel", "Ned", "Olive", "Percy", "Quill", "Rosie", "Sid", "Tilly", "Vic", "Wilf", "Archie", "Edie", "Frank", "Gus"]
const LAST := ["Ashdown", "Barlow", "Crane", "Dunmore", "Ellery", "Finch", "Garrick", "Harlow", "Iveson", "Jessop", "Kettle", "Larkin", "Mercer", "Nash", "Oakes", "Pruitt", "Quarry", "Rudd", "Sallow", "Thorne", "Upton", "Vane", "Webb", "Yardley", "Birch", "Holloway"]

static func info(type: String) -> Dictionary:
	if UNITS.has(type): return UNITS[type]
	if STRUCTS.has(type): return STRUCTS[type]
	return WORKS[type]

static func dir_of(side: int) -> float:
	return 1.0 if side == 0 else -1.0

static func plural(type: String) -> String:
	var n: String = UNITS[type].name.to_lower()
	return {"rifle": "riflemen", "cavalry": "cavalry"}.get(type, n + "s")
