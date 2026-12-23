extends Node2D

const GOLD := Color("ffdb93")
const INK := Color("0a101f")
const PAPER := Color("fff5e5")
const FAINT := Color("a7bbcd")
# Background grade, mid-layer opacity and parallax vector. These are display
# settings only. Replay compatibility depends on the encounter catalog.
const THEMES = {
	"festival_guide_fox": [Color(1.8,1.55,1.3),0.86,Vector2(0,24),Color("ffbb62")],
	"oni_market_leader": [Color(2.35,1.50,0.85),0.76,Vector2(20,0),Color("ff974b")],
	"bamboo_illusionist": [Color(0.86,2.20,1.78),0.27,Vector2(6,-13),Color("8bf3cf")],
	"mountain_wind_tengu": [Color(0.87,1.54,2.28),0.42,Vector2(-22,8),Color("9fdfff")],
	"banquet_oni_princess": [Color(3.12,1.13,1.38),0.91,Vector2(0,-12),Color("ff8482")],
	"hyakki_night_festival_god": [Color(1.75,1.18,2.78),0.42,Vector2(-8,-18),Color("c6aeff")]
}
# Same movement keeps the same icon across all stages. Faster tiers are
# smaller and brighter. The echo ring has distinct leading and trailing art.
const Finale = preload("res://campaign/finale.gd")
const PrizeStyle = preload("res://campaign/prize_style.gd")
const SHAPES = {"arch":"lotus_core","bellflower":"astral_star","wing":"moon_wisp","shuttle":"mirror_drop","bow":"storm_arc","chime":"boss_sigil","shear":"ember_needle","unfold":"moon_wisp",
	"lotus":"moon_wisp",
	"gust":"storm_arc",
	"curl":"storm_arc",
	"quill":"fast_shard",
	"bloom":"astral_star","tip":"lotus_core","pleat":"ember_needle","lining":"moon_wisp",
	"trail":"fast_shard", "reed":"storm_arc", "bud":"lotus_core", "petal":"moon_wisp",
	"gate":"lotus_core", "aim":"fast_shard", "return":"spiral_seed",
	"cross":"ember_needle", "bounce":"clock_gear", "mirror":"mirror_drop",
	"mist":"moon_wisp", "wind":"storm_arc", "drum":"boss_sigil",
	"echo":"slow_orb", "crown":"astral_star", "spiral":"astral_star"
}
const CUES = {
	"brocade":"循花隙换位",
	"abacus":"等墙边折回再横移","orchid":"等分叉后穿中缝","quills":"顺着羽梢换位",
	"chimes":"等快拍，再移向环隙","garland":"穿过两道花拱间",
	"blossom":"走花瓣之间","fold":"沿折扇缺口走",
	"trail":"停步引弹再侧移", "reed":"等弧线转过再穿", "bud":"亮起后向两侧分",
	"gate":"找扇面缺口", "aim":"引弹后侧移", "return":"让出回弯内侧",
	"cross":"先离开交点", "bounce":"留意边墙反弹", "mirror":"等折返再换侧",
	"mist":"雾散后再穿缝", "wind":"随风小步横移", "drum":"先等加速拍",
	"echo":"放过后排再回位", "crown":"沿花瓣间隙走", "spiral":"顺着旋臂换位"
}
const BULLET_PATH = "effects/bullets/enemy_bullet_"
const SIZE = [25,22,19]
const GAIN = [Color(1.15,1.2,1.3),Color(1.4,1.45,1.5),Color(1.85,1.8,1.65)]
# Keep the original silhouettes, alpha, hit locations and three speed tiers.
# The banquet's warm sprites pick up gold, and the shrine's violet facets pick up blue.
const LATE_DANGER_TINTS = {
	"banquet_oni_princess": {
		"clock_gear": [Color(1.32, 2.48, 1.36), Color(1.55, 2.95, 1.54), Color(1.88, 3.55, 1.76)],
		"boss_sigil": [Color(1.65, 2.30, 1.42), Color(1.92, 2.75, 1.62), Color(2.2, 3.18, 1.85)],
		"fast_shard": [Color(1.25, 2.30, 1.36), Color(1.55, 2.76, 1.55), Color(1.9, 3.20, 1.78)],
		"astral_star": [Color(1.18, 1.72, 1.65), Color(1.43, 2.02, 1.84), Color(1.88, 2.38, 2.07)],
	},
	"hyakki_night_festival_god": {
		"storm_arc": [Color(1.38, 2.12, 1.34), Color(1.60, 2.37, 1.53), Color(1.91, 2.70, 1.78)],
		"lotus_core": [Color(1.28, 1.8, 1.37), Color(1.53, 2.1, 1.58), Color(1.88, 2.42, 1.8)],
		"mirror_drop": [Color(1.17, 2.95, 1.32), Color(1.45, 3.44, 1.53), Color(1.86, 3.95, 1.72)],
		"moon_wisp": [Color(1.18, 2.36, 1.32), Color(1.46, 2.75, 1.55), Color(1.88, 3.15, 1.76)],
		"astral_star": [Color(1.18, 1.95, 1.65), Color(1.43, 2.24, 1.84), Color(1.88, 2.55, 2.07)],
	}
}
var textures := {}
var game
var best := 0
var font := SystemFont.new()
var display := SystemFont.new()
var ending: Dictionary

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","SimHei"])
	display.font_names = PackedStringArray(["STZhongsong","SimSun","Microsoft YaHei UI"])
	display.font_weight = 700
	ending = JSON.parse_string(FileAccess.get_file_as_string("res://content/design/endings.json")).endings.miko
	for key in SHAPES.values(): texture(BULLET_PATH+key)
	for level in game.catalog: texture("characters/bosses/"+level.boss+"_portrait")
	for phase in ["start","sustain","finish"]: texture("effects/bombs/miko_"+phase+"_plate")

func texture(key: String) -> Texture2D:
	if not textures.has(key):
		textures[key] = load("res://assets/" + key + ".png")
	return textures[key]

func image(key: String, pos: Vector2, size: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect(texture(key),Rect2(pos-size/2,size),false,tint)

func text(s: String, x: float, y: float, size: int, color := PAPER, heading := false) -> void:
	var face := display if heading else font
	draw_string_outline(face,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color(0.02,0.03,0.07,0.88))
	draw_string(face,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func center(s: String, y: float, size: int, color := PAPER) -> void:
	text(s,360-font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2,y,size,color)

func _clear_destination() -> String:
	if game.route != "story":
		return "练习结束 · 返回战绩"
	if game.stage + 1 >= game.catalog.size():
		return "百鬼夜祭落幕 · 前往结局"
	return "下一幕  第 %02d 关  ·  %s" % [game.stage + 2,game.catalog[game.stage + 1].title]

func _folio(label: String, y: int) -> void:
	text(label,48,y,18,GOLD)
	draw_line(Vector2(48,y+18),Vector2(312,y+18),Color(GOLD,0.8),1.5)

func _choices(options: Array, chosen: int, y: int) -> void:
	for i in options.size():
		var top := y+i*62
		var selected := chosen==i
		if selected:
			draw_rect(Rect2(0,top,331,54),Color(0.55,0.115,0.125,0.92))
			draw_line(Vector2(0,top+54),Vector2(331,top+54),GOLD,2)
		text("%02d" % (i+1),48,top+35,16,GOLD if selected else FAINT)
		text(options[i],96 if selected else 88,top+37,26 if selected else 23,PAPER if selected else FAINT)

func _title() -> void:
	var breathe := sin(game.timer/67.0)
	image("backgrounds/stage_06/far",Vector2(360+8*breathe,519),Vector2(805,1084),Color(2.2,1.8,2.3))
	image("backgrounds/stage_01/mid",Vector2(360-10*breathe,515),Vector2(820,1100),Color(1.5,1.25,1.1,0.58))
	image("characters/protagonists/miko_portrait",Vector2(505+3*breathe,575),Vector2(667,973))
	draw_rect(Rect2(0,0,720,1038),Color(0.05,0.03,0.10,0.16))
	_folio("夜 祭 奇 谭      /      HARD",76)
	text("百鬼",42,216,116,PAPER,true)
	text("夜祭",42,340,116,PAPER,true)
	text("异",304,218,56,GOLD,true)
	text("变",304,292,56,GOLD,true)
	text("巫女  A    ·    追踪符札",51,398,22,GOLD)
	_choices(game.MENU,game.menu,436)
	draw_rect(Rect2(0,773,720,95),Color(INK,0.8))
	if game.menu in [1,2]:
		var label: String = game.catalog[game.chosen].title
		if game.menu == 2: label += "   /   "+game.catalog[game.chosen].encounters[game.spells()[game.spell]].name
		text("‹  %02d   %s  ›" % [game.chosen+1,label],45,811,21,GOLD)
		text("← → 选择关卡    Shift + ← → 切换符卡" if game.menu==2 else "← → 选择关卡    Z 开始练习",46,845,17)
	elif game.notice != "": text(game.notice,46,827,21,GOLD)
	elif game.menu==3:
		text("上次记录   ·   %09d" % game.last_run.get("score",0) if not game.last_run.is_empty() else "还没有本版记录",46,827,21,GOLD)
	else: text("故事最高分   %09d" % best,46,827,21,GOLD)
	draw_rect(Rect2(0,911,720,127),Color(INK,0.94))
	draw_line(Vector2(48,930),Vector2(672,930),GOLD,1.0)
	text("↑ ↓ 选择     Z 确认 / 射击     方向键或 WASD 移动",48,967,19)
	text("Shift 低速     X 灵击     Esc 暂停     Q 回到标题",48,1006,18,FAINT)

func _pause() -> void:
	draw_rect(Rect2(0,0,720,960),Color(INK,0.54))
	image("characters/protagonists/miko_portrait",Vector2(585,530),Vector2(528,770),Color(0.84,0.84,0.94,0.78))
	_folio("第 %02d 关   /   %s" % [game.stage+1,game.catalog[game.stage].title],156)
	text("暂 歇",42,306,84,PAPER,true)
	text("暂停中   ·   %09d" % game.battle.score,48,364,21,GOLD)
	_choices(["继续调查","重新开始" if game.route!="story" else "从第一关重试","回到标题"],game.pause_choice,444)
	text("↑ ↓ 选择     Z 确认     Esc 继续",48,815,20)
	text("R 重试     Q 回到标题",48,855,19,FAINT)
	text("P 升火力   命 / 灵两片提前补给   漏捡换关补足",48,916,18,GOLD)

func _curtain() -> void:
	var level: Dictionary = game.catalog[game.stage]
	var time: int = game.timer
	var leads: bool = game.route=="story" and game.stage+1<game.catalog.size()
	var reveal := smoothstep(0,24,time)
	var fade := smoothstep(70,124,time) if leads else 0.0
	var hue: Color = THEMES[level.boss][3]
	draw_rect(Rect2(0,0,720,960),Color(INK,0.46*reveal))
	if leads:
		var next: Dictionary = game.catalog[game.stage+1]
		var grade := Color(THEMES[next.boss][0],fade)
		image("backgrounds/stage_%02d/far" % (game.stage+2),Vector2(360,480),Vector2(720,960),grade)
		image("backgrounds/stage_%02d/mid" % (game.stage+2),Vector2(360,480),Vector2(772,1016),Color(grade,fade*THEMES[next.boss][1]))
	image("characters/bosses/"+level.boss+"_portrait",Vector2(655-143*reveal+315*fade,535),Vector2(576,838),Color(1,1,1,reveal*(1.0-fade)))
	if not leads or time<86:
		_folio("第 %02d 关   /   %s" % [game.stage+1,level.title],170)
		text("突破",38,341,104,PAPER,true)
		text(level.boss_name+"   ·   退场",47,410,25,hue)
		text("%09d" % game.battle.score,45,586,40,GOLD)
		text("火力 %d 阶　残机 %d　灵击 %d"%[game.battle.rank,game.battle.lives,game.battle.bombs],47,698,20,Color("98f7ff"))
		text("失误  %d    灵击  %d" % [game.battle.misses,game.battle.bombs_used],47,640,21)
	if leads and time>=86:
		text("第 %02d 关" % (game.stage+2),48,430,25,GOLD)
		text(game.catalog[game.stage+1].title,44,526,64,PAPER,true)
	else:
		text(_clear_destination(),46,855,23,GOLD)
	draw_line(Vector2(0,957),Vector2(720.0*time/126.0,957),hue,3.0)

func _report() -> void:
	var lost: bool = game.state=="lost"
	image("backgrounds/stage_%02d/far" % (game.stage+1),Vector2(360,519),Vector2(784,1040),Color(1.4,1.1,1.3))
	image("characters/protagonists/miko_portrait",Vector2(540,554),Vector2(615,896),Color(0.75,0.73,0.83) if lost else Color.WHITE)
	draw_rect(Rect2(0,0,720,1038),Color(INK,0.30))
	_folio("巫女  A    /    HARD",150)
	var title := "封印超时" if game.battle.time_up else "符力耗尽"
	if not lost: title = "调查完成" if game.route=="story" else "练习完成"
	if game.state=="diverged": title="回放中止"
	text(title,42,297,70,PAPER,true)
	text("第 %02d 关   ·   %s" % [game.stage+1,game.catalog[game.stage].title],48,365,24,GOLD)
	text("%09d" % game.battle.score,44,523,48,GOLD)
	text("失误  %d   灵击  %d   擦弹  %d" % [game.battle.misses,game.battle.bombs_used,game.battle.field.grazes],48,592,20)
	if game.notice!="": text(game.notice,48,692,19,GOLD)
	draw_rect(Rect2(0,896,720,142),Color(INK,0.92))
	text("Z   返回标题" if game.watching else "R   重试       Z   返回标题",48,974,23)

# The outgoing formation may still be falling while a new attack charges.
# Keep the attack cue and dialogue intact. Never predict player movement.
# A local reading cue for surviving shots. No future path or hit test.
# Use the same source IDs through a wave handoff, including its exit beat.
static func carry_gain(shot, boundary:int, exiting:bool, player:Vector2) -> float:
	if not exiting and shot.origin_id>=boundary:return 0.0
	if not Rect2(0,480,720,480).has_point(shot.pos):return 0.0
	var delta:Vector2=player-shot.pos
	var dist:=delta.length()
	if dist>=204.0:return 0.0
	var closing:=smoothstep(-0.2,0.3,delta.normalized().dot(shot.velocity.normalized()))
	return (1.0-smoothstep(135.0,204.0,dist))*maxf(closing,1.0-smoothstep(16.0,56.0,dist))

static func carry_text(wing:int) -> String:
	match wing:
		2:return "余翼在下"
		3:return "余扇近身"
		4:return "灯门余弹"
	return "余弹近身"

func _hud(b, d, accent: Color, carry: bool, wing:int) -> void:
	draw_rect(Rect2(0,960,720,78),INK)
	draw_rect(Rect2(0,960,720,2),accent)
	draw_line(Vector2(0,1000),Vector2(720,1000),Color(FAINT,0.20),1)
	var speaking: bool = d.boss and d.stage.has("talk") and d.tick<300 and (d.index==0 or d.stage.encounters[d.index-1].kind!="boss")
	if speaking and LATE_DANGER_TINTS.has(d.stage.boss):
		# Two fixed reading lines, outside play. No new pause or reveal delay.
		var exchange: Array = d.stage.talk[d.spec.kind]
		text(d.stage[d.spec.kind+"_name"],18,988,17,accent)
		text("巫女",18,1024,17,Color("93faff"))
		text(exchange[0],124,988,20,PAPER)
		text(exchange[1],124,1024,20,PAPER)
		draw_line(Vector2(427,974),Vector2(427,1026),Color(FAINT,0.40),1.0)
		text("命 %d    灵 %d    火力 %d" % [b.lives,b.bombs,b.rank],448,988,20,PAPER)
		text("擦弹 %04d" % b.field.grazes,448,1024,16,FAINT)
		text("%09d" % b.score,563,1024,22,accent)
	else:
		var next: int = [3,8,16,16][b.rank]
		var level: String = "满阶" if b.rank==3 else "%d/%d"%[b.power,next]
		text("火力 %d   %s"%[b.rank,level],15,988,18,Color("98f7ff"))
		text("残机 %d"%b.lives,156,988,18,PAPER)
		text("◆" if b.life_parts else "◇",222,988,17,Color("ff9bc5"))
		text("灵击 %d"%b.bombs,261,988,18,PAPER)
		text("◆" if b.bomb_parts else "◇",327,988,17,Color("9df6b5"))
		text("擦弹 %04d"%b.field.grazes,373,988,16,FAINT)
		text("%09d"%b.score,551,989,22,accent)
		if speaking:
			var pair: Array = d.stage.talk[d.spec.kind]
			var line := "%s「%s」　巫女「%s」" % [d.stage[d.spec.kind+"_name"],pair[0],pair[1]]
			center(line,1027,17,PAPER)
		else:
			if b.reward_ticks>0: text(b.reward_text,16,1027,19,GOLD)
			else: text(["追踪御札","追踪 · 伴羽","双列 · 飞花","三列 · 星翼"][b.rank],16,1027,17,Color("98f7ff"))
			if carry:
				text("当心上波双翼　留意下方" if wing==2 else "上波余弹　留意身边",198,1027,18,Color("93faff"))
			else:
				text("命片、灵片集满两枚补给",198,1027,16,FAINT)
			text("低速吸取    上方回收",518,1027,16,FAINT)
	draw_rect(Rect2(0,0,720,43), Color(0.02,0.04,0.09,0.86))
	text("%02d  %s" % [game.stage+1,d.stage.title],14,29,18,accent)
	var name: String = d.spec.name
	if d.boss: name = String(d.stage[d.spec.kind+"_name"]) + "  ·  " + name
	text(name,155,29,17)
	if carry: text(carry_text(wing),382,28,16,Color("93faff"))
	text(d.attack.get("cue",CUES[d.attack.pattern]),469,28,16,accent)
	text("%02d / %02d" % [d.index+1,d.stage.encounters.size()],630,28,16,FAINT)
	if d.boss and d.units.size():
		var hp_ratio := clampf(d.units[0].hp/float(d.spec.hp),0.0,1.0)
		var time_ratio := clampf(float(maxi(0,int(d.spec.duration)-d.tick))/float(d.spec.duration),0.0,1.0)
		draw_rect(Rect2(0,42,720.0*hp_ratio,5),accent)
		draw_rect(Rect2(552,48,132,3),Color(FAINT,0.28))
		draw_rect(Rect2(552,48,132.0*time_ratio,3),accent)
		text("%02d" % ceili(maxi(0,int(d.spec.duration)-d.tick)/60.0),663,82,21)
	if d.resident!=null: center("换 符   /   "+String(d.stage.encounters[d.index+1].name),79,18,GOLD)
	if game.watching: text("回 放",22,83,18,GOLD)

func _backdrop(b, theme: Array) -> void:
	var prefix := "backgrounds/stage_%02d/" % (game.stage+1)
	var grade: Color = theme[0]
	var motion: Vector2 = theme[2] * sin(b.ticks/152.0)
	image(prefix+"far",Vector2(360,480),Vector2(720,960),grade)
	grade.a = theme[1]
	image(prefix+"mid",Vector2(360,480)+motion,Vector2(772,1016),grade)
	if b.director.boss:
		grade.a = 0.28
		image(prefix+"spell",Vector2(360,480)-motion,Vector2(772,1016),grade)
	var wash: Color = theme[3]
	wash.a = 0.036
	draw_rect(Rect2(0,0,720,960),wash)

func _charge(unit, boss: bool, accent: Color) -> void:
	# The two brackets close on the emitter over the actual warning window.
	# No free-floating warning dots that might read as live projectiles.
	var remaining: float = float(unit.warning) / game.battle.director.WARN
	var radius := (51.0 if boss else 30.0) + 16.0*remaining
	for angle in [0.0,PI]:
		var arc := 0.40 + (1.0-remaining)*0.86
		draw_arc(unit.pos,radius,angle-arc,angle+arc,22,INK,5,true)
		var signal_color := accent.lerp(PAPER,1.0-remaining)
		if boss and game.battle.director.spec.pattern=="echo":
			signal_color = Color("ffc876").lerp(PAPER,1.0-remaining)
		draw_arc(unit.pos,radius,angle-arc,angle+arc,22,signal_color,2.5,true)

func _echo(bullet, speed: float) -> void:
	# Both rings contain layer-zero orbs. Separate the slower follow-up from
	# the slow leads by speed. Keep the original full-size footprint underneath.
	var delayed: bool = bullet.velocity.length_squared() < speed*speed*0.72*0.72
	var key: String = BULLET_PATH + ("slow_orb" if bullet.layer==0 else "astral_star")
	var diameter: float = SIZE[bullet.layer]
	var size := Vector2.ONE*diameter
	var accent := Color(0.46,1.86,1.08) if delayed else Color(1.90,1.24,0.48)
	if bullet.layer==1: accent = Color(1.9,0.92,1.0)
	if bullet.layer==2: accent = Color(2.1,1.9,0.62)
	# No cropping or fading. A dark full sprite and inset copy of the
	# same art keep adjacent luminous edges from merging into a white disk.
	image(key,bullet.pos,size,Color(0.43,0.48,0.59))
	image(key,bullet.pos,size*0.79,accent)

func _projectile(bullet, incoming:float=0.0) -> void:
	var shape: String = SHAPES[bullet.type]
	if bullet.type == "echo" and bullet.layer > 0: shape = "astral_star"
	var diameter: float = SIZE[bullet.layer]
	if shape in ["fast_shard","ember_needle","mirror_drop"]: diameter += 3
	var brightness: Color = GAIN[bullet.layer]
	if bullet.type=="bloom": brightness=Color(1.75,1.62,1.85)
	if bullet.type=="tip": brightness=Color(1.75,1.85,1.08)
	var stage_key: String = game.battle.director.stage.boss
	if LATE_DANGER_TINTS.has(stage_key) and LATE_DANGER_TINTS[stage_key].has(shape):
		brightness = LATE_DANGER_TINTS[stage_key][shape][bullet.layer]
	# Keep the same size, texture and draw order. Lift only approaching old shots.
	if incoming>0.0:brightness*=Color.WHITE.lerp(Color(1.32,1.48,1.36),incoming)
	if bullet.type == "bud" and bullet.age >= 30 and bullet.age <= 52:
		brightness = brightness.lerp(Color(2.9,2.35,1.2),smoothstep(30,52,bullet.age))
	if bullet.type=="chime":
		var release:=90 if bullet.side>0 else 126
		brightness*=Color.WHITE.lerp(Color(2.6,2.2,1.45),smoothstep(release-26,release,bullet.age)*(1.0-smoothstep(release,release+18,bullet.age)))
	if bullet.type=="lotus" and bullet.age>=28 and bullet.age<72:
		brightness*=Color(1.65,1.6,1.1)
		draw_set_transform(bullet.pos,lerp_angle(bullet.velocity.angle(),PI/2+bullet.side*0.28,smoothstep(28,49,bullet.age))+PI/2)
		image(BULLET_PATH+shape,Vector2.ZERO,Vector2.ONE*diameter,brightness)
		draw_set_transform(Vector2.ZERO)
		return
	if bullet.type=="drum" and bullet.age<=42:brightness*=Color.WHITE.lerp(Color(2.25,1.96,1.21),smoothstep(15,42,bullet.age))
	if bullet.type=="gust": brightness*=Color(0.98,1.8,2.3) if bullet.side<0 else Color(1.95,1.35,0.94)
	if bullet.type=="curl" and bullet.age<76: brightness*=Color(1.0,1.0+0.5*sin(PI*bullet.age/76.0),1.15)
	if bullet.type == "petal": brightness *= Color(1.34,1.32,0.90)
	if shape in ["fast_shard","ember_needle","mirror_drop","moon_wisp","storm_arc"]:
		draw_set_transform(bullet.pos,bullet.velocity.angle()+PI/2)
		image(BULLET_PATH+shape,Vector2.ZERO,Vector2.ONE*diameter,brightness)
		draw_set_transform(Vector2.ZERO)
	else:
		image(BULLET_PATH+shape,bullet.pos,Vector2.ONE*diameter,brightness)

func _bomb(b) -> void:
	# Only shipped miko plates, behind actors and the player's core.
	var age: int = 100-b.bomb_ticks
	var tag := "start"
	var progress := smoothstep(0,16,age)
	var size := lerpf(90,290,progress)
	var opacity := 0.25+0.40*progress
	if age>=16 and age<74:
		tag = "sustain"
		size = 285+285*smoothstep(16,35,age)
		opacity = lerpf(0.62,0.32,smoothstep(26,74,age))
	elif age>=74:
		tag = "finish"
		size = 570+140*smoothstep(74,100,age)
		opacity = 0.35*(1.0-smoothstep(74,100,age))
	draw_set_transform(b.player,0.009*age)
	image("effects/bombs/miko_"+tag+"_plate",Vector2.ZERO,Vector2.ONE*size,Color(1,1,1,opacity))
	draw_set_transform(Vector2.ZERO)

func _actor(unit, d, accent: Color) -> void:
	var pose: String = unit.pose
	var side := 126.0 if d.boss else 71.0
	var lean := 0.0
	var tone := Color.WHITE
	match pose:
		"herald","relay":
			var side_sign := -1 if unit.anchor.x<360 else 1
			lean = side_sign*0.32*(unit.warning/24.0 if unit.warning else sin(d.tick*0.05))
			if unit.warning: tone=Color(1.6,1.3,1.14)
		"porter":
			lean = 0.12*sin(d.tick*0.033) if not unit.warning else 0.0
			tone = Color(1.45,1.16,0.84)
		"diver":
			lean = 0.24*sin((d.tick-54)*0.0432)
			tone = Color(1.08,1.27,1.48)
		"skater":
			lean = clampf((unit.pos.x-unit.anchor.x)*0.003,-0.25,0.25)
			tone = Color(1.22,1.44,1.15)
		"sentinel":
			side = 82.0
			tone = Color(1.36,1.04,1.48)
	if d.resident!=null: tone = Color(1.3,1.18,0.95)
	if unit.flash: tone = tone.lerp(Color(1.8,1.8,1.8),0.65)
	draw_set_transform(unit.pos,lean)
	image(unit.texture,Vector2.ZERO,Vector2.ONE*side,tone)
	draw_set_transform(Vector2.ZERO)
	if unit.warning: _charge(unit,d.boss,accent)
	if d.attack.has("finale") and (unit.warning or d.answer_at>d.tick) and unit!=d.resident:
		var replying:bool=d.answer_at>d.tick
		var v:int=d.volley-int(replying)
		var arc_size:float=8.0+(float(d.answer_at-d.tick) if replying else unit.warning*0.36)
		for arm in int(d.attack.weave[2]):
			var port:=Finale.port(unit.pos,d.attack.weave,arm,v)
			var angle:float=unit.pos.angle_to_point(port)
			draw_arc(port,arc_size,angle-1.04,angle+1.04,12,INK,4.0,true)
			draw_arc(port,arc_size,angle-1.04,angle+1.04,12,accent.lerp(PAPER,0.5),1.8,true)

func _focus_ring(pos: Vector2) -> void:
	draw_arc(pos,19,0,TAU,48,INK,3,true)
	draw_arc(pos,19,0,TAU,48,Color("93faff"),1.5,true)

func _field() -> void:
	var b = game.battle
	var d = b.director
	var theme: Array = THEMES[d.stage.boss]
	var accent: Color = theme[3]
	_backdrop(b,theme)
	for item in b.drops:
		var style:=PrizeStyle.style(item.kind,item.age,item.recall)
		draw_set_transform(item.pos,style.turn)
		image("items/item_"+item.kind,Vector2.ZERO,style.scale,style.light)
		draw_set_transform(Vector2.ZERO)
	if b.bomb_ticks>0: _bomb(b)
	for s in b.shots:
		draw_set_transform(s.pos,s.velocity.angle()+PI/2)
		var card: bool = s.skin=="homing_charm" or s.skin=="focus_lance"
		image("effects/bullets/player_bullet_"+s.skin,Vector2.ZERO,Vector2(18,31) if card else Vector2(19,23),Color(0.68,1.22,1.40,0.78 if card else 0.65))
		draw_set_transform(Vector2.ZERO)
	if d.resident!=null: _actor(d.resident,d,accent)
	for unit in d.units: _actor(unit,d,accent)
	var tint := Color(1,1,1,0.50) if b.invincible and b.ticks%12<6 else Color.WHITE
	image("characters/protagonists/miko_sprite_sheet",b.player,Vector2(79,79),tint)
	var approach: bool = (game.stage == 0 or d.spec.has("weave") or d.spec.has("music")) and not game.legacy
	# Warn during the 32-tick handoff, even before the next wave enters.
	var carry:bool = approach and not d.boss and d.units.is_empty() and d.first_clear>=0 and not b.field.active.is_empty()
	var exiting:bool=carry
	carry=false
	var wing:=0
	var first_id:int=int(d.stage.id)*10000+d.index*100
	if approach and b.focus:
		_focus_ring(b.player)
	for bullet in b.field.active:
		# Split children inherit origin_id, even if their own age is short.
		var incoming:=carry_gain(bullet,first_id,exiting,b.player) if approach else 0.0
		if incoming>=0.20:
			carry=true
			if bullet.type=="wing":wing=2
			elif wing==0:wing=3 if bullet.type=="pleat" else (4 if bullet.type=="arch" else 1)
		if bullet.type=="echo" and d.boss and d.spec.pattern=="echo":
			_echo(bullet,d.spec.speed)
		else:
			_projectile(bullet,incoming)
	if b.focus and not approach:
		_focus_ring(b.player)
	# The white disk is the actual 3px core, the dark rim is only contrast.
	draw_circle(b.player,6,Color("092333"))
	draw_arc(b.player,6,0,TAU,32,Color("75faff"),1.4,true)
	draw_circle(b.player,b.field.CORE,Color.WHITE)
	if game.legacy and d.boss and d.tick<112 and d.stage.encounters[d.index-1].kind != "boss":
		center(d.stage.line if d.tick < 55 else d.stage.answer,79,19,accent)
	_hud(b,d,accent,carry,wing)

func _draw() -> void:
	if game == null: return
	draw_rect(Rect2(0,0,720,1038),INK)
	if game.state in ["title","exit"]:
		_title()
		return
	if game.state == "ending":
		image("endings/miko_ending",Vector2(360,438),Vector2(720,876))
		draw_rect(Rect2(0,700,720,338),Color(0.03,0.05,0.1,0.94))
		draw_line(Vector2(40,724),Vector2(680,724),GOLD,1.5)
		text("夜 祭 异 变 录",50,748,15,FAINT)
		text(ending.title,50,786,42,GOLD,true)
		for i in range(0,ending.body.length(),25):
			text(ending.body.substr(i,25),50,847+floori(i/25.0)*39,22)
		text("Z / 确认    查看战绩",486,998,18,FAINT)
		return
	if game.state in ["lost","results","diverged"]:
		_report()
		return
	_field()
	if game.state=="pause": _pause()
	if game.state=="clear": _curtain()
