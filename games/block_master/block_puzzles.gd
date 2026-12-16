extends RefCounted
## Block Master puzzle levels: hand-designed boards, each with a fixed piece
## sequence and a goal. "empty" = clear every block on the board, a number =
## clear that many lines. "par" is how many pieces the designed solution uses;
## the rest of the sequence are spares (fewer pieces used = more stars).
## Every puzzle stores its solution as [rotations, column] per piece, replayed
## through the real game rules by the test suite to prove it is solvable.
## Boards are bottom-aligned rows; "#" is a block, "." is empty. No hole sits
## under an overhang, so every solution is a plain rotate, slide and drop.

const PUZZLES := [
	{"name": "First gap", "goal": "empty", "par": 1,
		"rows": ["###....###"],
		"pieces": ["bar", "twin"],
		"solution": [[0, 3]]},
	{"name": "Square hole", "goal": "empty", "par": 1,
		"rows": ["####..####", "####..####"],
		"pieces": ["square", "twin"],
		"solution": [[0, 3]]},
	{"name": "Deep well", "goal": "empty", "par": 1,
		"rows": ["#####.####", "#####.####", "#####.####", "#####.####"],
		"pieces": ["bar", "corner"],
		"solution": [[1, 3]]},
	{"name": "Upside down", "goal": "empty", "par": 1,
		"rows": ["###...####", "####.#####"],
		"pieces": ["tee", "twin"],
		"solution": [[2, 3]]},
	{"name": "Zig step", "goal": "1", "par": 1,
		"rows": ["##.....###", "###..#####"],
		"pieces": ["zig", "twin"],
		"solution": [[0, 2]]},
	{"name": "Zag step", "goal": "1", "par": 1,
		"rows": ["###.....##", "####..####"],
		"pieces": ["zag", "twin"],
		"solution": [[0, 4]]},
	{"name": "Hook it", "goal": "empty", "par": 1,
		"rows": ["#...######", "###.######"],
		"pieces": ["hook", "twin"],
		"solution": [[2, 1]]},
	{"name": "Crook it", "goal": "empty", "par": 1,
		"rows": ["#####...##", "#####.####"],
		"pieces": ["crook", "twin"],
		"solution": [[2, 5]]},
	{"name": "Star slot", "goal": "2", "par": 1,
		"rows": ["###...####", "####.#####"],
		"pieces": ["star", "twin"],
		"solution": [[0, 3]]},
	{"name": "Little ones", "goal": "empty", "par": 1,
		"rows": ["#..#######", "#.########"],
		"pieces": ["corner", "twin"],
		"solution": [[1, 1]]},
	{"name": "Two squares", "goal": "empty", "par": 2,
		"rows": ["###....###", "###....###"],
		"pieces": ["square", "square", "twin"],
		"solution": [[0, 2], [0, 4]]},
	{"name": "Twin towers", "goal": "empty", "par": 2,
		"rows": ["#.######.#", "#.######.#", "#.######.#", "#.######.#"],
		"pieces": ["bar", "bar", "corner"],
		"solution": [[1, -1], [1, 6]]},
	{"name": "Bar and box", "goal": "empty", "par": 2,
		"rows": ["##......##", "##..######"],
		"pieces": ["square", "bar", "twin"],
		"solution": [[0, 1], [0, 4]]},
	{"name": "Tee party", "goal": "empty", "par": 2,
		"rows": ["#......###", "##.##.####"],
		"pieces": ["tee", "tee", "twin"],
		"solution": [[2, 1], [2, 4]]},
	{"name": "Lightning", "goal": "empty", "par": 2,
		"rows": ["##....####", "###..#####"],
		"pieces": ["zag", "twin", "corner"],
		"solution": [[0, 3], [0, 2]]},
	{"name": "Hook and crook", "goal": "empty", "par": 3,
		"rows": ["#......###", "#......###"],
		"pieces": ["hook", "crook", "bar", "twin"],
		"solution": [[0, 1], [0, 4], [0, 2]]},
	{"name": "Star gazer", "goal": "2", "par": 2,
		"rows": ["#...#...##", "##.###.###"],
		"pieces": ["star", "star", "twin"],
		"solution": [[0, 1], [0, 5]]},
	{"name": "Staircase", "goal": "empty", "par": 5,
		"rows": ["......####", "#.....####", "##....####", "###...####"],
		"pieces": ["bar", "hook", "zig", "crook", "twin", "corner"],
		"solution": [[0, 2], [1, 3], [0, 0], [3, 2], [1, 5]]},
	{"name": "Pit stop", "goal": "empty", "par": 2,
		"rows": ["##....####", "##.##.####", "##.##.####"],
		"pieces": ["crook", "hook", "twin"],
		"solution": [[3, 4], [1, 1]]},
	{"name": "Three bars", "goal": "empty", "par": 3,
		"rows": ["#....#####", "#....#####", "#....#####"],
		"pieces": ["bar", "bar", "bar", "twin"],
		"solution": [[0, 1], [0, 1], [0, 1]]},
	{"name": "Corner shop", "goal": "empty", "par": 2,
		"rows": ["##..##..##", "##.####.##"],
		"pieces": ["corner", "corner", "twin"],
		"solution": [[1, 2], [2, 6]]},
	{"name": "Tetra mix", "goal": "empty", "par": 3,
		"rows": ["#....#####", "#....#####", "##...#####", "###.######"],
		"pieces": ["tee", "square", "square", "twin"],
		"solution": [[2, 2], [0, 0], [0, 2]]},
	{"name": "Side pocket", "goal": "empty", "par": 4,
		"rows": ["........##", "........##"],
		"pieces": ["bar", "bar", "bar", "bar", "twin"],
		"solution": [[0, 0], [0, 0], [0, 4], [0, 4]]},
	{"name": "Double down", "goal": "4", "par": 2,
		"rows": ["..########", "..########", ".#########", ".#########"],
		"pieces": ["bar", "twin", "hook"],
		"solution": [[1, -2], [1, 1]]},
	{"name": "Garbage day", "goal": "2", "par": 3,
		"rows": ["#.#######.", "##.######.", "#.#.######", "###.#####."],
		"pieces": ["corner", "bar", "twin", "tee", "zig", "star"],
		"solution": [[2, 0], [1, 7], [1, 2]]},
	{"name": "Tower clear", "goal": "4", "par": 3,
		"rows": ["#####.####", "#####.####", "####..####", "####.#####", "####.#####", "###..#####"],
		"pieces": ["bar", "zig", "crook", "hook", "twin"],
		"solution": [[1, 3], [0, 0], [3, 3]]},
	{"name": "Hollow", "goal": "2", "par": 3,
		"rows": ["##......##", "##.####.##", "##.####.##", "##......##"],
		"pieces": ["bar", "bar", "hook", "crook", "twin"],
		"solution": [[0, 3], [1, 0], [1, 6]]},
	{"name": "Star field", "goal": "2", "par": 2,
		"rows": ["###......#", "####.##.##"],
		"pieces": ["star", "star", "twin"],
		"solution": [[0, 3], [0, 6]]},
	{"name": "Zigzag road", "goal": "1", "par": 2,
		"rows": ["##..##..##"],
		"pieces": ["zig", "zig", "twin"],
		"solution": [[0, 1], [0, 5]]},
	{"name": "Quad squad", "goal": "4", "par": 1,
		"rows": [".#########", ".#########", ".#########", ".#########"],
		"pieces": ["bar", "twin"],
		"solution": [[1, -2]]},
	{"name": "Big finish", "goal": "2", "par": 5,
		"rows": ["#.........", "##........", "###......."],
		"pieces": ["bar", "bar", "hook", "crook", "tee", "twin", "corner"],
		"solution": [[0, 2], [0, 1], [0, 5], [3, 8], [2, 6]]},
	{"name": "Grand master", "goal": "empty", "par": 3,
		"rows": ["#........#", "#.######.#", "#.######.#"],
		"pieces": ["hook", "crook", "bar", "corner", "twin"],
		"solution": [[1, 0], [3, 7], [0, 3]]},
]


static func count() -> int:
	return PUZZLES.size()


## 1-based puzzle data.
static func get_puzzle(n: int) -> Dictionary:
	return PUZZLES[clampi(n - 1, 0, PUZZLES.size() - 1)]


## Human goal text for the HUD / banner.
static func goal_text(p: Dictionary) -> String:
	if str(p.goal) == "empty":
		return "Clear the board"
	var n := int(p.goal)
	return "Clear %d line%s" % [n, "" if n == 1 else "s"]


## Stars: solved within par = 3, one spare used = 2, more = 1.
static func stars_for(p: Dictionary, used: int) -> int:
	var par := int(p.par)
	return 3 if used <= par else (2 if used == par + 1 else 1)
