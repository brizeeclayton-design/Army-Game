class_name Defs
extends RefCounted
## Every unit, and structure with its numbers. Balance the game from this file.

const MAP_W := 72
const MAP_D := 44
const ZONE := 9.0            ## players deploy behind x = -9 and x = +9
const BATTLE_TIME := 180.0
const TUNNEL_MAX := 26.0
const TICK := 0.1

enum Order { HOLD, ATTACK, FLANK_LEFT, FLANK_RIGHT, SNEAK, FOLLOW }
const ORDER_NAMES := ["Hold", "Attack", "Flank left", "Flank right", "Sneak", "Follow"]
const GOING := [Order.ATTACK, Order.FLANK_LEFT, Order.FLANK_RIGHT] ## orders that wait for a start time

## spd: units per second, rng: reach, acc: hit chance up close, cd: seconds between shots, r: base radius
const UNITS := {
	"rifle": {name = "Rifleman", group = "Infantry", cost = 10, hp = 100, spd = 1.55, rng = 17.0, dmg = 55, acc = .34, cd = 2.3, r = .55, order = 1, rank = "Pvt.", role = "Front-line infantry", blurb = "Shoots at medium range and fights with the bayonet up close. Good at everything, best at nothing. Bring plenty to attack or to hold trenches. Can't hurt tanks."},
	"grenadier": {name = "Grenadier", group = "Infantry", cost = 20, hp = 105, spd = 1.6, rng = 12.0, dmg = 88, acc = 1.0, cd = 4.6, r = .55, order = 1, lob = true, rank = "Pvt.", role = "Trench breaker", blurb = "Fires grenades in a high arc, so they drop on troops in trenches that bullets can't reach. Each blast hits everyone close together. Slow to reload and weak within 3 paces."},
	"raider": {name = "Trench raider", group = "Infantry", cost = 18, hp = 115, spd = 2.3, rng = 8.5, dmg = 26, acc = .42, cd = .5, r = .55, order = 1, grenade = true, rank = "Cpl.", role = "Close-quarters attacker", blurb = "Runs fast, throws bombs into trenches from 7 paces, then clears them with a submachine gun and club. Deadly up close, harmless at long range. Send them at a trench, not across open ground."},
	"lmg": {name = "Light gunner", group = "Infantry", cost = 26, hp = 110, spd = 1.35, rng = 15.0, dmg = 18, acc = .19, cd = .2, r = .6, order = 1, supp = .08, rank = "Gnr.", role = "Moving fire support", blurb = "Fires long bursts that pin enemies down, so they move slowly and shoot badly. Light enough to attack with your riflemen. Each bullet does little damage."},
	"mg": {name = "Machine gun crew", group = "Infantry", cost = 40, hp = 140, spd = .7, rng = 20.0, dmg = 23, acc = .2, cd = .16, r = .75, order = 0, supp = .11, rank = "Gnr.", role = "Defensive gun", blurb = "Pours out bullets over a long range, killing and pinning anyone in the open. Moves very slowly and can't fight hand to hand, so put it in a trench facing where the enemy will come."},
	"scout": {name = "Scout", group = "Specialists", cost = 14, hp = 75, spd = 2.5, rng = 9.0, dmg = 35, acc = .3, cd = 1.6, r = .55, order = 4, stealth = .5, sight = 11.0, rank = "L/Cpl.", role = "Spotter for your guns", blurb = "Mortars, field guns and howitzers can only aim at enemies a scout sees within 11 paces. Order Sneak to slip past the enemy and report what is there the night before. Your troops also hit spotted enemies more often. Disarms most traps. Weak in a fight, and guards kill it on sight."},
	"sniper": {name = "Sniper", group = "Specialists", cost = 30, hp = 70, spd = 1.5, rng = 27.0, dmg = 115, acc = .82, cd = 4.4, r = .55, order = 0, stealth = .75, sight = 7.0, rank = "L/Cpl.", role = "Long-range killer", blurb = "Longest reach of any soldier, and one hit kills or nearly kills a soldier. Aims first for officers, then machine gunners and snipers. Order Sneak and it also spots for your guns, but only within 7 paces. Slow to reload. Enemy guards kill it up close."},
	"guard": {name = "Guard", group = "Specialists", cost = 35, hp = 110, spd = 1.5, rng = 8.0, dmg = 40, acc = .3, cd = 1.4, r = .55, order = 0, guard = 6.0, rank = "Sgt.", role = "Stops scouts and snipers", blurb = "Reveals and kills any enemy scout or sniper that comes inside its circle, at night and in battle. The circle reaches 6 paces and only you can see it. Stays where you put it, so place it beside your guns, officers or command post. An average shot against anyone else."},
	"engineer": {name = "Engineer", group = "Specialists", cost = 16, hp = 105, spd = 1.7, rng = 12.0, dmg = 40, acc = .28, cd = 2.4, r = .55, order = 1, cuts = true, rank = "Spr.", role = "Path clearer", blurb = "Cuts through barbed wire in about 2 seconds and disarms most mines and pits it reaches. Send some with the first whistle so the others aren't stuck. An average shot."},
	"flamer": {name = "Flamethrower", group = "Specialists", cost = 30, hp = 130, spd = 1.6, rng = 4.6, dmg = 17, acc = 1.0, cd = .16, r = .6, order = 1, flame = true, rank = "Pvt.", role = "Trench burner", blurb = "Its flames never miss and ignore cover, so it empties trenches fast. It has to get within 4 paces, and bursts into flame when killed, burning anyone beside it."},
	"antitank": {name = "Anti-tank rifle", group = "Specialists", cost = 24, hp = 105, spd = 1.2, rng = 19.0, dmg = 170, acc = .55, cd = 4.0, r = .6, order = 0, at = true, rank = "Gnr.", role = "Tank killer", blurb = "The only soldier whose bullets go through armor. Aims at tanks first. Slow to fire and weaker against infantry, so buy it when you expect tanks."},
	"officer": {name = "Officer", group = "Specialists", cost = 32, hp = 100, spd = 1.6, rng = 9.0, dmg = 40, acc = .4, cd = 1.2, r = .55, order = 1, rank = "Capt.", role = "Leader", blurb = "Soldiers within 7 paces hit about a fifth more often and recover their nerve faster, so fewer run away. If the officer dies, those closest lose heart. Keep it near the fight but not in front."},
	"cavalry": {name = "Cavalry", group = "Heavy", cost = 28, hp = 150, spd = 4.3, rng = 1.9, dmg = 95, acc = .85, cd = .9, r = .85, order = 1, mounted = true, rank = "Tpr.", role = "Fast charger", blurb = "The fastest unit. Rides down infantry and gun crews with a sword and has no gun. Barbed wire stops it almost dead, it can't cross water, and it can barely scratch tanks. Best sent round the flanks."},
	"lighttank": {name = "Light tank", group = "Heavy", cost = 80, hp = 480, spd = 1.6, rng = 13.0, dmg = 75, acc = .7, cd = 2.6, r = 1.25, order = 1, armor = true, vehicle = true, rank = "Crew of", role = "Fast armor", blurb = "Fires small explosive shells while bullets bounce off. Crushes wire and trees and keeps up with infantry. Watch for anti-tank rifles, mines and field guns."},
	"tank": {name = "Heavy tank", group = "Heavy", cost = 130, hp = 950, spd = .95, rng = 16.0, dmg = 120, acc = .75, cd = 3.4, r = 1.7, order = 1, armor = true, vehicle = true, rank = "Crew of", role = "Heavy breakthrough", blurb = "The toughest unit, with twice the health of a light tank and harder-hitting shells. Crushes wire and leads an attack through the line. Very slow. Watch for anti-tank rifles, mines and field guns."},
	"mortar": {name = "Trench mortar", group = "Guns", cost = 35, hp = 130, spd = 0.0, rng = 27.0, minr = 5.0, dmg = 95, cd = 5.2, r = .8, order = 0, gun = true, blast = 2.0, flight = 1.7, arc = 9.0, rank = "Bdr.", role = "Short-range gun", blurb = "Drops shells on troops 5 to 27 paces away and reloads quickly. Can't move. Only fires at enemies your scouts or sneaking snipers spot, apart from the barrage you aim."},
	"fieldgun": {name = "Field gun", group = "Guns", cost = 50, hp = 170, spd = 0.0, rng = 45.0, minr = 7.0, dmg = 105, cd = 4.6, r = 1.15, order = 0, gun = true, blast = 1.9, flight = .9, arc = 2.6, rank = "Bdr.", role = "Tank-hunting gun", blurb = "Fast, flat shells that hit tanks extra hard, and it aims at tanks first. Reaches 7 to 45 paces. Can't move. Only fires at enemies your scouts or sneaking snipers spot, apart from the barrage you aim."},
	"howitzer": {name = "Howitzer", group = "Guns", cost = 70, hp = 190, spd = 0.0, rng = 72.0, minr = 10.0, dmg = 155, cd = 8.5, r = 1.25, order = 0, gun = true, blast = 3.1, flight = 2.4, arc = 11.0, rank = "Sgt.", role = "Heavy long-range gun", blurb = "The biggest blast in the game, and it reaches the whole table except the nearest 10 paces. Slow to reload and can't move. Only fires at enemies your scouts or sneaking snipers spot, apart from the barrage you aim."},
}
const TROOPS := ["rifle", "grenadier", "raider", "lmg", "mg", "scout", "sniper", "guard", "engineer", "flamer", "antitank", "officer", "cavalry", "lighttank", "tank"]
const GUNS := ["mortar", "fieldgun", "howitzer"]

const STRUCTS := {
	"hq": {name = "Command post", cost = 0, hp = 600, r = 1.5, blurb = "Lose it and you lose the battle. You have one, and moving it is free."},
}
const WORKS := {
	"trench": {name = "Trench", cost = 1, per = " per step", blurb = "Drag to dig. The best cover on the field."},
	"tunnel": {name = "Tunnel", cost = 3, per = " per step", blurb = "Drag from your side into no man's land. Attackers near the entrance use it unseen."},
	"wire": {name = "Barbed wire", cost = 3, per = " per coil", blurb = "Drag to lay. Holds infantry in the open and stops horses."},
	"sandbag": {name = "Sandbags", cost = 2, per = " per stack", blurb = "Drag to stack. Good cover where you can't dig."},
	"mine": {name = "Land mine", cost = 6, per = "", blurb = "Goes off under the first enemy to step on it."},
	"pit": {name = "Spike pit", cost = 6, per = "", blurb = "Hidden under leaves. Swallows two soldiers or one horse."},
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
