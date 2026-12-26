-- Definicao de todos os nos (pista, cenarios, obstaculos, hospital).
local function node(name, def)
	def.diggable = false
	def.pointable = false
	def.is_ground_content = false
	def.paramtype = def.paramtype or "light"
	def.groups = def.groups or {}
	minetest.register_node("rr_game:" .. name, def)
end

-- pista
node("pista",         { tiles = { "rr_pista.png" } })
node("pista_linha",   { tiles = { "rr_pista_linha.png", "rr_pista.png" } })
node("turbo",         { tiles = { "rr_turbo.png", "rr_pista.png" }, light_source = 6 })
node("faixa",         { tiles = { "rr_faixa.png", "rr_pista.png" } })   -- faixa de pedestres
node("terra",         { tiles = { "rr_terra.png" } })
node("terra_trilha",  { tiles = { "rr_terra_trilha.png", "rr_terra.png" } })
node("lama",          { tiles = { "rr_lama.png" } })
node("chegada_a",     { tiles = { "rr_chegada_a.png" } })
node("chegada_b",     { tiles = { "rr_chegada_b.png" } })

-- laterais
node("muro_concreto", { tiles = { "rr_muro_concreto.png" } })
node("mureta",        { tiles = { "rr_mureta.png" } })
node("cerca",         { tiles = { "rr_cerca.png" } })
node("calcada",       { tiles = { "rr_calcada.png" } })
node("areia",         { tiles = { "rr_areia.png" } })
node("grama",         { tiles = { "rr_grama.png" } })
node("agua",          { drawtype = "glasslike", tiles = { "rr_agua.png" }, use_texture_alpha = "blend",
                        sunlight_propagates = true })
node("agua_fundo",    { tiles = { "rr_agua_fundo.png" } })

-- construcoes
for i = 1, 4 do
	node("predio_" .. i, { tiles = { "rr_predio_topo.png", "rr_predio_topo.png", "rr_predio_" .. i .. ".png" } })
	node("loja_" .. i,   { tiles = { "rr_predio_topo.png", "rr_predio_topo.png", "rr_loja_" .. i .. ".png" } })
end
for i = 1, 3 do
	node("casa_" .. i,   { tiles = { "rr_telhado.png", "rr_telhado.png", "rr_casa_" .. i .. ".png" } })
end
node("telhado",       { tiles = { "rr_telhado.png" } })
node("bloco",         { tiles = { "rr_telhado.png", "rr_bloco.png", "rr_bloco.png" } })
node("tronco",        { tiles = { "rr_tronco.png" } })
node("folha",         { tiles = { "rr_folha.png" } })
node("palma",         { tiles = { "rr_palma.png" } })

-- obstaculos
node("obstaculo",     { tiles = { "rr_obstaculo.png" } })
node("barraca",       { tiles = { "rr_barraca.png" } })
node("carro_1",       { tiles = { "rr_carro_1_topo.png", "rr_pedra.png", "rr_carro_1_lado.png" } })
node("carro_2",       { tiles = { "rr_carro_2_topo.png", "rr_pedra.png", "rr_carro_2_lado.png" } })
node("feira",         { tiles = { "rr_feira.png" } })
node("pedra",         { tiles = { "rr_pedra.png" } })
node("barril",        { tiles = { "rr_barril.png" } })
node("barreira",      { tiles = { "rr_barreira.png" } })
node("rampa_solida",  { tiles = { "rr_rampa.png" } })

-- rampa: 4 variantes (fracao 0, 1/4, 1/2, 3/4 da altura do no), subindo para +Z
for f = 0, 3 do
	local base = -0.5 + f * 0.25
	local boxes = {}
	if f > 0 then boxes[#boxes+1] = { -0.5, -0.5, -0.5, 0.5, base, 0.5 } end
	for i = 0, 3 do
		boxes[#boxes+1] = { -0.5, base, -0.5 + i * 0.25, 0.5, base + 0.0625 * (i + 1), 0.5 }
	end
	node("rampa_" .. f, {
		drawtype = "nodebox",
		node_box = { type = "fixed", fixed = boxes },
		tiles = { "rr_rampa.png" },
		sunlight_propagates = true,
	})
end

-- hospital
node("hosp_branco",   { tiles = { "rr_hosp_branco.png" } })
node("hosp_fachada",  { tiles = { "rr_hosp_fachada.png" } })
node("hosp_cruz",     { tiles = { "rr_hosp_cruz.png" } })
node("cruz_vermelha", { tiles = { "rr_vermelho.png" }, light_source = 8 })
for _, ch in ipairs({ "H", "O", "S", "P", "I", "T", "A", "L" }) do
	node("letra_" .. ch, { tiles = { "rr_letra_" .. ch .. ".png" }, light_source = 8 })
end

-- fazenda (fase 5)
node("estrada_fazenda",        { tiles = { "rr_estrada_fazenda.png" } })
node("estrada_fazenda_trilha", { tiles = { "rr_estrada_fazenda_trilha.png", "rr_estrada_fazenda.png" } })
node("milho",         { tiles = { "rr_milho_topo.png", "rr_milho_topo.png", "rr_milho.png" } })
node("trigo",         { tiles = { "rr_trigo_topo.png", "rr_trigo_topo.png", "rr_trigo.png" } })
node("celeiro",       { tiles = { "rr_celeiro_teto.png", "rr_celeiro.png", "rr_celeiro.png" } })
node("celeiro_x",     { tiles = { "rr_celeiro.png", "rr_celeiro.png", "rr_celeiro_x.png" } })
node("celeiro_teto",  { tiles = { "rr_celeiro_teto.png" } })
node("silo",          { tiles = { "rr_silo_topo.png", "rr_silo_topo.png", "rr_silo.png" } })
node("fardo",         { tiles = { "rr_fardo_topo.png", "rr_fardo_topo.png", "rr_fardo.png" } })
node("caixote",       { tiles = { "rr_caixote.png" } })

-- aldeia indigena (destino da fase 5): portico de grafismos, ocas de palha e fogueira
node("palha",         { tiles = { "rr_palha.png" } })
node("grafismo",      { tiles = { "rr_grafismo.png" } })
node("oca_porta",     { tiles = { "rr_oca_porta.png" } })
node("pena_vermelha", { tiles = { "rr_pena_vermelha.png" }, light_source = 4 })
node("pena_azul",     { tiles = { "rr_pena_azul.png" }, light_source = 4 })
node("pena_amarela",  { tiles = { "rr_pena_amarela.png" }, light_source = 4 })
node("fogo",          { tiles = { "rr_fogo.png" }, light_source = 13 })
for _, ch in ipairs({ "D", "E" }) do
	node("letra_" .. ch, { tiles = { "rr_letra_" .. ch .. ".png" }, light_source = 8 })
end
