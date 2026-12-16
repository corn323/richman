# -*- coding: utf-8 -*-
"""Generate Localization/zh_TW.json, en.json and ja.json for Richman.

All player-visible text lives in these tables. ja falls back to English
strings (allowed by docs/ARCHITECTURE.md) but every key exists in all three.

Run:  python GodotProject/Tools/gen_localization.py
"""
import json
import os

OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "Localization"))

ZH = {}
EN = {}


def add(key, zh, en):
    ZH[key] = zh
    EN[key] = en


# --------------------------------------------------------------------------
# Board / districts / properties
# --------------------------------------------------------------------------
TILES = [
    ("起點", "Start"), ("港灣碼頭", "Harbor Pier"), ("港灣市集", "Harbor Market"),
    ("機會", "Chance"), ("港灣燈塔", "Harbor Lighthouse"), ("機場", "Airport"),
    ("舊城茶館", "Old Town Teahouse"), ("舊城老街", "Old Town Street"),
    ("銀行", "Bank"), ("舊城鐘樓", "Old Town Clock Tower"),
    ("科技軟體園", "Tech Software Park"), ("科技研發館", "Tech R&D Hall"),
    ("命運", "Destiny"), ("科技資料塔", "Tech Data Tower"),
    ("神秘商人", "Mysterious Merchant"), ("藝文劇場", "Arts Theater"),
    ("監獄", "Jail"), ("藝文畫廊", "Arts Gallery"), ("藝文廣場", "Arts Plaza"),
    ("機會", "Chance"), ("綠丘公園", "Green Hills Park"), ("醫院", "Hospital"),
    ("綠丘社區", "Green Hills Community"), ("綠丘莊園", "Green Hills Manor"),
    ("荒島", "Desert Island"), ("天際辦公樓", "Skyline Office"),
    ("天際酒店", "Skyline Hotel"), ("稅務局", "Tax Office"),
    ("天際觀景台", "Skyline Observatory"), ("休息站", "Rest Stop"),
    ("機會", "Chance"), ("命運", "Destiny"),
]
for i, (zh, en) in enumerate(TILES):
    add("tile.%d.name" % i, zh, en)
for i in (1, 2, 4, 6, 7, 9, 10, 11, 13, 15, 17, 18, 20, 22, 23, 25, 26, 28):
    add("property.%d.name" % i, TILES[i][0], TILES[i][1])

DISTRICTS = [
    ("harbor", "港灣市集", "Harbor Market"), ("oldtown", "舊城街區", "Old Town"),
    ("tech", "科技園區", "Tech Park"), ("arts", "藝文特區", "Arts Quarter"),
    ("green", "綠丘住宅", "Green Hills"), ("skyline", "天際中心", "Skyline"),
]
for did, zh, en in DISTRICTS:
    add("district.%s.name" % did, zh, en)

# --------------------------------------------------------------------------
# 24 characters: id, zh, en, title_zh, title_en, desc_zh, desc_en,
# passive zh name/desc/en desc, active zh name/en name/zh desc/en desc
# --------------------------------------------------------------------------
CHARS = [
    ("agent", "房仲", "Real Estate Agent", "成交高手", "Deal Maker",
     "一眼看穿價格，總能談到好價錢。", "Sees the true price of everything.",
     "議價高手", "購買地產時價格 −10%。", "Property purchases cost 10% less.",
     "佣金結算", "Commission", "依擁有的地產數獲得獎金（上限 $200）。", "Earn a bonus per owned property (max $200)."),
    ("banker", "銀行家", "Banker", "資金調度者", "Money Mover",
     "銀行就是他的主場。", "The bank is his home turf.",
     "金融人脈", "貸款額度 50%、利率 5%，過起點另有存款利息。", "50% credit limit, 5% loan interest, savings interest at start.",
     "緊急貸款", "Emergency Loan", "獲得 $300，3 個回合後償還 $345。", "Gain $300, repay $345 in 3 turns."),
    ("vendor", "夜市攤主", "Night Market Vendor", "人情味十足", "Street Charmer",
     "哪裡熱鬧，哪裡就有他。", "Where there is a crowd, he is there.",
     "熟客優惠", "停在自己的地產或特殊格得 $15。", "Earn $15 on your own property or special tile.",
     "攤位特調", "Signature Special", "3 回合內對手停你的地產多付 $25 租金。", "For 3 turns opponents pay +$25 rent on your properties."),
    ("investor", "投資客", "Investor", "眼光精準", "Sharp Eye",
     "市場的風向就是他的直覺。", "Reads the market like a weather map.",
     "投資眼光", "過起點得 min($120, $12 × 地產數)。", "Passing start: min($120, $12 x properties).",
     "區域炒作", "District Hype", "指定一區，3 回合內該區租金 +40%。", "Pick a district: +40% rent there for 3 turns."),
    ("architect", "建築師", "Architect", "空間魔法師", "Space Shaper",
     "藍圖一攤開，城市就長高了。", "Unrolls a blueprint and the city grows.",
     "精算設計", "升級費用 ×0.8。", "Upgrades cost 20% less.",
     "免費藍圖", "Free Blueprint", "指定自己的地產免費升 1 級。", "Upgrade one of your properties for free."),
    ("plumber", "水電師傅", "Plumber", "管線救星", "Pipe Whisperer",
     "沒有他修不好的東西。", "Nothing a wrench cannot fix.",
     "專業維修", "維修類費用 ×0.5。", "Repair fees are halved.",
     "管線專家", "Pipe Expert", "依建築等級獲得現金，並免疫下次維修費。", "Gain cash by total building level and shrug off the next repair fee."),
    ("farmer", "農夫", "Farmer", "腳踏實地", "Down to Earth",
     "一步一腳印，收成最實在。", "Slow and steady harvests.",
     "辛勤耕耘", "過起點得 min($160, $20 × level≤1 的地產數)。", "Passing start: min($160, $20 x low-level properties).",
     "收成", "Harvest", "依低等級地產獲得現金（上限 $200）。", "Gain cash from low-level properties (max $200)."),
    ("designer", "室內設計師", "Interior Designer", "品味擔當", "Taste Maker",
     "細節決定一切。", "Details make the difference.",
     "空間美學", "自己 level 2 以上的地產租金 +15%。", "+15% rent on your level 2+ properties.",
     "空間改造", "Renovation", "指定自己的地產，永久租金 +20%（每塊一次）。", "Permanently +20% rent on one property (once each)."),
    ("pilot", "飛行員", "Pilot", "自在翱翔", "Free Spirit",
     "天空才是他的極限。", "The sky is not the limit.",
     "航線熟悉", "停機場或休息站得 $60，機票免費。", "Earn $60 at airport or rest stop; flights are free.",
     "自由航線", "Free Flight", "免費飛往任一地產格並結算。", "Fly to any property tile for free."),
    ("taxi_driver", "計程車司機", "Taxi Driver", "街頭萬事通", "Street Smart",
     "整座城市都是他的導航。", "Knows every shortcut in town.",
     "短程紅利", "擲骰總和 ≤5 時得 $20。", "Earn $20 when a roll totals 5 or less.",
     "抄近路", "Shortcut", "前進 1–3 格並結算落點。", "Move 1-3 tiles forward and resolve."),
    ("postman", "郵差", "Postman", "使命必達", "Always Delivers",
     "每一封信都有它的去處。", "Every letter finds its way.",
     "勤快腳程", "過起點 +$40，停特殊格 +$20。", "+$40 passing start, +$20 on special tiles.",
     "快遞獎金", "Express Bonus", "獲得 $90。", "Gain $90."),
    ("tour_guide", "導遊", "Tour Guide", "熱情帶路", "Local Host",
     "跟著他，城市故事說不完。", "Knows the story behind every corner.",
     "行程優惠", "設施格得 $25，租金 −10%。", "Earn $25 on facility tiles; pay 10% less rent.",
     "帶團", "Group Tour", "前進到最近的設施格並結算。", "Advance to the nearest facility tile and resolve."),
    ("chef", "廚師", "Chef", "掌勺一方", "Master of Flavour",
     "一鍋好菜，賓主盡歡。", "One pan, everyone fed.",
     "老主顧", "停在自己的地產得 $20。", "Earn $20 on your own property.",
     "私房料理", "Secret Dish", "3 回合內對手停你的地產多付 $30 租金。", "For 3 turns opponents pay +$30 rent on yours."),
    ("musician", "街頭音樂家", "Street Musician", "自在隨性", "Free Spirit",
     "街角就是舞台。", "Every corner is a stage.",
     "街頭打賞", "停對手地產獲銀行打賞 $10。", "Earn a $10 tip from the bank on opponents' properties.",
     "街頭演出", "Street Show", "每位對手付你 $25；下次移動 −1。", "Each opponent pays you $25; your next move is -1."),
    ("photographer", "攝影師", "Photographer", "捕捉瞬間", "Moment Catcher",
     "最好的畫面總在下一秒。", "The best shot is always next.",
     "取景補貼", "停設施格得 $35。", "Earn $35 on facility tiles.",
     "快門", "Shutter", "指定對手，其下次移動 −2。", "Target opponent: their next move is -2."),
    ("painter", "畫家", "Painter", "色彩玩家", "Colour Player",
     "用顏色重新定義街道。", "Repaints the street in new colours.",
     "藝術價值", "自己的地產租金 +10%。", "+10% rent on your own properties.",
     "傑作", "Masterpiece", "指定自己的地產，3 回合內租金 +50%。", "One of your properties: +50% rent for 3 turns."),
    ("firefighter", "消防員", "Firefighter", "衝第一線", "First Responder",
     "有難，他先到。", "First one in when it matters.",
     "打火兄弟", "所有拘留天數 −1（最低 1）。", "All detention turns are reduced by 1 (minimum 1).",
     "搶救", "Rescue", "解除自己入獄、荒島或住院狀態。", "Clear your own jail, island or hospital status."),
    ("doctor", "醫生", "Doctor", "專業守護", "Steady Hands",
     "再大的傷也難不倒他。", "Calm under pressure.",
     "醫者仁心", "高額租金再減 20%。", "Heavy rent bills are reduced by 20%.",
     "急診保險", "Emergency Cover", "下次無力付款時吸收差額、保留 $100。", "Absorb the next unpayable bill, keeping $100."),
    ("police", "警察", "Police Officer", "秩序維護者", "Keeper of Order",
     "該出手時就出手。", "Steps in when it counts.",
     "鐵面無私", "免疫小偷、駭客、攝影師的干擾。", "Immune to thief, hacker and photographer tricks.",
     "封鎖", "Lockdown", "指定對手，其下回合不能使用主動技能。", "Target opponent cannot use their active skill next turn."),
    ("lawyer", "律師", "Lawyer", "條文專家", "Fine Print",
     "每個字都有意義。", "Every word matters.",
     "產權談判", "破產時債權人須額外支付 20% 收購費。", "On your bankruptcy the creditor pays a 20% surcharge.",
     "假處分", "Injunction", "指定任一地產，3 回合內不可購買、交易或升級。", "Protect any property from buying, trade or upgrade for 3 turns."),
    ("magician", "魔術師", "Magician", "變幻莫測", "Illusionist",
     "眼見不一定為憑。", "Nothing is quite what it seems.",
     "戲法收益", "卡片收益 +25%、損失 −50%。", "Card gains +25%, card losses -50%.",
     "瞬間交換", "Grand Swap", "與指定對手交換位置（不結算落點）。", "Swap positions with an opponent without resolving tiles."),
    ("fortune_teller", "占卜師", "Fortune Teller", "洞察先機", "Sees Ahead",
     "牌面早已告訴她一切。", "The cards already told her.",
     "靈感", "每圈一次：丟棄負面卡並重抽。", "Once per lap: discard a negative card and redraw.",
     "預知", "Foresight", "下次擲骰取兩組中的較高點數。", "Roll twice next time and keep the better total."),
    ("hacker", "駭客", "Hacker", "幕後操盤", "Behind the Screen",
     "規則只是另一種程式碼。", "Rules are just another kind of code.",
     "效率優化", "自己的主動技能冷卻 −1（最低 3）。", "Your active cooldown is reduced by 1 (minimum 3).",
     "入侵", "Intrusion", "指定對手，其技能冷卻 +2。", "Target opponent: their cooldown increases by 2."),
    ("thief", "小偷", "Thief", "順手牽羊", "Light Fingers",
     "手快，眼更快。", "Quick hands, quicker eyes.",
     "妙手空空", "移動經過對手時偷 $15（每回合一次）。", "Steal $15 when passing an opponent (once per turn).",
     "扒手", "Pickpocket", "指定對手，隨機偷取 1 個道具。", "Steal a random item from an opponent."),
]

CATEGORY_ZH = ["經濟", "經濟", "經濟", "經濟", "建設", "建設", "建設", "建設",
               "移動", "移動", "移動", "移動", "文化", "文化", "文化", "文化",
               "公共", "公共", "公共", "公共", "特殊", "特殊", "特殊", "特殊"]
CATEGORY_EN = ["Economy", "Economy", "Economy", "Economy", "Builder", "Builder", "Builder", "Builder",
               "Movement", "Movement", "Movement", "Movement", "Culture", "Culture", "Culture", "Culture",
               "Public", "Public", "Public", "Public", "Special", "Special", "Special", "Special"]
CATEGORY_ID = ["economy", "economy", "economy", "economy", "construction", "construction", "construction", "construction",
               "movement", "movement", "movement", "movement", "culture", "culture", "culture", "culture",
               "public", "public", "public", "public", "special", "special", "special", "special"]

for i, c in enumerate(CHARS):
    cid = c[0]
    add("character.%s.name" % cid, c[1], c[2])
    add("character.%s.title" % cid, c[3], c[4])
    add("character.%s.desc" % cid, c[5], c[6])
    add("character.%s.category" % cid, CATEGORY_ZH[i], CATEGORY_EN[i])
    add("skill.%s.passive.name" % cid, c[7], c[7])
    add("skill.%s.passive.desc" % cid, c[8], c[9])
    add("skill.%s.active.name" % cid, c[10], c[11])
    add("skill.%s.active.desc" % cid, c[12], c[13])

for cid in ("economy", "construction", "movement", "culture", "public", "special"):
    idx = CATEGORY_ID.index(cid)
    add("character.category.%s" % cid, CATEGORY_ZH[idx], CATEGORY_EN[idx])

# --------------------------------------------------------------------------
# Items
# --------------------------------------------------------------------------
ITEMS = [
    ("escape_pass", "逃脫令", "Escape Pass", "被拘留時可立即脫逃。", "Escape jail or island instantly."),
    ("loaded_dice", "幸運骰", "Loaded Dice", "下次擲骰每顆 +1。", "+1 per die on your next roll."),
    ("teleport_ticket", "傳送券", "Teleport Ticket", "傳送到任一地產格。", "Teleport to any property tile."),
    ("shield_token", "防護盾", "Shield Token", "下次非自願付款最多減免 $400。", "Absorb up to $400 of the next forced payment."),
    ("salary_coupon", "加倍薪水券", "Salary Coupon", "下次過起點薪水加倍。", "Double salary next time you pass start."),
    ("lucky_charm", "幸運符", "Lucky Charm", "抵銷下一張負面卡。", "Cancel the next negative card."),
]
for iid, zh, en, dzh, den in ITEMS:
    add("item.%s.name" % iid, zh, en)
    add("item.%s.desc" % iid, dzh, den)

# --------------------------------------------------------------------------
# Cards
# --------------------------------------------------------------------------
CARDS = [
    ("chance_bank_dividend", "銀行派息", "Bank Dividend", "領取 $60。", "Collect $60."),
    ("chance_street_performance", "街頭表演", "Street Performance", "領取 $40。", "Collect $40."),
    ("chance_old_friend", "老朋友還錢", "Old Friend Repays", "領取 $50。", "Collect $50."),
    ("chance_charity", "慈善捐款", "Charity Donation", "支付 $50。", "Pay $50."),
    ("chance_tax_audit", "稅務審查", "Tax Audit", "支付 $100。", "Pay $100."),
    ("chance_court_summons", "法院傳票", "Court Summons", "入獄 2 回合。", "Go to jail for 2 turns."),
    ("chance_shortcut", "抄近路", "Shortcut", "前進 3 格。", "Move 3 tiles forward."),
    ("chance_detour", "改道", "Detour", "前進 2 格。", "Move 2 tiles forward."),
    ("chance_house_repair", "房屋維修", "House Repair", "每建築等級支付 $25。", "Pay $25 per building level."),
    ("chance_dinner_split", "晚餐分攤", "Dinner Split", "支付每位對手 $25。", "Pay each opponent $25."),
    ("chance_mystery_gift", "神秘禮物", "Mystery Gift", "獲得隨機道具（背包滿則改得 $80）。", "Gain a random item (or $80 if full)."),
    ("chance_choice_tip", "意外之財", "Surprise Tip", "選擇獎勵。", "Choose your reward."),
    ("destiny_payday", "額外獎金", "Payday Bonus", "領取 $100。", "Collect $100."),
    ("destiny_found_wallet", "撿到錢包", "Found Wallet", "領取 $45。", "Collect $45."),
    ("destiny_community_award", "社區表揚", "Community Award", "領取 $90。", "Collect $90."),
    ("destiny_inheritance", "遠房遺產", "Inheritance", "領取 $150。", "Collect $150."),
    ("destiny_poor_harvest", "投資失利", "Bad Investment", "支付 $80。", "Pay $80."),
    ("destiny_late_fee", "逾期罰款", "Late Fee", "支付 $60。", "Pay $60."),
    ("destiny_shipwreck", "船難", "Shipwreck", "前往荒島 2 回合。", "Go to the island for 2 turns."),
    ("destiny_health_check", "健康檢查", "Health Check", "住院 2 回合。", "Stay in hospital for 2 turns."),
    ("destiny_road_repair", "道路維修", "Road Repair", "每建築等級支付 $40。", "Pay $40 per building level."),
    ("destiny_street_fund", "街坊募款", "Street Fund", "支付每位對手 $30。", "Pay each opponent $30."),
    ("destiny_lucky_detour", "幸運改道", "Lucky Detour", "前進 4 格。", "Move 4 tiles forward."),
    ("destiny_choice_trip", "小旅行", "Short Trip", "選擇：前進 5 格或領取 $40。", "Choose: move 5 tiles or collect $40."),
]
for cid, zh, en, dzh, den in CARDS:
    add("card.%s.title" % cid, zh, en)
    add("card.%s.desc" % cid, dzh, den)
add("card.chance_choice_tip.choice.cash.title", "拿 $70", "Take $70")
add("card.chance_choice_tip.choice.item.title", "幸運骰", "Loaded Dice")
add("card.destiny_choice_trip.choice.travel.title", "前進 5 格", "Move 5 tiles")
add("card.destiny_choice_trip.choice.stay.title", "領 $40", "Take $40")

# --------------------------------------------------------------------------
# Reasons / difficulties / phases
# --------------------------------------------------------------------------
REASONS = [
    ("rent", "租金", "Rent"), ("tax", "稅金", "Tax"), ("card", "卡牌", "Card"),
    ("card_loss", "卡牌損失", "Card Loss"), ("card_toll", "卡牌收費", "Card Toll"),
    ("card_split", "卡牌分攤", "Card Split"), ("repair_fee", "維修費", "Repair Fee"),
    ("pay_each", "分攤付款", "Shared Payment"), ("performance", "演出", "Performance"),
    ("emergency_loan", "緊急貸款", "Emergency Loan"), ("escape_fee", "逃脫費", "Escape Fee"),
    ("thief_steal", "竊盜", "Thief"), ("bank_dividend", "銀行股息", "Bank Dividend"),
    ("salary", "薪水", "Salary"), ("item_overflow", "道具溢出", "Item Overflow"),
    ("musician_tip", "音樂家打賞", "Musician Tip"), ("taxi_bonus", "計程車紅利", "Taxi Bonus"),
    ("insolvent", "資不抵債", "Insolvent"), ("owner_detained", "地主被拘留", "Owner Detained"),
    ("fortune_redo", "占卜師重抽", "Fortune Redo"), ("lucky_charm", "幸運符", "Lucky Charm"),
    ("go_to_jail", "入獄", "Jail"), ("teleport_ticket", "傳送券", "Teleport Ticket"),
    ("airport", "機場", "Airport"), ("pilot", "飛行員", "Pilot"),
    ("triple_doubles", "連續三次雙骰", "Triple Doubles"), ("paid", "已付費", "Paid"),
    ("escaped", "逃脫", "Escaped"), ("served", "刑滿", "Served"), ("healed", "治療", "Healed"),
    ("invalid", "無效", "Invalid"), ("last_player_standing", "最後倖存", "Last Standing"),
    ("round_limit", "回合上限", "Round Limit"), ("card_choice", "卡牌選擇", "Card Choice"),
    ("airport_flight", "機場飛行", "Airport Flight"), ("trade", "交易", "Trade"),
    ("buy_property", "購買地產", "Buy Property"),
]
for rid, zh, en in REASONS:
    add("reason.%s" % rid, zh, en)

for did, zh, en in (("easy", "簡單", "Easy"), ("normal", "普通", "Normal"), ("hard", "困難", "Hard")):
    add("difficulty.%s" % did, zh, en)

for pid, zh, en in (("waiting_roll", "等待擲骰", "Waiting for roll"),
                    ("awaiting_decision", "等待決定", "Awaiting decision"),
                    ("awaiting_action", "等待行動", "Awaiting action"),
                    ("finished", "遊戲結束", "Game over")):
    add("phase.%s" % pid, zh, en)

# --------------------------------------------------------------------------
# Events (log lines). Placeholders are always supplied by the UI formatter.
# --------------------------------------------------------------------------
EVENTS = [
    ("GameStarted", "遊戲開始（種子 {seed}）", "Game started (seed {seed})"),
    ("TurnStarted", "輪到 {player}", "{player}'s turn"),
    ("TurnEnded", "{player} 結束回合", "{player} ended the turn"),
    ("TurnSkipped", "{player} 跳過回合（{reason}）", "{player} skipped ({reason})"),
    ("DiceRolled", "{player} 擲出 {total}", "{player} rolled {total}"),
    ("PawnStepped", "{player} 走到格 {to}", "{player} moved to tile {to}"),
    ("PawnTeleported", "{player} 傳送到格 {to}", "{player} teleported to tile {to}"),
    ("SalaryCollected", "{player} 領取薪水 ${amount}", "{player} collected salary ${amount}"),
    ("InterestCharged", "{player} 被收取利息 ${amount}", "{player} paid interest ${amount}"),
    ("TileResolved", "{player} 停在格 {tile}", "{player} landed on tile {tile}"),
    ("PropertyPurchased", "{player} 買下 {property}", "{player} bought {property}"),
    ("PurchaseDeclined", "{player} 放棄購買 {property}", "{player} declined {property}"),
    ("PurchaseUnavailable", "{player} 無法購買 {property}", "{player} cannot buy {property}"),
    ("PropertyUpgraded", "{player} 將 {property} 升到 Lv{level}", "{player} upgraded {property} to Lv{level}"),
    ("BuildingSold", "{player} 出售 {property} 的建築", "{player} sold a building on {property}"),
    ("PropertyMortgaged", "{player} 抵押 {property}", "{player} mortgaged {property}"),
    ("PropertyRedeemed", "{player} 贖回 {property}", "{player} redeemed {property}"),
    ("RentWaived", "{property} 的租金免除（{reason}）", "Rent on {property} waived ({reason})"),
    ("RentPaid", "{from} 支付租金 ${amount} 給 {to}", "{from} paid ${amount} rent to {to}"),
    ("PaymentMade", "{from} 支付 ${amount}（{reason}）", "{from} paid ${amount} ({reason})"),
    ("MoneyGained", "{player} 獲得 ${amount}（{reason}）", "{player} gained ${amount} ({reason})"),
    ("MoneyTransferred", "{from} 轉帳 ${amount} 給 {to}", "{from} transferred ${amount} to {to}"),
    ("PlayerBankrupt", "{player} 破產（{reason}）", "{player} went bankrupt ({reason})"),
    ("CardDrawn", "{player} 抽到「{card}」", "{player} drew \"{card}\""),
    ("CardResolved", "{player} 結算「{card}」", "{player} resolved \"{card}\""),
    ("CardDiscarded", "棄置「{card}」（{reason}）", "\"{card}\" discarded ({reason})"),
    ("CardEffectNegated", "{player} 的卡牌效果被抵銷", "{player}'s card was negated"),
    ("DeckReshuffled", "牌堆重新洗牌", "Deck reshuffled"),
    ("DecisionRequested", "{player} 需要做出決定", "{player} must decide"),
    ("DecisionResolved", "{player} 完成決定", "{player} decided"),
    ("ItemPurchased", "{player} 購買道具「{item}」", "{player} bought \"{item}\""),
    ("ItemUsed", "{player} 使用「{item}」", "{player} used \"{item}\""),
    ("ItemEffectTriggered", "{player} 的「{item}」觸發", "{player}'s \"{item}\" triggered"),
    ("ItemAcquired", "{player} 取得「{item}」", "{player} acquired \"{item}\""),
    ("ItemStolen", "{player} 被偷走「{item}」", "{player} lost \"{item}\" to a thief"),
    ("ActiveSkillUsed", "{player} 使用主動技能", "{player} used their active skill"),
    ("PassiveTriggered", "{player} 的被動技能觸發", "{player}'s passive triggered"),
    ("Detained", "{player} 被拘留（{reason}）", "{player} was detained ({reason})"),
    ("Released", "{player} 被釋放", "{player} was released"),
    ("EscapeSucceeded", "{player} 逃脫成功", "{player} escaped"),
    ("EscapeFailed", "{player} 逃脫失敗", "{player} failed to escape"),
    ("AirportFlightOffered", "{player} 抵達機場", "{player} reached the airport"),
    ("AirportFlightDeclined", "{player} 放棄飛行", "{player} skipped the flight"),
    ("PlayerFlew", "{player} 飛往格 {to}", "{player} flew to tile {to}"),
    ("MerchantStockRefreshed", "神秘商人補貨了", "The merchant restocked"),
    ("MerchantVisited", "{player} 拜訪神秘商人", "{player} visited the merchant"),
    ("BankLoanTaken", "{player} 向銀行借款 ${amount}", "{player} borrowed ${amount}"),
    ("BankRepaid", "{player} 償還銀行 ${amount}", "{player} repaid ${amount}"),
    ("EmergencyLoanTaken", "{player} 取得緊急貸款 ${amount}", "{player} took an emergency loan ${amount}"),
    ("EmergencyLoanDue", "{player} 的緊急貸款到期 ${amount}", "{player}'s emergency loan is due ${amount}"),
    ("TradeProposed", "{from} 向 {to} 提出交易", "{from} proposed a trade to {to}"),
    ("TradeResolved", "交易結束（{accepted}）", "Trade resolved ({accepted})"),
    ("GameFinished", "遊戲結束，贏家是 {player}", "Game over, winner: {player}"),
]
for etype, zh, en in EVENTS:
    add("event.%s" % etype, zh, en)

# --------------------------------------------------------------------------
# Errors
# --------------------------------------------------------------------------
ERRORS = [
    ("game_finished", "遊戲已結束。", "The game is over."),
    ("unknown_command", "未知的操作。", "Unknown command."),
    ("not_your_turn", "還沒輪到你。", "It is not your turn."),
    ("invalid_phase", "目前階段不能執行此操作。", "That action is not allowed now."),
    ("pending_decision", "請先完成目前的決定。", "Finish the current decision first."),
    ("no_pending_decision", "目前沒有待處理的決定。", "There is no pending decision."),
    ("wrong_decision_player", "這不是你的決定。", "That decision belongs to another player."),
    ("invalid_choice", "無效的選項。", "Invalid choice."),
    ("decision_mismatch", "決定已過期。", "The decision has expired."),
    ("insufficient_cash", "現金不足。", "Not enough cash."),
    ("insufficient_credit", "可貸額度不足。", "Not enough credit."),
    ("invalid_property", "無效的地產。", "Invalid property."),
    ("not_owner", "你不是這塊地產的擁有者。", "You do not own that property."),
    ("property_mortgaged", "地產已抵押。", "That property is mortgaged."),
    ("not_mortgaged", "地產未抵押。", "That property is not mortgaged."),
    ("property_protected", "地產受保護中。", "That property is protected."),
    ("property_has_building", "地產上有建築。", "That property has a building."),
    ("max_level", "已是最高等級。", "Already at max level."),
    ("no_building", "沒有可出售的建築。", "No building to sell."),
    ("item_not_owned", "你沒有這個道具。", "You do not own that item."),
    ("item_not_available", "道具目前不可用。", "That item cannot be used now."),
    ("already_used_item", "本回合已使用過道具。", "You already used an item this turn."),
    ("already_used_active", "本回合已使用過主動技能。", "You already used your active skill."),
    ("inventory_full", "道具背包已滿。", "Item inventory is full."),
    ("not_at_merchant", "不在神秘商人格。", "You are not at the merchant."),
    ("skill_on_cooldown", "技能冷卻中。", "Skill is cooling down."),
    ("skill_no_uses", "技能次數已用完。", "No skill uses left."),
    ("skill_blocked", "技能被封鎖。", "Skill is blocked."),
    ("skill_unavailable_here", "此地不能使用技能。", "Skill cannot be used here."),
    ("invalid_target", "無效的目標。", "Invalid target."),
    ("invalid_params", "參數不正確。", "Invalid parameters."),
    ("not_detained", "你沒有被拘留。", "You are not detained."),
    ("cannot_escape_hospital", "住院中無法使用逃脫令。", "Escape Pass cannot be used in hospital."),
    ("cannot_end_turn", "現在不能結束回合。", "You cannot end the turn now."),
    ("trade_invalid", "交易內容不合法。", "That trade is invalid."),
    ("no_pending_trade", "沒有待回應的交易。", "There is no pending trade."),
    ("emergency_loan_outstanding", "緊急貸款尚未清償。", "Emergency loan still outstanding."),
    ("core_missing", "找不到遊戲核心（Scripts/core）。請先完成 Core 實作。",
     "Game core (Scripts/core) not found. The core must be implemented first."),
    ("data_missing", "找不到遊戲資料（Data/*.json）。", "Game data (Data/*.json) not found."),
    ("load_failed", "載入失敗。", "Loading failed."),
]
for code, zh, en in ERRORS:
    add("error.%s" % code, zh, en)

# --------------------------------------------------------------------------
# UI
# --------------------------------------------------------------------------
UI = [
    ("ui.app_title", "玩具城市大富翁", "Toy City Richman"),
    ("ui.app_subtitle", "3D 桌上玩具城市地產遊戲", "A 3D toy-city property game"),
    ("ui.back", "返回", "Back"), ("ui.cancel", "取消", "Cancel"),
    ("ui.confirm", "確認", "Confirm"), ("ui.close", "關閉", "Close"),
    ("ui.ok", "確定", "OK"), ("ui.apply", "套用", "Apply"),
    ("ui.yes", "是", "Yes"), ("ui.no", "否", "No"),
    ("ui.player", "玩家 {n}", "Player {n}"),
    ("ui.human", "你", "You"), ("ui.ai", "AI", "AI"),
    ("ui.loading", "載入中…", "Loading..."),
    ("ui.core_missing_title", "遊戲核心尚未就緒", "Game core not ready"),
    ("ui.core_missing_body", "呈現層已載入，但找不到 Scripts/core 的 GameSession。請等待 Core 完成後再開始對局。",
     "The presentation layer is loaded but GameSession was not found in Scripts/core. Start a match once the core is ready."),
    ("ui.continue", "繼續", "Continue"),

    ("menu.new_game", "新遊戲", "New Game"),
    ("menu.continue", "繼續遊戲", "Continue"),
    ("menu.load", "讀取存檔", "Load Game"),
    ("menu.settings", "設定", "Settings"),
    ("menu.quit", "離開遊戲", "Quit"),
    ("menu.subtitle", "擲骰、買地、蓋樓，成為玩具城市的大亨。",
     "Roll, buy, build and become the tycoon of the toy city."),

    ("newgame.title", "新遊戲設定", "New Game"),
    ("newgame.players", "玩家數量", "Players"),
    ("newgame.character", "你的角色", "Your character"),
    ("newgame.character_hint", "選擇一位角色（24 位可瀏覽）", "Pick one of 24 characters"),
    ("newgame.difficulty", "AI 難度", "AI difficulty"),
    ("newgame.ai_roster", "AI 角色", "AI characters"),
    ("newgame.ai_auto", "自動分配", "Auto assign"),
    ("newgame.seed", "亂數種子（進階）", "Random seed (advanced)"),
    ("newgame.seed_random", "隨機", "Random"),
    ("newgame.start", "開始遊戲", "Start Game"),
    ("newgame.player_count", "{count} 位玩家", "{count} players"),
    ("newgame.passive", "被動", "Passive"),
    ("newgame.active", "主動", "Active"),
    ("newgame.model", "模型", "Model"),
    ("newgame.legacy_model", "使用者提供舊版模型（無骨架動畫）", "User-provided legacy model (no skeletal animation)"),
    ("newgame.core_needed", "需要 Core 才能開始對局。", "The core is required to start a match."),

    ("hud.round", "第 {round} 回合", "Round {round}"),
    ("hud.turn", "回合 {turn}", "Turn {turn}"),
    ("hud.current_player", "目前玩家", "Current player"),
    ("hud.phase", "階段", "Phase"),
    ("hud.cash", "現金", "Cash"),
    ("hud.net_worth", "淨資產", "Net worth"),
    ("hud.debt", "負債", "Debt"),
    ("hud.properties", "地產", "Properties"),
    ("hud.items", "道具", "Items"),
    ("hud.detained", "拘留中：{kind}（{turns} 回合）", "Detained: {kind} ({turns})"),
    ("hud.roll", "擲骰", "Roll"),
    ("hud.end_turn", "結束回合", "End Turn"),
    ("hud.bank", "銀行", "Bank"),
    ("hud.shop", "商店", "Shop"),
    ("hud.trade", "交易", "Trade"),
    ("hud.skill", "技能", "Skill"),
    ("hud.item", "道具", "Items"),
    ("hud.pause", "選單", "Menu"),
    ("hud.log", "事件紀錄", "Event log"),
    ("hud.ai_thinking", "AI 正在思考…", "AI is thinking..."),
    ("hud.camera_hint", "右鍵／中鍵拖曳旋轉・滾輪縮放・R 重置・F 聚焦",
     "Right/middle drag to orbit - wheel to zoom - R reset - F focus"),
    ("hud.waiting", "等待其他玩家…", "Waiting for other players..."),
    ("hud.your_turn", "輪到你了", "Your turn"),
    ("hud.actions", "可用行動", "Available actions"),
    ("hud.skip_animation", "點擊跳過動畫", "Click to skip animation"),
    ("hud.escape", "逃脫", "Escape"),

    ("panel.property", "地產詳情", "Property"),
    ("panel.bank", "銀行", "Bank"),
    ("panel.merchant", "神秘商人", "Merchant"),
    ("panel.trade", "交易", "Trade"),
    ("panel.skill", "主動技能", "Active Skill"),
    ("panel.item", "道具", "Items"),
    ("panel.settings", "設定", "Settings"),
    ("panel.save", "存檔", "Save"),
    ("panel.load", "讀檔", "Load"),
    ("panel.detention", "拘留", "Detention"),
    ("panel.airport", "機場", "Airport"),
    ("panel.card", "卡牌", "Card"),
    ("panel.decision", "決定", "Decision"),
    ("panel.game_over", "結算", "Results"),
    ("panel.pause", "暫停", "Paused"),
    ("panel.log", "紀錄", "Log"),

    ("property.owner", "擁有者", "Owner"),
    ("property.no_owner", "無主", "Unowned"),
    ("property.level", "等級", "Level"),
    ("property.rent", "租金", "Rent"),
    ("property.price", "價格", "Price"),
    ("property.mortgaged", "已抵押", "Mortgaged"),
    ("property.upgrade", "升級", "Upgrade"),
    ("property.sell", "賣屋", "Sell building"),
    ("property.mortgage", "抵押", "Mortgage"),
    ("property.redeem", "贖回", "Redeem"),
    ("property.district", "區域", "District"),
    ("property.protected", "保護中（{turns} 回合）", "Protected ({turns})"),
    ("property.rent_bonus", "永久租金加成 +{pct}%", "Permanent rent bonus +{pct}%"),
    ("property.select_hint", "點選棋盤格查看地產。", "Click a tile to inspect a property."),

    ("bank.title", "銀行", "Bank"),
    ("bank.cash", "現金", "Cash"),
    ("bank.debt", "負債", "Debt"),
    ("bank.credit", "可貸額度", "Available credit"),
    ("bank.rate", "每圈利率", "Interest per lap"),
    ("bank.loan", "借款", "Borrow"),
    ("bank.repay", "還款", "Repay"),
    ("bank.repay_all", "全部還清", "Repay all"),
    ("bank.amount", "金額", "Amount"),

    ("merchant.title", "神秘商人", "Mysterious Merchant"),
    ("merchant.stock", "庫存 {n}", "Stock {n}"),
    ("merchant.inventory", "背包 {n}/{max}", "Inventory {n}/{max}"),
    ("merchant.buy", "購買 ${price}", "Buy ${price}"),
    ("merchant.empty", "目前不在商人格。", "You are not at the merchant."),
    ("merchant.owned", "已持有 {n}", "Owned {n}"),

    ("trade.title", "交易", "Trade"),
    ("trade.target", "交易對象", "Trade with"),
    ("trade.offer", "你提供", "You give"),
    ("trade.request", "你要求", "You receive"),
    ("trade.cash", "現金", "Cash"),
    ("trade.properties", "地產", "Properties"),
    ("trade.propose", "提出交易", "Propose"),
    ("trade.accept", "接受", "Accept"),
    ("trade.decline", "拒絕", "Decline"),
    ("trade.no_properties", "沒有可交易的地產", "No tradable properties"),
    ("trade.incoming", "{from} 向你提出交易", "{from} proposed a trade"),
    ("trade.waiting", "等待對方回應…", "Waiting for the answer..."),

    ("card.title", "抽卡", "Card"),
    ("card.draw", "抽一張", "Draw"),
    ("card.choice", "選擇", "Choose"),

    ("decision.buy_title", "要買下這塊地嗎？", "Buy this property?"),
    ("decision.buy", "購買 ${price}", "Buy ${price}"),
    ("decision.decline", "放棄", "Decline"),
    ("decision.discounted", "房仲折扣價", "Agent discount"),
    ("decision.airport_title", "機場：要飛去哪裡？", "Airport: where to?"),
    ("decision.fly", "飛往 ${fee}", "Fly for ${fee}"),
    ("decision.fly_free", "免費飛行", "Fly free"),
    ("decision.skip", "不飛", "Skip"),
    ("decision.fee", "機票 ${fee}", "Ticket ${fee}"),
    ("decision.waiting_other", "等待其他玩家決定…", "Waiting for another player..."),

    ("detention.title", "拘留中", "Detained"),
    ("detention.kind.jail", "監獄", "Jail"),
    ("detention.kind.island", "荒島", "Island"),
    ("detention.kind.hospital", "醫院", "Hospital"),
    ("detention.turns_left", "剩餘 {n} 回合", "{n} turns left"),
    ("detention.pay_bail", "付保釋金 $150", "Pay $150 bail"),
    ("detention.pay_fee", "付船費 $100", "Pay $100 boat fee"),
    ("detention.escape_pass", "使用逃脫令", "Use Escape Pass"),
    ("detention.roll_escape", "擲骰逃脫（雙骰成功）", "Roll to escape (doubles)"),
    ("detention.skill", "使用技能脫困", "Use skill to escape"),
    ("detention.end_turn", "結束回合", "End turn"),

    ("settings.title", "設定", "Settings"),
    ("settings.language", "語言", "Language"),
    ("settings.master_volume", "主音量", "Master volume"),
    ("settings.sfx_volume", "音效音量", "SFX volume"),
    ("settings.anim_speed", "動畫速度", "Animation speed"),
    ("settings.fullscreen", "全螢幕", "Fullscreen"),
    ("settings.camera_follow", "鏡頭跟隨目前玩家", "Camera follows current player"),
    ("settings.back", "返回", "Back"),

    ("save.title", "存讀檔", "Save / Load"),
    ("save.slot", "存檔 {n}", "Slot {n}"),
    ("save.autosave", "自動存檔", "Autosave"),
    ("save.empty", "空存檔", "Empty"),
    ("save.save", "存檔", "Save"),
    ("save.load", "讀取", "Load"),
    ("save.delete", "刪除", "Delete"),
    ("save.overwrite", "覆蓋這個存檔？", "Overwrite this save?"),
    ("save.saved", "已存檔。", "Saved."),
    ("save.loaded", "已讀取。", "Loaded."),
    ("save.deleted", "已刪除。", "Deleted."),
    ("save.meta", "{character}・第 {round} 回合・{difficulty}",
     "{character} - round {round} - {difficulty}"),
    ("save.error.corrupt", "存檔損壞或格式錯誤。", "The save is corrupt or malformed."),
    ("save.error.version", "存檔版本不支援。", "Unsupported save version."),
    ("save.error.checksum", "存檔檢查碼不符。", "Save checksum mismatch."),
    ("save.error.invalid", "存檔內容無效。", "The save state is invalid."),
    ("save.error.missing", "找不到存檔。", "Save not found."),
    ("save.error.core", "需要 Core 才能讀取存檔。", "The core is required to load a save."),

    ("gameover.title", "遊戲結束", "Game Over"),
    ("gameover.winner", "贏家：{name}", "Winner: {name}"),
    ("gameover.rank", "名次", "Rank"),
    ("gameover.net_worth", "淨資產", "Net worth"),
    ("gameover.cash", "現金", "Cash"),
    ("gameover.properties", "地產", "Properties"),
    ("gameover.rounds", "回合數", "Rounds"),
    ("gameover.play_again", "再來一局", "Play Again"),
    ("gameover.main_menu", "回主選單", "Main Menu"),

    ("pause.title", "暫停", "Paused"),
    ("pause.resume", "繼續遊戲", "Resume"),
    ("pause.save", "存檔", "Save"),
    ("pause.load", "讀檔", "Load"),
    ("pause.settings", "設定", "Settings"),
    ("pause.main_menu", "回主選單", "Main Menu"),

    ("ai.thinking", "AI 思考中", "AI thinking"),
    ("ai.acting", "AI 行動中", "AI acting"),

    # Corporate additions (SubQ): dynamic families checked by Tools/check_localization.gd.
    ("error.invalid_config", "遊戲設定無效。", "Invalid game configuration."),
    ("event.TradeDeclined", "交易被拒絕。", "Trade declined."),
    ("event.TurnEffectExpired", "效果結束。", "Effect expired."),
    ("hud.no_actions", "目前沒有可執行的動作。", "No actions available."),
    ("panel.buy", "購買地產", "Buy Property"),
]

for key, zh, en in UI:
    add(key, zh, en)

# --------------------------------------------------------------------------
# Write
# --------------------------------------------------------------------------
def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    ja = dict(EN)  # allowed fallback: ja keys exist with English strings
    tables = {"zh_TW": ZH, "en": EN, "ja": ja}
    for lang, table in tables.items():
        path = os.path.join(OUT_DIR, "%s.json" % lang)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(dict(sorted(table.items())), f, ensure_ascii=False, indent=2)
            f.write("\n")
        print("wrote %s (%d keys)" % (path, len(table)))
    missing = [k for k in ZH if k not in EN]
    if missing:
        print("MISSING in en: %s" % missing)
        raise SystemExit(1)
    print("OK: all keys present in zh_TW/en/ja")


if __name__ == "__main__":
    main()
