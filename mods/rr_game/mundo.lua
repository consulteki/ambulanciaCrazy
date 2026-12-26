-- mundo.lua: escreve a pista no mapa e troca de rodada reescrevendo so o que muda.
--
-- O cenario fixo (P.base) e escrito pelo mapgen. O que muda a cada rodada
-- (obstaculos, rampas, fossos, turbos, lama = P.dyn) e comparado com a rodada
-- anterior e so as diferencas sao reescritas no mapa ja gerado.
local P = rr_game.P
local M = {}

local WP = minetest.get_worldpath()
M.STAMP = WP .. "/mundo.txt"

local cids = {}
local function cid(name)
	local c = cids[name]
	if not c then c = minetest.get_content_id(name); cids[name] = c end
	return c
end
local AIR = minetest.CONTENT_AIR

---------------------------------------------------------------------
-- Mapgen
---------------------------------------------------------------------
minetest.register_on_generated(function(minp, maxp)
	if maxp.z < P.Z_MIN or minp.z > P.Z_MAX or minp.y > 24 or maxp.y < -4
	   or minp.x > 34 or maxp.x < -62 then
		return
	end
	local vm, emin, emax = minetest.get_mapgen_object("voxelmanip")
	local data = vm:get_data()
	local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
	local function paint(col, z)
		for key, name in pairs(col) do
			local x, y = P.unkey(key)
			if x >= minp.x and x <= maxp.x and y >= minp.y and y <= maxp.y then
				data[area:index(x, y, z)] = name and cid(name) or AIR
			end
		end
	end
	for z = math.max(minp.z, P.Z_MIN), math.min(maxp.z, P.Z_MAX) do
		if P.base[z] then paint(P.base[z], z) end
		if P.dyn[z] then paint(P.dyn[z], z) end   -- por cima do cenario fixo
	end
	vm:set_data(data)
	vm:calc_lighting()
	vm:write_to_map()
end)

---------------------------------------------------------------------
-- Marca do mundo: versao do cenario e rodada gravada no mapa
---------------------------------------------------------------------
local function read_stamp()
	local f = io.open(M.STAMP, "r")
	if not f then return nil end
	local t = {}
	for line in f:lines() do
		local k, v = line:match("^(%w+)=(.*)$")
		if k then t[k] = tonumber(v) or v end
	end
	f:close()
	return t
end

-- sem argumentos: mapa limpo na rodada atual. Com (de, para): troca em andamento;
-- se o jogo for fechado no meio, o proximo inicio refaz o trecho (ver M.repair)
local function write_stamp(from, to)
	local f = io.open(M.STAMP, "w")
	if f then
		if from then
			f:write("versao=", P.VERSION, "\nrodada=", from, "\ndestino=", to, "\n")
		else
			f:write("versao=", P.VERSION, "\nrodada=", P.round, "\n")
		end
		f:close()
	end
end
M.write_stamp = write_stamp

local stamp = read_stamp()
if not stamp then
	write_stamp()                       -- mundo novo: rodada 1
elseif stamp.versao ~= P.VERSION then
	minetest.log("warning", "[rr_game] mapa salvo e de uma versao antiga do cenario: "
		.. "apague map.sqlite do mundo (o jogar.sh faz isso sozinho)")
elseif stamp.destino and stamp.rodada then
	-- a troca de rodada foi interrompida: o mapa esta metade em cada rodada
	M.repair_from, M.repair_to = stamp.rodada, stamp.destino
	P.set_round(stamp.destino)
elseif stamp.rodada and stamp.rodada ~= P.round then
	P.set_round(stamp.rodada)           -- o mapa salvo ainda esta na rodada em que parou
end

---------------------------------------------------------------------
-- Troca de rodada
---------------------------------------------------------------------
local SEG = 96
M.busy = false

-- lista de {x,y,z,nome|false} onde o mapa muda de old_dyn para new_dyn
local function diff(old_dyn, new_dyn)
	local out = {}
	local function effective(dyn, z, key)
		local d = dyn[z] and dyn[z][key]
		if d ~= nil then return d end
		return (P.base[z] and P.base[z][key]) or false
	end
	local zs = {}
	for z in pairs(old_dyn) do zs[z] = true end
	for z in pairs(new_dyn) do zs[z] = true end
	for z in pairs(zs) do
		local keys = {}
		for k in pairs(old_dyn[z] or {}) do keys[k] = true end
		for k in pairs(new_dyn[z] or {}) do keys[k] = true end
		for k in pairs(keys) do
			local a, b = effective(old_dyn, z, k), effective(new_dyn, z, k)
			if a ~= b then
				local x, y = P.unkey(k)
				out[#out+1] = { x, y, z, b }
			end
		end
	end
	return out
end

-- escreve as mudancas por trechos de SEG nos de comprimento (sem travar o servidor)
local function apply(changes, done)
	local segs, order = {}, {}
	for _, c in ipairs(changes) do
		local k = math.floor(c[3] / SEG)
		if not segs[k] then segs[k] = {}; order[#order+1] = k end
		table.insert(segs[k], c)
	end
	table.sort(order)
	local i = 0
	local function step()
		i = i + 1
		local list = segs[order[i]]
		if not list then return done() end
		local x0, y0, z0, x1, y1, z1 = 1e9, 1e9, 1e9, -1e9, -1e9, -1e9
		for _, c in ipairs(list) do
			x0, y0, z0 = math.min(x0, c[1]), math.min(y0, c[2]), math.min(z0, c[3])
			x1, y1, z1 = math.max(x1, c[1]), math.max(y1, c[2]), math.max(z1, c[3])
		end
		local vm = minetest.get_voxel_manip()
		local emin, emax = vm:read_from_map({ x = x0, y = y0, z = z0 }, { x = x1, y = y1, z = z1 })
		local data = vm:get_data()
		local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
		for _, c in ipairs(list) do
			data[area:index(c[1], c[2], c[3])] = c[4] and cid(c[4]) or AIR
		end
		vm:set_data(data)
		vm:write_to_map(true)
		minetest.after(0, step)
	end
	step()
end

-- leva o mundo para a rodada r; cb() quando o mapa estiver pronto
function M.goto_round(r, cb)
	cb = cb or function() end
	if M.busy then M.queued = { r = r, cb = cb }; return end
	if P.round == r then return cb() end
	M.busy = true

	local old_dyn = P.dyn
	local new_level, new_dyn = P.make_round(r)
	local changes = diff(old_dyn, new_dyn)

	local finished = false
	local function finish()
		if finished then return end
		finished = true
		local from = P.round
		P.round, P.level, P.dyn = r, new_level, new_dyn
		write_stamp(from, r)            -- marca "em andamento" ate o mapa ficar pronto
		apply(changes, function()
			write_stamp()
			M.busy = false
			cb()
			local q = M.queued
			M.queued = nil
			if q then M.goto_round(q.r, q.cb) end
		end)
	end

	if #changes == 0 then return finish() end
	local x0, y0, z0, x1, y1, z1 = 1e9, 1e9, 1e9, -1e9, -1e9, -1e9
	for _, c in ipairs(changes) do
		x0, y0, z0 = math.min(x0, c[1]), math.min(y0, c[2]), math.min(z0, c[3])
		x1, y1, z1 = math.max(x1, c[1]), math.max(y1, c[2]), math.max(z1, c[3])
	end
	-- garante que todos os trechos existem no mapa antes de reescrever
	minetest.emerge_area({ x = x0, y = y0, z = z0 }, { x = x1, y = y1, z = z1 },
		function(_, _, remaining) if remaining == 0 then finish() end end)
	minetest.after(20, finish)    -- seguranca
end

-- refaz tudo que as rodadas from/to tocam para o que a rodada atual (P.dyn) manda.
-- Usado quando uma troca foi interrompida e o mapa ficou misturado.
function M.repair(from, to, cb)
	cb = cb or function() end
	M.busy = true
	local _, old_dyn = P.make_round(from)
	local changes, seen = {}, {}
	local function add(dyn)
		for z, col in pairs(dyn) do
			for key in pairs(col) do
				local id = z .. ":" .. key
				if not seen[id] then
					seen[id] = true
					local x, y = P.unkey(key)
					changes[#changes+1] = { x, y, z, P.node_at(x, y, z) or false }
				end
			end
		end
	end
	add(old_dyn)
	add(P.dyn)
	minetest.log("action", string.format("[rr_game] troca %d->%d interrompida: refazendo %d nos", from, to, #changes))
	local done = false
	local function go()
		if done then return end
		done = true
		apply(changes, function()
			write_stamp()
			M.busy = false
			cb()
			local q = M.queued
			M.queued = nil
			if q then M.goto_round(q.r, q.cb) end
		end)
	end
	minetest.emerge_area({ x = -64, y = -4, z = P.Z_MIN - 2 }, { x = 34, y = 24, z = P.Z_MAX + 2 },
		function(_, _, remaining) if remaining == 0 then go() end end)
	minetest.after(60, go)
end

if M.repair_from then
	M.busy = true                       -- jogadores esperam o conserto terminar
	minetest.after(0, function() M.repair(M.repair_from, M.repair_to) end)
end

M.diff = diff
return M
