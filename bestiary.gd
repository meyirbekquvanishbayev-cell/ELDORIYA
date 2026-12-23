extends RefCounted
## One entry per species. Groups of twelve map to the twelve cities.
const COUNT=54
const FIRST_RARE=48
const RARE_PRICES=[85,100,115,95,110,125]
const RARE_XP=[42,46,50,44,48,52]
const SHAPES=[
	"wolf","giant","drake","wolf","giant","drake","wolf","giant","drake","wolf","giant","drake",
	"spider","owl","scorpion","boar","moth","wyrm","crab","eye","bat","owl","spider","beetle",
	"moth","wyrm","bat","spider","beetle","scorpion","owl","crab","boar","eye","bat","wyrm",
	"boar","spider","eye","beetle","owl","bat","moth","wyrm","scorpion","crab","beetle","moth",
	"lynx","icewing","cinder","stag","tempest","emberclaw"
]
# Six spell forms (dart, burst, ring, spear, echoes, pulse) per element.
# A permutation of the 48 pairs gives every species a distinct transferable power.
const POWER=[
	18,1,0,5,9,8,26,17,4,6,23,14,
	13,11,12,20,15,24,33,30,22,31,25,16,
	21,32,40,46,28,36,35,41,10,38,39,34,
	44,42,47,29,19,3,37,45,2,27,7,43,
	54,49,52,53,50,48
]
const RESPAWN=8.0
static func element(kind:int) -> int: return POWER[kind]%8
static func form(kind:int) -> int: return POWER[kind]/8
static func health(base:int,kind:int) -> int: return base+[0,9,16,24,70][kind/12]
static func price(base:int,kind:int) -> int: return RARE_PRICES[kind-48] if kind>=48 else base+5*(kind/12)
static func sale_xp(base:int,kind:int) -> int: return RARE_XP[kind-48] if kind>=48 else base+3*(kind/12)
static func cooldown(kind:int) -> float: return [8.,8.,6.,7.,6.,7.][kind-48] if kind>=48 else [3.0,4.6,4.0,4.5,5.0,4.0][form(kind)]
static func power(kind:int) -> int: return [48,45,48,39,51,40][kind-48] if kind>=48 else [57,42,46,78,39,53][form(kind)]
