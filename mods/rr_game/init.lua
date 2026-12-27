-- Rampa Rush: ambulancia em missao de resgate. O jogo nao acaba: ao cumprir as 5 fases
-- ele volta para a fase 1, mais dificil, ate o motorista perder todas as vidas.
-- No fim a pontuacao entra no ranking (Top 10).
local modpath = minetest.get_modpath("rr_game")
rr_game = {}
local P = dofile(modpath .. "/pista.lua")
rr_game.P = P
dofile(modpath .. "/nodes.lua")
local M = dofile(modpath .. "/mundo.lua")
rr_game.M = M
local R = dofile(modpath .. "/ranking.lua")
rr_game.R = R
local L = P.level
local WP = minetest.get_worldpath()

minetest.set_mapgen_setting("mg_name", "singlenode", true)

---------------------------------------------------------------------
-- Entidades (modelos feitos no Blender)
---------------------------------------------------------------------
local PAL = { off = "rr_paleta_amb_off.png", a = "rr_paleta_amb_a.png", b = "rr_paleta_amb_b.png" }
local PITCH_SIGN = 1   -- troque para -1 se a ambulancia empinar para o lado errado

local function register_model(name, mesh, textures, size)
	minetest.register_entity("rr_game:" .. name, {
		initial_properties = {
			physical = false, collide_with_objects = false, pointable = false,
			visual = "mesh", mesh = mesh, textures = textures,
			visual_size = { x = size, y = size, z = size },   -- 1 unidade do modelo = 1/10 de no
			static_save = false, backface_culling = false,
		},
	})
end
register_model("ambulancia", "rr_ambulancia.obj", { PAL.off }, 7)
register_model("equipe", "rr_equipe.obj", { "rr_paleta_pessoas.png" }, 11)
register_model("paciente", "rr_paciente.obj", { "rr_paleta_pessoas.png" }, 11)
-- transito da fase 3 (a textura/cor de cada um e escolhida ao criar)
register_model("carro", "rr_carro.obj", { "rr_paleta_carro_1.png" }, 7.5)
register_model("pedestre", "rr_pedestre.obj", { "rr_paleta_ped_1.png" }, 0.95)
register_model("cachorro", "rr_cachorro.obj", { "rr_paleta_cachorro_1.png" }, 1.2)
register_model("gato", "rr_gato.obj", { "rr_paleta_gato_1.png" }, 0.9)
register_model("porco", "rr_porco.obj", { "rr_paleta_porco_1.png" }, 1.2)
-- fazenda (fase 5)
register_model("trator", "rr_trator.obj", { "rr_paleta_trator_1.png" }, 1.0)
register_model("colheitadeira", "rr_colheitadeira.obj", { "rr_paleta_colheitadeira_1.png" }, 0.8)
register_model("boi", "rr_boi.obj", { "rr_paleta_boi_1.png" }, 0.8)
register_model("cavalo", "rr_cavalo.obj", { "rr_paleta_cavalo_1.png" }, 0.8)
register_model("cobra", "rr_cobra.obj", { "rr_paleta_cobra_1.png" }, 1.4)
register_model("javali", "rr_javali.obj", { "rr_paleta_javali_1.png" }, 1.0)
register_model("ovelha", "rr_ovelha.obj", { "rr_paleta_ovelha_1.png" }, 0.8)
register_model("galinha", "rr_galinha.obj", { "rr_paleta_galinha_1.png" }, 0.8)

local MOVER_TEX = { carro = { "carro", 4 }, pedestre = { "ped", 4 }, cachorro = { "cachorro", 2 },
	gato = { "gato", 3 }, porco = { "porco", 1 },
	trator = { "trator", 3 }, colheitadeira = { "colheitadeira", 3 }, boi = { "boi", 3 }, cavalo = { "cavalo", 4 },
	cobra = { "cobra", 3 }, javali = { "javali", 2 }, ovelha = { "ovelha", 2 }, galinha = { "galinha", 2 } }
local S = minetest.get_translator("rr_game")
-- traducao no servidor (mensagens de chat, desligamento) no idioma do jogador
local function TS(who, key, ...)
	local name = type(who) == "string" and who or who:get_player_name()
	local info = minetest.get_player_information(name)
	return minetest.get_translated_string(info and info.lang_code or "", S(key, ...))
end

local MOVER_NAME = { carro = "ONCOMING CAR", pedestre = "PEDESTRIANS CROSSING", cachorro = "DOG ON THE ROAD",
	gato = "CAT ON THE ROAD", porco = "PIG ON THE ROAD",
	trator = "ONCOMING TRACTOR", colheitadeira = "ONCOMING HARVESTER", boi = "OX ON THE ROAD",
	cavalo = "HORSE ON THE ROAD", cobra = "SNAKE ON THE ROAD", javali = "BOAR ON THE ROAD", ovelha = "SHEEP ON THE ROAD",
	galinha = "CHICKEN ON THE ROAD" }

---------------------------------------------------------------------
-- Jogo por jogador
--   g.mode: "form" (pedindo o nome) | "loading" (trocando de rodada)
--           | "playing" | "gameover" (ranking na tela)
---------------------------------------------------------------------
local games = {}

local function fmt_time(t) return string.format("%d:%05.2f", math.floor(t / 60), t % 60) end

local function set_msg(g, text, secs, color)
	g.msg, g.msg_t, g.msg_color = text, secs or 2, color or 0xFFFFFF
end

local function clear_pickups(g)
	for _, obj in pairs(g.pk) do
		if obj:get_pos() then obj:remove() end
	end
	g.pk = {}
	for _, obj in pairs(g.mv) do
		if obj:get_pos() then obj:remove() end
	end
	g.mv = {}
end

-- comeca a rodada r (o mapa ja esta pronto)
local function begin_round(player, g, r, first)
	if first then
		g.s = P.new_state()
		g.sirene_auto = false     -- a sirene liga sozinha ao pegar a 1a equipe medica de cada partida
		if r > 1 then P.start_round(g.s, r) end   -- depuracao: rr_rodada
		local sz = tonumber(minetest.settings:get("rr_startz"))   -- depuracao: comecar mais a frente
		if sz then
			g.s.z = sz; g.s.dist = sz; g.s.phase = P.phase_of(sz)
			for _, p in ipairs(L.pickups) do   -- depuracao: pessoas ja passadas contam como pegas
				if p.phase == g.s.phase and p.z < sz - 10 then g.s.got[p.id] = true end
			end
		end
	else
		P.start_round(g.s, r)
	end
	g.s.siren = g.siren or false
	g.pitch, g.hud_t, g.blink = 0, 0, 0
	g.over_in, g.next_round_in = nil, nil
	g.fim_in = tonumber(minetest.settings:get("rr_fim_em"))   -- depuracao: encerra a partida depois de N s
	clear_pickups(g)
	local ph = P.PHASES[g.s.phase]
	set_msg(g, S("ROUND @1  -  @2", g.s.round, S(ph.name)), 5, 0x40E0FF)
	player:set_pos({ x = 0, y = 2, z = g.s.z })
	if g.obj and g.obj:get_pos() then
		g.obj:set_pos({ x = 0, y = 0.5, z = g.s.z })
		g.obj:set_properties({ is_visible = true })
	end
	g.mode = "playing"
end

-- leva o mundo para a rodada r e comeca a jogar
local function go_round(player, g, r, first)
	g.mode = "loading"
	set_msg(g, S("PREPARING THE TRACK..."), 60, 0xFFE040)
	if g.obj and g.obj:get_pos() then g.obj:set_velocity({ x = 0, y = 0, z = 0 }) end
	M.goto_round(r, function()
		if games[player:get_player_name()] ~= g then return end
		L = P.level
		begin_round(player, g, r, first)
	end)
end

local function setup_player(player)
	player:set_physics_override({ gravity = 0, speed = 0, jump = 0, sneak = false })
	player:set_properties({ visual_size = { x = 0, y = 0, z = 0 }, pointable = false })
	player:hud_set_flags({
		hotbar = false, healthbar = false, breathbar = false, crosshair = false,
		wielditem = false, minimap = false, minimap_radar = false,
	})
	player:set_inventory_formspec("")
	player:set_fov(80, false)
end

local function add_hud(player, g)
	local function text(y, size, color)
		return player:hud_add({
			type = "text", position = { x = 0.5, y = y }, alignment = { x = 0, y = 0 },
			text = "", number = color, size = { x = size, y = size }, z_index = 10,
		})
	end
	g.hud_flash = player:hud_add({
		type = "image", position = { x = 0.5, y = 0.5 }, alignment = { x = 0, y = 0 },
		scale = { x = -100, y = -100 }, text = "rr_vazio.png", z_index = -50,
	})
	g.hud_info = text(0.04, 2, 0xFFFFFF)
	g.hud_obj  = text(0.09, 1, 0xFFE080)
	g.hud_msg  = text(0.28, 3, 0xFFFFFF)
	g.hud_sub  = text(0.95, 1, 0xDDDDDD)
end

---------------------------------------------------------------------
-- Motorista: foto (desenho) e nome na lateral direita da tela
---------------------------------------------------------------------
local function photo_tex(g) return g.foto and "rr_motorista.png" or "rr_motorista_padrao.png" end

local function set_driver(player, g, nome, foto, launcher)
	g.nome = R.clean_name(nome)
	if g.nome == "" then g.nome = "Driver" end
	g.foto, g.launcher = foto and true or false, launcher and true or false
	local label = S("Driver: @1", g.nome)
	if g.hud_foto then
		player:hud_change(g.hud_foto, "text", photo_tex(g))
		player:hud_change(g.hud_nome, "text", label)
		return
	end
	local pos = { x = 0.88, y = 0.60 }
	g.hud_foto = player:hud_add({
		type = "image", position = pos, alignment = { x = 0, y = 0 },
		scale = { x = 1, y = 1 }, text = photo_tex(g), z_index = 5,
	})
	g.hud_placa = player:hud_add({
		type = "image", position = pos, alignment = { x = 0, y = 0 }, offset = { x = 0, y = 118 },
		scale = { x = 204, y = 26 }, text = "rr_placa.png", z_index = 5,
	})
	g.hud_nome = player:hud_add({
		type = "text", position = pos, alignment = { x = 0, y = 0 }, offset = { x = 0, y = 118 },
		text = label, number = 0xFFFFFF, size = { x = 1, y = 1 }, z_index = 6,
	})
end

-- dados deixados pelo jogar.sh (so valem para uma partida)
local function read_jogador()
	local f = io.open(WP .. "/jogador.txt", "r")
	if not f then return nil end
	local t = {}
	for line in f:lines() do
		local k, v = line:match("^(%w+)=(.*)$")
		if k then t[k] = v end
	end
	f:close()
	local w = io.open(WP .. "/jogador.txt", "w")
	if w then w:close() end
	if not t.nome or t.nome == "" then return nil end
	return t
end

-- avisa o jogar.sh que a partida terminou (ele reabre a tela de nome e foto)
local function signal_launcher(what)
	local f = io.open(WP .. "/fim.txt", "w")
	if f then f:write(what, "\n"); f:close() end
end

---------------------------------------------------------------------
-- Telas (formspecs)
---------------------------------------------------------------------
local function show_name_form(player, g)
	g.mode = "form"
	local fs = table.concat({
		"formspec_version[6]", "size[9,6.4]", "bgcolor[#08101CF0;true]",
		"style_type[label;font_size=+3]",
		"label[0.6,0.8;", minetest.colorize("#FF5050", "AMBULÂNCIA CRAZY"), "  -  ", minetest.formspec_escape(S("Rescue Team")), "]",
		"style_type[label;font_size=+0]",
		"label[0.6,1.9;" .. minetest.formspec_escape(S("What is your name, driver?")) .. "]",
		"field[0.6,2.4;7.8,0.9;nome;;Driver]",
		"field_close_on_enter[nome;true]",
		"button_exit[3,3.7;3,0.9;jogar;" .. minetest.formspec_escape(S("Play")) .. "]",
		"label[0.6,5.1;" .. minetest.formspec_escape(S("To appear with your cartoon photo,")) .. "]",
		"label[0.6,5.6;" .. minetest.formspec_escape(S("open the game with the jogar.sh shortcut")) .. "]",
	})
	minetest.show_formspec(player:get_player_name(), "rr_game:nome", fs)
end

local MEDAL = { "#FFD700", "#E4E4E4", "#E39A55" }

local function show_ranking(player, g, list, pos, final)
	local e = minetest.formspec_escape
	local t = { "formspec_version[6]", "size[11,13.4]", "bgcolor[#08101CF0;true]" }
	local function add(s) t[#t+1] = s end
	local function color(c, text) return minetest.colorize(c, e(text)) end

	add("image[0.5,0.5;2.3,2.3;" .. photo_tex(g) .. "]")
	add("style_type[label;font_size=+4]")
	if final then
		add("label[3.1,0.9;" .. color("#FF5050", S("GAME OVER")) .. "]")
	else
		add("label[3.1,0.9;" .. color("#FFD700", S("RANKING")) .. "]")
	end
	add("style_type[label;font_size=+0]")
	add("label[3.1,1.7;" .. color("#FFFFFF", S("Driver: @1", g.nome)) .. "]")
	if final then
		add("label[3.1,2.3;" .. color("#C8D0E0", S("@1 points   -   reached Round @2, Phase @3",
			final.pts, final.rodada, final.fase)) .. "]")
	end

	add("label[0.6,3.5;" .. color("#40E0FF", S("TOP 10 - who went the farthest")) .. "]")
	local y0 = 4.2
	add("label[0.6," .. y0 .. ";" .. color("#8090A8", "#") .. "]")
	add("label[1.5," .. y0 .. ";" .. color("#8090A8", S("Driver")) .. "]")
	add("label[5.6," .. y0 .. ";" .. color("#8090A8", S("Points")) .. "]")
	add("label[7.6," .. y0 .. ";" .. color("#8090A8", S("Reached")) .. "]")
	for i = 1, R.MAX do
		local y = y0 + 0.7 + (i - 1) * 0.62
		local row = list[i]
		if i == pos then add("box[0.4," .. (y - 0.3) .. ";10.2,0.6;#FFFFFF28]") end
		if row then
			local c = (i == pos) and "#FFE060" or MEDAL[i] or "#C8D0E0"
			add("label[0.6," .. y .. ";" .. color(c, i .. ".") .. "]")
			add("label[1.5," .. y .. ";" .. color(c, row.nome) .. "]")
			add("label[5.6," .. y .. ";" .. color(c, tostring(row.pontos)) .. "]")
			add("label[7.6," .. y .. ";" .. color(c, S("Round @1 - Phase @2", row.rodada, row.fase)) .. "]")
		else
			add("label[0.6," .. y .. ";" .. color("#40485A", i .. ".   -") .. "]")
		end
	end

	if final then
		local msg
		if pos then
			msg = color("#60FF90", S("Congratulations! You placed number @1 in the Top 10!", pos))
		else
			local need = (R.cutoff() - final.pts)
			msg = color("#FF9060", S("Outside the Top 10. You needed @1 more points to get in.", math.max(1, need)))
		end
		add("label[0.6,11.8;" .. msg .. "]")
		add("button_exit[0.5,12.3;3.2,0.9;again;" .. e(S("Play again")) .. "]")
		add("button_exit[3.9,12.3;3.2,0.9;novo;" .. e(S("New driver")) .. "]")
		add("button_exit[7.3,12.3;3.2,0.9;sair;" .. e(S("Quit")) .. "]")
	else
		add("button_exit[3.9,12.3;3.2,0.9;fechar;" .. e(S("Close")) .. "]")
	end
	minetest.show_formspec(player:get_player_name(), "rr_game:ranking", table.concat(t))
end

-- registra a partida no ranking
local function record_run(g)
	local s = g.s
	g.final = { pts = P.score(s), rodada = s.round, fase = s.phase }
	g.list, g.pos = R.add(g.nome, g.final.pts, s.round, s.phase)
end

---------------------------------------------------------------------
-- Pessoas a resgatar: so existem como entidade perto do carro
---------------------------------------------------------------------
local function ensure_car(player, g)
	if g.obj and g.obj:get_pos() then return true end
	local s = g.s
	if not minetest.get_node_or_nil({ x = 0, y = 0, z = math.floor(s.z) }) then return false end
	local obj = minetest.add_entity({ x = s.x, y = 0.5 + s.y, z = s.z }, "rr_game:ambulancia")
	if not obj then return false end
	g.obj = obj
	player:set_attach(obj, "", { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 })
	player:set_eye_offset({ x = 0, y = 34, z = -68 }, { x = 0, y = 0, z = 0 })
	return true
end

local function sparks(pos, amount, tex)
	minetest.add_particlespawner({
		amount = amount, time = 0.15,
		minpos = { x = pos.x - 0.5, y = pos.y, z = pos.z - 0.5 },
		maxpos = { x = pos.x + 0.5, y = pos.y + 1, z = pos.z + 0.5 },
		minvel = { x = -5, y = 1, z = -5 }, maxvel = { x = 5, y = 7, z = 5 },
		minacc = { x = 0, y = -12, z = 0 }, maxacc = { x = 0, y = -12, z = 0 },
		minexptime = 0.4, maxexptime = 1.0, minsize = 2, maxsize = 5,
		texture = tex or "rr_faisca.png", glow = 14,
	})
end

local function sync_pickups(g)
	local s = g.s
	for _, p in ipairs(L.pickups) do
		local obj = g.pk[p.id]
		if obj and not obj:get_pos() then g.pk[p.id] = nil; obj = nil end
		local want = (not s.got[p.id]) and p.phase == s.phase and math.abs(p.z - s.z) < 240
		if want and not obj then
			if minetest.get_node_or_nil({ x = math.floor(p.x + 0.5), y = 0, z = p.z }) then
				g.pk[p.id] = minetest.add_entity({ x = p.x, y = 0.5, z = p.z },
					(p.kind == "team") and "rr_game:equipe" or "rr_game:paciente")
			end
		elseif obj and not want then
			obj:remove(); g.pk[p.id] = nil
		end
	end
end

-- transito: carros na contramao e pedestres/animais atravessando. A posicao vem da
-- mesma conta da fisica (P.mover_pos), entao o que se ve e o que bate.
local function sync_movers(g)
	local s = g.s
	for _, m in ipairs(L.movers) do
		local obj = g.mv[m.id]
		if obj and not obj:get_pos() then g.mv[m.id] = nil; obj = nil end
		local x, z, moving
		if m.phase == s.phase and not s.mhit[m.id] then
			local t0 = s.mt[m.id]
			if t0 then
				x, z = P.mover_pos(m, t0, s.t)
				moving = s.t >= t0
			elseif not P.MOVER[m.kind].veiculo then
				x, z = m.x0, m.z            -- espera na beira da pista
			end
			if x and (math.abs(z - s.z) > 230 or z < s.z - 40) then x = nil end
		end
		if x then
			local pos = { x = x, y = 0.5, z = z }
			if not obj and minetest.get_node_or_nil({ x = 0, y = 0, z = math.floor(z) }) then
				obj = minetest.add_entity(pos, "rr_game:" .. m.kind)
				if obj then
					local t = MOVER_TEX[m.kind]
					obj:set_properties({ textures = { string.format("rr_paleta_%s_%d.png", t[1], (m.var - 1) % t[2] + 1) } })
					obj:set_yaw(P.MOVER[m.kind].veiculo and math.pi or (-m.dir * math.pi / 2))
					g.mv[m.id] = obj
				end
			end
			if obj then
				obj:set_pos(pos)
				if moving then
					obj:set_velocity(P.MOVER[m.kind].veiculo and { x = 0, y = 0, z = -m.v } or { x = m.dir * m.v, y = 0, z = 0 })
				else
					obj:set_velocity({ x = 0, y = 0, z = 0 })
				end
			end
		elseif obj then
			obj:remove(); g.mv[m.id] = nil
		end
	end
end

---------------------------------------------------------------------
-- Musica e sirene
---------------------------------------------------------------------
local MUSIC_GAIN, MUSIC_GAIN_SIREN = 0.55, 0.22

local function music_on(player, g)
	if g.music then return end
	g.music = minetest.sound_play("rr_rock", {
		to_player = player:get_player_name(), gain = g.siren and MUSIC_GAIN_SIREN or MUSIC_GAIN, loop = true,
	})
end

local function music_off(g)
	if g.music then minetest.sound_stop(g.music); g.music = nil end
end

local function set_siren(player, g, on)
	if (g.siren or false) == on then return end
	g.siren = on
	if g.s then g.s.siren = on end
	if on then
		g.siren_snd = minetest.sound_play("rr_sirene", {
			to_player = player:get_player_name(), gain = 0.5, loop = true,
		})
		if g.music then minetest.sound_fade(g.music, 1.0, MUSIC_GAIN_SIREN) end
		g.sir_t, g.sir_phase = 0, nil
		set_msg(g, S("SIREN ON  (points x1.5)"), 1.5, 0xFF6060)
	else
		if g.siren_snd then minetest.sound_stop(g.siren_snd); g.siren_snd = nil end
		if g.music then minetest.sound_fade(g.music, 1.0, MUSIC_GAIN) end
		if g.obj and g.obj:get_pos() then g.obj:set_properties({ textures = { PAL.off } }) end
		player:hud_change(g.hud_flash, "text", "rr_vazio.png")
		set_msg(g, S("Siren off"), 1.2, 0xDDDDDD)
	end
end

-- pisca as luzes do teto (textura), a tela e solta particulas nas luzes
local function siren_visuals(player, g, dtime)
	g.sir_t = (g.sir_t or 0) + dtime
	local ph = math.floor(g.sir_t * 4) % 2
	if ph == g.sir_phase then return end
	g.sir_phase = ph
	local s = g.s
	g.obj:set_properties({ textures = { ph == 0 and PAL.a or PAL.b } })
	player:hud_change(g.hud_flash, "text", ph == 0 and "rr_flash_vermelho.png" or "rr_flash_azul.png")
	local y = 0.5 + s.y + 1.75
	local left, right = (ph == 0) and "rr_luz_vermelha.png" or "rr_luz_azul.png",
	                    (ph == 0) and "rr_luz_azul.png" or "rr_luz_vermelha.png"
	for _, l in ipairs({ { -0.3, left }, { 0.3, right } }) do
		minetest.add_particle({
			pos = { x = s.x + l[1], y = y, z = s.z + 0.4 }, velocity = { x = 0, y = 0, z = s.speed },
			expirationtime = 0.24, size = 7, texture = l[2], glow = 14,
		})
	end
end

---------------------------------------------------------------------
-- Eventos e HUD
---------------------------------------------------------------------
local function handle_events(player, g, evs)
	local s = g.s
	local pos = { x = s.x, y = 0.5 + s.y, z = s.z }
	for _, e in ipairs(evs) do
		if e.t == "crash" then
			sparks(pos, 50)
			if not s.over and e.why ~= "transito" then
				set_msg(g, (e.why == "queda") and S("FELL!") or S("CRASH!"), 1.6, 0xFF6040)
			end
		elseif e.t == "mover" then
			if (g.msg_t or 0) <= 0.3 then set_msg(g, S("WATCH OUT: @1!", S(MOVER_NAME[e.kind])), 2, 0xFFC040) end
		elseif e.t == "mover_hit" then
			local obj = g.mv[e.id]
			if obj then
				if obj:get_pos() then sparks(obj:get_pos(), 30, "rr_faisca.png"); obj:remove() end
				g.mv[e.id] = nil
			end
			set_msg(g, P.MOVER[e.kind].veiculo and S("HEAD-ON CRASH!") or S("OOPS! YOU HIT SOMETHING!"), 2.5, 0xFF6040)
		elseif e.t == "jump" then
			set_msg(g, S("JUMP! +@1", e.pts), 1.8, 0x60FF80)
		elseif e.t == "pickup" then
			local obj = g.pk[e.id]
			if obj then
				if obj:get_pos() then sparks(obj:get_pos(), 40, "rr_luz_azul.png"); obj:remove() end
				g.pk[e.id] = nil
			end
			local extra = ""
			if e.kind == "team" and not g.sirene_auto then
				g.sirene_auto = true
				if not g.siren then set_siren(player, g, true); extra = "  -  " .. S("SIREN ON") end
			end
			set_msg(g, S("@1 ON BOARD!  +@2@3", e.kind == "team" and S("MEDICAL TEAM") or S("PATIENT"), e.pts, extra), 2.5, 0x60FFA0)
		elseif e.t == "missed" then
			set_msg(g, e.kind == "team" and S("LOST THE MEDICAL TEAM!") or S("LOST THE PATIENT!"), 2.5, 0xFF6040)
		elseif e.t == "delivered" then
			sparks(pos, 60, "rr_luz_vermelha.png")
			if P.PHASES[e.phase].dest == "Village" then
				set_msg(g, S("PATIENT DELIVERED TO THE VILLAGE SHAMAN!  +@1", e.pts), 4, 0x40E0FF)
			else
				set_msg(g, S("PATIENT DELIVERED!  +@1", e.pts), 4, 0x40E0FF)
			end
		elseif e.t == "phase" then
			local ph = P.PHASES[e.phase]
			set_msg(g, S(ph.name) .. " - " .. S(ph.sub), 5, 0xFFE040)
		elseif e.t == "round_end" then
			set_msg(g, S("ROUND @1 COMPLETE!  +@2", e.round, e.pts), 6, 0x40E0FF)
			g.next_round_in = 4
		elseif e.t == "over" then
			sparks(pos, 50)
			set_msg(g, S("GAME OVER"), 8, 0xFF4040)
			g.mode = "gameover"
			record_run(g)
			g.over_in = 2.5
		end
	end
end

local function mark(b) return b and "X" or " " end

local function update_hud(player, g, dtime)
	g.hud_t = g.hud_t + dtime
	if g.msg_t and g.msg_t > 0 then g.msg_t = g.msg_t - dtime end
	if g.hud_t < 0.1 then return end
	g.hud_t = 0
	local s = g.s
	local ph = P.PHASES[s.phase]

	player:hud_change(g.hud_info, "text", S(
		"@1 km/h     Lives: @2     Score: @3     @4",
		math.floor(s.speed * 4), string.rep("*", math.max(0, s.lives)), P.score(s), fmt_time(s.t)))

	local team, patient = false, false
	for _, p in ipairs(L.pickups) do
		if p.phase == s.phase and s.got[p.id] then
			if p.kind == "team" then team = true else patient = true end
		end
	end
	local kind, tz = P.target(L, s)
	local dest = S(ph.dest or "Hospital")
	local what = ({ team = S("Medical team"), patient = S("Patient"), hospital = dest })[kind]
	player:hud_change(g.hud_obj, "text", S(
		"ROUND @1  -  @2     [@3] Medical team   [@4] Patient   [@5] @6     >> @7: @8 m",
		s.round, S(ph.name), mark(team), mark(patient), mark(s.delivered[s.phase]), dest, what, math.max(0, math.floor(tz - s.z))))

	if g.msg_t and g.msg_t > 0 then
		player:hud_change(g.hud_msg, "text", g.msg)
		player:hud_change(g.hud_msg, "number", g.msg_color)
	else
		player:hud_change(g.hud_msg, "text", "")
	end
	local sub = g.siren and S("[SIREN ON - press Aux1 to turn it off]") or S("[press Aux1 to turn the siren on]")
	if g.auto then sub = sub .. "   " .. S("[autopilot: /piloto to turn it off]") end
	if s.mud then sub = S("MUD! the car slows down") end
	player:hud_change(g.hud_sub, "text", sub)
	player:set_fov(math.max(72, math.min(100, 68 + s.speed * 0.9)), false, 0.3)
end

-- botoes da tela de fim de jogo
local function ranking_action(player, g, fields)
	if fields.sair then
		if g.launcher then signal_launcher("sair") end
		minetest.request_shutdown(TS(player, "See you next time!"), false, 1)
	elseif fields.novo then
		if g.launcher then
			signal_launcher("novo")
			minetest.request_shutdown(TS(player, "Next driver!"), false, 1)
		else
			show_name_form(player, g)
		end
	else   -- "Jogar de novo" (ou Esc)
		go_round(player, g, 1, true)
	end
end

minetest.register_globalstep(function(dtime)
	for _, player in ipairs(minetest.get_connected_players()) do
		local g = games[player:get_player_name()]
		if g then
			if not ensure_car(player, g) then
				player:set_pos({ x = 0, y = 2, z = g.s.z })
			else
				local s = g.s
				local c = player:get_player_control()

				if g.mode == "playing" then
					if c.aux1 and not g.aux_prev then set_siren(player, g, not g.siren) end
					g.aux_prev = c.aux1

					local inp
					if g.auto then
						inp = P.bot_input(L, s)
					else
						inp = { up = c.up, down = c.down, left = c.left, right = c.right }
					end
					local evs, rem = {}, math.min(dtime, 0.25)
					while rem > 1e-6 and g.mode == "playing" do
						local h = math.min(rem, 1 / 50)
						for _, e in ipairs(P.step(L, s, inp, h)) do evs[#evs+1] = e end
						rem = rem - h
					end
					handle_events(player, g, evs)
					if g.fim_in then
						g.fim_in = g.fim_in - dtime
						if g.fim_in <= 0 then
							g.fim_in = nil
							s.over = true
							handle_events(player, g, { { t = "over" } })
						end
					end

					g.obj:set_pos({ x = s.x, y = 0.5 + s.y, z = s.z })
					g.obj:set_velocity({ x = s.vx, y = s.vy, z = s.speed })
					local fwd = math.max(s.speed, 1)
					g.pitch = g.pitch + (math.atan2(s.vy, fwd) - g.pitch) * math.min(1, dtime * 8)
					g.obj:set_rotation({ x = PITCH_SIGN * g.pitch, y = -math.atan2(s.vx, fwd), z = 0 })

					g.blink = g.blink + dtime
					g.obj:set_properties({ is_visible = not (s.invuln > 0 and math.floor(g.blink * 10) % 2 == 0) })
					if s.turbo and math.floor(g.blink * 20) % 2 == 0 then
						sparks({ x = s.x, y = 0.5 + s.y, z = s.z - 1.5 }, 3)
					end

					g.sync_t = (g.sync_t or 0) - dtime
					if g.sync_t <= 0 then
						g.sync_t = 0.5
						sync_pickups(g)
					end
					sync_movers(g)
				else
					g.obj:set_velocity({ x = 0, y = 0, z = 0 })
					g.obj:set_properties({ is_visible = true })
				end
				player:set_look_horizontal(minetest.settings:get_bool("rr_sidecam") and math.pi / 2 or 0)
				player:set_look_vertical(0.32)
				if g.siren then siren_visuals(player, g, dtime) end

				g.emerge_t = (g.emerge_t or 0) - dtime
				if g.emerge_t <= 0 then
					g.emerge_t = 1.5
					minetest.emerge_area({ x = -64, y = -4, z = math.floor(s.z) },
						{ x = 34, y = 24, z = math.min(P.Z_MAX, math.floor(s.z) + 220) })
				end
				update_hud(player, g, dtime)

				-- proxima rodada (depois de cumprir as 5 fases)
				if g.next_round_in then
					g.next_round_in = g.next_round_in - dtime
					if g.next_round_in <= 0 then
						g.next_round_in = nil
						go_round(player, g, s.round + 1, false)
					end
				end
				-- ranking (depois do fim de jogo)
				if g.over_in then
					g.over_in = g.over_in - dtime
					if g.over_in <= 0 then
						g.over_in = nil
						show_ranking(player, g, g.list, g.pos, g.final)
						local botao = minetest.settings:get("rr_botao")   -- depuracao: aperta um botao sozinho
						if botao then
							minetest.after(3, function()
								if games[player:get_player_name()] == g and g.mode == "gameover" then
									minetest.close_formspec(player:get_player_name(), "rr_game:ranking")
									ranking_action(player, g, { [botao] = "true" })
								end
							end)
						end
					end
				end
			end
		end
	end
end)

minetest.register_on_player_receive_fields(function(player, formname, fields)
	local g = games[player:get_player_name()]
	if not g then return end
	if formname == "rr_game:nome" then
		if g.mode == "form" then
			set_driver(player, g, fields.nome or "", false, false)
			go_round(player, g, 1, true)
		end
		return true
	elseif formname == "rr_game:ranking" then
		if g.mode ~= "gameover" then return true end
		ranking_action(player, g, fields)
		return true
	end
end)

minetest.register_on_joinplayer(function(player)
	local g = { auto = minetest.settings:get_bool("rr_autopilot") or false, pk = {}, siren = false,
		s = P.new_state(), mode = "form", pitch = 0, hud_t = 0, blink = 0, mv = {} }
	games[player:get_player_name()] = g
	setup_player(player)
	minetest.set_timeofday(0.5)   -- sempre meio-dia
	add_hud(player, g)
	if minetest.settings:get_bool("rr_musica", true) then music_on(player, g) end
	if minetest.settings:get_bool("rr_sirene_inicio") then set_siren(player, g, true) end

	local j = read_jogador()
	local nome = j and j.nome or minetest.settings:get("rr_nome")   -- rr_nome: depuracao
	if nome then
		set_driver(player, g, nome, j and j.foto == "1" or minetest.settings:get_bool("rr_foto"), j and j.launcher == "1")
		go_round(player, g, tonumber(minetest.settings:get("rr_rodada")) or 1, true)
	else
		-- espera a tela montar antes de abrir o formulario
		minetest.after(1, function()
			if games[player:get_player_name()] == g then
				set_driver(player, g, "Driver", false, false)
				show_name_form(player, g)
			end
		end)
	end
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	local g = games[name]
	if g then
		clear_pickups(g)
		if g.obj then g.obj:remove() end
		if g.siren_snd then minetest.sound_stop(g.siren_snd) end
		music_off(g)
	end
	games[name] = nil
end)

minetest.register_chatcommand("reiniciar", {
	description = "Restart from scratch (score is not recorded)",
	func = function(name)
		local player, g = minetest.get_player_by_name(name), games[name]
		if player and g and g.mode ~= "form" then go_round(player, g, 1, true) end
		return true, TS(name, "Race restarted.")
	end,
})

minetest.register_chatcommand("fim", {
	description = "End the run and record the score in the ranking",
	func = function(name)
		local player, g = minetest.get_player_by_name(name), games[name]
		if not (player and g) or g.mode ~= "playing" or g.s.over then return false, TS(name, "No run in progress.") end
		g.s.over = true
		handle_events(player, g, { { t = "over" } })
		return true
	end,
})

minetest.register_chatcommand("ranking", {
	description = "Show the Top 10",
	func = function(name)
		local player, g = minetest.get_player_by_name(name), games[name]
		if not (player and g) then return false end
		show_ranking(player, g, R.load(), nil, nil)
		return true
	end,
})

minetest.register_chatcommand("sirene", {
	description = "Toggle the siren (also: Aux1 key)",
	func = function(name)
		local player, g = minetest.get_player_by_name(name), games[name]
		if not (player and g) then return false end
		set_siren(player, g, not g.siren)
		return true, g.siren and TS(name, "Siren on.") or TS(name, "Siren off.")
	end,
})

minetest.register_chatcommand("musica", {
	description = "Toggle the rock music",
	func = function(name)
		local player, g = minetest.get_player_by_name(name), games[name]
		if not (player and g) then return false end
		if g.music then music_off(g); return true, TS(name, "Music off.") end
		music_on(player, g); return true, TS(name, "Music on.")
	end,
})

minetest.register_chatcommand("piloto", {
	description = "Toggle the autopilot",
	func = function(name)
		local g = games[name]
		if not g then return false end
		g.auto = not g.auto
		return true, g.auto and TS(name, "Autopilot on.") or TS(name, "Autopilot off.")
	end,
})

if minetest.settings:get_bool("rr_selftest") then
	dofile(modpath .. "/selftest.lua")
end
