local ADDON, ns = ...

-- Núcleo: base de datos por personaje, detección de profesiones, lectura de
-- cooldowns (hechizo, objeto y ventana de profesión), avisos al quedar listos
-- y comandos. Todos los tiempos se guardan en época (time()) para que sirvan
-- entre sesiones y entre personajes.

local D = ns.Data
local time, GetTime, format, max = time, GetTime, format, math.max

local defaults = {
	notify = true, -- tostada al quedar listo un cooldown
	sound = true,
	chat = true, -- mensaje en el chat además de la tostada
	loginSummary = true, -- resumen de cooldowns listos al entrar
	onlyReady = false,
	collapsed = {},
	minimap = { angle = 210, hide = false },
	window = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0, w = 460, h = 440 },
	toast = { point = "TOP", relPoint = "TOP", x = 0, y = -140 },
}

local db, me, myKey -- db = ProfessionsReminderDB, me = registro del personaje actual

-- Utilidades ------------------------------------------------------------------

function ns.Print(...)
	DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffProfessions Reminder|r: " .. string.join(" ", tostringall(...)))
end
local Print = ns.Print

function ns.FormatTime(sec)
	if sec <= 0 then return "Listo" end
	local d, h, m = floor(sec / 86400), floor(sec % 86400 / 3600), floor(sec % 3600 / 60)
	if d > 0 then return format("%dd %dh", d, h) end
	if h > 0 then return format("%dh %dm", h, m) end
	if m > 0 then return format("%dm", m) end
	return "<1m"
end

function ns.ClassColor(class)
	local c = class and (RAID_CLASS_COLORS or {})[class]
	if c then return c.r, c.g, c.b, c.colorStr or format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
	return 1, 1, 1, "ffffffff"
end

-- Compatibilidad: el cliente mezcla API moderna (C_Spell, C_Container) y clásica.

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	return (GetSpellInfo(id))
end

local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	if GetSpellTexture then return GetSpellTexture(id) end
	return select(3, GetSpellInfo(id))
end

local function SpellCooldown(id)
	if C_Spell and C_Spell.GetSpellCooldown then
		local c = C_Spell.GetSpellCooldown(id)
		if c then return c.startTime or 0, c.duration or 0 end
		return 0, 0
	end
	local s, d = GetSpellCooldown(id)
	return s or 0, d or 0
end

local function ItemCooldown(id)
	local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
	local s, d = f(id)
	return s or 0, d or 0
end

local function ItemCount(id)
	local f = (C_Item and C_Item.GetItemCount) or GetItemCount
	return f(id, true) or 0 -- true: cuenta también el banco
end

local function ItemNameIcon(id)
	local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or GetItemInfo(id)
	local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
	return name, icon
end

local function IsKnown(id)
	if IsPlayerSpell and IsPlayerSpell(id) then return true end
	return IsSpellKnown and IsSpellKnown(id) or false
end

-- Cooldown (start, duration de GetTime) -> instante listo en época.
-- Si el cooldown empezó antes de arrancar el PC, el cliente devuelve un start
-- "envuelto" a 2^32 ms; se corrige para no ver cooldowns de semanas.
local WRAP = 2 ^ 32 / 1000
local function ToEpoch(start, duration)
	if not duration or duration <= 1.5 or not start or start <= 0 then return 0 end
	local now = GetTime()
	if start > now then start = start - WRAP end
	local left = start + duration - now
	if left <= 0 then return 0 end
	return time() + left
end

-- Profesiones ---------------------------------------------------------------

local profByName -- nombre localizado -> definición de D.PROFESSIONS

local function ProfByName(name)
	if not profByName then
		profByName = {}
		for _, p in ipairs(D.PROFESSIONS) do
			local n = SpellName(p.spell)
			if n then profByName[n] = p end
			for _, alias in ipairs(p.names or {}) do profByName[alias] = p end
		end
	end
	return name and profByName[name]
end

function ns.ProfessionName(key)
	local p = D.byProfession[key]
	return p and SpellName(p.spell) or key
end

function ns.ProfessionIcon(key)
	local p = D.byProfession[key]
	return p and p.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function ScanProfessions()
	local found = {}
	if GetProfessions and GetProfessionInfo then
		-- API moderna: índices de las profesiones del personaje.
		for _, idx in pairs({ GetProfessions() }) do
			local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(idx)
			local p = D.bySkillLine[skillLine] or ProfByName(name)
			if p then found[p.key] = { rank = rank or 0, max = maxRank or 0 } end
		end
	end
	if not next(found) and GetNumSkillLines then
		for i = 1, GetNumSkillLines() do
			local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
			local p = not isHeader and ProfByName(name)
			if p then found[p.key] = { rank = rank or 0, max = maxRank or 0 } end
		end
	end
	-- Si la cabecera "Profesiones" está plegada no vemos nada: conservamos lo anterior.
	if next(found) or not next(me.professions) then me.professions = found end
end

-- Cooldowns -----------------------------------------------------------------

local function Entry(key, def)
	local e = me.cds[key]
	if not e then
		e = { notified = true }
		me.cds[key] = e
	end
	if def then
		e.profession = def.profession or e.profession
		e.name = def.name or e.name
		e.icon = def.icon or e.icon
		e.duration = e.duration or def.fallback
	end
	return e
end

-- Actualiza el instante listo. "trusted" indica que la lectura es fiable también
-- cuando dice "listo" (ventana de profesión, objetos, o GetSpellCooldown cuando
-- ya hemos comprobado que en este cliente devuelve cooldowns de recetas).
local function SetReady(e, readyAt, duration, trusted)
	local now = time()
	if readyAt > now + 1 then
		if duration and duration > D.LONG_COOLDOWN then e.duration = duration end
		if not e.readyAt or math.abs(e.readyAt - readyAt) > 30 then
			e.readyAt = readyAt
			e.notified = false
		end
	elseif trusted or not e.readyAt or e.readyAt <= now then
		if e.readyAt and e.readyAt > now then e.notified = true end -- ya usable: nada que avisar
		e.readyAt = 0
	end
end

local function ScanSpellGroup(def, key)
	local known, best, bestDur = false, 0, nil
	local knownList = me.knownSpells
	for _, id in ipairs(def.spells) do
		if knownList[id] or IsKnown(id) then
			known = true
			knownList[id] = true
			local s, d = SpellCooldown(id)
			local at = ToEpoch(s, d)
			if at > best then best, bestDur = at, d end
		end
	end
	if not known then return end
	if best > 0 and bestDur > D.LONG_COOLDOWN then db.spellCooldownWorks = true end
	local e = Entry(key, def)
	if not e.name then e.name = SpellName(def.spells[1]) end
	if not e.icon then e.icon = SpellIcon(def.spells[1]) end
	SetReady(e, best, bestDur, db.spellCooldownWorks)
end

local function ScanItem(def)
	local e = me.cds[def.key]
	if ItemCount(def.item) == 0 and not e then return end
	e = Entry(def.key, def)
	local name, icon = ItemNameIcon(def.item)
	e.name = e.name or name
	e.icon = e.icon or icon
	local s, d = ItemCooldown(def.item)
	SetReady(e, ToEpoch(s, d), d, true)
end

function ns.ScanCooldowns()
	if not me then return end
	for _, def in ipairs(D.COOLDOWNS) do
		if def.item then ScanItem(def) else ScanSpellGroup(def, def.key) end
	end
	for id, info in pairs(db.discovered) do
		if not D.bySpell[id] then
			ScanSpellGroup({ spells = { id }, profession = info.profession, name = info.name, icon = info.icon },
				"spell:" .. id)
		end
	end
	-- No se borran cooldowns aunque la profesión no aparezca en la lista: esa
	-- lista puede llegar incompleta según el cliente. Para olvidar: /pr borrar.
	ns.CheckReady()
end

-- Recetas de la ventana de profesión abierta: { id, name, icon, left }.
-- El cliente puede traer la API moderna (C_TradeSkillUI, interfaz de
-- profesiones de retail) o la clásica (GetTradeSkillInfo); se prueban ambas.
local function TradeSkillRecipes()
	local list, line = {}, nil
	local T = C_TradeSkillUI
	if T and T.GetAllRecipeIDs then
		-- No guardar nada al mirar la profesión de otro jugador, del gremio o de un PNJ.
		if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
			or (T.IsNPCCrafting and T.IsNPCCrafting()) then
			return list
		end
		local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
		line = base and base.professionName
		-- Abrir la ventana confirma la profesión y su nivel.
		local p = base and (D.bySkillLine[base.professionID] or ProfByName(line))
		if p and base.skillLevel and base.skillLevel > 0 then
			me.professions[p.key] = { rank = base.skillLevel, max = base.maxSkillLevel or 0 }
		end
		for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
			local r = T.GetRecipeInfo(id)
			if r and r.learned then
				local left = T.GetRecipeCooldown and T.GetRecipeCooldown(id) or 0
				list[#list + 1] = { id = id, name = r.name, icon = r.icon, left = left or 0 }
			end
		end
		return list, line, base and base.professionID
	end
	if not GetNumTradeSkills then return list end
	if IsTradeSkillLinked and IsTradeSkillLinked() then return list end
	line = GetTradeSkillLine and GetTradeSkillLine()
	for i = 1, GetNumTradeSkills() do
		local name, kind = GetTradeSkillInfo(i)
		if name and kind ~= "header" and kind ~= "subheader" then
			local link = GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(i)
			local id = link and tonumber(link:match("enchant:(%d+)"))
			if id then
				local left = GetTradeSkillCooldown and GetTradeSkillCooldown(i) or 0
				list[#list + 1] = { id = id, name = name, icon = GetTradeSkillIcon and GetTradeSkillIcon(i), left = left or 0 }
			end
		end
	end
	return list, line
end

-- Ventana de profesión: la fuente más fiable. También descubre cooldowns largos
-- que no están en Data.lua (p. ej. recetas de otras temporadas).
local function ScanTradeSkill()
	if not me then return end
	local recipes, line, skillLine = TradeSkillRecipes()
	local prof = D.bySkillLine[skillLine] or ProfByName(line)
	local profKey = prof and prof.key or line
	local groups = {}
	for _, r in ipairs(recipes) do
		local id, left = r.id, r.left
		local def = D.bySpell[id]
		if not def and (left > D.LONG_COOLDOWN or db.discovered[id]) then
			if not db.discovered[id] then
				Print(format("nuevo cooldown largo detectado: %s (%s)", r.name or "?", ns.FormatTime(left)))
			end
			db.discovered[id] = { name = r.name, icon = r.icon or SpellIcon(id), profession = profKey }
			def = { key = "spell:" .. id, profession = profKey, name = r.name, icon = db.discovered[id].icon }
		end
		if def then
			me.knownSpells[id] = true
			local g = groups[def.key]
			if not g then
				g = { def = def, left = 0 }
				groups[def.key] = g
			end
			if left > g.left then g.left = left end
		end
	end
	local now = time()
	for key, g in pairs(groups) do
		local e = Entry(key, g.def)
		if not e.name then e.name = SpellName(g.def.spells and g.def.spells[1] or 0) end
		-- Sin duración conocida (recetas descubiertas), el restante es la mejor cota.
		if g.left > (e.duration or 0) then e.duration = g.left end
		SetReady(e, g.left > 0 and now + g.left or 0, nil, true)
	end
	ns.CheckReady()
end

-- La ventana moderna lanza muchos eventos seguidos: se agrupan.
local tradePending = false
local function RequestTradeScan()
	if tradePending then return end
	tradePending = true
	C_Timer.After(0.3, function()
		tradePending = false
		ScanTradeSkill()
	end)
end

-- Al lanzar una receta rastreada: si GetSpellCooldown no da el dato en este
-- cliente, al menos ponemos la duración conocida desde ahora.
local function OnCast(spellID)
	local def = D.bySpell[spellID]
	local key = def and def.key
	if not def and db.discovered[spellID] then key = "spell:" .. spellID end
	if not key then return end
	me.knownSpells[spellID] = true
	C_Timer.After(0.5, function()
		ns.ScanCooldowns()
		local e = me.cds[key]
		if e and (not e.readyAt or e.readyAt <= time()) and e.duration then
			SetReady(e, time() + e.duration, e.duration, true)
			ns.Refresh()
		end
	end)
end

-- Avisos --------------------------------------------------------------------

-- Recorre todos los personajes y avisa de lo que acaba de quedar listo.
function ns.CheckReady()
	if not db then return end
	local now = time()
	for key, c in pairs(db.chars) do
		for _, e in pairs(c.cds) do
			if not e.notified and e.readyAt and e.readyAt <= now then
				e.notified = true
				e.readyAt = 0
				-- Al entrar se agrupa todo en un resumen en lugar de una tostada por cooldown.
				if not ns.loggingIn then ns.Notify:Ready(key, c, e) end
			end
		end
	end
	ns.Refresh()
end

function ns.ReadyList()
	local list, now = {}, time()
	for key, c in pairs(db.chars) do
		for _, e in pairs(c.cds) do
			if e.readyAt and e.readyAt <= now then list[#list + 1] = { key = key, char = c, entry = e } end
		end
	end
	return list
end

function ns.Refresh()
	if ns.UI then ns.UI:Refresh() end
	if ns.Minimap then ns.Minimap:Refresh() end
	if ns.Config then ns.Config:Refresh() end
end

-- API pública para la UI ----------------------------------------------------

function ns.DB() return db end
function ns.MyKey() return myKey end

function ns.DeleteChar(key)
	if key == myKey then return Print("no puedes borrar el personaje conectado") end
	if db.chars[key] then
		db.chars[key] = nil
		Print("borrado: " .. key)
		ns.Refresh()
	else
		Print("no hay datos de " .. key)
	end
end

-- Slash ---------------------------------------------------------------------

local function PrintList()
	local now = time()
	for key, c in pairs(db.chars) do
		local n = 0
		for _, e in pairs(c.cds) do
			n = n + 1
			local left = (e.readyAt or 0) - now
			Print(format("%s · %s: %s", key, e.name or "?", left > 0 and ns.FormatTime(left) or "|cff33ff66listo|r"))
		end
		if n == 0 then Print(key .. ": sin cooldowns largos") end
	end
end

local function Debug()
	Print("C_Spell.GetSpellCooldown:", tostring(C_Spell and C_Spell.GetSpellCooldown ~= nil),
		"IsPlayerSpell:", tostring(IsPlayerSpell ~= nil),
		"GetTradeSkillRecipeLink:", tostring(GetTradeSkillRecipeLink ~= nil),
		"C_TradeSkillUI:", tostring(C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs ~= nil),
		"GetProfessions:", tostring(GetProfessions ~= nil),
		"C_Container.GetItemCooldown:", tostring(C_Container and C_Container.GetItemCooldown ~= nil))
	Print("GetSpellCooldown fiable con recetas:", tostring(db.spellCooldownWorks or false))
	for _, def in ipairs(D.COOLDOWNS) do
		for _, id in ipairs(def.spells or {}) do
			local s, d = SpellCooldown(id)
			if IsKnown(id) or me.knownSpells[id] or d > 0 then
				Print(format("  %d %s known=%s start=%.0f dur=%.0f", id, SpellName(id) or "?",
					tostring(IsKnown(id)), s, d))
			end
		end
	end
	local profs = {}
	for k, p in pairs(me.professions) do profs[#profs + 1] = format("%s %d/%d", ns.ProfessionName(k), p.rank, p.max) end
	Print("profesiones:", #profs > 0 and table.concat(profs, ", ") or "ninguna (¿cabecera plegada?)")
end

local TOGGLES = { notif = "notify", sonido = "sound", chat = "chat", resumen = "loginSummary" }

SLASH_PROFESSIONSREMINDER1 = "/pr"
SLASH_PROFESSIONSREMINDER2 = "/profrem"
SlashCmdList.PROFESSIONSREMINDER = function(msg)
	local cmd, arg = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
	cmd = cmd:lower()
	if not db then return Print("todavía no está listo (se inicia al entrar con el personaje)") end
	if cmd == "" then
		ns.UI:Toggle()
	elseif TOGGLES[cmd] then
		local k = TOGGLES[cmd]
		db.settings[k] = not db.settings[k]
		Print(cmd .. ": " .. (db.settings[k] and "activado" or "desactivado"))
		ns.Refresh()
	elseif cmd == "minimapa" then
		db.settings.minimap.hide = not db.settings.minimap.hide
		ns.Refresh()
	elseif cmd == "config" or cmd == "opciones" then
		ns.Config:Open()
	elseif cmd == "lista" then
		PrintList()
	elseif cmd == "borrar" and arg ~= "" then
		ns.DeleteChar(arg)
	elseif cmd == "test" then
		ns.Notify:Ready(myKey, me, { name = "Tela lunar", icon = "Interface\\Icons\\INV_Fabric_Moonrag_01", profession = "tailoring" })
	elseif cmd == "debug" then
		ns.ScanCooldowns()
		Debug()
	else
		Print("comandos:")
		Print("  /pr — abrir / cerrar la ventana")
		Print("  /pr lista — cooldowns de todos tus personajes en el chat")
		Print("  /pr notif | sonido | chat | resumen — activar / desactivar avisos")
		Print("  /pr config — panel de opciones")
		Print("  /pr minimapa — mostrar / ocultar el botón del minimapa")
		Print("  /pr borrar Nombre-Reino — olvidar un personaje")
		Print("  /pr test — tostada de prueba")
		Print("  /pr debug — comprobar la API del cliente")
	end
end

-- Eventos -------------------------------------------------------------------

local function ApplyDefaults(t, def)
	for k, v in pairs(def) do
		if type(v) == "table" then
			if type(t[k]) ~= "table" then t[k] = {} end
			ApplyDefaults(t[k], v)
		elseif t[k] == nil then
			t[k] = v
		end
	end
end

local scanPending = false
local function RequestScan()
	if scanPending then return end
	scanPending = true
	C_Timer.After(0.5, function()
		scanPending = false
		ns.ScanCooldowns()
	end)
end

local function Init()
	ProfessionsReminderDB = ProfessionsReminderDB or {}
	db = ProfessionsReminderDB
	db.chars = db.chars or {}
	db.discovered = db.discovered or {}
	db.settings = db.settings or {}
	ApplyDefaults(db.settings, defaults)

	local name, realm = UnitName("player"), GetRealmName()
	myKey = name .. "-" .. realm
	me = db.chars[myKey] or {}
	db.chars[myKey] = me
	me.name, me.realm = name, realm
	me.class = select(2, UnitClass("player"))
	me.level = UnitLevel("player")
	me.faction = UnitFactionGroup("player")
	me.professions = me.professions or {}
	me.cds = me.cds or {}
	me.knownSpells = me.knownSpells or {}
	me.lastSeen = time()
end

local function LoginSummary()
	if not db.settings.loginSummary then return end
	local list = ns.ReadyList()
	if #list > 0 then ns.Notify:Summary(list) end
end

-- Eventos de la ventana de profesión: los de la API clásica y los de la moderna.
-- Cada cliente solo trae algunos, y registrar uno desconocido lanza un error.
local TRADE_EVENTS = {
	TRADE_SKILL_SHOW = true,
	TRADE_SKILL_UPDATE = true, -- clásica
	TRADE_SKILL_LIST_UPDATE = true, -- moderna
	TRADE_SKILL_DATA_SOURCE_CHANGED = true, -- moderna
}

local f = CreateFrame("Frame")
local function Register(event)
	if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then return end
	pcall(f.RegisterEvent, f, event)
end
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "SKILL_LINES_CHANGED", "SPELL_UPDATE_COOLDOWN",
	"BAG_UPDATE_COOLDOWN", "PLAYER_LEVEL_UP" }) do
	Register(event)
end
for event in pairs(TRADE_EVENTS) do Register(event) end
pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
f:SetScript("OnEvent", function(_, event, a1, _, a3)
	if event == "PLAYER_LOGIN" then
		Init()
		ns.Minimap:Init()
		ns.Config:Init()
		ns.loggingIn = true
		C_Timer.After(3, function()
			ScanProfessions()
			ns.ScanCooldowns()
			ns.loggingIn = false
			LoginSummary()
		end)
		-- Comprobación periódica barata: solo compara números guardados.
		C_Timer.NewTicker(10, ns.CheckReady)
		return
	end
	if not me then return end
	if event == "PLAYER_LOGOUT" then
		me.lastSeen = time()
	elseif event == "SKILL_LINES_CHANGED" then
		ScanProfessions()
		RequestScan()
	elseif event == "PLAYER_LEVEL_UP" then
		me.level = a1
	elseif TRADE_EVENTS[event] then
		RequestTradeScan()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		OnCast(a3)
	else
		RequestScan()
	end
end)
