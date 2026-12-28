class_name ChampionSkillCatalog
extends RefCounted

# These exact unlock levels and notch costs come from the Chamrosh diagrams/CSVs.
# Mana costs were BLANK in the spreadsheets: 2 is a playtest-only default.
const ACTIVE_MANA_COST: int = 2
# All values below can be tuned during the offline playtest.
const SEVEN_KHANS_POINTS: int = 5
const PALANGI_POINTS: int = 5
const LEGENDARY_POINTS: int = 3 # CSV says 3/5
const VAKANDAN_POINTS: int = 5
const PATIENCE_POINTS: int = 10
const DEVILS_BARGAIN_POINTS: int = 10
const THIRST_POINTS_PER_POISON: int = 5
const POISON_DAGGER_CARDS: int = 3 # CSV says 3-4
const HUNGER_CARDS: int = 3
const TRICKSTER_MIN_MANA: int = 10

const CAPACITY_BY_LEVEL: Array[int] = [
	0, 5, 5, 5, 7, 9, 9, 11, 12, 12, 14,
	15, 15, 16, 16, 17, 17, 18, 18, 19, 20
]
# The skill IDs and mechanics are the original catalog's; this only localizes UI.
const HERO_NAMES := {"rostam": "رستم", "tahmineh": "تهمینه", "afrasiab": "افراسیاب"}
const NAMES_FA := {
	"seven_khans": "هفت‌خوان",
	"palangi_armor": "زره پلنگی",
	"naaz_sleep": "خواب ناز",
	"legendary_pahlevoon": "پهلوان افسانه‌ای",
	"rakhsh_active": "محافظت رخش (فعال)",
	"rakhsh_passive": "محافظت رخش (غیرفعال)",
	"vakandan_stone": "سنگ واکاندان",
	"switching_queen": "ملکه جابه‌جایی",
	"motherhood": "مادری",
	"patience": "شکیبایی",
	"guardian_angel": "فرشته نگهبان",
	"motherhood_plus": "مادری پلاس",
	"devils_bargain": "معامله شیطان",
	"hunger": "گرسنگی",
	"trickster": "حقه‌باز",
	"eye_toran": "چشم توران",
	"poison_dagger": "خنجر سمی",
	"thirst_war": "عطش جنگ"
}
const DESCRIPTIONS_FA := {
	"seven_khans": "با تکمیل هر چرخه کامل سنگ، کاغذ و قیچی، ۵ امتیاز به دست می‌آوری.",
	"palangi_armor": "وقتی رستم خواب است، هر برخوردی که در آن شکست بخوری ۵ امتیاز به تو می‌دهد.",
	"naaz_sleep": "مهارت فعال: رستم به انتخاب تو در این نوبت می‌خوابد؛ بعد از خشم بعدی، خوابِ پس از خشم را نخواهد داشت.",
	"legendary_pahlevoon": "وقتی رستم فقط ۱ جان داشته باشد، کارت‌های خودی در هر برخورد سنگ، کاغذ، قیچی ۳ امتیاز اضافه می‌گیرند.",
	"rakhsh_active": "مهارت فعال: نجات رستم را آماده کن. پیش از برخورد بعدی که به شکست او می‌انجامد، رخش او را از آن موقعیت جابه‌جا می‌کند.",
	"rakhsh_passive": "مهارت غیرفعال: یک بار در هر مسابقه، رخش به‌صورت خودکار رستم را از برخوردِ بازنده نجات می‌دهد و جابه‌جا می‌کند.",
	"vakandan_stone": "هر بار سپر تهمینه یک شکست را به مساوی تبدیل کند، ۵ امتیاز دریافت می‌کنی.",
	"switching_queen": "پس از هر چرخه کامل سنگ، کاغذ و قیچی، یک کارت خودی دیگر به‌صورت تصادفی ۱ سپر می‌گیرد؛ حداکثر ۳ سپر.",
	"motherhood": "مهارت فعال: تهمینه در این نوبت ریشه‌دار و نوعش قفل می‌شود، اما جریمه ریشه/قفل نوع از «سپر و قفل» بعدی حذف می‌شود.",
	"patience": "وقتی تهمینه ریشه‌دار است، هر برخورد مساوی یا شکست، ۱۰ امتیاز به تو می‌دهد.",
	"guardian_angel": "مهارت فعال: یکی از سپرهای تهمینه را مصرف کن و به دیگر کارت‌های خودی در همان ستون، هر کدام ۱ سپر بده.",
	"motherhood_plus": "مهارت فعال: تهمینه برای این نوبت ریشه‌دار و نوعش قفل می‌شود؛ همه کارت‌های دیگر خودی روی زمین ۱ سپر می‌گیرند.",
	"devils_bargain": "مهارت فعال: یک کارت سم از دسته کارت‌های کشیدنی حریف حذف کن و ۱۰ امتیاز بگیر.",
	"hunger": "مهارت فعال: ۱ جان قهرمان از دست بده تا ۳ کارت سم به دستت اضافه شود.",
	"trickster": "مهارت فعال: کارت غیرقهرمان حریف که مقابل افراسیاب است به دسته کشیدنی حریف برمی‌گردد و هزینه مانای آن حداقل ۱۰ می‌شود.",
	"eye_toran": "مهارت فعال: اگر دسته کشیدنی حریف دست‌کم ۲ سم داشته باشد، نوع سنگ/کاغذ/قیچی قهرمان حریف را آشکار کن.",
	"poison_dagger": "مهارت فعال: برد بعدی افراسیاب در نبرد قهرمان‌ها، به جای آسیب مستقیم به جان، ۳ کارت سم به دست نوبت بعد حریف اضافه می‌کند.",
	"thirst_war": "مهارت فعال: همه سم‌های دسته کشیدنی حریف را مصرف کن؛ برای هر سم ۵ امتیاز دریافت کن."
}

const DATA: Dictionary = {
	"rostam": [
		{"id":"seven_khans", "name":"Seven Khans", "level":2, "notch":3, "active":false, "description":"Every complete Rock/Paper/Scissors cycle gives +5 score."},
		{"id":"palangi_armor", "name":"Palangi Armor", "level":3, "notch":3, "active":false, "description":"While sleeping, every lost clash gives +5 score."},
		{"id":"naaz_sleep", "name":"Naaz Sleep", "level":6, "notch":5, "active":true, "description":"Sleep voluntarily this turn; the next Fury has no after-Fury sleep."},
		{"id":"legendary_pahlevoon", "name":"Legendary Pahlevoon", "level":9, "notch":8, "active":false, "description":"At 1 HP, friendly cards gain +3 score on each resolved RPS clash."},
		{"id":"rakhsh_active", "name":"Rakhsh Protect (Active)", "level":12, "notch":7, "active":true, "description":"Arm a rescue: before the next clash, swap Rostam away from a losing matchup."},
		{"id":"rakhsh_passive", "name":"Rakhsh Protect (Passive)", "level":16, "notch":10, "active":false, "description":"Once per match, automatically save Rostam from a losing matchup by swapping."}
	],
	"tahmineh": [
		{"id":"vakandan_stone", "name":"Vakandan of Stone", "level":2, "notch":3, "active":false, "description":"Whenever Tahmineh's shield converts a loss to a tie: +5 score."},
		{"id":"switching_queen", "name":"Switching Queen", "level":3, "notch":4, "active":false, "description":"On every complete R/P/S cycle, grant another random friendly card 1 shield (max 3)."},
		{"id":"motherhood", "name":"Motherhood", "level":6, "notch":3, "active":true, "description":"Root/type-lock Tahmineh now to cancel the root/type-lock penalty on her next Shield Lock."},
		{"id":"patience", "name":"Patience", "level":9, "notch":5, "active":false, "description":"When rooted, every loss or tie gives +10 score."},
		{"id":"guardian_angel", "name":"Guardian Angel", "level":12, "notch":6, "active":true, "description":"Spend a Tahmineh shield to give +1 shield to other friendly cards in her column."},
		{"id":"motherhood_plus", "name":"Motherhood+", "level":16, "notch":10, "active":true, "description":"Root/type-lock Tahmineh this turn, grant 1 shield to every other friendly board card."}
	],
	"afrasiab": [
		{"id":"devils_bargain", "name":"Devil's Bargain", "level":2, "notch":3, "active":true, "description":"Consume 1 Poison from enemy draw pile, gain +10 score."},
		{"id":"hunger", "name":"Hunger", "level":3, "notch":3, "active":true, "description":"Lose 1 Hero HP, gain 3 Poison cards to your hand."},
		{"id":"trickster", "name":"Trickster", "level":6, "notch":6, "active":true, "description":"Return the non-Hero enemy card opposite Afrasiab to enemy draw pile with mana cost at least 10."},
		{"id":"eye_toran", "name":"Eye of Toran", "level":9, "notch":5, "active":true, "description":"If enemy draw pile has 2+ Poison, reveal enemy Hero's R/P/S type."},
		{"id":"poison_dagger", "name":"Poison Dagger", "level":12, "notch":7, "active":true, "description":"Arm: next Hero duel win replaces direct HP damage with 3 Poison in enemy draw pile."},
		{"id":"thirst_war", "name":"Thirst of War", "level":16, "notch":10, "active":true, "description":"Consume all Poison from enemy draw pile: +5 score per Poison."}
	]
}

static func get_skills(hero_key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for skill: Variant in DATA.get(hero_key, []):
		result.append((skill as Dictionary).duplicate(true))
	return result

static func get_skill(hero_key: String, skill_id: String) -> Dictionary:
	for skill: Dictionary in get_skills(hero_key):
		if String(skill.get("id", "")) == skill_id:
			return skill
	return {}

static func capacity(level: int) -> int:
	return CAPACITY_BY_LEVEL[clampi(level, 1, 20)]

static func notch_cost(hero_key: String, selected: Array) -> int:
	var total: int = 0
	for skill_id: Variant in selected:
		total += int(get_skill(hero_key, String(skill_id)).get("notch", 0))
	return total

static func is_valid_loadout(hero_key: String, level: int, selected: Array) -> bool:
	var ids: Array[String] = []
	for entry: Variant in selected:
		var id: String = String(entry)
		var skill: Dictionary = get_skill(hero_key, id)
		if skill.is_empty() or ids.has(id) or int(skill["level"]) > level:
			return false
		ids.append(id)
	return notch_cost(hero_key, ids) <= capacity(level)
