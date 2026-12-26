-- pista.lua: fases, layout da pista, missao de resgate e fisica arcade.
-- Puro Lua (sem API do Luanti) para poder ser testado com um piloto automatico.
--
-- Coordenadas: a pista corre ao longo de +Z. Altura "y" aqui e relativa a
-- superficie da pista (no mundo: y_mundo = y + 0.5). Cada no ocupa [n-0.5, n+0.5].

local P = {}

-- aumente quando mudar o cenario fixo (o launcher apaga o mapa salvo se a versao mudar)
P.VERSION = 5

P.PHASES = {
	{ key = "cidade",    name = "FASE 1: CIDADE",             sub = "ruas vazias",     z0 = 0,    z1 = 520 },
	{ key = "litoral",   name = "FASE 2: ZONA LITORANEA",     sub = "beira-mar",       z0 = 520,  z1 = 1060 },
	{ key = "comercio",  name = "FASE 3: CENTRO COMERCIAL",   sub = "transito intenso", z0 = 1060, z1 = 1600 },
	{ key = "periferia", name = "FASE 4: PERIFERIA",          sub = "estrada de chao", z0 = 1600, z1 = 2140 },
	{ key = "fazenda",   name = "FASE 5: FAZENDA",            sub = "tratores e bichos na estrada",
	  z0 = 2140, z1 = 2680, dest = "Aldeia" },
}
P.LENGTH   = P.PHASES[#P.PHASES].z1
P.Z_MIN    = -14
P.Z_MAX    = P.LENGTH + 45
P.WALL_X   = 6.75       -- limite lateral do centro do carro
P.GRAV     = 24
P.CRUISE   = 21         -- velocidade sem acelerar
P.VMAX     = 30         -- acelerando
P.TURBO_MAX = 38
P.MUD_MAX  = 11         -- velocidade maxima na lama
P.SLOPE    = 0.25       -- inclinacao das rampas
P.TOP      = 2.0        -- altura de obstaculos e barreiras
P.LANES    = { -7, -4, -1, 2, 5 }   -- canto (x) de cada obstaculo 2x2
P.LANE_C   = { -6.5, -3.5, -0.5, 2.5, 5.5 }

-- configuracao de cada fase: quanto mais para frente, mais obstaculos
local CFG = {
	cidade    = { p_row = 70, p_special = 15, gap = 56, kmin = 1, kmax = 2, obst = { "obstaculo" } },
	litoral   = { p_row = 55, p_special = 30, gap = 42, kmin = 1, kmax = 2, obst = { "barraca" } },
	comercio  = { p_row = 70, p_special = 15, gap = 26, kmin = 2, kmax = 3, obst = { "carro_1", "carro_2", "feira" } },
	periferia = { p_row = 45, p_special = 20, gap = 28, kmin = 2, kmax = 3, obst = { "pedra", "barril" }, mud = true },
	fazenda   = { p_row = 45, p_special = 20, gap = 30, kmin = 1, kmax = 3, obst = { "fardo", "caixote" }, mud = true },
}

-- dificuldade por rodada: a cada volta completa o jogo recomeca na fase 1, mais dificil
function P.round_info(r)
	r = math.max(1, r or 1)
	return {
		gap_mul  = math.max(0.5, 1 - 0.14 * (r - 1)),   -- distancia entre fileiras de obstaculos
		kadd     = math.floor((r - 1) / 2),             -- obstaculos a mais por fileira
		prow_add = math.min(25, 5 * (r - 1)),           -- mais fileiras
		cruise   = math.min(26, 21 + (r - 1)),          -- velocidade sem acelerar
		vmax     = math.min(38, 30 + 1.5 * (r - 1)),    -- velocidade acelerando
	}
end
function P.seed_of(r) return 424242 + (r - 1) * 104729 end

function P.phase_of(z)
	for i, ph in ipairs(P.PHASES) do
		if z < ph.z1 then return i end
	end
	return #P.PHASES
end

-- Transito da fase 3: carros na contramao e travessias de pedestres e animais.
-- rx/rz: meia-largura/meio-comprimento da area de batida; v: faixa de velocidade (m/s)
P.MOVER = {
	carro    = { rx = 1.9, rz = 3.4, veiculo = true },
	-- fazenda: veiculos (na contramao, devagar) e bichos da roca (esperam na beira e atravessam)
	trator        = { rx = 2.7, rz = 3.5, veiculo = true, v0 = 8, v1 = 11 },
	colheitadeira = { rx = 3.5, rz = 4.7, veiculo = true, v0 = 6, v1 = 9 },
	boi      = { rx = 2.4, rz = 1.9, v0 = 2.0, v1 = 3.2 },
	cavalo   = { rx = 2.4, rz = 1.8, v0 = 7.0, v1 = 10.0 },
	cobra    = { rx = 2.8, rz = 1.3, v0 = 3.0, v1 = 4.6 },
	javali   = { rx = 1.9, rz = 1.6, v0 = 7.0, v1 = 10.0 },
	ovelha   = { rx = 1.5, rz = 1.6, v0 = 3.0, v1 = 4.5 },
	galinha  = { rx = 1.1, rz = 1.2, v0 = 3.0, v1 = 5.0 },
	pedestre = { rx = 1.1, rz = 1.5, v0 = 2.2, v1 = 3.0 },
	cachorro = { rx = 1.1, rz = 1.5, v0 = 5.0, v1 = 7.0 },
	gato     = { rx = 0.9, rz = 1.3, v0 = 6.0, v1 = 8.0 },
	porco    = { rx = 1.3, rz = 1.8, v0 = 3.0, v1 = 4.5 },
}
P.CROSS_X = 6.8        -- pedestres e bichos esperam a esquerda ou a direita da pista (x = +-6,8)
P.CROSS_LEN = 14.6     -- ate onde andam antes de sumir (largura da pista = 13,6)

-- posicao (x, z) do movel no instante t, tendo comecado em t0; nil se ainda nao existe ou ja saiu
function P.mover_pos(m, t0, t)
	local dt = t - t0
	if P.MOVER[m.kind].veiculo then
		if dt < 0 then return nil end
		local z = m.z0 - m.v * dt
		if z < m.z0 - 400 then return nil end
		return m.x, z
	end
	local d = math.max(0, dt) * m.v
	if d > (m.len or P.CROSS_LEN) then return nil end
	return m.x0 + m.dir * d, m.z
end

-- chave de um no no mapa: (x+100)*64 + (y+4)
function P.key(x, y) return (x + 100) * 64 + (y + 4) end
function P.unkey(k) return math.floor(k / 64) - 100, k % 64 - 4 end

local function floor_(v) return math.floor(v) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

---------------------------------------------------------------------
-- Geracao do nivel (deterministica)
---------------------------------------------------------------------
function P.generate(seed, r)
	local D = P.round_info(r or 1)
	local s = seed
	local function rnd(n) s = (s * 16807) % 2147483647; return (math.floor(s / 4096) % n) + 1 end

	local L = { ramps = {}, pits = {}, boxes = {}, turbos = {}, slows = {}, pickups = {}, hosp = {},
		movers = {}, crossings = {} }

	local function obstacle(lane, z, name)
		local x = P.LANES[lane]
		L.boxes[#L.boxes+1] = { kind = "obst", node = name, ix = x, iz = z,
			x0 = x - 0.5, x1 = x + 1.5, z0 = z - 0.5, z1 = z + 1.5, top = P.TOP }
	end
	local function barrier(z)
		L.boxes[#L.boxes+1] = { kind = "barr", node = "barreira", iz = z,
			x0 = -7.5, x1 = 7.5, z0 = z - 0.5, z1 = z + 1.5, top = P.TOP }
	end
	local function ramp(z, n)
		L.ramps[#L.ramps+1] = { z0 = z, n = n, a = z - 0.5, b = z - 0.5 + n, xa = -3.5, xb = 3.5 }
	end
	local function pit(z, len)
		L.pits[#L.pits+1] = { z0 = z, z1 = z + len - 1, a = z - 0.5, b = z + len - 0.5 }
	end
	local function turbo(z, len)
		L.turbos[#L.turbos+1] = { z0 = z, z1 = z + len - 1, a = z - 0.5, b = z + len - 0.5, xa = -3.5, xb = 3.5 }
	end
	local function mud(z, len)
		L.slows[#L.slows+1] = { z0 = z, z1 = z + len - 1, a = z - 0.5, b = z + len - 0.5 }
	end

	for pi, ph in ipairs(P.PHASES) do
		local cfg = CFG[ph.key]
		local gap   = math.max(14, floor_(cfg.gap * D.gap_mul))
		local kmax  = math.min(4, cfg.kmax + D.kadd)
		local kmin  = math.min(kmax, cfg.kmin + floor_(D.kadd / 2))
		local p_row = math.min(88, cfg.p_row + D.prow_add)
		local reserved = {}
		local function reserve(a, b) reserved[#reserved+1] = { a, b } end
		local function free(a, b)
			for _, r in ipairs(reserved) do if a < r[2] and b > r[1] then return false end end
			return true
		end

		-- equipe medica, paciente e hospital
		local function pickup(kind, z)
			L.pickups[#L.pickups+1] = { id = #L.pickups + 1, kind = kind, phase = pi,
				x = P.LANE_C[rnd(5)], z = z }
			reserve(z - 22, z + 16)
		end
		pickup("team", ph.z0 + 140 + rnd(40))
		pickup("patient", ph.z0 + 300 + rnd(40))
		local zh = ph.z1 - 10
		L.hosp[pi] = { z = zh, phase = pi }
		reserve(zh - 36, ph.z1 + 2)
		reserve(ph.z0 - 5, ph.z0 + 40)

		-- transito intenso (fase 3): carros na contramao, travessias de pedestres e de animais.
		-- Entra antes dos obstaculos (que desviam dele) e usa um sorteio proprio, para nao mudar o resto.
		if ph.key == "comercio" or ph.key == "fazenda" then
			local rr = r or 1
			local ms = seed * 31 + 7 + rr * 977 + (pi - 3) * 131
			local function rnd2(n) ms = (ms * 16807) % 2147483647; return (math.floor(ms / 4096) % n) + 1 end
			local function place(before, after, fn)      -- acha um z livre e chama fn(z)
				for _ = 1, 400 do
					local zmin = (ph.key == "fazenda") and 60 or 110
					local zc = ph.z0 + zmin + rnd2(ph.z1 - ph.z0 - zmin - 70)
					if free(zc - before, zc + after) then
						reserve(zc - before, zc + after)
						fn(zc)
						return true
					end
				end
				return false
			end
			local function add(m)
				m.id = #L.movers + 1; m.phase = pi
				local info = P.MOVER[m.kind]
				m.rx, m.rz = info.rx, info.rz
				L.movers[m.id] = m
			end
			local function crosser(kind, zc, dir, trig_dist)
				local info = P.MOVER[kind]
				add({ kind = kind, z = zc, x0 = -dir * P.CROSS_X, dir = dir,
					v = info.v0 + (info.v1 - info.v0) * (rnd2(100) - 1) / 99,
					trig = zc - trig_dist, var = rnd2(4) })
			end

			if ph.key == "comercio" then
			local bichos = { "cachorro", "gato", "porco" }
			for i = 1, 3 + math.floor(rr / 3) do            -- animais atravessando (um de cada, depois sorteio)
				place(8, 8, function(zc)
					local kind = (i <= 3) and bichos[i] or bichos[rnd2(3)]
					crosser(kind, zc, (rnd2(2) == 1) and 1 or -1, 70 + rnd2(25))
				end)
			end
			for _ = 1, math.min(3, 2 + math.floor((rr - 1) / 3)) do      -- faixas de pedestres
				place(9, 9, function(zc)
					L.crossings[#L.crossings+1] = { z = zc }
					local dir = (rnd2(2) == 1) and 1 or -1
					crosser("pedestre", zc, dir, 80 + rnd2(25))
					if rnd2(100) <= 60 + 10 * rr then crosser("pedestre", zc + 1, -dir, 70 + rnd2(25)) end
				end)
			end
			for _ = 1, 3 + math.floor(rr / 4) do            -- carros na contramao
				place(22, 16, function(zc)
					local v = 13 + rnd2(5)
					local tau = 130 / (v + 24)
					local trig = zc - 24 * tau
					add({ kind = "carro", x = P.LANE_C[rnd2(5)], z0 = trig + 130, v = v, trig = trig, var = rnd2(4) })
				end)
			end
			else
				-- fazenda: bichos da roca atravessando e tratores/colheitadeiras na contramao
				local BICHOS = { "boi", "cavalo", "cobra", "javali", "ovelha", "galinha" }
				local off = rnd2(#BICHOS)
				local function travessia(kind, zc)
					local info = P.MOVER[kind]
					local dir = (rnd2(2) == 1) and 1 or -1
					local v = info.v0 + (info.v1 - info.v0) * (rnd2(100) - 1) / 99
					local alvo = (rnd2(100) - 50) / 10                -- x em que estara quando o carro chegar (-5..5)
					local d = 7.6 + dir * alvo                         -- quanto precisa andar ate la
					local dist = math.max(75 + rnd2(20), 24 * d / v + 12)
					add({ kind = kind, z = zc, x0 = -dir * 7.6, dir = dir, len = 2 * 7.6 + 1.2, v = v,
						trig = zc - dist, delay = math.max(0, dist / 24 - d / v), var = rnd2(4) })
				end
				local function veiculo(kind, lanes, zc)
					local info = P.MOVER[kind]
					local v = info.v0 + rnd2(info.v1 - info.v0 + 1) - 1
					local tau = 130 / (v + 24)
					local trig = zc - 24 * tau
					add({ kind = kind, x = P.LANE_C[lanes[rnd2(#lanes)]], z0 = trig + 130, v = v, trig = trig, var = rnd2(3) })
				end
				for i = 1, math.min(9, 5 + math.floor(rr / 2)) do
					place(7, 7, function(zc)
						local kind = (i <= #BICHOS) and BICHOS[(i + off - 2) % #BICHOS + 1] or BICHOS[rnd2(#BICHOS)]
						travessia(kind, zc)
					end)
				end
				for _ = 1, math.min(3, 1 + math.floor(rr / 3)) do
					place(22, 16, function(zc) veiculo("colheitadeira", { 1, 2, 4, 5 }, zc) end)
				end
				for _ = 1, math.min(4, 2 + math.floor(rr / 3)) do
					place(18, 12, function(zc) veiculo("trator", { 1, 2, 3, 4, 5 }, zc) end)
				end
			end
		end

		-- obstaculos e saltos (poucos)
		local z, lane_free = ph.z0 + 45, 3
		while z < ph.z1 - 60 do
			local t = rnd(100)
			if t <= p_row then
				if free(z - 4, z + 6) then
					lane_free = clamp(lane_free + rnd(3) - 2, 1, 5)
					local k = kmin + rnd(kmax - kmin + 1) - 1
					local lanes = {}
					for lane = 1, 5 do if lane ~= lane_free then lanes[#lanes+1] = lane end end
					for i = #lanes, 2, -1 do local j = rnd(i); lanes[i], lanes[j] = lanes[j], lanes[i] end
					for i = 1, math.min(k, #lanes) do
						obstacle(lanes[i], z, cfg.obst[rnd(#cfg.obst)])
					end
				end
				z = z + gap + rnd(10)
			elseif t <= p_row + cfg.p_special then
				local n = (rnd(2) == 1) and 8 or 12
				local barr = rnd(2) == 1
				local pitlen = (n == 8) and 11 or 15
				local span = 6 + 20 + n + (barr and (8 + 2 + 22) or (pitlen + 22))
				if free(z, z + span) then
					local zz = z + 6
					turbo(zz, 8); zz = zz + 12
					ramp(zz, n); zz = zz + n
					if barr then barrier(zz + 8) else pit(zz, pitlen) end
					reserve(z, z + span)
					z = z + span + 6
				else
					z = z + 24
				end
			else
				if cfg.mud then
					local len = 14 + rnd(8)
					if free(z - 4, z + len + 6) then mud(z, len); reserve(z - 4, z + len + 6) end
					z = z + len + 30
				else
					if free(z - 4, z + 14) then turbo(z, 8); reserve(z - 4, z + 14) end
					z = z + 30
				end
			end
		end
	end
	return L
end

---------------------------------------------------------------------
-- Cenario
---------------------------------------------------------------------
local function hash(a, b) return ((a * 73856093 + b * 19349663) % 4294967296) / 4294967296 end

-- Cenario fixo (igual em todas as rodadas): P.base[z][P.key(x,y)] = nome do no
function P.build_base()
	local map = {}
	local function put(x, y, z, name)
		local c = map[z]
		if not c then c = {}; map[z] = c end
		c[P.key(x, y)] = "rr_game:" .. name
	end

	local trees = {}   -- {x, z, kind}

	for z = P.Z_MIN, P.Z_MAX do
		local pi = P.phase_of(z)
		local ph = P.PHASES[pi]
		local key = ph.key

		-- pista (fossos, turbos e lama entram depois, em build_dyn)
		for x = -7, 7 do
			local name
			if key == "periferia" then
				name = (x == -2 or x == 2) and "terra_trilha" or "terra"
			elseif key == "fazenda" then
				name = (x == -3 or x == 3) and "estrada_fazenda_trilha" or "estrada_fazenda"
			else
				name = ((x == -3 or x == 3) and z % 8 < 4) and "pista_linha" or "pista"
			end
			put(x, 0, z, name)
		end

		-- laterais de cada cenario
		local lot, zin
		for _, sg in ipairs({ -1, 1 }) do
			local function at(k, y, name) put(sg * k, y, z, name) end

			if key == "cidade" then
				at(8, 0, "muro_concreto"); at(8, 1, "muro_concreto")
				for k = 9, 11 do at(k, 0, "calcada") end
				lot, zin = floor_((z - ph.z0) / 14), (z - ph.z0) % 14
				local filled = hash(lot, sg) > 0.5 and zin < 12
				local h = 6 + floor_(hash(lot, sg * 7) * 10)
				local v = 1 + floor_(hash(lot, sg * 3) * 4)
				for k = 12, 31 do
					if filled and k <= 19 then
						for y = 0, h do at(k, y, "predio_" .. v) end
					else
						at(k, 0, (k <= 13) and "calcada" or "grama")
					end
				end

			elseif key == "litoral" then
				at(8, 0, "mureta"); at(8, 1, "mureta")
				if sg < 0 then                              -- mar a esquerda
					for k = 9, 24 do at(k, 0, "areia") end
					for k = 25, 60 do at(k, 0, "agua"); at(k, -1, "agua_fundo") end
					if (z - ph.z0) % 11 == 5 then trees[#trees+1] = { -12, z, "palma" } end
				else                                         -- casas de praia a direita
					for k = 9, 10 do at(k, 0, "calcada") end
					lot, zin = floor_((z - ph.z0) / 14), (z - ph.z0) % 14
					local filled = zin < 11
					local v = 1 + floor_(hash(lot, 5) * 3)
					for k = 11, 31 do
						if filled and k >= 12 and k <= 17 then
							for y = 0, 4 do at(k, y, "casa_" .. v) end
							at(k, 5, "telhado")
						else
							at(k, 0, (k <= 11) and "calcada" or "areia")
						end
					end
				end

			elseif key == "comercio" then
				at(8, 0, "muro_concreto"); at(8, 1, "muro_concreto")
				for k = 9, 10 do at(k, 0, "calcada") end
				lot, zin = floor_((z - ph.z0) / 10), (z - ph.z0) % 10
				local filled = zin < 9
				local h = 7 + floor_(hash(lot, sg * 11) * 8)
				local v = 1 + floor_(hash(lot, sg * 5) * 4)
				for k = 11, 31 do
					if filled and k <= 18 then
						for y = 0, 3 do at(k, y, "loja_" .. v) end
						for y = 4, h do at(k, y, "predio_" .. v) end
					else
						at(k, 0, "calcada")
					end
				end

			elseif key == "fazenda" then
				local zr = z - ph.z0
				if zr >= (ph.z1 - ph.z0) - 34 then
					-- aldeia: terra batida dos dois lados (as ocas entram depois)
					for k = 8, 31 do at(k, 0, "terra") end
				else
					if z % 2 == 0 then at(8, 0, "cerca"); at(8, 1, "cerca") else at(8, 0, "grama") end
					for k = 9, 31 do at(k, 0, "grama") end
					lot, zin = floor_(zr / 30), zr % 30
					local kind = floor_(hash(lot, sg * 23) * 5)       -- 0/4 pasto, 1 milharal, 2 trigal, 3 celeiro
					if kind == 1 and zin >= 1 and zin <= 28 then
						for k = 10, 26 do
							if k % 6 ~= 0 then for y = 0, 2 do at(k, y, "milho") end end
						end
					elseif kind == 2 and zin >= 1 and zin <= 28 then
						for k = 10, 26 do for y = 0, 1 do at(k, y, "trigo") end end
					elseif kind == 3 then
						if zin >= 4 and zin <= 17 then
							for k = 13, 20 do for y = 0, 5 do at(k, y, "celeiro") end end
							if zin >= 9 and zin <= 11 then for y = 0, 3 do at(13, y, "celeiro_x") end end
							for y = 6, 9 do                               -- telhado de duas aguas
								for k = 13 + (y - 6), 20 - (y - 6) do at(k, y, "celeiro_teto") end
							end
						elseif zin >= 22 and zin <= 24 then              -- silo
							for k = 14, 16 do for y = 0, 9 do at(k, y, "silo") end end
						end
					end
					if (kind == 0 or kind == 4) and hash(z, sg * 13) > ((kind == 4) and 0.93 or 0.96) then
						trees[#trees+1] = { sg * (19 + floor_(hash(z, 3) * 9)), z, "arvore" }
					end
				end

			else -- periferia
				if z % 2 == 0 then at(8, 0, "cerca"); at(8, 1, "cerca") else at(8, 0, "grama") end
				for k = 9, 31 do at(k, 0, "grama") end
				lot, zin = floor_((z - ph.z0) / 24), (z - ph.z0) % 24
				if hash(lot, sg * 17) > 0.4 and zin >= 3 and zin <= 11 then
					for k = 12, 16 do for y = 0, 3 do at(k, y, "bloco") end end
					for k = 11, 17 do at(k, 4, "telhado") end
				elseif hash(z, sg * 13) > 0.955 then
					trees[#trees+1] = { sg * (19 + floor_(hash(z, 3) * 9)), z, "arvore" }
				end
			end
		end
	end

	-- palmeiras e arvores
	for _, t in ipairs(trees) do
		local x, z = t[1], t[2]
		if t[3] == "palma" then
			for y = 1, 5 do put(x, y, z, "tronco") end
			for dx = -2, 2 do for dz = -2, 2 do
				if math.abs(dx) + math.abs(dz) <= 2 and (dx ~= 0 or dz ~= 0) then put(x + dx, 6, z + dz, "palma") end
			end end
			put(x, 6, z, "palma"); put(x, 7, z, "palma")
		else
			for y = 1, 3 do put(x, y, z, "tronco") end
			for dx = -1, 1 do for dz = -1, 1 do for y = 4, 5 do put(x + dx, y, z + dz, "folha") end end end
		end
	end

	-- hospitais: portico com letreiro + predio ao lado da pista
	local letters = { "H", "O", "S", "P", "I", "T", "A", "L" }
	for _, phase in ipairs(P.PHASES) do
	  if phase.key ~= "fazenda" then
		local zh = phase.z1 - 10
		for y = 2, 9 do put(-8, y, zh, "hosp_branco"); put(8, y, zh, "hosp_branco") end
		for x = -8, 8 do put(x, 9, zh, "hosp_branco") end
		for i, ch in ipairs(letters) do put(-5 + i, 10, zh, "letra_" .. ch) end
		put(-7, 10, zh, "hosp_cruz"); put(7, 10, zh, "hosp_cruz")
		for z = zh - 9, zh + 9 do
			for x = 9, 18 do for y = 0, 13 do put(x, y, z, "hosp_fachada") end end
		end
		for _, d in ipairs({ { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			put(9, 8 + d[2], zh + d[1], "cruz_vermelha")
		end
	  end
	end

	-- aldeia indigena (destino da fase 5): portico de grafismos e penas, ocas de palha,
	-- a grande oca do paje com a fogueira na frente
	do
		local zv = P.PHASES[#P.PHASES].z1 - 10
		for y = 1, 9 do put(-8, y, zv, "grafismo"); put(8, y, zv, "grafismo") end
		for x = -8, 8 do put(x, 9, zv, "grafismo") end
		for i, ch in ipairs({ "A", "L", "D", "E", "I", "A" }) do put(-4 + i, 10, zv, "letra_" .. ch) end
		local penas = { "pena_vermelha", "pena_amarela", "pena_azul", "pena_vermelha" }
		for _, sx in ipairs({ -8, 8 }) do
			for i, nome in ipairs(penas) do put(sx, 9 + i, zv, nome) end
			put(sx * 7 / 8, 10, zv, "pena_amarela"); put(sx * 7 / 8, 11, zv, "pena_azul")
		end

		-- oca: piramide de palha em degraus, centro (cx, cz), raio r; porta voltada para a pista
		local function oca(cx, cz, r, band)
			local sx = (cx > 0) and -1 or 1                       -- lado da pista
			for y = 0, 2 * r - 1 do
				local rad = r - floor_(y / 2)
				for x = cx - rad, cx + rad do for z = cz - rad, cz + rad do
					put(x, y, z, "palha")
				end end
			end
			for y = 2 * r, 2 * r + 2 do put(cx, y, cz, "grafismo") end         -- mastro no topo
			put(cx, 2 * r + 3, cz, "pena_vermelha"); put(cx, 2 * r + 4, cz, "pena_amarela")
			local xd = cx + sx * r
			for z = cz - 1, cz + 1 do for y = 0, 1 do put(xd, y, z, "oca_porta") end end
			if band then                                            -- faixa de grafismo ao redor da base
				for x = cx - r, cx + r do for z = cz - r, cz + r do
					if (x == cx - r or x == cx + r or z == cz - r or z == cz + r)
						and not (x == xd and math.abs(z - cz) <= 1) then put(x, 1, z, "grafismo") end
				end end
			end
		end
		oca(17, zv, 6, true)                    -- oca do paje (a maior)
		oca(-15, zv - 8, 4); oca(-15, zv + 8, 4)
		oca(16, zv + 22, 4); oca(-15, zv + 24, 4)
		-- fogueira na frente da oca do paje, com toras em volta
		for x = 9, 10 do for z = zv - 1, zv + 0 do
			put(x, 0, z, "tronco"); put(x, 1, z, "fogo")
		end end
		put(9, 2, zv - 1, "fogo")
	end

	-- largada
	for x = -7, 7 do put(x, 0, 0, "chegada_" .. (((x) % 2 == 0) and "a" or "b")) end
	-- parede de fundo
	for x = -8, 8 do for y = 0, 4 do put(x, y, P.Z_MAX, "muro_concreto") end end
	return map
end

---------------------------------------------------------------------
-- Parte que muda a cada rodada: fossos, turbos, lama, rampas e obstaculos.
-- dyn[z][key] = nome do no, ou false (ar). Vale por cima de P.base.
---------------------------------------------------------------------
function P.build_dyn(L)
	local dyn = {}
	local function put(x, y, z, name)
		local c = dyn[z]
		if not c then c = {}; dyn[z] = c end
		c[P.key(x, y)] = name
	end
	for _, p in ipairs(L.pits) do
		for z = p.z0, p.z1 do for x = -7, 7 do put(x, 0, z, false) end end
	end
	for _, t in ipairs(L.turbos) do
		for z = t.z0, t.z1 do for x = -3, 3 do put(x, 0, z, "rr_game:turbo") end end
	end
	for _, m in ipairs(L.slows) do
		for z = m.z0, m.z1 do for x = -7, 7 do put(x, 0, z, "rr_game:lama") end end
	end
	for _, r in ipairs(L.ramps) do
		for k = 0, r.n - 1 do
			local zc, top = r.z0 + k, 1 + floor_(k / 4)
			for x = -3, 3 do
				put(x, top, zc, "rr_game:rampa_" .. (k % 4))
				for y = 1, top - 1 do put(x, y, zc, "rr_game:rampa_solida") end
			end
		end
	end
	for _, b in ipairs(L.boxes) do
		local xa, xb = b.ix or -7, (b.ix and b.ix + 1) or 7
		for x = xa, xb do for zz = b.iz, b.iz + 1 do for y = 1, 2 do put(x, y, zz, "rr_game:" .. b.node) end end end
	end
	for _, c in ipairs(L.crossings) do      -- faixa de pedestres: listras brancas ao longo da pista
		for zz = c.z - 1, c.z + 2 do
			for x = -7, 7, 2 do put(x, 0, zz, "rr_game:faixa") end
		end
	end
	return dyn
end

-- no que existe de fato em (x,y,z): nome ou nil (ar)
function P.node_at(x, y, z)
	local k = P.key(x, y)
	local d = P.dyn[z] and P.dyn[z][k]
	if d ~= nil then return d or nil end
	return P.base[z] and P.base[z][k]
end

-- rodada atual: P.round, P.level (logica) e P.dyn (nos)
function P.make_round(r)
	local level = P.generate(P.seed_of(r), r)
	return level, P.build_dyn(level)
end
function P.set_round(r)
	P.round = r
	P.level, P.dyn = P.make_round(r)
end

---------------------------------------------------------------------
-- Consultas de terreno
---------------------------------------------------------------------
local function floor_h(L, x, z)
	if x < -7.5 or x > 7.5 then return nil, 0 end
	for _, p in ipairs(L.pits) do
		if z >= p.a and z <= p.b then return nil, 0 end
	end
	for _, r in ipairs(L.ramps) do
		if x >= r.xa and x <= r.xb and z >= r.a and z < r.b then
			return (z - r.a) * P.SLOPE, P.SLOPE
		end
	end
	return 0, 0
end

local function box_top(L, x, z, ix, iz)
	local best, bb
	for _, b in ipairs(L.boxes) do
		if z >= b.z0 - iz and z <= b.z1 + iz and x >= b.x0 - ix and x <= b.x1 + ix then
			if not best or b.top > best then best, bb = b.top, b end
		end
	end
	return best, bb
end

local function on_turbo(L, x, z)
	for _, t in ipairs(L.turbos) do
		if x >= t.xa and x <= t.xb and z >= t.a and z <= t.b then return true end
	end
	return false
end

local function in_mud(L, z)
	for _, m in ipairs(L.slows) do
		if z >= m.a and z <= m.b then return true end
	end
	return false
end

---------------------------------------------------------------------
-- Estado e passo de fisica
---------------------------------------------------------------------
function P.new_state()
	local D = P.round_info(1)
	return {
		x = 0, y = 0, z = 3, vx = 0, vy = 0, speed = 10,
		grounded = true, airtime = 0, bonus = 0, dist = 0, base = 0, round = 1,
		lives = 3, invuln = 0, t = 0, cruise = D.cruise, vmax = D.vmax,
		finished = false, over = false, turbo = false, mud = false, siren = false,
		phase = 1, got = {}, delivered = {}, mt = {}, mhit = {},
	}
end

-- pontos = distancia total percorrida (todas as rodadas) + bonus
function P.score(s) return floor_(s.base + s.dist) + s.bonus end

-- recomeca na fase 1 com a dificuldade da rodada r (a pontuacao continua)
function P.start_round(s, r)
	local D = P.round_info(r)
	s.base = s.base + s.dist
	s.round, s.cruise, s.vmax = r, D.cruise, D.vmax
	s.z, s.x, s.y, s.vx, s.vy, s.speed = 3, 0, 0, 0, 0, 10
	s.dist, s.grounded, s.airtime = 0, true, 0
	s.finished, s.lives, s.invuln = false, 3, 1.5
	s.phase, s.got, s.delivered, s.mt, s.mhit = 1, {}, {}, {}, {}
end

-- o que falta fazer: "team" | "patient" | "hospital", com a posicao z
function P.target(L, s)
	for _, p in ipairs(L.pickups) do
		if p.phase == s.phase and not s.got[p.id] then return p.kind, p.z, p end
	end
	local H = L.hosp[s.phase]
	return "hospital", H and H.z or P.LENGTH, nil
end

-- ao voltar atras (respawn), os moveis que ainda nao tinham comecado a andar recomecam
local function reset_movers(L, s)
	for _, m in ipairs(L.movers) do
		if s.mt[m.id] and m.trig > s.z then s.mt[m.id] = nil; s.mhit[m.id] = nil end
	end
end

local function lose_life(s, ev)
	s.lives = s.lives - 1
	if s.lives <= 0 then
		s.over = true
		ev[#ev+1] = { t = "over" }
		return true
	end
	return false
end

local function crash(L, s, why, box, ev)
	ev[#ev+1] = { t = "crash", why = why }
	if lose_life(s, ev) then return end
	s.invuln = 2.0
	s.vx = 0
	if why == "queda" or (box and box.kind == "barr") then
		-- volta para antes do turbo/rampa mais recente da fase
		local zr
		for _, r in ipairs(L.ramps) do
			if r.a < s.z + 2 then zr = r.a - 16 end
		end
		local z0 = P.PHASES[s.phase].z0 + 3
		s.z = math.max(z0, zr or (s.z - 25))
		s.x, s.y, s.vy, s.speed, s.grounded = 0, 0, 0, 14, true
		reset_movers(L, s)
		ev[#ev+1] = { t = "respawn" }
	else
		s.speed = math.max(9, s.speed * 0.45)
	end
end

local function missed(L, s, p, ev)
	ev[#ev+1] = { t = "missed", kind = p.kind, id = p.id }
	if lose_life(s, ev) then return end
	s.z = math.max(P.PHASES[s.phase].z0 + 3, p.z - 40)
	s.x, s.y, s.vy, s.vx, s.speed, s.grounded = 0, 0, 0, 0, 12, true
	s.invuln = 2.0
	reset_movers(L, s)
	ev[#ev+1] = { t = "respawn" }
end

function P.step(L, s, inp, dt)
	local ev = {}
	if s.over then return ev end

	if s.finished then
		s.speed = math.max(0, s.speed - 14 * dt)
		s.z = math.min(P.Z_MAX - 3, s.z + s.speed * dt)
		s.vx = 0
		return ev
	end

	s.t = s.t + dt
	if s.invuln > 0 then s.invuln = s.invuln - dt end

	-- velocidade (so no chao)
	s.turbo, s.mud = false, false
	if s.grounded then
		local target = inp.down and 6 or (inp.up and (s.vmax or P.VMAX) or (s.cruise or P.CRUISE))
		if s.speed < target then
			s.speed = math.min(target, s.speed + (inp.down and 22 or (inp.up and 8 or 4)) * dt)
		else
			s.speed = math.max(target, s.speed - (inp.down and 22 or 6) * dt)
		end
		if on_turbo(L, s.x, s.z) then
			s.speed = math.min(P.TURBO_MAX, s.speed + 40 * dt)
			s.turbo = true
		end
		if in_mud(L, s.z) then
			s.mud = true
			if s.speed > P.MUD_MAX then s.speed = math.max(P.MUD_MAX, s.speed - 26 * dt) end
		end
	end

	-- direcao
	local steer = (inp.right and 1 or 0) - (inp.left and 1 or 0)
	local vtarget = steer * 10.5 * (s.grounded and 1 or 0.6)
	s.vx = s.vx + clamp(vtarget - s.vx, -50 * dt, 50 * dt)

	s.x = s.x + s.vx * dt
	s.z = s.z + s.speed * dt
	if s.z > s.dist then s.dist = s.z end
	if s.x > P.WALL_X then
		s.x = P.WALL_X; if s.vx > 0 then s.vx = 0 end
		s.speed = math.max(5, s.speed - 8 * dt)
	elseif s.x < -P.WALL_X then
		s.x = -P.WALL_X; if s.vx < 0 then s.vx = 0 end
		s.speed = math.max(5, s.speed - 8 * dt)
	end

	-- colisoes
	local fh, slope = floor_h(L, s.x, s.z)
	if s.invuln <= 0 then
		local tb, box = box_top(L, s.x, s.z, 0.75, 1.1)
		if tb and tb - s.y > 0.35 then
			crash(L, s, "obstaculo", box, ev)
			if s.over then return ev end
			fh, slope = floor_h(L, s.x, s.z)
		elseif fh and fh - s.y > 0.55 then
			crash(L, s, "rampa", nil, ev)
			if s.over then return ev end
			fh, slope = floor_h(L, s.x, s.z)
		end
	end

	-- vertical
	local g = fh
	local bt = box_top(L, s.x, s.z, 0.3, 0.8)
	if bt and (not g or bt > g) then g, slope = bt, 0 end

	s.vy = s.vy - P.GRAV * dt
	s.y = s.y + s.vy * dt
	if g and s.y <= g + 1e-3 then
		if not s.grounded then
			if s.airtime > 0.45 and s.vy < -2 then
				local pts = floor_(s.airtime * 100 * (s.siren and 1.5 or 1))
				s.bonus = s.bonus + pts
				ev[#ev+1] = { t = "jump", air = s.airtime, pts = pts }
			end
			ev[#ev+1] = { t = "land" }
		end
		s.y = g
		s.vy = (slope > 0) and slope * s.speed or 0
		s.grounded, s.airtime = true, 0
	else
		if s.grounded then s.grounded, s.airtime = false, 0 end
		s.airtime = s.airtime + dt
	end

	if s.y < -10 then
		crash(L, s, "queda", nil, ev)
		if s.over then return ev end
	end

	-- fase atual
	local pi = P.phase_of(s.z)
	if pi ~= s.phase then
		s.phase = pi
		ev[#ev+1] = { t = "phase", phase = pi }
	end

	-- transito: carros na contramao, pedestres e animais atravessando
	for _, m in ipairs(L.movers) do
		if m.phase == s.phase and not s.mhit[m.id] then
			local t0 = s.mt[m.id]
			if not t0 and s.z >= m.trig then
				t0 = s.t + (m.delay or 0)
				s.mt[m.id] = t0
				ev[#ev+1] = { t = "mover", kind = m.kind, id = m.id }
			end
			if t0 and s.t >= t0 and s.invuln <= 0 and s.y < 1.4 then
				local mx, mz = P.mover_pos(m, t0, s.t)
				if mx and math.abs(mz - s.z) < m.rz and math.abs(mx - s.x) < m.rx then
					s.mhit[m.id] = true
					ev[#ev+1] = { t = "mover_hit", kind = m.kind, id = m.id }
					crash(L, s, "transito", nil, ev)
					if s.over then return ev end
					break
				end
			end
		end
	end

	-- equipe medica / paciente
	for _, p in ipairs(L.pickups) do
		if p.phase == s.phase and not s.got[p.id] then
			if math.abs(s.z - p.z) < 2.5 and math.abs(s.x - p.x) < 2.1 then
				s.got[p.id] = true
				local pts = floor_(200 * (s.siren and 1.5 or 1))
				s.bonus = s.bonus + pts
				ev[#ev+1] = { t = "pickup", kind = p.kind, id = p.id, pts = pts }
			elseif s.z > p.z + 8 then
				missed(L, s, p, ev)
				return ev
			end
		end
	end

	-- hospital
	local H = L.hosp[s.phase]
	if H and not s.delivered[s.phase] and s.z >= H.z then
		s.delivered[s.phase] = true
		local pts = floor_((500 + s.lives * 100) * (s.siren and 1.5 or 1))
		s.bonus = s.bonus + pts
		s.lives = 3
		ev[#ev+1] = { t = "delivered", phase = s.phase, pts = pts }
		if s.phase == #P.PHASES then
			local bonus = 500 * s.round
			s.bonus = s.bonus + bonus
			s.finished = true
			ev[#ev+1] = { t = "round_end", round = s.round, pts = bonus }
		end
	end
	return ev
end

---------------------------------------------------------------------
-- Piloto automatico (testa o nivel e serve de demo: /piloto)
---------------------------------------------------------------------
-- custo de estar na faixa x=c quando o transito passar (previsao para os proximos 4,5 s)
local function mover_cost(L, s, c, zmax)
	local cost = 0
	local spd = math.max(s.speed, 10)
	for _, m in ipairs(L.movers) do
		if m.phase == s.phase and not s.mhit[m.id] then
			local zref = P.MOVER[m.kind].veiculo and m.z0 or m.z
			if zref > s.z - 8 and m.trig < s.z + 180 then
				local t0 = s.mt[m.id] or (s.t + math.max(0, m.trig - s.z) / spd + (m.delay or 0))
				for k = 0, 18 do
					local tau = k * 0.25
					local pz = s.z + spd * tau
					local dxl = c - s.x                       -- a troca de faixa leva tempo: ~7 m/s de lado
					local px = s.x + clamp(dxl, -7 * math.max(0, tau - 0.1), 7 * math.max(0, tau - 0.1))
					local mx, mz = P.mover_pos(m, t0, s.t + tau)
					if zmax and pz > zmax then break end     -- depois da pessoa a rota e replanejada
					if mx and s.t + tau >= t0 and math.abs(mz - pz) < m.rz + 2.0 and math.abs(px - mx) < m.rx + 1.3 then
						cost = cost + ((tau < 2.4) and 1e5 or 2)
						break
					end
				end
			end
		end
	end
	return cost
end

function P.bot_input(L, s)
	local brake = false
	local want_x, up = nil, s.speed < (s.cruise or P.CRUISE) + 3

	-- pessoa a buscar logo a frente tem prioridade sobre alinhar com a rampa
	local pending
	for _, p in ipairs(L.pickups) do
		if p.phase == s.phase and not s.got[p.id] and p.z > s.z - 3 and p.z < s.z + 60 then pending = p; break end
	end
	for _, r in ipairs(L.ramps) do
		if s.z > r.a - 45 and s.z < r.b + 35 and not (pending and pending.z < r.a) then want_x, up = 0, true end
	end

	if not want_x then
		local rows, seen = {}, {}
		for _, b in ipairs(L.boxes) do
			if b.z1 + 1.5 > s.z and b.z0 - 1.5 < s.z + 30 + s.speed * 0.4 then
				local k = b.iz
				if not seen[k] then seen[k] = { z = k, list = {} }; rows[#rows+1] = seen[k] end
				table.insert(seen[k].list, b)
			end
		end
		table.sort(rows, function(a, b) return a.z < b.z end)

		local pk
		for _, p in ipairs(L.pickups) do
			if p.phase == s.phase and not s.got[p.id] and p.z > s.z - 3 and p.z < s.z + 60 then pk = p; break end
		end

		-- a pessoa vem antes da proxima linha de obstaculos: va direto nela
		if pk and (#rows == 0 or rows[1].z - 1.5 > pk.z + 6) and mover_cost(L, s, pk.x, pk.z + 6) < 1 then
			local err = pk.x - s.x
			local inp = { up = up }
			if err > 0.3 + math.max(0, s.vx) * 0.1 then inp.right = true
			elseif err < -0.3 + math.min(0, s.vx) * 0.1 then inp.left = true end
			return inp
		end

		local best, bc
		for c = -6.5, 6.5, 0.5 do
			local cost = math.abs(c - s.x) * 0.5 + mover_cost(L, s, c, pk and pk.z + 6)
			if pk then cost = cost + math.abs(c - pk.x) * 4 end
			for i = 1, math.min(3, #rows) do
				local blocked = false
				for _, b in ipairs(rows[i].list) do
					if c > b.x0 - 1.15 and c < b.x1 + 1.15 then blocked = true; break end
				end
				if blocked then cost = cost + ((i == 1) and 1e6 or (i == 2 and 6 or 3)) end
			end
			if not bc or cost < bc then best, bc = c, cost end
		end
		want_x = best or s.x
		-- nenhuma faixa livre do transito: freia e espera passar
		if mover_cost(L, s, want_x, pk and pk.z + 6) >= 1e5 then brake = true end
	end

	local err = want_x - s.x
	local inp = { up = up and not brake, down = brake or nil }
	if err > 0.3 + math.max(0, s.vx) * 0.1 then inp.right = true
	elseif err < -0.3 + math.min(0, s.vx) * 0.1 then inp.left = true end
	return inp
end

P.base = P.build_base()
P.set_round(1)

return P
