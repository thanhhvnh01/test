extends RefCounted
## Fighters and their move lists. Frames are 1/60 s, distances are metres (y up).
## y = vertical reach of the attack; "low" must be blocked crouching, "over" standing.
## mound = clip and time of a bare heap of dirt.
## clip = sprite animation, rate = its speed. su must be the clip's strike time (STRIKES) / rate.
## beast / human = the kit a fighter turns into, see Fighter.become().
## arc = slash drawn over the strike: [x px, y px, quarter turns, size].
## inv = untouchable while underground, seek = tunnels towards the foe during those frames.

const EAT := {"name": "ĂN BÁNH MÌ", "clip": "eat", "seq": "DD", "btn": "J", "special": true, "su": 999, "ac": 0, "dmg": 0, "heal_at": 44, "bites": [14, 29, 44]}
## Known to every fighter: triple crouch, then kick.
const DROP_KICK := {"name": "SONG PHI CƯỚC", "clip": "drop_kick", "seq": "DDD", "btn": "K", "special": true, "su": 8, "ac": 6, "dmg": 13, "reach": 1.42, "y": [0.4, 1.6], "stun": 32, "push": 6.0, "launch": 5.0, "heavy": true, "react": "mid", "fwd": [[3, 15, 6.0]]}

const KITS := {
	"tu_nguoi": {
		"title": "TƯ XẺNG", "chips": "dust", "slash": "e4f2ff", "stride": 1.3, "beast": "tu_xeng",
		"stand": {"U": "stab", "I": "cleave", "J": "slash", "K": "kick"},
		"crouch": {"U": "low_slash", "I": "rise", "J": "low_slash", "K": "low_slash"},
		"air": "dive", "specials": ["drop_kick", "throw", "eat"],
		"moves": {
			"stab": {"name": "Đâm Vuốt", "clip": "stab", "su": 5, "reach": 1.44, "ac": 4, "dmg": 4, "y": [1.1, 1.5], "stun": 22, "push": 1.6, "chain": {"U": "slash", "J": "slash"}, "fwd": [[1, 6, 7.0]]},
			"slash": {"name": "Chém Vuốt", "clip": "slash", "su": 7, "reach": 1.53, "arc": [20, -36, 0, 1.2], "ac": 4, "dmg": 6, "y": [0.8, 1.5], "stun": 25, "push": 1.2, "cut": true, "react": "mid", "chain": {"I": "rise", "K": "kick"}, "fwd": [[1, 8, 5.0]]},
			"cleave": {"name": "Song Trảm", "clip": "cleave", "su": 13, "reach": 1.61, "arc": [18, -34, 0, 1.4], "ac": 4, "dmg": 11, "y": [0.4, 1.8], "stun": 30, "push": 3.0, "type": "over", "cut": true, "heavy": true, "react": "mid", "fwd": [[7, 14, 4.5]]},
			"kick": {"name": "Đá Ngang", "clip": "kick", "su": 8, "reach": 1.33, "ac": 5, "dmg": 7, "y": [0.6, 1.3], "stun": 28, "push": 5.0, "heavy": true, "react": "mid", "fwd": [[2, 9, 4.0]]},
			"rise": {"name": "Trảm Thăng", "clip": "rise", "su": 6, "reach": 1.3, "arc": [10, -48, -1, 1.3], "ac": 7, "dmg": 8, "y": [0.4, 2.2], "stun": 30, "push": 1.2, "launch": 7.4, "cut": true, "heavy": true, "fwd": [[1, 8, 6.5]]},
			"low_slash": {"name": "Chém Thấp", "clip": "low_slash", "su": 7, "reach": 1.53, "arc": [18, -12, 0, 0.9], "ac": 4, "dmg": 5, "y": [0.0, 0.5], "stun": 28, "push": 1.2, "launch": 3.2, "type": "low", "base": "crouch"},
			"dive": {"name": "Bổ Nhào", "clip": "dive", "su": 7, "reach": 1.31, "arc": [16, -30, 0, 1.2], "ac": 10, "dmg": 8, "y": [-0.6, 1.5], "stun": 26, "push": 2.6, "type": "over", "base": "jump", "cut": true},
			"drop_kick": DROP_KICK,
			"throw": {"name": "PHI DAO", "clip": "knife_throw", "seq": "DF", "btn": "J", "special": true, "shot": "knife_projectile", "shot_height": 30.0, "su": 10, "ac": 0, "dmg": 8, "stun": 28, "push": 3.0, "y": [0.8, 1.1]},
			"eat": EAT,
		},
	},
	"tu_xeng": {
		"title": "TƯ XẺNG", "chips": "fur", "stride": 1.16, "slash": "ffe0dc", "human": "tu_nguoi", "mound": ["burrow_move", 0],
		"stand": {"U": "claw_jab", "I": "double_rake", "J": "claw_cross", "K": "helmet_butt", "H": "double_rake"},
		"crouch": {"U": "low_rake", "I": "rising_shovel", "J": "low_rake", "K": "sweep", "H": "rising_shovel"},
		"air": "air_claw", "specials": ["drop_kick", "throw", "drill_rush", "burrow_ambush", "eat"],
		"moves": {
			"claw_jab": {"name": "Cào Nhanh", "clip": "claw_jab", "arc": [20, -38, 0, 0.8], "su": 5, "ac": 4, "dmg": 5, "reach": 1.95, "y": [1.15, 1.6], "stun": 22, "push": 1.6, "cut": true,
				"chain": {"U": "claw_cross", "J": "claw_cross"}, "fwd": [[2, 8, 1.6]]},
			"claw_cross": {"name": "Cào Chéo", "clip": "claw_cross", "arc": [20, -34, 0, 1.0], "su": 7, "ac": 4, "dmg": 6, "reach": 1.95, "y": [0.8, 1.4], "stun": 25, "push": 1.4, "cut": true, "react": "mid",
				"chain": {"I": "rising_shovel", "K": "helmet_butt"}, "fwd": [[1, 9, 2.2]]},
			"rising_shovel": {"name": "Xẻng Hất", "clip": "rising_shovel", "arc": [10, -48, -1, 1.2], "su": 6, "ac": 7, "dmg": 9, "reach": 1.5, "y": [0.4, 2.2], "stun": 30, "push": 1.2, "launch": 7.6, "cut": true, "heavy": true,
				"fwd": [[2, 9, 3.0]]},
			"double_rake": {"name": "Bổ Đôi", "clip": "double_rake", "arc": [22, -32, 0, 1.25], "su": 13, "ac": 5, "dmg": 11, "reach": 2.05, "y": [0.5, 1.8], "stun": 30, "push": 3.0, "type": "over", "cut": true, "heavy": true, "react": "mid",
				"rate": 0.7, "fwd": [[9, 16, 2.8]]},
			"helmet_butt": {"name": "Húc Đầu", "clip": "helmet_butt", "su": 8, "ac": 5, "dmg": 8, "reach": 1.65, "y": [0.6, 1.4], "stun": 28, "push": 5.0, "heavy": true, "react": "mid",
				"fwd": [[4, 11, 2.6]]},
			"low_rake": {"name": "Cào Thấp", "clip": "low_rake", "arc": [18, -14, 0, 0.8], "su": 6, "ac": 4, "dmg": 4, "reach": 1.85, "y": [0.1, 0.7], "stun": 18, "push": 1.4, "type": "low", "base": "crouch", "cut": true, "react": "mid"},
			"sweep": {"name": "Xúc Chân", "clip": "low_rake", "arc": [18, -14, 0, 0.8], "su": 10, "ac": 4, "dmg": 7, "reach": 1.85, "y": [0.0, 0.4], "stun": 30, "push": 1.2, "launch": 3.4, "type": "low", "base": "crouch", "rate": 0.6},
			"air_claw": {"name": "Vồ Không", "clip": "air_claw", "arc": [18, -26, 0, 1.1], "su": 7, "ac": 10, "dmg": 8, "reach": 1.8, "y": [-0.5, 1.6], "stun": 26, "push": 2.6, "type": "over", "base": "jump", "cut": true},
			# Specials. "seq" is read relative to facing: D down, F forward, B back.
			"drop_kick": DROP_KICK,
			"throw": {"name": "NÉM ĐÁ", "clip": "rock_toss", "seq": "DF", "btn": "J", "special": true, "shot": "rock_projectile", "shot_height": 34.0, "spin": true, "su": 14, "ac": 0, "dmg": 9, "stun": 30, "push": 3.0, "y": [0.8, 1.1]},
			"drill_rush": {"name": "MŨI KHOAN", "clip": "drill_rush", "seq": "DB", "btn": "U", "special": true, "wide": true, "su": 6, "ac": 3, "hits": 4, "gap": 4, "dmg": 4, "reach": 1.8, "y": [0.2, 1.1], "stun": 26, "push": 2.4,
				"last_launch": 6.4, "cut": true, "fwd": [[5, 22, 5.5]]},
			"burrow_ambush": {"name": "PHỤC KÍCH ĐẤT", "clip": "burrow_ambush", "seq": "BF", "btn": "I", "special": true, "ghost": true, "su": 34, "ac": 9, "dmg": 14, "reach": 1.35, "y": [0.0, 2.4], "stun": 34, "push": 1.4, "launch": 8.0, "heavy": true,
				"inv": [12, 34], "seek": [15, 32]},
			"eat": EAT,
			"fatality": {"name": "FATALITY", "clip": "burrow_ambush", "length": 9000, "su": 9999, "ac": 0, "dmg": 0, "ghost": true},
		},
	},
	"te_van": {
		"title": "TÊ VÂN", "chips": "scale", "stride": 1.44, "slash": "8ff0dc", "mound": ["drill_burst", 22],
		"stand": {"U": "jab", "I": "tail_whip", "J": "cross", "K": "heel_kick"},
		"crouch": {"U": "tail_sweep", "I": "rising_scale", "J": "tail_sweep", "K": "tail_sweep"},
		"air": "air_heel", "specials": ["drop_kick", "throw", "shell_roll", "drill_burst"],
		"moves": {
			"jab": {"name": "Đấm Thẳng", "clip": "jab", "su": 5, "ac": 4, "dmg": 4, "reach": 1.5, "y": [1.2, 1.6], "stun": 22, "push": 1.6, "chain": {"U": "cross", "J": "cross"}, "fwd": [[2, 8, 1.6]]},
			"cross": {"name": "Đấm Xoáy", "clip": "cross", "su": 6, "ac": 5, "dmg": 6, "reach": 1.55, "y": [1.2, 1.6], "stun": 25, "push": 1.8, "chain": {"I": "rising_scale", "K": "heel_kick"}, "fwd": [[2, 9, 2.0]]},
			"rising_scale": {"name": "Vảy Ngược", "clip": "rising_scale", "arc": [6, -52, -1, 1.2], "su": 6, "ac": 7, "dmg": 9, "reach": 1.3, "y": [0.4, 2.3], "stun": 30, "push": 1.2, "launch": 7.6, "heavy": true, "fwd": [[2, 9, 3.0]]},
			"heel_kick": {"name": "Đạp Gót", "clip": "heel_kick", "arc": [8, -36, 0, 0.8], "su": 9, "ac": 5, "dmg": 8, "reach": 1.35, "y": [0.6, 1.2], "stun": 28, "push": 5.0, "heavy": true, "react": "mid", "rate": 0.8, "fwd": [[3, 11, 2.4]]},
			"tail_whip": {"name": "Quật Đuôi", "clip": "tail_whip", "arc": [24, -40, 0, 1.1], "su": 10, "ac": 6, "dmg": 10, "reach": 1.85, "y": [0.8, 1.4], "stun": 30, "push": 3.4, "heavy": true, "rate": 0.8},
			"tail_sweep": {"name": "Quét Đuôi", "clip": "tail_sweep", "arc": [26, -12, 0, 0.8], "su": 10, "ac": 6, "dmg": 7, "reach": 1.85, "y": [0.0, 0.4], "stun": 30, "push": 1.2, "launch": 3.4, "type": "low", "base": "crouch", "rate": 0.8},
			"air_heel": {"name": "Phi Cước", "clip": "air_heel", "arc": [6, -22, 0, 0.9], "su": 7, "ac": 10, "dmg": 7, "reach": 1.25, "y": [-0.3, 1.3], "stun": 26, "push": 4.0, "type": "over", "base": "jump", "heavy": true},
			"drop_kick": DROP_KICK,
			"throw": {"name": "PHÓNG VẢY", "clip": "shard_fan", "seq": "DF", "btn": "J", "special": true, "shot": "shard_projectile", "shot_height": 39.0, "su": 11, "ac": 0, "dmg": 8, "stun": 28, "push": 2.6, "y": [0.9, 1.2]},
			"shell_roll": {"name": "LĂN VẢY", "clip": "shell_roll", "seq": "DB", "btn": "U", "special": true, "wide": true, "su": 8, "ac": 3, "hits": 4, "gap": 4, "dmg": 4, "reach": 0.95, "y": [0.0, 1.0], "stun": 26, "push": 2.4,
				"last_launch": 6.4, "fwd": [[7, 25, 7.0]]},
			"drill_burst": {"name": "ĐỊA CHẤN", "clip": "drill_burst", "seq": "BF", "btn": "I", "special": true, "ghost": true, "su": 35, "ac": 9, "dmg": 14, "reach": 1.3, "y": [0.0, 2.4], "stun": 34, "push": 1.4, "launch": 8.0, "heavy": true,
				"inv": [16, 35], "seek": [18, 33]},
		},
	},
}
## When each clip draws its strike, from the sprite build.
const STRIKES := {"tu_xeng": {"claw_jab": 5, "claw_cross": 7, "helmet_butt": 8, "rising_shovel": 6, "double_rake": 9, "low_rake": 6, "air_claw": 7, "drill_rush": 6, "burrow_ambush": 34, "drop_kick": 8}, "te_van": {"jab": 5, "cross": 6, "rising_scale": 6, "heel_kick": 7, "tail_whip": 8, "tail_sweep": 8, "air_heel": 7, "shell_roll": 8, "drill_burst": 35, "drop_kick": 8}, "tu_nguoi": {"stab": 5, "slash": 7, "cleave": 13, "kick": 8, "rise": 6, "low_slash": 7, "dive": 7, "drop_kick": 8}}
## The blast when the beast breaks out.
const MORPH_BLAST := {"dmg": 3, "stun": 26, "push": 6.0, "launch": 3.5, "heavy": true}
const FATALITY_SEQ := "DDF"
