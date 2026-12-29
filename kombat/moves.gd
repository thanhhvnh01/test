extends RefCounted
## Fighters and their move lists. Frames are 1/60 s, distances are metres (y up).
## y = vertical reach of the attack; "low" must be blocked crouching, "over" standing.
## clip = sprite animation; su must match the clip's hit frame. rate plays the clip slower or faster.
## inv = untouchable while underground, seek = tunnels towards the foe during those frames.

const EAT := {"name": "ĂN BÁNH MÌ", "clip": "eat", "seq": "DD", "btn": "J", "special": true, "su": 999, "ac": 0, "dmg": 0, "heal_at": 44, "bites": [14, 29, 44]}

const KITS := {
	"tu_xeng": {
		"title": "TƯ XẺNG", "chips": "fur", "stride": 1.16, "mound": ["burrow_ambush", 5],
		"stand": {"U": "claw_jab", "I": "double_rake", "J": "claw_cross", "K": "helmet_butt"},
		"crouch": {"U": "low_rake", "I": "rising_shovel", "J": "low_rake", "K": "sweep"},
		"air": "air_claw", "specials": ["throw", "drill_rush", "burrow_ambush", "eat"],
		"moves": {
			"claw_jab": {"name": "Cào Nhanh", "clip": "claw_jab", "su": 5, "ac": 4, "dmg": 5, "reach": 1.6, "y": [1.15, 1.6], "stun": 22, "push": 1.6, "cut": true,
				"chain": {"U": "claw_cross", "J": "claw_cross"}, "fwd": [[2, 8, 1.6]]},
			"claw_cross": {"name": "Cào Chéo", "clip": "claw_cross", "su": 7, "ac": 4, "dmg": 6, "reach": 1.65, "y": [0.8, 1.4], "stun": 25, "push": 1.4, "cut": true, "react": "mid",
				"chain": {"I": "rising_shovel", "K": "helmet_butt"}, "fwd": [[1, 9, 2.2]]},
			"rising_shovel": {"name": "Xẻng Hất", "clip": "rising_shovel", "su": 6, "ac": 7, "dmg": 9, "reach": 1.5, "y": [0.4, 2.2], "stun": 30, "push": 1.2, "launch": 7.6, "cut": true, "heavy": true,
				"fwd": [[2, 9, 3.0]]},
			"double_rake": {"name": "Bổ Đôi", "clip": "double_rake", "su": 9, "ac": 5, "dmg": 11, "reach": 1.75, "y": [0.5, 1.8], "stun": 30, "push": 3.0, "type": "over", "cut": true, "heavy": true, "react": "mid",
				"rate": 0.7, "fwd": [[7, 14, 2.8]]},
			"helmet_butt": {"name": "Húc Mũ", "clip": "helmet_butt", "su": 8, "ac": 5, "dmg": 8, "reach": 1.55, "y": [0.6, 1.4], "stun": 28, "push": 5.0, "heavy": true, "react": "mid",
				"fwd": [[4, 11, 2.6]]},
			"low_rake": {"name": "Cào Thấp", "clip": "low_rake", "su": 6, "ac": 4, "dmg": 4, "reach": 1.55, "y": [0.1, 0.7], "stun": 18, "push": 1.4, "type": "low", "base": "crouch", "cut": true, "react": "mid"},
			"sweep": {"name": "Xúc Chân", "clip": "low_rake", "su": 6, "ac": 4, "dmg": 7, "reach": 1.55, "y": [0.0, 0.4], "stun": 30, "push": 1.2, "launch": 3.4, "type": "low", "base": "crouch", "rate": 0.6},
			"air_claw": {"name": "Vồ Không", "clip": "air_claw", "su": 7, "ac": 10, "dmg": 8, "reach": 1.5, "y": [-0.5, 1.6], "stun": 26, "push": 2.6, "type": "over", "base": "jump", "cut": true},
			# Specials. "seq" is read relative to facing: D down, F forward, B back.
			"throw": {"name": "NÉM ĐÁ", "clip": "rock_toss", "seq": "DF", "btn": "J", "special": true, "shot": "rock_projectile", "shot_height": 34.0, "spin": true, "su": 14, "ac": 0, "dmg": 9, "stun": 30, "push": 3.0, "y": [0.8, 1.1]},
			"drill_rush": {"name": "MŨI KHOAN", "clip": "drill_rush", "seq": "DB", "btn": "U", "special": true, "wide": true, "su": 6, "ac": 3, "hits": 4, "gap": 4, "dmg": 4, "reach": 1.6, "y": [0.2, 1.1], "stun": 26, "push": 2.4,
				"last_launch": 6.4, "cut": true, "fwd": [[5, 22, 5.5]]},
			"burrow_ambush": {"name": "PHỤC KÍCH ĐẤT", "clip": "burrow_ambush", "seq": "BF", "btn": "I", "special": true, "ghost": true, "su": 34, "ac": 9, "dmg": 14, "reach": 1.35, "y": [0.0, 2.4], "stun": 34, "push": 1.4, "launch": 8.0, "heavy": true,
				"inv": [12, 34], "seek": [15, 32]},
			"eat": EAT,
			"fatality": {"name": "FATALITY", "clip": "burrow_ambush", "length": 9000, "su": 9999, "ac": 0, "dmg": 0, "ghost": true},
		},
	},
	"te_van": {
		"title": "TÊ VÂN", "chips": "scale", "stride": 1.44, "mound": ["drill_burst", 6],
		"stand": {"U": "jab", "I": "tail_whip", "J": "cross", "K": "heel_kick"},
		"crouch": {"U": "tail_sweep", "I": "rising_scale", "J": "tail_sweep", "K": "tail_sweep"},
		"air": "air_heel", "specials": ["throw", "shell_roll", "drill_burst"],
		"moves": {
			"jab": {"name": "Đấm Thẳng", "clip": "jab", "su": 5, "ac": 4, "dmg": 4, "reach": 1.5, "y": [1.2, 1.6], "stun": 22, "push": 1.6, "chain": {"U": "cross", "J": "cross"}, "fwd": [[2, 8, 1.6]]},
			"cross": {"name": "Đấm Xoáy", "clip": "cross", "su": 6, "ac": 5, "dmg": 6, "reach": 1.55, "y": [1.2, 1.6], "stun": 25, "push": 1.8, "chain": {"I": "rising_scale", "K": "heel_kick"}, "fwd": [[2, 9, 2.0]]},
			"rising_scale": {"name": "Vảy Ngược", "clip": "rising_scale", "su": 6, "ac": 7, "dmg": 9, "reach": 1.3, "y": [0.4, 2.3], "stun": 30, "push": 1.2, "launch": 7.6, "heavy": true, "fwd": [[2, 9, 3.0]]},
			"heel_kick": {"name": "Đạp Gót", "clip": "heel_kick", "su": 7, "ac": 5, "dmg": 8, "reach": 1.35, "y": [0.6, 1.2], "stun": 28, "push": 5.0, "heavy": true, "react": "mid", "rate": 0.8, "fwd": [[3, 11, 2.4]]},
			"tail_whip": {"name": "Quật Đuôi", "clip": "tail_whip", "su": 8, "ac": 6, "dmg": 10, "reach": 1.85, "y": [0.8, 1.4], "stun": 30, "push": 3.4, "heavy": true, "rate": 0.8},
			"tail_sweep": {"name": "Quét Đuôi", "clip": "tail_sweep", "su": 8, "ac": 6, "dmg": 7, "reach": 1.85, "y": [0.0, 0.4], "stun": 30, "push": 1.2, "launch": 3.4, "type": "low", "base": "crouch", "rate": 0.8},
			"air_heel": {"name": "Phi Cước", "clip": "air_heel", "su": 7, "ac": 10, "dmg": 7, "reach": 1.25, "y": [-0.3, 1.3], "stun": 26, "push": 4.0, "type": "over", "base": "jump", "heavy": true},
			"throw": {"name": "PHÓNG VẢY", "clip": "shard_fan", "seq": "DF", "btn": "J", "special": true, "shot": "shard_projectile", "shot_height": 39.0, "su": 11, "ac": 0, "dmg": 8, "stun": 28, "push": 2.6, "y": [0.9, 1.2]},
			"shell_roll": {"name": "LĂN VẢY", "clip": "shell_roll", "seq": "DB", "btn": "U", "special": true, "wide": true, "su": 8, "ac": 3, "hits": 4, "gap": 4, "dmg": 4, "reach": 0.95, "y": [0.0, 1.0], "stun": 26, "push": 2.4,
				"last_launch": 6.4, "fwd": [[7, 25, 7.0]]},
			"drill_burst": {"name": "ĐỊA CHẤN", "clip": "drill_burst", "seq": "BF", "btn": "I", "special": true, "ghost": true, "su": 35, "ac": 9, "dmg": 14, "reach": 1.3, "y": [0.0, 2.4], "stun": 34, "push": 1.4, "launch": 8.0, "heavy": true,
				"inv": [16, 35], "seek": [18, 33]},
		},
	},
}
const FATALITY_SEQ := "DDF"
