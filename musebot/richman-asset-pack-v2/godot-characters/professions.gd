extends RefCounted
## 24 位職業共用資料（選角畫面與棋盤共用）
## 技能精神依 profession-skills-24-v1.csv；無道具卡系統的技能以等值金幣替代（見 README_V9.md）

const CATEGORIES: Array = ["經濟", "建設", "移動", "文化", "公共", "特殊"]
const CATEGORY_COLORS: Dictionary = {
	"經濟": Color(0.85, 0.62, 0.20),
	"建設": Color(0.25, 0.62, 0.55),
	"移動": Color(0.30, 0.58, 0.88),
	"文化": Color(0.88, 0.45, 0.55),
	"公共": Color(0.35, 0.50, 0.80),
	"特殊": Color(0.58, 0.40, 0.85),
}

# prof / cat / model / color(玩家代表色) / passive / skill(主動名) / skill_desc / cd
const DATA: Array = [
	{"prof": "房仲", "cat": "經濟", "model": "models_richman/01_real_estate_agent.glb", "color": Color(0.90, 0.30, 0.25), "passive": "購買無主地費用 -10%", "skill": "強制競標", "skill_desc": "以市價 130% 收購對手一塊土地（律師的土地需 150%，凍結/壁畫中的土地不可收購）", "cd": 7},
	{"prof": "銀行家", "cat": "經濟", "model": "models_richman/02_banker.glb", "color": Color(0.20, 0.30, 0.55), "passive": "經過起點時依持有現金領 5% 利息（上限 $500）", "skill": "緊急貸款", "skill_desc": "立即借得 $1,600，3 回合後償還 $1,840（115%）", "cd": 7},
	{"prof": "夜市攤主", "cat": "經濟", "model": "models_richman/03_night_market_vendor.glb", "color": Color(0.95, 0.55, 0.15), "passive": "停在自己土地或特殊格時獲得 $150 營業收入", "skill": "開張大吉", "skill_desc": "3 回合內，對手停在你的土地額外付 $200 消費", "cd": 5},
	{"prof": "投資客", "cat": "經濟", "model": "models_richman/04_investor.glb", "color": Color(0.80, 0.62, 0.10), "passive": "經過起點時，每塊持有土地增值分紅 $40（上限 $400）", "skill": "炒作地段", "skill_desc": "指定一個區域，3 回合內該區地價與過路費 +40%（自己也受影響）", "cd": 6},
	{"prof": "建築師", "cat": "建設", "model": "models_richman/05_architect.glb", "color": Color(0.15, 0.60, 0.55), "passive": "建築升級費用 -20%", "skill": "趕工施工", "skill_desc": "免費升級自己一棟建築一級（上限 Lv3，凍結中不可）", "cd": 6},
	{"prof": "水電師傅", "cat": "建設", "model": "models_richman/06_plumber_electrician.glb", "color": Color(0.20, 0.55, 0.85), "passive": "建築受損事件不降級（損失減半）", "skill": "緊急維修", "skill_desc": "修復一棟受損建築恢復正常收費；無受損建築時接案賺 $300", "cd": 5},
	{"prof": "農夫", "cat": "建設", "model": "models_richman/07_farmer.glb", "color": Color(0.35, 0.65, 0.25), "passive": "經過起點時，每塊低等級土地（Lv≤1）收入 $80（上限 $480）", "skill": "豐收", "skill_desc": "立即依空地與低等級土地數獲得金幣（每塊 $150，上限 $900）", "cd": 5},
	{"prof": "室內設計師", "cat": "建設", "model": "models_richman/08_interior_designer.glb", "color": Color(0.90, 0.45, 0.65), "passive": "Lv2 以上建築過路費 +15%", "skill": "翻新開幕", "skill_desc": "指定自己一棟建築，3 回合內過路費 +50%", "cd": 6},
	{"prof": "飛行員", "cat": "移動", "model": "models_richman/09_pilot.glb", "color": Color(0.25, 0.50, 0.95), "passive": "停在機場格額外獲得獎勵（共 $500）", "skill": "直飛航班", "skill_desc": "直接飛到最近的機場格並領取機場獎勵", "cd": 7},
	{"prof": "計程車司機", "cat": "移動", "model": "models_richman/10_taxi_driver.glb", "color": Color(0.92, 0.78, 0.12), "passive": "擲出 1–3 點時獲得 $120 車資", "skill": "短程接送", "skill_desc": "本回合不擲骰，改為指定前進 1–3 格", "cd": 4},
	{"prof": "郵差", "cat": "移動", "model": "models_richman/11_post_carrier.glb", "color": Color(0.15, 0.72, 0.62), "passive": "經過起點額外 +$150；停在特殊格投遞獎勵 +$100", "skill": "寄送包裹", "skill_desc": "寄出包裹：2 回合後領 $400；期間若被小偷偷竊，包裹會擋下該次偷竊", "cd": 5},
	{"prof": "導遊", "cat": "移動", "model": "models_richman/12_tour_guide.glb", "color": Color(0.95, 0.45, 0.35), "passive": "停在機場/休息站/起點帶團收入 +$250；付過路費 -10%", "skill": "熱門路線", "skill_desc": "前進到前方最近的機場/休息站/起點並結算收益", "cd": 6},
	{"prof": "廚師", "cat": "文化", "model": "models_richman/13_chef.glb", "color": Color(0.85, 0.25, 0.35), "passive": "停在自己土地時獲得 $200 餐廳收入", "skill": "主廚宴席", "skill_desc": "3 回合內對手停在你的土地額外付 $300 餐費", "cd": 6},
	{"prof": "街頭音樂家", "cat": "文化", "model": "models_richman/14_street_musician.glb", "color": Color(0.55, 0.35, 0.85), "passive": "移動經過對手土地時獲得 $60 演出費（每回合一次）", "skill": "街頭演出", "skill_desc": "同區域對手各付 $200 打賞（無同區對手時全場各付 $100）；你下回合移動 -1", "cd": 5},
	{"prof": "攝影師", "cat": "文化", "model": "models_richman/15_photographer.glb", "color": Color(0.40, 0.45, 0.55), "passive": "停在機場/休息站/起點打卡獲得 $200", "skill": "閃光燈", "skill_desc": "指定一名對手，下回合移動 -2（最低擲 1 點；警察有機率抵抗）", "cd": 6},
	{"prof": "畫家", "cat": "文化", "model": "models_richman/16_painter.glb", "color": Color(0.80, 0.30, 0.60), "passive": "自己土地過路費 +10%", "skill": "壁畫熱點", "skill_desc": "指定自己一塊地，3 回合過路費 +50% 且不可被收購", "cd": 6},
	{"prof": "消防員", "cat": "公共", "model": "models_richman/17_firefighter.glb", "color": Color(0.72, 0.20, 0.15), "passive": "負面狀態（封印/拘留）持續時間 -1 回合", "skill": "滅火救援", "skill_desc": "解除自己與自己土地的封印、移動懲罰、拘留、凍結與建築受損", "cd": 5},
	{"prof": "醫生", "cat": "公共", "model": "models_richman/18_doctor.glb", "color": Color(0.20, 0.72, 0.78), "passive": "單次過路費超過持有現金 30% 時，該次費用 -20%", "skill": "緊急救治", "skill_desc": "備妥救治：下一次足以讓你破產的付款改為只付到剩 $500", "cd": 7},
	{"prof": "警察", "cat": "公共", "model": "models_richman/19_police_officer.glb", "color": Color(0.15, 0.25, 0.70), "passive": "被偷竊或干擾技能命中時 50% 機率抵抗", "skill": "臨檢", "skill_desc": "指定一名對手，下回合不能使用主動技能", "cd": 6},
	{"prof": "律師", "cat": "公共", "model": "models_richman/20_lawyer.glb", "color": Color(0.45, 0.30, 0.20), "passive": "你的土地被收購時，對手需多付 20%", "skill": "訴訟凍結", "skill_desc": "指定一塊土地，3 回合內不可被收購或升級", "cd": 6},
	{"prof": "魔術師", "cat": "特殊", "model": "models_richman/21_magician.glb", "color": Color(0.60, 0.35, 0.90), "passive": "隨機事件收益 +50%，負面事件損失減半", "skill": "移形換位", "skill_desc": "與一名對手交換位置", "cd": 6},
	{"prof": "占卜師", "cat": "特殊", "model": "models_richman/22_fortune_teller.glb", "color": Color(0.50, 0.25, 0.55), "passive": "抽到負面事件時可重抽一次（每回合一次）", "skill": "預知未來", "skill_desc": "預知下一次骰子結果，擲骰前可決定是否重擲", "cd": 5},
	{"prof": "駭客", "cat": "特殊", "model": "models_richman/23_hacker.glb", "color": Color(0.45, 0.82, 0.25), "passive": "自己的主動技能冷卻 -1 回合（最低 3 回合）", "skill": "系統干擾", "skill_desc": "使一名對手主動技能冷卻 +2 回合", "cd": 6},
	{"prof": "小偷", "cat": "特殊", "model": "models_richman/24_thief.glb", "color": Color(0.35, 0.35, 0.40), "passive": "移動經過對手時偷取 $80（每回合一次）", "skill": "妙手空空", "skill_desc": "偷取一名對手 $400（無道具卡系統，以金幣替代；場上有警察時金額減半，郵差包裹可擋下）", "cd": 6},
]
