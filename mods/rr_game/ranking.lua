-- ranking.lua: Top 10 de pontuacoes, gravado em ranking.txt na pasta do mundo.
-- Uma linha por registro:  pontos|rodada|fase|data|nome
local R = {}
R.MAX = 10
R.NAME_MAX = 14
R.FILE = minetest.get_worldpath() .. "/ranking.txt"

-- nome seguro: sem controles nem '|', espacos normalizados, ate NAME_MAX letras (UTF-8)
function R.clean_name(n)
	n = tostring(n or ""):gsub("[%c|]", " "):gsub("%s+", " ")
	n = n:match("^%s*(.-)%s*$") or ""
	local pat = "^" .. string.rep("[%z\1-\127\194-\244][\128-\191]*", R.NAME_MAX)
	return n:match(pat) or n
end

function R.load()
	local list = {}
	local f = io.open(R.FILE, "r")
	if not f then return list end
	local seq = 0
	for line in f:lines() do
		local pts, rod, fase, data, nome = line:match("^(%d+)|(%d+)|(%d+)|([^|]*)|(.*)$")
		if pts then
			seq = seq + 1
			list[#list+1] = { pontos = tonumber(pts), rodada = tonumber(rod), fase = tonumber(fase),
				data = data, nome = nome, seq = seq }
		end
	end
	f:close()
	return list
end

local function save(list)
	local f = io.open(R.FILE, "w")
	if not f then return false end
	for _, e in ipairs(list) do
		f:write(string.format("%d|%d|%d|%s|%s\n", e.pontos, e.rodada, e.fase, e.data or "", e.nome))
	end
	f:close()
	return true
end

-- registra uma partida; devolve a lista (so o Top 10) e a posicao (nil se ficou de fora)
function R.add(nome, pontos, rodada, fase)
	local list = R.load()
	local rec = { nome = R.clean_name(nome), pontos = math.floor(pontos), rodada = rodada, fase = fase,
		data = os.date("%d/%m/%Y"), seq = 1e9 }
	if rec.nome == "" then rec.nome = "Motorista" end
	list[#list+1] = rec
	table.sort(list, function(a, b)
		if a.pontos ~= b.pontos then return a.pontos > b.pontos end
		return a.seq < b.seq             -- empate: quem chegou primeiro fica na frente
	end)
	local pos
	for i, e in ipairs(list) do if e == rec then pos = i end end
	while #list > R.MAX do list[#list] = nil end
	if pos and pos > R.MAX then pos = nil end
	save(list)
	return list, pos
end

-- pontos necessarios para entrar no Top 10 (0 se ainda ha vaga)
function R.cutoff()
	local list = R.load()
	if #list < R.MAX then return 0 end
	return list[#list].pontos + 1
end

return R
