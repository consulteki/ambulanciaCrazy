-- Autoteste (servidor com rr_selftest=true, sem janela):
--  1. piloto automatico joga varias rodadas seguidas e mostra ate onde chega
--  2. ranking: ordem, Top 10, empate e arquivo
--  3. mapa: conferencia do mapgen e da troca de rodada (nos escritos = nos esperados)
local P, M, R = rr_game.P, rr_game.M, rr_game.R

local function log(msg) minetest.log("action", "[rr_selftest] " .. msg) end

---------------------------------------------------------------------
-- 1. piloto automatico por varias rodadas
---------------------------------------------------------------------
local TRACE
do
	local tr = minetest.settings:get("rr_selftest_trace")
	if tr then local a, b, c = tr:match("(%d+),(%d+),?(%d*)"); TRACE = { tonumber(a), tonumber(b), tonumber(c) } end
end
local ROUNDS = tonumber(minetest.settings:get("rr_selftest_rodadas")) or 6

local function level_stats(r)
	local L = P.generate(P.seed_of(r), r)
	local per = { 0, 0, 0, 0, 0 }
	for _, b in ipairs(L.boxes) do per[P.phase_of(b.iz)] = per[P.phase_of(b.iz)] + 1 end
	local mv = {}
	for _, m in ipairs(L.movers) do mv[m.kind] = (mv[m.kind] or 0) + 1 end
	log(string.format("rodada %d: %d obstaculos (%d/%d/%d/%d/%d por fase), %d rampas, %d turbos, %d lamas",
		r, #L.boxes, per[1], per[2], per[3], per[4], per[5], #L.ramps, #L.turbos, #L.slows))
	if minetest.settings:get_bool("rr_selftest_dump") and r == (tonumber(minetest.settings:get("rr_selftest_dump_round")) or 1) then
		for _, p in ipairs(L.pickups) do if p.phase == (tonumber(minetest.settings:get("rr_selftest_dump_phase")) or 3) then log(string.format("   pessoa %s z=%d x=%.1f", p.kind, p.z, p.x)) end end
		for _, m in ipairs(L.movers) do
			log(string.format("   mover %d %s z=%.0f trig=%.0f v=%.1f x=%.1f", m.id, m.kind, m.z or m.z0, m.trig, m.v, m.x or m.x0))
		end
		for _, b in ipairs(L.boxes) do if P.phase_of(b.iz) == (tonumber(minetest.settings:get("rr_selftest_dump_phase")) or 3) then log(string.format("   obst z=%d x=%d", b.iz, b.ix or 0)) end end
	end
	log(string.format("   transito fase 3: %d carros, %d pedestres (%d faixas), %d cachorros, %d gatos, %d porcos",
		mv.carro or 0, mv.pedestre or 0, #L.crossings, mv.cachorro or 0, mv.gato or 0, mv.porco or 0))
	log(string.format("   fazenda fase 5: %d tratores, %d colheitadeiras, %d bois, %d cavalos, %d cobras, %d javalis, %d ovelhas, %d galinhas",
		mv.trator or 0, mv.colheitadeira or 0, mv.boi or 0, mv.cavalo or 0, mv.cobra or 0, mv.javali or 0, mv.ovelha or 0, mv.galinha or 0))
	return L
end

local function run_bot()
	local s = P.new_state()
	local L = level_stats(1)
	local dt, t = 1 / 30, 0
	local crashes, jumps, round_t0 = {}, 0, 0
	local lost = false
	while t < 3000 do
		local inp = P.bot_input(L, s)
		if TRACE and s.round == (TRACE[3] or 1) and s.z >= TRACE[1] and s.z <= TRACE[2] and math.floor(t * 4) ~= math.floor((t - dt) * 4) then
			log(string.format("   trace t=%.1f z=%.0f x=%.1f spd=%.1f %s%s%s", s.t, s.z, s.x, s.speed,
				inp.left and "L" or "", inp.right and "R" or "", inp.down and " FREIA" or ""))
		end
		for _, e in ipairs(P.step(L, s, inp, dt)) do
			if e.t == "crash" then
				crashes[#crashes+1] = string.format("r%d batida/queda (%s) z=%.0f fase %d", s.round, e.why, s.z, s.phase)
			elseif e.t == "jump" then jumps = jumps + 1
			elseif e.t == "missed" then
				crashes[#crashes+1] = string.format("r%d perdeu pessoa z=%.0f", s.round, s.z)
			elseif e.t == "round_end" then
				log(string.format("bot: rodada %d completa em %.0fs, pontos=%d, vidas=%d", e.round, s.t - round_t0,
					P.score(s), s.lives))
				round_t0 = s.t
				if e.round >= ROUNDS then
					log(string.format("bot: parou na rodada %d (limite do teste), pontos=%d", e.round, P.score(s)))
					for _, c in ipairs(crashes) do log("bot: " .. c) end
					log("bot: saltos=" .. jumps)
					return
				end
				P.start_round(s, e.round + 1)
				L = level_stats(e.round + 1)
			elseif e.t == "over" then
				lost = true
			end
		end
		if lost then
			log(string.format("bot: PERDEU na rodada %d, fase %d (z=%.0f), pontos=%d", s.round, s.phase, s.z, P.score(s)))
			for _, c in ipairs(crashes) do log("bot: " .. c) end
			return
		end
		t = t + dt
	end
	log("bot: tempo esgotado")
end

-- percorre so uma fase (a do transito) em cada rodada, com o piloto automatico, contando as batidas
local function stress_fase(fi)
	for r = 1, ROUNDS do
		P.set_round(r)
		local L = P.level
		local s = P.new_state()
		P.start_round(s, r)
		s.lives = 99
		s.phase, s.z = fi, P.PHASES[fi].z0 + 3
		for _, p in ipairs(L.pickups) do if p.phase < fi then s.got[p.id] = true end end
		for i = 1, fi - 1 do s.delivered[i] = true end
		local dt, n_trans, n_obst, n_miss = 1 / 30, 0, 0, 0
		local t, done = 0, false
		while t < 400 and not done do
			for _, e in ipairs(P.step(L, s, P.bot_input(L, s), dt)) do
				if e.t == "crash" then
					if e.why == "transito" then n_trans = n_trans + 1 else n_obst = n_obst + 1 end
				elseif e.t == "missed" then n_miss = n_miss + 1
				elseif e.t == "delivered" and e.phase == fi then done = true
				end
			end
			t = t + dt
		end
		log(string.format("fase %d, rodada %d: %s em %.0fs, batidas no transito=%d, em obstaculos=%d, pessoas perdidas=%d",
			fi, r, done and "entregou" or "NAO ENTREGOU", t, n_trans, n_obst, n_miss))
	end
	P.set_round(1)
end

---------------------------------------------------------------------
-- 2. ranking
---------------------------------------------------------------------
local function test_ranking()
	local old = R.FILE
	R.FILE = minetest.get_worldpath() .. "/ranking_teste.txt"
	local f = io.open(R.FILE, "w"); if f then f:close() end   -- comeca vazio
	local ok = true
	local function check(cond, what) if not cond then ok = false; log("ranking: FALHOU " .. what) end end

	local _, pos = R.add("Ana", 500, 1, 2); check(pos == 1, "primeiro lugar")
	local list; list, pos = R.add("Bruno", 900, 1, 3); check(pos == 1 and list[2].nome == "Ana", "ordem")
	list, pos = R.add("Carla", 900, 2, 1); check(pos == 2, "empate: quem chegou antes fica na frente")
	for i = 1, 12 do R.add("J" .. i, 1000 + i, 1, 1) end
	list, pos = R.add("Fraco", 10, 1, 1); check(pos == nil and #list == 10, "fora do top 10")
	check(#R.load() == 10 and R.load()[1].pontos == 1012, "so 10 gravados, melhor no topo")
	check(R.cutoff() == 1004, "pontos de corte = " .. R.cutoff())
	local n1 = R.clean_name("  Jo|ao\n da   Silva Pereira Santos ")
	check(n1 == "Jo ao da Silva", "nome limpo: [" .. n1 .. "]")
	local n2 = R.clean_name("Zé do Pão e Água Fresca")
	check(n2 == "Zé do Pão e Ág", "acentos: [" .. n2 .. "]")
	local f2 = io.open(R.FILE, "w"); if f2 then f2:close() end
	R.FILE = old
	log("ranking: " .. (ok and "OK" or "COM FALHAS"))
end

---------------------------------------------------------------------
-- 3. mapa
---------------------------------------------------------------------
-- confere que o mapa tem exatamente P.node_at nos pontos onde base/dyn atual/anteriores tocam
local function verify(extra_dyns, label)
	local miss, n = 0, 0
	local function check(x, y, z)
		n = n + 1
		local want = P.node_at(x, y, z) or "air"
		local got = minetest.get_node({ x = x, y = y, z = z }).name
		if got ~= want then
			miss = miss + 1
			if miss <= 5 then log(string.format("%s: divergente (%d,%d,%d): esperado %s, achou %s", label, x, y, z, want, got)) end
		end
	end
	for z, col in pairs(P.base) do
		for key in pairs(col) do local x, y = P.unkey(key); check(x, y, z) end
	end
	local function scan(dyn)
		for z, col in pairs(dyn) do
			for key in pairs(col) do local x, y = P.unkey(key); check(x, y, z) end
		end
	end
	scan(P.dyn)
	for _, d in ipairs(extra_dyns or {}) do scan(d) end
	log(string.format("%s: %d nos conferidos, divergentes = %d", label, n, miss))
	return miss
end

local function test_world(done)
	local t0 = os.clock()
	minetest.emerge_area({ x = -64, y = -4, z = P.Z_MIN - 2 }, { x = 34, y = 24, z = P.Z_MAX + 2 },
		function(_, _, remaining)
			if remaining > 0 then return end
			log(string.format("mundo gerado em %.1fs", os.clock() - t0))
			verify(nil, "mapgen (rodada " .. P.round .. ")")
			local seen = { P.dyn }
			local seq = { 2, 3, 1 }
			local i = 0
			local function nxt()
				i = i + 1
				if i > #seq then
					-- troca interrompida: mapa misturado entre rodada 2 e a atual, marca "em andamento"
					local cur = P.round
					local _, other = P.make_round(cur == 2 and 3 or 2)
					local n = 0
					for z, col in pairs(other) do
						for key, name in pairs(col) do
							local x, y = P.unkey(key)
							minetest.swap_node({ x = x, y = y, z = z }, { name = name or "air" })
							n = n + 1
						end
					end
					for z, col in pairs(P.dyn) do
						for key in pairs(col) do
							if (z + key) % 3 == 0 then
								local x, y = P.unkey(key)
								minetest.swap_node({ x = x, y = y, z = z }, { name = "air" })
							end
						end
					end
					log(string.format("interrupcao simulada: %d nos de outra rodada colocados no mapa", n))
					local before = verify(nil, "mapa corrompido")
					M.write_stamp(cur == 2 and 3 or 2, cur)
					M.repair(cur == 2 and 3 or 2, cur, function()
						local after = verify(seen, "apos o conserto")
						log(before > 0 and after == 0 and "conserto de troca interrompida: OK" or "conserto de troca interrompida: FALHOU")
						done()
					end)
					return
				end
				local r, t1 = seq[i], os.clock()
				M.goto_round(r, function()
					log(string.format("troca para a rodada %d em %.2fs", r, os.clock() - t1))
					verify(seen, "rodada " .. r)
					seen[#seen+1] = P.dyn
					minetest.after(0, nxt)
				end)
			end
			nxt()
		end)
end

-- diagnostico: confere um mundo ja jogado (copia da pasta do mundo) contra a rodada da marca
if minetest.settings:get_bool("rr_verify_mundo") then
	log(string.format("verificando mundo salvo: versao %d, marca na rodada %d", P.VERSION, P.round))
	minetest.after(0.5, function()
		minetest.emerge_area({ x = -64, y = -4, z = P.Z_MIN - 2 }, { x = 34, y = 24, z = P.Z_MAX + 2 },
			function(_, _, remaining)
				if remaining > 0 then return end
				local others = {}
				for r = 1, 8 do local _, d = P.make_round(r); others[r] = d end
				local n, kinds, samples, rounds = 0, {}, {}, {}
				local function eff(dyn, x, y, z)
					local d = dyn[z] and dyn[z][P.key(x, y)]
					if d ~= nil then return d or "air" end
					return (P.base[z] and P.base[z][P.key(x, y)]) or "air"
				end
				local function check(x, y, z)
					local want = P.node_at(x, y, z) or "air"
					local got = minetest.get_node({ x = x, y = y, z = z }).name
					n = n + 1
					if got ~= want then
						local kind = (got == "air") and "faltando" or (want == "air" and "sobrando" or "trocado")
						local ph = P.phase_of(z)
						local k = kind .. " fase " .. tostring(ph)
						kinds[k] = (kinds[k] or 0) + 1
						local m = {}
						for r = 1, 8 do if eff(others[r], x, y, z) == got then m[#m+1] = r end end
						local mk = table.concat(m, ",")
						rounds[mk] = (rounds[mk] or 0) + 1
						if #samples < 8 and kind ~= "trocado" then samples[#samples+1] = string.format("(%d,%d,%d) esperado %s, achou %s", x, y, z, want, got) end
					end
				end
				local seen = {}
				local function scan(col_by_z)
					for z, col in pairs(col_by_z) do for key in pairs(col) do
						local x, y = P.unkey(key); local id = x .. "," .. y .. "," .. z
						if not seen[id] then seen[id] = true; check(x, y, z) end
					end end
				end
				scan(P.base)
				for r = 1, 8 do scan(others[r]) end
				log(string.format("mundo salvo: %d nos conferidos", n))
				for k, c in pairs(kinds) do log(string.format("   %s: %d", k, c)) end
				for k, c in pairs(rounds) do log(string.format("   igual as rodadas [%s]: %d", k, c)) end
				for _, s in ipairs(samples) do log("   " .. s) end
				minetest.request_shutdown("verificacao")
			end)
	end)
	return
end

log(string.format("versao do cenario %d, mundo na rodada %d", P.VERSION, P.round))
run_bot()
stress_fase(3)
stress_fase(5)
test_ranking()
minetest.after(0.5, function()
	test_world(function()
		local f = io.open(M.STAMP, "r")
		local txt = f and f:read("*a"):gsub("\n", " ") or "ausente"
		if f then f:close() end
		log("marca do mundo: " .. txt)
		minetest.request_shutdown("selftest ok")
	end)
end)
