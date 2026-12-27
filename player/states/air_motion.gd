extends RefCounted

# Keep the animation names at the boundary with the animation state machine.
enum Move {
	NONE, JUMP, WALL_KICK, GOLDEN_JUMP, DOUBLE_JUMP, ROLLOUT, LONG_JUMP,
	BACKFLIP, SIDE_FLIP, CHAIN_JUMP, TRIPLE_JUMP, BONK, GROUND_POUND,
	POUND_WINDUP, POLE_JUMP, BOUNCE, SPIN,
}

const POSES := [
	&"", &"Jump", &"WallKick", &"GoldenJump", &"DoubleJump", &"Rollout", &"LongJump",
	&"Backflip", &"SideFlip", &"ChainJump", &"TripleJump", &"Bonk", &"GroundPound",
	&"PoundWindup", &"PoleJump", &"Bounce", &"Spin",
]
