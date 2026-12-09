extends Node2D
# Bloques - menú, 3 mundos x 20 niveles, power-ups y guardado. Godot 4.x
# Uso: nodo raíz Node2D con este script. Ajusta en "empezar()" la dificultad.

const SAVE := "user://save.cfg"
const C := HORIZONTAL_ALIGNMENT_CENTER
const VACIO := -1
const COLORES := [Color("e63946"), Color("2a9d8f"), Color("f4a261"), Color("457b9d"), Color("9b5de5"), Color("ffd166"), Color("ff70a6")]
const MUNDOS := ["Bosque", "Desierto", "Galaxia"]
const FONDOS := [Color("1b4332"), Color("6f4e37"), Color("10002b")]
const PU := ["color", "bomba", "mezcla", "hielo"]
const DIF := ["Fácil", "Normal", "Difícil", "Experto", "Extremo"]
const DIF_COL := [Color("80ed99"), Color("ffd166"), Color("f77f00"), Color("e63946"), Color("9d4edd")]
const PU_TXT := {"color": "Color", "bomba": "Bomba", "mezcla": "Mezcla", "hielo": "Hielo"}

var pantalla := "menu"
var btns := []
var mundo := 0
var nivel := 0            # 0..19, -1 = modo libre
var max_nivel := 0
var estrellas := []
var inv := {"color": 1, "bomba": 1, "mezcla": 1, "hielo": 1}
var chispas := []
var caja := StyleBoxFlat.new()
var t_anim := 0.0
var dif_actual := 1
var est_ult := 0
var vis := []
var pops := []
var textos := []
var sacudida := 0.0
var fade := 1.0
var punt_vis := 0.0
var tuto_txt := ""
var rec_libre := 0
var tablero := []
var filas := 8
var cols := 8
var tipos := 3
var objetivo := 0
var tiempo := 0.0
var tiempo_total := 1.0
var congelado := 0.0
var puntos := 0
var modo_pu := ""
var resultado := ""
var recompensa := ""
var tam := 40.0
var origen := Vector2.ZERO


func _ready() -> void:
	cargar()
	get_viewport().size_changed.connect(construir)
	ir("menu")


# ---------- GUARDADO ----------
func guardar() -> void:
	var c := ConfigFile.new()
	c.set_value("j", "max", max_nivel)
	c.set_value("j", "est", estrellas)
	c.set_value("j", "inv", inv)
	c.set_value("j", "rec", rec_libre)
	c.save(SAVE)


func cargar() -> void:
	estrellas.resize(60)
	estrellas.fill(0)
	var c := ConfigFile.new()
	if c.load(SAVE) == OK:
		max_nivel = c.get_value("j", "max", 0)
		estrellas = c.get_value("j", "est", estrellas)
		inv = c.get_value("j", "inv", inv)
		for k in PU:
			if not inv.has(k):
				inv[k] = 1
		rec_libre = c.get_value("j", "rec", 0)


func borrar() -> void:
	max_nivel = 0
	rec_libre = 0
	inv = {"color": 1, "bomba": 1, "mezcla": 1, "hielo": 1}
	estrellas.fill(0)
	guardar()
	ir("menu")


# ---------- PANTALLAS Y BOTONES ----------
func ir(p: String) -> void:
	pantalla = p
	fade = 1.0
	construir()


func ir_mundo(m: int) -> void:
	mundo = m
	ir("niveles")


func btn(r: Rect2, t: String, fn: Callable, act := true, sel := false, dif := 0, est := 0) -> void:
	btns.append([r, t, fn, act, sel, dif, est])


func construir() -> void:
	btns.clear()
	var v := get_viewport_rect().size
	var w := v.x * 0.7
	var x := (v.x - w) / 2.0
	var y := v.y * 0.35
	match pantalla:
		"menu":
			btn(Rect2(x, y, w, 90), "Jugar", ir.bind("mundos"))
			btn(Rect2(x, y + 110, w, 90), "Modo libre", empezar.bind(0, -1))
			btn(Rect2(x, y + 220, w, 90), "Borrar progreso", borrar)
			btn(Rect2(x, y + 330, w, 90), "Salir", get_tree().quit)
		"mundos":
			btn(Rect2(20, 20, 150, 60), "< Atrás", ir.bind("menu"))
			for m in 3:
				btn(Rect2(x, 250 + m * 140, w, 110), "Mundo %d: %s" % [m + 1, MUNDOS[m]], ir_mundo.bind(m), max_nivel >= m * 20)
		"niveles":
			btn(Rect2(20, 20, 150, 60), "< Atrás", ir.bind("mundos"))
			var s := minf(v.x * 0.17, 130.0)
			var gx := (v.x - s * 5 - 4 * 12) / 2.0
			for l in 20:
				var i := mundo * 20 + l
				var t := str(l + 1) + "\n" if false else str(l + 1) + " " + "*".repeat(estrellas[i])
				btn(Rect2(gx + (l % 5) * (s + 12), 220 + (l / 5) * (s + 12), s, s), str(l + 1), empezar.bind(mundo, l), i <= max_nivel, false, params(i).dif, estrellas[i])
		"juego":
			tam = minf(v.x / cols, (v.y - 340.0) / filas)
			origen = Vector2((v.x - tam * cols) / 2.0, 150)
			var libre := resultado == ""
			btn(Rect2(v.x - 170, 20, 150, 60), "Menú", ir.bind("niveles" if nivel >= 0 else "menu"), libre)
			var bw := v.x / 4.0 - 10
			for k in 4:
				var p: String = PU[k]
				btn(Rect2(5 + k * (bw + 10), v.y - 150, bw, 110), "%s\nx%d" % [PU_TXT[p], inv[p]] if false else "%s x%d" % [PU_TXT[p], inv[p]], usar_pu.bind(p), libre and inv[p] > 0, modo_pu == p)
			if resultado != "":
				var oy := v.y * 0.55
				if resultado == "gana" and nivel >= 0 and mundo * 20 + nivel < 59:
					btn(Rect2(x, oy, w, 80), "Siguiente", siguiente)
					oy += 100
				btn(Rect2(x, oy, w, 80), "Reintentar", empezar.bind(mundo, nivel))
				btn(Rect2(x, oy + 100, w, 80), "Menú", ir.bind("niveles" if nivel >= 0 else "menu"))
	queue_redraw()


func siguiente() -> void:
	var i := mundo * 20 + nivel + 1
	empezar(i / 20, i % 20)


func usar_pu(k: String) -> void:
	if inv[k] <= 0 or resultado != "":
		return
	if k == "hielo":
		inv[k] -= 1
		congelado = 8.0
		guardar()
	elif k == "mezcla":
		inv[k] -= 1
		mezclar()
		guardar()
	else:
		modo_pu = "" if modo_pu == k else k
	construir()


# ---------- PARTIDA ----------
func empezar(m: int, l: int) -> void:
	mundo = m
	nivel = l
	puntos = 0
	resultado = ""
	recompensa = ""
	modo_pu = ""
	congelado = 0.0
	tuto_txt = ""
	punt_vis = 0.0
	pops.clear()
	textos.clear()
	var rng := RandomNumberGenerator.new()
	if l < 0:
		filas = 10; cols = 8; tipos = 4; objetivo = 0; tiempo = -1.0; dif_actual = 2
		rng.randomize()
	else:
		var i := m * 20 + l
		var p := params(i)
		tipos = p.tipos; filas = p.filas; cols = p.cols; objetivo = p.objetivo; tiempo = p.tiempo; dif_actual = p.dif; tuto_txt = p.tuto
		rng.seed = i * 7919 + 1
	tiempo_total = tiempo
	tablero.clear()
	for f in filas:
		var fila := []
		for c in cols:
			fila.append(rng.randi() % tipos)
		tablero.append(fila)
	vis.clear()
	for f in filas:
		var vf := []
		for c in cols:
			vf.append(Vector2(c, f - filas - 2 - c * 0.35))
		vis.append(vf)
	fade = 1.0
	pantalla = "juego"
	construir()


func _process(delta: float) -> void:
	t_anim += delta
	fade = maxf(0.0, fade - delta * 3.0)
	sacudida = maxf(0.0, sacudida - delta * 40.0)
	position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * sacudida
	punt_vis = lerpf(punt_vis, float(puntos), minf(1.0, 8.0 * delta))
	for c in chispas:
		c[0] += c[1] * delta
		c[1] = c[1] + Vector2(0, 900.0 * delta)
		c[2] -= delta
	chispas = chispas.filter(func(c): return c[2] > 0.0)
	for q in pops:
		q[2] -= delta
	pops = pops.filter(func(q): return q[2] > 0.0)
	for q in textos:
		q[0] = q[0] + Vector2(0, -70.0 * delta)
		q[2] -= delta
	textos = textos.filter(func(q): return q[2] > 0.0)
	if pantalla == "juego":
		for f in filas:
			for c in cols:
				var d: Vector2 = Vector2(c, f) - vis[f][c]
				if d.length() > 0.001:
					vis[f][c] = vis[f][c].move_toward(Vector2(c, f), maxf(d.length() * 9.0, 5.0) * delta)
		if resultado == "" and tiempo >= 0.0:
			if congelado > 0.0:
				congelado -= delta
			else:
				tiempo -= delta
				if tiempo <= 0.0:
					tiempo = 0.0
					terminar("pierde")
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	for b in btns:
		if b[3] and b[0].has_point(e.position):
			b[2].call()
			return
	if pantalla == "juego" and resultado == "":
		var c := int(floor((e.position.x - origen.x) / tam))
		var f := int(floor((e.position.y - origen.y) / tam))
		if f >= 0 and f < filas and c >= 0 and c < cols:
			pulsar(f, c)


func pulsar(f: int, c: int) -> void:
	if tablero[f][c] == VACIO:
		return
	var antes := tablero.duplicate(true)
	var p0 := puntos
	match modo_pu:
		"color":
			var t: int = tablero[f][c]
			var n := 0
			for y in filas:
				for x in cols:
					if tablero[y][x] == t:
						tablero[y][x] = VACIO
						n += 1
			puntos += n * 3
			gastar()
		"bomba":
			for y in range(maxi(f - 1, 0), mini(f + 2, filas)):
				for x in range(maxi(c - 1, 0), mini(c + 2, cols)):
					if tablero[y][x] != VACIO:
						tablero[y][x] = VACIO
						puntos += 4
			gastar()
		_:
			var g := buscar_grupo(f, c)
			if g.size() < 2:
				return
			for p in g:
				tablero[p.y][p.x] = VACIO
			puntos += g.size() * g.size()
	soltar_chispas(antes, puntos - p0)
	gravedad()
	compactar()
	if tablero_vacio():
		puntos += 500
	if objetivo > 0 and puntos >= objetivo:
		terminar("gana")
	elif not hay_mov() and inv.mezcla <= 0:
		terminar("pierde" if objetivo > 0 else "fin")
	else:
		construir()


func gastar() -> void:
	inv[modo_pu] -= 1
	modo_pu = ""
	guardar()


func terminar(r: String) -> void:
	resultado = r
	if r == "gana":
		var i := mundo * 20 + nivel
		var s := 3 if tiempo < 0.0 else 1 + int(tiempo >= tiempo_total * 0.25) + int(tiempo >= tiempo_total * 0.5)
		est_ult = s
		for _n in 70:
			chispas.append([get_viewport_rect().size * Vector2(0.5, 0.45), Vector2(randf_range(-550, 550), randf_range(-1000, -300)), randf_range(1.0, 2.0), COLORES[randi() % 7]])
		if estrellas[i] == 0 and nivel % 5 == 4:       # cada 5 niveles: premio
			recompensa = PU[(i / 5) % 4]
			inv[recompensa] += 1
		estrellas[i] = maxi(estrellas[i], s)
		max_nivel = mini(maxi(max_nivel, i + 1), 59)
	elif nivel < 0:
		rec_libre = maxi(rec_libre, puntos)
	guardar()
	construir()


# ---------- LÓGICA DEL TABLERO ----------
func buscar_grupo(f: int, c: int) -> Array:
	var tipo: int = tablero[f][c]
	var ini := Vector2i(c, f)
	var visto := {ini: true}
	var pila := [ini]
	var grupo := []
	while not pila.is_empty():
		var p: Vector2i = pila.pop_back()
		grupo.append(p)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if n.x < 0 or n.x >= cols or n.y < 0 or n.y >= filas or visto.has(n):
				continue
			if tablero[n.y][n.x] != tipo:
				continue
			visto[n] = true
			pila.append(n)
	return grupo


func gravedad() -> void:
	for c in cols:
		var piezas := []
		var vs := []
		for f in range(filas - 1, -1, -1):
			if tablero[f][c] != VACIO:
				piezas.append(tablero[f][c])
				vs.append(vis[f][c])
		for i in filas:
			var f := filas - 1 - i
			tablero[f][c] = piezas[i] if i < piezas.size() else VACIO
			vis[f][c] = vs[i] if i < vs.size() else Vector2(c, f)


func compactar() -> void:
	var llenas := []
	var vlle := []
	for c in cols:
		var col := []
		var vc := []
		var vacia := true
		for f in filas:
			col.append(tablero[f][c])
			vc.append(vis[f][c])
			if tablero[f][c] != VACIO:
				vacia = false
		if not vacia:
			llenas.append(col)
			vlle.append(vc)
	for c in cols:
		for f in filas:
			tablero[f][c] = llenas[c][f] if c < llenas.size() else VACIO
			vis[f][c] = vlle[c][f] if c < llenas.size() else Vector2(c, f)


func tablero_vacio() -> bool:
	for fila in tablero:
		for t in fila:
			if t != VACIO:
				return false
	return true


func hay_mov() -> bool:
	for f in filas:
		for c in cols:
			var t: int = tablero[f][c]
			if t == VACIO:
				continue
			if c + 1 < cols and tablero[f][c + 1] == t:
				return true
			if f + 1 < filas and tablero[f + 1][c] == t:
				return true
	return false


# ---------- EXTRAS ----------
func params(i: int) -> Dictionary:
	if i < 3:   # 3 niveles de tutorial
		var tut := [
			{"tipos": 2, "filas": 5, "cols": 5, "objetivo": 40, "tiempo": -1.0, "dif": 1, "tuto": "Toca grupos de 2 o más piezas iguales. ¡Cuanto más grandes, más puntos!"},
			{"tipos": 3, "filas": 6, "cols": 6, "objetivo": 70, "tiempo": -1.0, "dif": 1, "tuto": "Puntos = piezas². Intenta crear grupos grandes antes de romperlos."},
			{"tipos": 3, "filas": 6, "cols": 7, "objetivo": 100, "tiempo": 100.0, "dif": 1, "tuto": "¡Ahora hay tiempo! Usa los power-ups tocando su botón."}]
		return tut[i]
	var j := i - 3
	var d := {"tipos": clampi(3 + j / 7, 3, 7), "filas": clampi(6 + j / 5, 6, 12), "cols": clampi(6 + j / 6, 6, 11), "tuto": ""}
	var celdas: int = d.filas * d.cols
	d.objetivo = int(celdas * (0.9 + j * 0.05))
	d.tiempo = maxf(30.0, 105.0 - j * 1.5)
	var pts: float = d.tipos * 2.0 + celdas / 20.0 + d.objetivo / float(celdas) * 2.0 + (105.0 - d.tiempo) / 15.0
	d.dif = clampi(int((pts - 8.0) / 5.0) + 1, 1, 5)
	return d


func mezclar() -> void:
	var vals := []
	for fila in tablero:
		for t in fila:
			if t != VACIO:
				vals.append(t)
	for _n in 30:
		vals.shuffle()
		var k := 0
		for f in filas:
			for c in cols:
				if tablero[f][c] != VACIO:
					tablero[f][c] = vals[k]
					k += 1
		if hay_mov():
			break


func soltar_chispas(antes: Array, ganado: int) -> void:
	var suma := Vector2.ZERO
	var n := 0
	for f in filas:
		for c in cols:
			if antes[f][c] != VACIO and tablero[f][c] == VACIO:
				var ctr: Vector2 = origen + (vis[f][c] + Vector2(0.5, 0.5)) * tam
				suma += ctr
				n += 1
				pops.append([ctr, COLORES[antes[f][c]], 0.28])
				for _n in 5:
					chispas.append([ctr, Vector2(randf_range(-260, 260), randf_range(-420, -80)), randf_range(0.4, 0.8), COLORES[antes[f][c]]])
	if n > 0:
		textos.append([suma / n, "+%d" % ganado, 1.0])
		if n >= 8:
			sacudida = minf(14.0, n * 0.9)


# ---------- DIBUJO ----------
func txt(s: String, pos: Vector2, size := 28, col := Color.WHITE, ancho := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	draw_string(f, pos + Vector2(2, 3), s, al, ancho, size, Color(0, 0, 0, 0.45))
	draw_string(f, pos, s, al, ancho, size, col)


func panel(r: Rect2, col: Color, radio := 16, grosor := 0) -> void:
	caja.bg_color = col
	caja.border_color = col.darkened(0.4)
	caja.set_border_width_all(0)
	caja.border_width_bottom = grosor
	caja.set_corner_radius_all(radio)
	draw_style_box(caja, r)


func estrella(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2 + k * PI / 5
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


func fondo(v: Vector2) -> void:
	var a: Color = FONDOS[mundo] if pantalla != "menu" else Color("1d1d2b")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(v.x, 0), v, Vector2(0, v.y)]),
		PackedColorArray([a.lightened(0.25), a.lightened(0.25), a.darkened(0.45), a.darkened(0.45)]))
	for k in 28:
		var py := v.y + 40.0 - fposmod(t_anim * (12.0 + (k % 5) * 6.0) + k * 97.0, v.y + 80.0)
		draw_circle(Vector2(fmod(k * 137.5, v.x) + sin(t_anim + k) * 18.0, py), 6.0 + (k % 4) * 8.0, Color(COLORES[k % 7], 0.10))


func _draw() -> void:
	var v := get_viewport_rect().size
	fondo(v)
	var inv_txt := "Power-ups: Color %d | Bomba %d | Mezcla %d | Hielo %d" % [inv.color, inv.bomba, inv.mezcla, inv.hielo]
	match pantalla:
		"menu":
			txt("BLOQUES", Vector2(0, v.y * 0.2 + sin(t_anim * 2.0) * 8.0), 84, Color("ffd166"), v.x, C)
			txt("Récord modo libre: %d" % rec_libre, Vector2(0, v.y * 0.27), 28, Color.LIGHT_GRAY, v.x, C)
			for k in 7:
				var pos := Vector2(v.x * (0.12 + k * 0.126), v.y * 0.31 + sin(t_anim * 2.0 + k) * 14.0)
				panel(Rect2(pos - Vector2(22, 22), Vector2(44, 44)), COLORES[k], 12, 5)
		"mundos":
			txt("Elige mundo", Vector2(0, 150), 48, Color.WHITE, v.x, C)
			txt(inv_txt, Vector2(0, v.y - 60), 22, Color.LIGHT_GRAY, v.x, C)
		"niveles":
			txt("Mundo %d: %s" % [mundo + 1, MUNDOS[mundo]], Vector2(0, 150), 44, Color.WHITE, v.x, C)
			txt(inv_txt, Vector2(0, v.y - 60), 22, Color.LIGHT_GRAY, v.x, C)
		"juego":
			var titulo := "Modo libre" if nivel < 0 else "Mundo %d - Nivel %d" % [mundo + 1, nivel + 1]
			txt(titulo, Vector2(20, 50), 26)
			txt("Tutorial" if tuto_txt != "" else DIF[dif_actual - 1], Vector2(20, 76), 20, DIF_COL[dif_actual - 1])
			txt("Puntos: %d%s" % [int(round(punt_vis)), "" if objetivo == 0 else " / %d" % objetivo], Vector2(20, 104), 28)
			var bw := v.x - 40.0
			if objetivo > 0:
				panel(Rect2(20, 112, bw, 10), Color(0, 0, 0, 0.4), 5)
				panel(Rect2(20, 112, maxf(10.0, bw * minf(1.0, puntos / float(objetivo))), 10), Color("ffd166"), 5)
			if tiempo >= 0.0:
				var fr := tiempo / tiempo_total
				var tc := Color("8ecae6") if congelado > 0.0 else (Color("e63946") if fr < 0.25 else Color("80ed99"))
				txt("%ds%s" % [ceili(tiempo), " HIELO" if congelado > 0.0 else ""], Vector2(v.x - 320, 104), 28, tc, 300.0, HORIZONTAL_ALIGNMENT_RIGHT)
				panel(Rect2(20, 128, bw, 10), Color(0, 0, 0, 0.4), 5)
				panel(Rect2(20, 128, maxf(10.0, bw * fr), 10), tc, 5)
			panel(Rect2(origen - Vector2(8, 8), Vector2(tam * cols + 16, tam * filas + 16)), Color(0, 0, 0, 0.35), 22)
			for f in filas:
				for c in cols:
					var t: int = tablero[f][c]
					if t == VACIO:
						continue
					var r := Rect2(origen + vis[f][c] * tam, Vector2(tam, tam)).grow(-tam * 0.05)
					panel(Rect2(r.position + Vector2(0, tam * 0.07), r.size), Color(0, 0, 0, 0.3), int(tam * 0.28))
					panel(r, COLORES[t], int(tam * 0.28), int(tam * 0.09))
					panel(Rect2(r.position + r.size * Vector2(0.08, 0.06), r.size * Vector2(0.84, 0.42)), Color(1, 1, 1, 0.2), int(tam * 0.22))
					draw_circle(r.position + r.size * Vector2(0.3, 0.27), tam * 0.07, Color(1, 1, 1, 0.65))
					draw_circle(r.position + r.size * Vector2(0.72, 0.8), tam * 0.04, Color(1, 1, 1, 0.25))
			for c in chispas:
				draw_circle(c[0], 3.0 + c[2] * 6.0, Color(c[3], clampf(c[2] * 1.5, 0.0, 1.0)))
			for q in pops:
				var k: float = q[2] / 0.28
				var sz := tam * (1.0 + (1.0 - k) * 0.5)
				panel(Rect2(q[0] - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), Color(q[1], k * 0.8), int(sz * 0.28))
			for q in textos:
				txt(q[1], q[0] + Vector2(-100, 0), 36, Color(1, 0.92, 0.4, clampf(q[2] * 2.0, 0.0, 1.0)), 200.0, C)
			if tuto_txt != "" and resultado == "":
				draw_multiline_string(ThemeDB.fallback_font, Vector2(30, v.y - 215), tuto_txt, C, v.x - 60, 24, 3, Color("ffd166"))
			if modo_pu != "":
				txt("Toca una pieza: " + PU_TXT[modo_pu], Vector2(0, v.y - 175), 24, Color("ffd166"), v.x, C)
			elif not hay_mov() and resultado == "":
				txt("¡Sin movimientos! Usa Mezcla", Vector2(0, v.y - 175), 24, Color("ff70a6"), v.x, C)
			if resultado != "":
				draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.6))
				panel(Rect2(40, v.y * 0.2, v.x - 80, v.y * 0.6), Color(0.07, 0.07, 0.16, 0.95), 28, 6)
				var t1 := "¡NIVEL SUPERADO!" if resultado == "gana" else ("FIN DE PARTIDA" if resultado == "fin" else "NIVEL FALLIDO")
				txt(t1, Vector2(0, v.y * 0.3), 48, Color.WHITE, v.x, C)
				txt("Puntuación: %d" % puntos, Vector2(0, v.y * 0.3 + 60), 30, Color.WHITE, v.x, C)
				if recompensa != "":
					txt("¡Premio: %s!" % PU_TXT[recompensa], Vector2(0, v.y * 0.3 + 110), 28, Color("ffd166"), v.x, C)
				if resultado == "gana":
					for k in 3:
						estrella(Vector2(v.x / 2.0 + (k - 1) * 80, v.y * 0.3 + 170), 32, Color("ffd166") if k < est_ult else Color(1, 1, 1, 0.2))
	for b in btns:
		var r: Rect2 = b[0]
		panel(r, Color("ffd166") if b[4] else (Color("5e60ce") if b[3] else Color("3a3a4a")), 18, 6)
		if b[5] > 0:
			var sw := r.size.x * 0.76 / 5.0
			for k in 5:
				panel(Rect2(r.position.x + r.size.x * 0.12 + k * sw, r.position.y + 8, sw - 3, 6), DIF_COL[b[5] - 1] if k < b[5] else Color(0, 0, 0, 0.3), 3)
			for k in 3:
				estrella(Vector2(r.position.x + r.size.x * (0.25 + 0.25 * k), r.end.y - 22), 10, Color("ffd166") if k < b[6] else Color(0, 0, 0, 0.35))
		var fs := int(minf(32.0, r.size.y * 0.4))
		txt(b[1], Vector2(r.position.x, r.position.y + r.size.y / 2.0 + fs / 3.0), fs, Color.WHITE if b[3] else Color(1, 1, 1, 0.4), r.size.x, C)
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, fade))
