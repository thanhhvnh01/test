extends RefCounted
## Move list and poses. Frames are 1/60 s. Poses only list what differs from their base.
## +X is the fighter's left (sword side), -X the right (banh mi side), +Z towards the foe.
## y = vertical reach of the attack; "low" must be blocked crouching, "over" standing.

const STANCE := {
	"root": Vector3.ZERO, "body": Vector3.ZERO, "hip": Vector3(0, -0.1, 0),
	"hips": Vector3(0, -35, 0), "chest": Vector3(8, -40, 0), "head": Vector3(4, -10, 0),
	"lh": Vector3(0.14, 1.12, 0.48), "rh": Vector3(-0.16, 1.18, 0.2),
	"sword": Vector3(-0.15, 0.85, 0.5), "bread": Vector3(0.1, 0.9, 0.35),
	"lf": Vector3(0.12, 0.09, 0.3), "rf": Vector3(-0.14, 0.09, -0.28),
	"lfr": Vector3(0, -8, 0), "rfr": Vector3(0, -55, 0),
}
const CROUCH := {
	"hip": Vector3(0, -0.47, -0.04), "chest": Vector3(24, -38, 0), "head": Vector3(0, -8, 0),
	"lh": Vector3(0.14, 0.78, 0.5), "rh": Vector3(-0.16, 0.86, 0.26),
	"lf": Vector3(0.16, 0.09, 0.3), "rf": Vector3(-0.17, 0.13, -0.28), "rfr": Vector3(28, -45, 0),
}
const BLOCK := {
	"hip": Vector3(0, -0.16, -0.06), "chest": Vector3(4, -25, 0), "head": Vector3(14, -8, 0),
	"lh": Vector3(0.12, 1.2, 0.4), "sword": Vector3(-0.55, 0.85, 0.05),
	"rh": Vector3(-0.1, 1.3, 0.36), "bread": Vector3(0.6, 0.8, 0.05),
}
const CROUCH_BLOCK := {
	"lh": Vector3(0.12, 0.76, 0.46), "sword": Vector3(-0.5, 0.85, 0.1),
	"rh": Vector3(-0.1, 0.92, 0.42), "bread": Vector3(0.6, 0.8, 0.05), "head": Vector3(12, -8, 0),
}
const JUMP := {
	"hip": Vector3(0, 0.0, 0), "chest": Vector3(20, -25, 0), "lh": Vector3(0.35, 1.2, 0.3), "rh": Vector3(-0.35, 1.2, 0.2),
	"lf": Vector3(0.12, 0.5, 0.25), "rf": Vector3(-0.12, 0.35, -0.15), "lfr": Vector3(25, 0, 0), "rfr": Vector3(45, -10, 0),
}
const HIT_HIGH := {
	"hip": Vector3(0, -0.12, -0.1), "chest": Vector3(-24, -15, 8), "head": Vector3(-38, 20, 10),
	"lh": Vector3(0.45, 1.25, 0.15), "rh": Vector3(-0.45, 1.3, 0.1), "sword": Vector3(0.6, 0.6, 0.3), "bread": Vector3(-0.6, 0.7, 0.2),
}
const HIT_MID := {
	"hip": Vector3(0, -0.2, -0.18), "chest": Vector3(42, -20, 0), "head": Vector3(38, -5, 0),
	"lh": Vector3(0.18, 0.9, 0.42), "rh": Vector3(-0.15, 0.95, 0.35), "sword": Vector3(0.5, -0.4, 0.6), "bread": Vector3(-0.3, 0.5, 0.6),
}
const AIR_HIT := {
	"root": Vector3(0, -0.1, 0), "body": Vector3(-62, 0, 0), "hip": Vector3.ZERO, "hips": Vector3(-10, -10, 0), "chest": Vector3(-18, -5, 0), "head": Vector3(-25, 0, 0),
	"lh": Vector3(0.45, 1.55, 0.25), "rh": Vector3(-0.45, 1.6, 0.2), "sword": Vector3(0.6, 0.7, 0.2), "bread": Vector3(-0.6, 0.7, 0.2),
	"lf": Vector3(0.18, 0.25, 0.4), "rf": Vector3(-0.18, 0.18, 0.2), "rfr": Vector3(10, -10, 0),
}
const LYING := {
	"root": Vector3(0, -0.82, 0), "body": Vector3(-90, 0, 0), "hip": Vector3.ZERO, "hips": Vector3.ZERO, "chest": Vector3(0, 0, 0), "head": Vector3(-6, 15, 0),
	"lh": Vector3(0.62, 1.22, -0.03), "rh": Vector3(-0.6, 1.1, -0.03), "sword": Vector3(0.8, 0.6, 0.0), "bread": Vector3(-0.8, 0.5, 0.0),
	"lf": Vector3(0.18, 0.13, 0.03), "rf": Vector3(-0.17, 0.2, 0.12), "lfr": Vector3(20, 15, 0), "rfr": Vector3(20, -15, 0),
}
const KNEEL := {
	"hip": Vector3(0, -0.45, -0.1), "chest": Vector3(45, -20, 0), "head": Vector3(20, 0, 0), "lh": Vector3(0.25, 0.45, 0.4), "rh": Vector3(-0.25, 0.4, 0.35),
	"rf": Vector3(-0.17, 0.13, -0.35), "rfr": Vector3(40, -20, 0),
}
const DIZZY := {
	"hip": Vector3(0, -0.18, 0), "chest": Vector3(20, -15, 0), "head": Vector3(30, 0, 0), "lh": Vector3(0.25, 0.75, 0.2), "rh": Vector3(-0.25, 0.75, 0.15),
}
const WIN := {
	"body": Vector3(0, -50, 0),
	"hip": Vector3(0, -0.02, 0), "hips": Vector3(0, -10, 0), "chest": Vector3(-6, -12, 0), "head": Vector3(-6, -10, 0),
	"lh": Vector3(0.22, 1.86, 0.12), "sword": Vector3(0.1, 1, 0.05), "rh": Vector3(-0.3, 1.22, 0.24), "bread": Vector3(-0.3, 0.9, 0.2),
	"lf": Vector3(0.16, 0.09, 0.14), "rf": Vector3(-0.18, 0.09, -0.12),
}
const BITE := {
	"body": Vector3(0, -60, 0), "chest": Vector3(2, -8, 0), "head": Vector3(10, 0, 0), "rh": Vector3(-0.2, 1.43, 0.34), "bread": Vector3(0.9, 0.12, -0.05),
	"lh": Vector3(0.3, 0.85, 0.3), "sword": Vector3(0.4, -0.7, 0.4), "hip": Vector3(0, -0.05, 0),
}
const CHEW := {
	"body": Vector3(0, -60, 0), "chest": Vector3(-2, -8, 0), "head": Vector3(-6, 0, 0), "rh": Vector3(-0.28, 1.3, 0.4), "bread": Vector3(0.9, 0.3, 0),
	"lh": Vector3(0.3, 0.85, 0.3), "sword": Vector3(0.4, -0.7, 0.4), "hip": Vector3(0, -0.05, 0),
}
const DRAW := {
	"hip": Vector3(0, -0.32, -0.1), "hips": Vector3(0, -60, 0), "chest": Vector3(28, -75, 0), "head": Vector3(0, -10, 0),
	"lh": Vector3(-0.25, 0.85, 0.05), "sword": Vector3(-0.35, -0.1, -0.9), "lf": Vector3(0.12, 0.09, 0.42), "rf": Vector3(-0.14, 0.12, -0.4),
}
const CUT := {
	"hip": Vector3(0, -0.34, 0.12), "hips": Vector3(0, 10, 0), "chest": Vector3(22, 25, 0), "head": Vector3(4, 0, 0),
	"lh": Vector3(0.62, 1.0, 0.35), "sword": Vector3(0.9, 0.05, 0.4), "rh": Vector3(-0.4, 1.0, -0.2), "bread": Vector3(-0.5, 0.3, -0.7),
	"lf": Vector3(0.14, 0.09, 0.52), "rf": Vector3(-0.14, 0.14, -0.42), "rfr": Vector3(30, -35, 0),
}

const MOVES := {
	"slash1": {"name": "Chém Ngang", "su": 6, "ac": 4, "dmg": 5, "reach": 1.55, "y": [1.2, 1.6], "stun": 22, "push": 1.6, "trail": "sword",
		"chain": {"U": "slash2", "J": "bread1"}, "fwd": [[2, 9, 1.6]], "keys": [
		[4, {"lh": Vector3(0.42, 1.38, 0.12), "sword": Vector3(0.7, 0.5, -0.5), "chest": Vector3(4, 0, 0), "hips": Vector3(0, -15, 0)}],
		[7, {"lh": Vector3(0.02, 1.34, 0.66), "sword": Vector3(-0.15, 0.05, 1), "chest": Vector3(12, -52, 0), "hip": Vector3(0, -0.14, 0.1)}],
		[10, {"lh": Vector3(-0.32, 1.2, 0.42), "sword": Vector3(-1, -0.15, 0.15), "chest": Vector3(12, -72, 0), "hip": Vector3(0, -0.14, 0.1)}],
		[23, {}]]},
	"slash2": {"name": "Chém Ngược", "su": 6, "ac": 4, "dmg": 6, "reach": 1.6, "y": [0.9, 1.5], "stun": 24, "push": 1.6, "trail": "sword", "react": "mid",
		"chain": {"I": "slash3", "K": "kick"}, "fwd": [[1, 9, 2.0]], "keys": [
		[3, {"lh": Vector3(-0.3, 1.05, 0.3), "sword": Vector3(-1, -0.2, -0.2), "chest": Vector3(10, -80, 0)}],
		[7, {"lh": Vector3(0.12, 1.15, 0.66), "sword": Vector3(0.1, 0.05, 1), "chest": Vector3(14, -30, 0), "hip": Vector3(0, -0.16, 0.12)}],
		[10, {"lh": Vector3(0.55, 1.3, 0.35), "sword": Vector3(1, 0.25, 0.1), "chest": Vector3(6, 12, 0), "hip": Vector3(0, -0.14, 0.12)}],
		[25, {}]]},
	"slash3": {"name": "Hất Tung", "su": 9, "ac": 5, "dmg": 8, "reach": 1.7, "y": [0.4, 2.1], "stun": 30, "push": 1.0, "launch": 7.2, "trail": "sword", "heavy": true,
		"fwd": [[2, 11, 3.0]], "keys": [
		[6, {"hip": Vector3(0, -0.34, 0), "lh": Vector3(0.12, 0.6, -0.05), "sword": Vector3(0.1, -0.4, -0.9), "chest": Vector3(30, -20, 0)}],
		[10, {"lh": Vector3(0.05, 1.2, 0.66), "sword": Vector3(0, 0.15, 1), "chest": Vector3(4, -40, 0), "hip": Vector3(0, -0.12, 0.12)}],
		[14, {"lh": Vector3(0.12, 1.86, 0.18), "sword": Vector3(0, 1, -0.25), "chest": Vector3(-14, -40, 0), "hip": Vector3(0, 0.0, 0.1), "head": Vector3(-12, -10, 0)}],
		[34, {}]]},
	"heavy": {"name": "Bổ Đầu", "su": 14, "ac": 4, "dmg": 11, "reach": 1.65, "y": [0.6, 1.8], "stun": 30, "push": 3.0, "type": "over", "trail": "sword", "heavy": true, "react": "mid",
		"fwd": [[8, 16, 2.8]], "keys": [
		[10, {"lh": Vector3(0.12, 1.84, -0.02), "sword": Vector3(0.05, 0.35, -0.95), "chest": Vector3(-14, -30, 0), "hip": Vector3(0, -0.02, -0.06)}],
		[15, {"lh": Vector3(0.02, 1.2, 0.7), "sword": Vector3(0, 0.1, 1), "chest": Vector3(26, -40, 0), "hip": Vector3(0, -0.24, 0.16), "lf": Vector3(0.12, 0.09, 0.46)}],
		[19, {"lh": Vector3(-0.04, 0.72, 0.52), "sword": Vector3(-0.1, -0.5, 0.85), "chest": Vector3(38, -45, 0), "hip": Vector3(0, -0.3, 0.16), "lf": Vector3(0.12, 0.09, 0.46)}],
		[38, {}]]},
	"bread1": {"name": "Tát Bánh Mì", "su": 7, "ac": 4, "dmg": 4, "reach": 1.25, "y": [1.2, 1.7], "stun": 23, "push": 1.4, "trail": "bread", "crumbs": true,
		"chain": {"J": "bread2", "K": "kick"}, "fwd": [[2, 10, 2.0]], "keys": [
		[5, {"rh": Vector3(-0.5, 1.4, -0.15), "bread": Vector3(-0.6, 0.6, -0.5), "chest": Vector3(4, -80, 0)}],
		[8, {"rh": Vector3(-0.02, 1.42, 0.58), "bread": Vector3(0.1, 0.25, 1), "chest": Vector3(12, 15, 0), "hips": Vector3(0, 0, 0), "hip": Vector3(0, -0.14, 0.1), "lh": Vector3(0.4, 1.1, 0.0)}],
		[11, {"rh": Vector3(0.3, 1.32, 0.42), "bread": Vector3(1, 0.1, 0.3), "chest": Vector3(12, 35, 0), "hips": Vector3(0, 5, 0), "hip": Vector3(0, -0.14, 0.1), "lh": Vector3(0.4, 1.1, 0.0)}],
		[24, {}]]},
	"bread2": {"name": "Vả Bánh Mì", "su": 7, "ac": 4, "dmg": 6, "reach": 1.3, "y": [1.1, 1.7], "stun": 26, "push": 2.0, "trail": "bread", "crumbs": true,
		"chain": {"I": "slash3", "K": "kick"}, "fwd": [[2, 10, 2.2]], "keys": [
		[4, {"rh": Vector3(0.28, 1.35, 0.3), "bread": Vector3(1, 0.2, -0.2), "chest": Vector3(10, 40, 0)}],
		[8, {"rh": Vector3(-0.1, 1.45, 0.6), "bread": Vector3(-0.1, 0.25, 1), "chest": Vector3(8, -30, 0), "hip": Vector3(0, -0.14, 0.12)}],
		[11, {"rh": Vector3(-0.55, 1.45, 0.25), "bread": Vector3(-1, 0.25, 0.1), "chest": Vector3(4, -75, 0), "hip": Vector3(0, -0.14, 0.12)}],
		[27, {}]]},
	"kick": {"name": "Đá Vòng", "su": 10, "ac": 4, "dmg": 8, "reach": 1.25, "y": [1.0, 1.7], "stun": 28, "push": 5.0, "heavy": true,
		"fwd": [[4, 12, 1.8]], "keys": [
		[6, {"rf": Vector3(-0.2, 0.75, 0.2), "rfr": Vector3(40, -20, 0), "chest": Vector3(-6, -20, 0), "hips": Vector3(0, -10, 0), "hip": Vector3(0, -0.06, 0.05)}],
		[11, {"rf": Vector3(0.0, 1.42, 0.86), "rfr": Vector3(-50, 20, 0), "chest": Vector3(-26, 30, 0), "hips": Vector3(-20, 40, 0), "hip": Vector3(0, -0.03, 0.12), "lh": Vector3(0.45, 1.1, -0.1), "rh": Vector3(-0.35, 1.1, 0.1), "lfr": Vector3(0, 60, 0)}],
		[14, {"rf": Vector3(0.25, 1.3, 0.75), "rfr": Vector3(-40, 40, 0), "chest": Vector3(-24, 45, 0), "hips": Vector3(-18, 60, 0), "hip": Vector3(0, -0.03, 0.12), "lh": Vector3(0.45, 1.1, -0.1), "rh": Vector3(-0.35, 1.1, 0.1), "lfr": Vector3(0, 60, 0)}],
		[22, {"rf": Vector3(-0.1, 0.5, 0.2), "rfr": Vector3(30, -20, 0)}], [32, {}]]},
	"low_slash": {"name": "Đâm Thấp", "su": 7, "ac": 4, "dmg": 4, "reach": 1.6, "y": [0.1, 0.6], "stun": 18, "push": 1.4, "type": "low", "base": "crouch", "trail": "sword", "react": "mid", "keys": [
		[4, {"lh": Vector3(0.25, 0.6, 0.05), "sword": Vector3(0.1, -0.05, 1)}],
		[8, {"lh": Vector3(0.05, 0.5, 0.72), "sword": Vector3(0, -0.12, 1), "chest": Vector3(40, -60, 0)}], [24, {}]]},
	"uppercut": {"name": "Thăng Thiên Trảm", "su": 8, "ac": 6, "dmg": 13, "reach": 1.35, "y": [0.4, 2.4], "stun": 30, "push": 2.2, "launch": 8.6, "base": "crouch", "trail": "sword", "heavy": true,
		"fwd": [[5, 11, 2.0]], "keys": [
		[5, {"hip": Vector3(0, -0.52, 0), "lh": Vector3(0.2, 0.42, 0.0), "sword": Vector3(0.1, -0.35, -0.9), "chest": Vector3(40, -10, 0)}],
		[9, {"hip": Vector3(0, -0.1, 0.12), "lh": Vector3(0.04, 1.3, 0.66), "sword": Vector3(0, 0.3, 1), "chest": Vector3(0, -45, 0)}],
		[14, {"hip": Vector3(0, 0.04, 0.12), "lh": Vector3(0.14, 1.92, 0.12), "sword": Vector3(0, 1, -0.35), "chest": Vector3(-20, -50, 0), "head": Vector3(-22, -10, 0), "rf": Vector3(-0.14, 0.16, -0.3), "lf": Vector3(0.12, 0.12, 0.3)}],
		[24, {"hip": Vector3(0, 0.0, 0.1), "lh": Vector3(0.14, 1.85, 0.1), "sword": Vector3(0, 1, -0.35), "chest": Vector3(-14, -50, 0), "lf": Vector3(0.12, 0.09, 0.3)}], [42, {}]]},
	"low_bread": {"name": "Thọc Bánh Mì", "su": 6, "ac": 3, "dmg": 3, "reach": 1.2, "y": [0.5, 1.0], "stun": 18, "push": 1.2, "base": "crouch", "trail": "bread", "crumbs": true, "react": "mid", "keys": [
		[3, {"rh": Vector3(-0.3, 0.8, 0.0), "bread": Vector3(0, 0.1, 1)}],
		[7, {"rh": Vector3(-0.02, 0.9, 0.62), "bread": Vector3(0, 0.15, 1), "chest": Vector3(28, 20, 0)}], [19, {}]]},
	"sweep": {"name": "Quét Trụ", "su": 10, "ac": 5, "dmg": 7, "reach": 1.45, "y": [0.0, 0.4], "stun": 30, "push": 1.2, "launch": 3.4, "type": "low", "base": "crouch", "keys": [
		[6, {"body": Vector3(0, 100, 0), "rf": Vector3(-0.3, 0.15, 0.1), "hip": Vector3(0, -0.55, 0)}],
		[12, {"body": Vector3(0, 340, 0), "rf": Vector3(0.0, 0.1, 0.95), "rfr": Vector3(-20, 0, 0), "hip": Vector3(0, -0.58, 0), "chest": Vector3(35, 0, 0), "lh": Vector3(0.35, 0.3, 0.1), "sword": Vector3(1, 0.1, -0.2)}],
		[16, {"body": Vector3(0, 370, 0), "rf": Vector3(0.1, 0.1, 0.95), "rfr": Vector3(-20, 0, 0), "hip": Vector3(0, -0.58, 0), "chest": Vector3(35, 0, 0), "lh": Vector3(0.35, 0.3, 0.1), "sword": Vector3(1, 0.1, -0.2)}],
		[36, {"body": Vector3(0, 360, 0)}]]},
	"air_slash": {"name": "Trảm Không", "su": 7, "ac": 9, "dmg": 8, "reach": 1.5, "y": [-0.5, 1.6], "stun": 26, "push": 2.4, "type": "over", "base": "jump", "trail": "sword", "keys": [
		[5, {"lh": Vector3(0.15, 1.85, -0.05), "sword": Vector3(0, 0.3, -0.95), "chest": Vector3(-12, -20, 0)}],
		[9, {"lh": Vector3(0.05, 1.1, 0.68), "sword": Vector3(0, -0.2, 1), "chest": Vector3(35, -40, 0)}],
		[13, {"lh": Vector3(0.0, 0.75, 0.4), "sword": Vector3(-0.1, -0.9, 0.35), "chest": Vector3(42, -40, 0)}], [60, {"lh": Vector3(0.0, 0.75, 0.4), "sword": Vector3(-0.1, -0.9, 0.35)}]]},
	"air_kick": {"name": "Phi Cước", "su": 6, "ac": 14, "dmg": 7, "reach": 1.2, "y": [-0.3, 1.2], "stun": 26, "push": 4.5, "type": "over", "base": "jump", "heavy": true, "keys": [
		[7, {"rf": Vector3(-0.05, 0.62, 0.85), "rfr": Vector3(-35, 0, 0), "lf": Vector3(0.1, 0.62, 0.05), "chest": Vector3(-16, -40, 0), "hips": Vector3(-20, -20, 0)}],
		[60, {"rf": Vector3(-0.05, 0.62, 0.85), "rfr": Vector3(-35, 0, 0), "lf": Vector3(0.1, 0.62, 0.05), "chest": Vector3(-16, -40, 0)}]]},
	# Specials. "seq" is read relative to facing: D down, F forward, B back.
	"throw": {"name": "BÁNH MÌ PHI TIÊU", "seq": "DF", "btn": "J", "special": true, "su": 15, "ac": 0, "dmg": 9, "stun": 30, "push": 3.0, "y": [1.15, 1.4], "crumbs": true, "react": "high", "keys": [
		[9, {"rh": Vector3(-0.42, 1.62, -0.25), "bread": Vector3(-0.2, 0.7, -0.7), "chest": Vector3(-14, -85, 0), "lh": Vector3(0.2, 1.2, 0.5)}],
		[15, {"rh": Vector3(-0.05, 1.35, 0.6), "bread": Vector3(0, 0.1, 1), "chest": Vector3(24, 20, 0), "hips": Vector3(0, 0, 0), "hip": Vector3(0, -0.2, 0.14), "lh": Vector3(0.42, 0.95, -0.1)}],
		[24, {"rh": Vector3(0.05, 1.1, 0.55), "chest": Vector3(28, 25, 0), "hip": Vector3(0, -0.2, 0.14), "lh": Vector3(0.42, 0.95, -0.1)}], [38, {}]]},
	"tornado": {"name": "LỐC KIẾM", "seq": "DB", "btn": "U", "special": true, "su": 8, "ac": 6, "hits": 4, "gap": 8, "dmg": 4, "reach": 1.5, "y": [0.5, 1.9], "stun": 26, "push": 2.0,
		"last_launch": 6.4, "trail": "sword", "fwd": [[6, 38, 2.6]], "keys": [
		[6, {"lh": Vector3(0.6, 1.15, 0.1), "sword": Vector3(1, 0, 0), "rh": Vector3(-0.6, 1.2, 0), "bread": Vector3(-1, 0.1, 0), "chest": Vector3(0, 30, 0)}],
		[40, {"body": Vector3(0, -1440, 0), "lh": Vector3(0.6, 1.25, 0.05), "sword": Vector3(1, 0.1, 0), "rh": Vector3(-0.6, 1.25, 0), "bread": Vector3(-1, 0.1, 0), "chest": Vector3(0, 0, 0), "hips": Vector3.ZERO, "hip": Vector3(0, -0.12, 0), "lf": Vector3(0.12, 0.09, 0.08), "rf": Vector3(-0.12, 0.09, -0.08)}],
		[60, {"body": Vector3(0, -1440, 0)}]]},
	"dash": {"name": "LƯỚT CHÉM", "seq": "BF", "btn": "I", "special": true, "su": 14, "ac": 9, "dmg": 13, "reach": 1.0, "y": [0.3, 1.7], "stun": 34, "push": -1.0, "launch": 4.8, "ghost": true, "trail": "sword", "heavy": true,
		"fwd": [[13, 22, 19.0]], "keys": [[11, DRAW], [16, CUT], [30, CUT], [46, {}]]},
	"eat": {"name": "ĂN BÁNH MÌ", "seq": "DD", "btn": "J", "special": true, "su": 999, "ac": 0, "dmg": 0, "heal_at": 44, "bites": [16, 30, 44], "keys": [
		[12, BITE], [18, CHEW],
		[25, BITE], [32, CHEW],
		[39, BITE], [46, BITE], [60, {}]]},
	# Fatality: draw, cut through, hold, then snack. Arena drives the events.
	"fatality": {"name": "FATALITY", "su": 9999, "ac": 0, "dmg": 0, "ghost": true, "trail": "sword", "keys": [
		[24, DRAW], [40, DRAW], [45, CUT], [100, CUT], [125, WIN], [150, BITE], [160, BITE], [172, WIN], [9000, WIN]]},
}
const SPECIALS := ["throw", "tornado", "dash", "eat"]
const FATALITY_SEQ := "DDF"


static func pose(overrides: Dictionary, base := "stand") -> Dictionary:
	var p := STANCE.duplicate()
	if base == "crouch":
		p.merge(CROUCH, true)
	elif base == "jump":
		p.merge(JUMP, true)
	p.merge(overrides, true)
	return p
