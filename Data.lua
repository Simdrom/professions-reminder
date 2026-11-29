local _, ns = ...

-- Datos estáticos: profesiones y cooldowns largos conocidos del cliente Classic.
-- La duración real se lee siempre del juego (GetSpellCooldown / GetItemCooldown);
-- "fallback" solo se usa para dibujar la barra si aún no la hemos leído.

local D = {}
ns.Data = D

local DAY = 86400

-- skillLine: ID de la línea de habilidad (lo que devuelven GetProfessionInfo y
-- C_TradeSkillUI); es lo más fiable para identificar la profesión.
-- Hechizo base de cada profesión: GetSpellInfo devuelve el nombre localizado,
-- que se compara con GetSkillLineInfo para detectar profesiones en cualquier idioma.
D.PROFESSIONS = {
	{ key = "alchemy", skillLine = 171, spell = 2259, icon = "Interface\\Icons\\Trade_Alchemy" },
	{ key = "blacksmithing", skillLine = 164, spell = 2018, icon = "Interface\\Icons\\Trade_BlackSmithing" },
	{ key = "enchanting", skillLine = 333, spell = 7411, icon = "Interface\\Icons\\Trade_Engraving" },
	{ key = "engineering", skillLine = 202, spell = 4036, icon = "Interface\\Icons\\Trade_Engineering" },
	{ key = "leatherworking", skillLine = 165, spell = 2108, icon = "Interface\\Icons\\Trade_LeatherWorking" },
	{ key = "tailoring", skillLine = 197, spell = 3908, icon = "Interface\\Icons\\Trade_Tailoring" },
	-- El hechizo base de herboristería se llama "Herb Gathering": nombres extra.
	{ key = "herbalism", skillLine = 182, spell = 2366, icon = "Interface\\Icons\\Trade_Herbalism", gathering = true,
		names = { "Herbalism", "Herboristería" } },
	{ key = "mining", skillLine = 186, spell = 2575, icon = "Interface\\Icons\\Trade_Mining", gathering = true },
	{ key = "skinning", skillLine = 393, spell = 8613, icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", gathering = true },
	{ key = "cooking", skillLine = 185, spell = 2550, icon = "Interface\\Icons\\INV_Misc_Food_15", secondary = true },
	{ key = "firstaid", skillLine = 129, spell = 3273, icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", secondary = true },
	{ key = "fishing", skillLine = 356, spell = 7620, icon = "Interface\\Icons\\Trade_Fishing", secondary = true },
}

-- Cooldowns rastreados. Cada entrada es un "grupo": varios hechizos que comparten
-- el mismo cooldown (todas las transmutaciones) se muestran en una sola fila.
--   spells: hechizos del grupo (el primero da nombre e icono si no hay "name")
--   item:   objeto con cooldown propio (p. ej. el Salero)
D.COOLDOWNS = {
	{
		key = "mooncloth",
		profession = "tailoring",
		spells = { 18560 },
		fallback = 4 * DAY,
	},
	{
		key = "transmute",
		profession = "alchemy",
		name = "Transmutación",
		icon = "Interface\\Icons\\INV_Misc_StoneTablet_05",
		spells = {
			17187, -- Arcanita
			11479, -- Hierro a oro
			11480, -- Mitril a veraplata
			17559, 17560, 17561, 17562, -- Elementales
			17563, 17564, 17565, 17566, -- No-muerte / vida
			25146, -- Fuego elemental
		},
		fallback = 2 * DAY,
	},
	{
		key = "saltshaker",
		profession = "leatherworking",
		item = 15846, -- Salero
		fallback = 3 * DAY,
	},
}

-- Índice spellID -> grupo, para resolver rápido los eventos de lanzamiento.
D.bySpell = {}
for _, cd in ipairs(D.COOLDOWNS) do
	for _, id in ipairs(cd.spells or {}) do D.bySpell[id] = cd end
end

D.byProfession, D.bySkillLine = {}, {}
for _, p in ipairs(D.PROFESSIONS) do
	D.byProfession[p.key] = p
	D.bySkillLine[p.skillLine] = p
end

-- Cualquier receta con más de esto de cooldown restante se considera "larga"
-- y se aprende automáticamente al abrir la ventana de la profesión.
D.LONG_COOLDOWN = 3600

-- Icono propio del addon (Media/Icon.tga).
D.ICON = "Interface\\AddOns\\ProfessionsReminder\\Media\\Icon"
-- Versión de 32 px ya reducida, para tamaños pequeños (minimapa).
D.ICON_SMALL = "Interface\\AddOns\\ProfessionsReminder\\Media\\IconSmall"
