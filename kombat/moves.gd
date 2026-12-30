extends RefCounted
## Fighters and their move lists. Frames are 1/60 s, distances are metres (y up).
## y = vertical reach of the attack; "low" must be blocked crouching, "over" standing.
## mound = clip and time of a bare heap of dirt.
## Frame data: su = startup, ac = active, rec = recovery, dmg = damage, stun = hitstun, stop = hitstop, push = knockback.
## chain = button (D in front: with down held) -> next move, inside the frames cancel [from, to). A move that touches nothing chains after its active frames.
## Optional: inv = untouchable, armor = takes damage but is not interrupted, both [from, to).
## clip = sprite animation. It is stretched to the frame data, with its strike drawing (STRIKES) on the first active frame.
## beast / human = the kit a fighter turns into, see Fighter.become().
## arc = slash drawn over the strike: [x px, y px, quarter turns, size].
## seek = tunnels towards the foe during those frames.

const EAT := {"name": "ĂN BÁNH MÌ", "clip": "eat", "seq": "DD", "btn": "I", "special": true, "su": 60, "ac": 0, "rec": 0, "dmg": 0, "heal_at": 44, "bites": [14, 29, 44]}
## Known to every fighter: triple crouch, then kick.
const DROP_KICK := {"name": "SONG PHI CƯỚC", "clip": "drop_kick", "seq": "DDD", "btn": "K", "special": true, "su": 8, "ac": 6, "rec": 11, "dmg": 13, "reach": 1.42, "y": [0.4, 1.6], "stun": 32, "stop": 13, "push": 6.0, "launch": 5.0, "heavy": true, "react": "mid", "fwd": [[3, 15, 6.0]]}
## Known to every fighter: punch or kick out of a sprint. The run carries into the blow.
const SPRINT_PUNCH := {"name": "XUNG QUYỀN", "clip": "sprint_punch", "su": 6, "ac": 5, "rec": 12, "dmg": 9, "reach": 1.67, "y": [0.6, 1.6], "stun": 32, "stop": 13, "push": 6.0, "heavy": true, "react": "mid", "fwd": [[0, 6, 8.75], [6, 14, 4.0]]}
const SPRINT_KICK := {"name": "TRƯỢT CƯỚC", "clip": "sprint_kick", "su": 6, "ac": 9, "rec": 12, "dmg": 8, "reach": 1.36, "y": [0.0, 0.5], "stun": 30, "stop": 13, "push": 2.0, "launch": 3.6, "type": "low", "base": "crouch", "heavy": true, "fwd": [[0, 6, 8.75], [6, 16, 6.0]]}

## Known to every fighter: kicks and an uppercut with a direction held.
const FWD_KICK := {"name": "ĐÁ BỔ", "clip": "fwd_kick", "su": 12, "ac": 4, "rec": 13, "dmg": 8, "reach": 1.47, "y": [0.4, 1.7], "stun": 26, "stop": 13, "push": 2.5, "type": "over", "heavy": true, "fwd": [[5, 13, 3.0]]}
const BACK_PUNCH := {"name": "ĐẤM MÓC", "clip": "back_punch", "su": 6, "ac": 5, "rec": 14, "dmg": 7, "reach": 1.0, "y": [0.9, 2.5], "stun": 26, "stop": 13, "push": 2.0, "heavy": true, "fwd": [[1, 7, 4.0]]}
const BACK_KICK := {"name": "ĐẠP LÙI", "clip": "back_kick", "su": 8, "ac": 4, "rec": 13, "dmg": 6, "reach": 1.08, "y": [0.5, 1.2], "stun": 24, "stop": 13, "push": 7.0, "heavy": true, "react": "mid", "fwd": [[2, 9, 4.0], [12, 20, -5.0]]}
const LOW_KICK := {"name": "QUÉT CHÂN", "clip": "low_kick", "su": 8, "ac": 4, "rec": 12, "dmg": 6, "reach": 1.33, "y": [0.0, 0.4], "stun": 28, "stop": 7, "push": 1.4, "launch": 3.2, "type": "low", "base": "crouch", "fwd": [[1, 8, 4.0]]}

const KITS := {
	"tu_nguoi": {
		"title": "MOLY", "chips": "dust", "slash": "e4f2ff", "stride": 1.3, "beast": "tu_xeng",
		"stand": {"J": "stab", "K": "kick"},
		"crouch": {"J": "low_slash", "K": "low_kick"},
		"forward": {"J": "fwd_punch", "K": "fwd_kick"}, "back": {"J": "back_punch", "K": "back_kick"},
		"air": "dive", "specials": ["drop_kick", "throw", "eat"],
		"moves": {
			"stab": {"name": "Đâm Vuốt", "clip": "stab", "su": 4, "reach": 1.44, "ac": 3, "rec": 7, "dmg": 4, "y": [1.1, 1.5], "stun": 14, "stop": 7, "push": 1.6, "cancel": [4, 14], "chain": {"J": "slash"}, "fwd": [[1, 5, 8.75]]},
			"slash": {"name": "Chém Vuốt", "clip": "slash", "su": 12, "reach": 1.53, "arc": [20, -36, 0, 1.2], "ac": 4, "rec": 18, "dmg": 6, "y": [0.8, 1.5], "stun": 20, "stop": 13, "push": 1.2, "cut": true, "react": "mid", "cancel": [12, 34], "heavy": true, "chain": {"J": "rise", "K": "kick", "DK": "low_kick"}, "fwd": [[5, 13, 4.4]]},
			"kick": {"name": "Đá Ngang", "clip": "kick", "su": 8, "reach": 1.33, "ac": 5, "rec": 9, "dmg": 7, "y": [0.6, 1.3], "stun": 28, "stop": 13, "push": 5.0, "heavy": true, "react": "mid", "fwd": [[2, 9, 4.0]]},
			"rise": {"name": "Trảm Thăng", "clip": "rise", "su": 6, "reach": 1.3, "arc": [10, -48, -1, 1.3], "ac": 7, "rec": 11, "dmg": 8, "y": [0.4, 2.2], "stun": 30, "stop": 13, "push": 1.2, "launch": 7.4, "cut": true, "heavy": true, "fwd": [[1, 8, 6.5]]},
			"low_slash": {"name": "Chém Thấp", "clip": "low_slash", "su": 7, "reach": 1.53, "arc": [18, -12, 0, 0.9], "ac": 4, "rec": 7, "dmg": 5, "y": [0.0, 0.5], "stun": 28, "stop": 7, "push": 1.2, "launch": 3.2, "type": "low", "base": "crouch"},
			"dive": {"name": "Bổ Nhào", "clip": "dive", "su": 7, "reach": 1.31, "arc": [16, -30, 0, 1.2], "ac": 10, "rec": 5, "dmg": 8, "y": [-0.6, 1.5], "stun": 26, "stop": 7, "push": 2.6, "type": "over", "base": "jump", "cut": true},
			"drop_kick": DROP_KICK,
			"sprint_punch": SPRINT_PUNCH,
			"sprint_kick": SPRINT_KICK,
			"fwd_punch": {"name": "Đấm Lao", "clip": "fwd_punch", "su": 7, "ac": 4, "rec": 12, "dmg": 5, "reach": 1.61, "y": [0.8, 1.5], "stun": 18, "stop": 7, "push": 2.4, "cut": true, "react": "mid", "cancel": [7, 23], "chain": {"J": "slash", "K": "kick", "DK": "low_kick"}, "fwd": [[2, 8, 7.0]]},
			"fwd_kick": FWD_KICK,
			"back_punch": BACK_PUNCH,
			"back_kick": BACK_KICK,
			"low_kick": LOW_KICK,
			"throw": {"name": "PHI DAO", "clip": "knife_throw", "seq": "DF", "btn": "J", "special": true, "shot": "knife_projectile", "shot_height": 30.0, "su": 10, "ac": 0, "rec": 15, "dmg": 8, "stun": 28, "stop": 7, "push": 3.0, "y": [0.8, 1.1]},
			"eat": EAT,
		},
	},
	"tu_xeng": {
		"title": "MOLY", "chips": "fur", "stride": 1.16, "slash": "ffe0dc", "human": "tu_nguoi", "mound": ["burrow_move", 0],
		"stand": {"J": "claw_jab", "K": "helmet_butt", "I": "double_rake"},
		"crouch": {"J": "low_rake", "K": "low_kick", "I": "rising_shovel"},
		"forward": {"J": "fwd_punch", "K": "fwd_kick"}, "back": {"J": "back_punch", "K": "back_kick"},
		"air": "air_claw", "specials": ["drop_kick", "throw", "drill_rush", "burrow_ambush", "eat"],
		"moves": {
			"claw_jab": {"name": "Cào Nhanh", "clip": "claw_jab", "arc": [20, -38, 0, 0.8], "su": 4, "ac": 3, "rec": 7, "dmg": 5, "reach": 1.95, "y": [1.15, 1.6], "stun": 14, "stop": 7, "push": 1.6, "cut": true,
				"cancel": [4, 14], "chain": {"J": "claw_cross"}, "fwd": [[1, 6, 1.6]]},
			"claw_cross": {"name": "Cào Chéo", "clip": "claw_cross", "arc": [20, -34, 0, 1.0], "su": 12, "ac": 4, "rec": 18, "dmg": 6, "reach": 1.95, "y": [0.8, 1.4], "stun": 20, "stop": 13, "push": 1.4, "cut": true, "react": "mid",
				"cancel": [12, 34], "heavy": true, "chain": {"J": "rising_shovel", "K": "helmet_butt", "DK": "low_kick"}, "fwd": [[5, 13, 2.2]]},
			"rising_shovel": {"name": "Xẻng Hất", "clip": "rising_shovel", "arc": [10, -48, -1, 1.2], "su": 6, "ac": 7, "rec": 11, "dmg": 9, "reach": 1.5, "y": [0.4, 2.2], "stun": 30, "stop": 13, "push": 1.2, "launch": 7.6, "cut": true, "heavy": true,
				"fwd": [[2, 9, 3.0]]},
			"double_rake": {"name": "Bổ Đôi", "clip": "double_rake", "arc": [22, -32, 0, 1.25], "su": 13, "ac": 5, "rec": 15, "dmg": 11, "reach": 2.05, "y": [0.5, 1.8], "stun": 30, "stop": 13, "push": 3.0, "type": "over", "cut": true, "heavy": true, "react": "mid",
				"fwd": [[9, 16, 2.8]]},
			"helmet_butt": {"name": "Húc Đầu", "clip": "helmet_butt", "su": 8, "ac": 5, "rec": 9, "dmg": 8, "reach": 1.65, "y": [0.6, 1.4], "stun": 28, "stop": 13, "push": 5.0, "heavy": true, "react": "mid",
				"fwd": [[4, 11, 2.6]]},
			"low_rake": {"name": "Cào Thấp", "clip": "low_rake", "arc": [18, -14, 0, 0.8], "su": 6, "ac": 4, "rec": 6, "dmg": 4, "reach": 1.85, "y": [0.1, 0.7], "stun": 18, "stop": 7, "push": 1.4, "type": "low", "base": "crouch", "cut": true, "react": "mid"},
			"air_claw": {"name": "Vồ Không", "clip": "air_claw", "arc": [18, -26, 0, 1.1], "su": 7, "ac": 10, "rec": 5, "dmg": 8, "reach": 1.8, "y": [-0.5, 1.6], "stun": 26, "stop": 7, "push": 2.6, "type": "over", "base": "jump", "cut": true},
			# Specials. "seq" is read relative to facing: D down, F forward, B back.
			"drop_kick": DROP_KICK,
			"sprint_punch": SPRINT_PUNCH,
			"sprint_kick": SPRINT_KICK,
			"fwd_punch": {"name": "Đấm Lao", "clip": "fwd_punch", "su": 7, "ac": 4, "rec": 12, "dmg": 5, "reach": 2.03, "y": [0.8, 1.5], "stun": 18, "stop": 7, "push": 2.4, "cut": true, "react": "mid", "cancel": [7, 23], "chain": {"J": "claw_cross", "K": "helmet_butt", "DK": "low_kick"}, "fwd": [[2, 8, 7.0]]},
			"fwd_kick": FWD_KICK,
			"back_punch": BACK_PUNCH,
			"back_kick": BACK_KICK,
			"low_kick": LOW_KICK,
			"throw": {"name": "NÉM ĐÁ", "clip": "rock_toss", "seq": "DF", "btn": "J", "special": true, "shot": "rock_projectile", "shot_height": 34.0, "spin": true, "su": 14, "ac": 0, "rec": 15, "dmg": 9, "stun": 30, "stop": 7, "push": 3.0, "y": [0.8, 1.1]},
			"drill_rush": {"name": "MŨI KHOAN", "clip": "drill_rush", "seq": "DB", "btn": "I", "special": true, "wide": true, "su": 6, "ac": 3, "rec": 9, "hits": 4, "gap": 4, "dmg": 4, "reach": 1.8, "y": [0.2, 1.1], "stun": 26, "stop": 7, "push": 2.4,
				"last_launch": 6.4, "cut": true, "fwd": [[5, 22, 5.5]]},
			"burrow_ambush": {"name": "PHỤC KÍCH ĐẤT", "clip": "burrow_ambush", "seq": "BF", "btn": "I", "special": true, "ghost": true, "su": 34, "ac": 9, "rec": 15, "dmg": 14, "reach": 1.35, "y": [0.0, 2.4], "stun": 34, "stop": 13, "push": 1.4, "launch": 8.0, "heavy": true,
				"inv": [12, 34], "seek": [15, 32]},
			"eat": EAT,
			"fatality": {"name": "FATALITY", "clip": "burrow_ambush", "su": 9000, "ac": 0, "rec": 0, "dmg": 0, "ghost": true},
		},
	},
	"te_van": {
		"title": "TÊ VÂN", "chips": "scale", "stride": 1.44, "slash": "8ff0dc", "mound": ["drill_burst", 22],
		"stand": {"J": "jab", "K": "heel_kick"},
		"crouch": {"J": "low_punch", "K": "tail_sweep"},
		"forward": {"J": "fwd_punch", "K": "fwd_kick"}, "back": {"J": "back_punch", "K": "back_kick"},
		"air": "air_heel", "specials": ["drop_kick", "throw", "shell_roll", "drill_burst"],
		"moves": {
			"jab": {"name": "Đấm Thẳng", "clip": "jab", "su": 4, "ac": 3, "rec": 7, "dmg": 4, "reach": 1.5, "y": [1.2, 1.6], "stun": 14, "stop": 7, "push": 1.6, "cancel": [4, 14], "chain": {"J": "cross"}, "fwd": [[1, 6, 1.6]]},
			"cross": {"name": "Đấm Xoáy", "clip": "cross", "su": 12, "ac": 4, "rec": 18, "dmg": 6, "reach": 1.55, "y": [1.2, 1.6], "stun": 20, "stop": 13, "push": 1.8, "cancel": [12, 34], "heavy": true, "chain": {"J": "rising_scale", "K": "heel_kick", "DK": "tail_sweep"}, "fwd": [[6, 13, 2.0]]},
			"rising_scale": {"name": "Vảy Ngược", "clip": "rising_scale", "arc": [6, -52, -1, 1.2], "su": 6, "ac": 7, "rec": 11, "dmg": 9, "reach": 1.3, "y": [0.4, 2.3], "stun": 30, "stop": 13, "push": 1.2, "launch": 7.6, "heavy": true, "fwd": [[2, 9, 3.0]]},
			"heel_kick": {"name": "Đạp Gót", "clip": "heel_kick", "arc": [8, -36, 0, 0.8], "su": 9, "ac": 5, "rec": 10, "dmg": 8, "reach": 1.35, "y": [0.6, 1.2], "stun": 28, "stop": 13, "push": 5.0, "heavy": true, "react": "mid", "fwd": [[3, 11, 2.4]]},
			"tail_sweep": {"name": "Quét Đuôi", "clip": "tail_sweep", "arc": [26, -12, 0, 0.8], "su": 10, "ac": 6, "rec": 13, "dmg": 7, "reach": 1.85, "y": [0.0, 0.4], "stun": 30, "stop": 7, "push": 1.2, "launch": 3.4, "type": "low", "base": "crouch"},
			"air_heel": {"name": "Phi Cước", "clip": "air_heel", "arc": [6, -22, 0, 0.9], "su": 7, "ac": 10, "rec": 5, "dmg": 7, "reach": 1.25, "y": [-0.3, 1.3], "stun": 26, "stop": 13, "push": 4.0, "type": "over", "base": "jump", "heavy": true},
			"drop_kick": DROP_KICK,
			"sprint_punch": SPRINT_PUNCH,
			"sprint_kick": SPRINT_KICK,
			"fwd_punch": {"name": "Đấm Lao", "clip": "fwd_punch", "su": 7, "ac": 4, "rec": 12, "dmg": 5, "reach": 1.89, "y": [0.8, 1.5], "stun": 18, "stop": 7, "push": 2.4, "react": "mid", "cancel": [7, 23], "chain": {"J": "cross", "K": "heel_kick", "DK": "tail_sweep"}, "fwd": [[2, 8, 7.0]]},
			"fwd_kick": FWD_KICK,
			"back_punch": BACK_PUNCH,
			"back_kick": BACK_KICK,
			"low_punch": {"name": "Đấm Thấp", "clip": "low_punch", "su": 5, "ac": 3, "rec": 8, "dmg": 3, "reach": 1.72, "y": [0.0, 0.6], "stun": 16, "stop": 7, "push": 1.4, "type": "low", "base": "crouch", "react": "mid"},
			"throw": {"name": "PHÓNG VẢY", "clip": "shard_fan", "seq": "DF", "btn": "J", "special": true, "shot": "shard_projectile", "shot_height": 39.0, "su": 11, "ac": 0, "rec": 16, "dmg": 8, "stun": 28, "stop": 7, "push": 2.6, "y": [0.9, 1.2]},
			"shell_roll": {"name": "LĂN VẢY", "clip": "shell_roll", "seq": "DB", "btn": "I", "special": true, "wide": true, "su": 8, "ac": 3, "rec": 13, "hits": 4, "gap": 4, "dmg": 4, "reach": 0.95, "y": [0.0, 1.0], "stun": 26, "stop": 7, "push": 2.4,
				"last_launch": 6.4, "fwd": [[7, 25, 7.0]]},
			"drill_burst": {"name": "ĐỊA CHẤN", "clip": "drill_burst", "seq": "BF", "btn": "I", "special": true, "ghost": true, "su": 35, "ac": 9, "rec": 14, "dmg": 14, "reach": 1.3, "y": [0.0, 2.4], "stun": 34, "stop": 13, "push": 1.4, "launch": 8.0, "heavy": true,
				"inv": [16, 35], "seek": [18, 33]},
		},
	},
}
## When each clip draws its strike, from the sprite build.
const STRIKES := {"tu_xeng": {"claw_jab": 5, "claw_cross": 7, "helmet_butt": 8, "rising_shovel": 6, "double_rake": 9, "low_rake": 6, "air_claw": 7, "drill_rush": 6, "burrow_ambush": 34, "drop_kick": 8, "sprint_punch": 6, "sprint_kick": 6, "fwd_punch": 7, "fwd_kick": 12, "back_punch": 6, "back_kick": 8, "low_kick": 7}, "te_van": {"jab": 5, "cross": 6, "rising_scale": 6, "heel_kick": 7, "tail_whip": 8, "tail_sweep": 8, "air_heel": 7, "shell_roll": 8, "drill_burst": 35, "drop_kick": 8, "sprint_punch": 6, "sprint_kick": 6, "fwd_punch": 7, "fwd_kick": 12, "back_punch": 6, "back_kick": 8, "low_punch": 5}, "tu_nguoi": {"stab": 5, "slash": 7, "cleave": 13, "kick": 8, "rise": 6, "low_slash": 7, "dive": 7, "drop_kick": 8, "sprint_punch": 6, "sprint_kick": 6, "fwd_punch": 7, "fwd_kick": 12, "back_punch": 6, "back_kick": 8, "low_kick": 7}}
## The blast when the beast breaks out.
const MORPH_BLAST := {"dmg": 3, "stun": 26, "stop": 13, "push": 6.0, "launch": 3.5, "heavy": true}
const FATALITY_SEQ := "DDF"
