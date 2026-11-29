local _, ns = ...

-- Ventana principal: un bloque por personaje (conectado primero) con sus
-- profesiones y, debajo, una fila por cooldown largo con barra de progreso y
-- tiempo restante. Solo se crea al abrirla y solo se refresca mientras se ve.

local UI = {}
ns.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8x8"
local BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local HEADER_H, ROW_H, EMPTY_H, PAD = 42, 28, 22, 10
local READY = { 0.2, 1, 0.4 }
local WAIT = { 1, 0.75, 0.2 }

local frame, scroll, content, ticker
local headers, rows, notes = {}, {}, {}
local format, floor, time = format, math.floor, time

local function SaveGeometry()
	local w = ns.DB().settings.window
	local point, _, relPoint, x, y = frame:GetPoint(1)
	w.point, w.relPoint, w.x, w.y = point, relPoint, x, y
	w.w, w.h = frame:GetSize()
end

local function HideTooltip() GameTooltip:Hide() end

-- Borrar alter (Mayús + clic derecho en su cabecera) ---------------------------

StaticPopupDialogs.PROFESSIONSREMINDER_DELETE = {
	text = "¿Olvidar los datos de %s?",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, key) ns.DeleteChar(key) end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

-- Cabeceras de personaje -------------------------------------------------------

local function HeaderOnClick(h, button)
	local s = ns.DB().settings
	if button == "RightButton" and IsShiftKeyDown() then
		if h.key ~= ns.MyKey() then
			local dialog = StaticPopup_Show("PROFESSIONSREMINDER_DELETE", h.key)
			if dialog then dialog.data = h.key end
		end
		return
	end
	s.collapsed[h.key] = not s.collapsed[h.key] or nil
	UI:Refresh()
end

local function HeaderOnEnter(h)
	local c = ns.DB().chars[h.key]
	if not c then return end
	GameTooltip:SetOwner(h, "ANCHOR_RIGHT")
	local r, g, b = ns.ClassColor(c.class)
	GameTooltip:AddLine(h.key, r, g, b)
	for k, p in pairs(c.professions or {}) do
		GameTooltip:AddDoubleLine("|T" .. ns.ProfessionIcon(k) .. ":14|t " .. ns.ProfessionName(k),
			format("%d / %d", p.rank, p.max), 1, 1, 1, 1, 0.82, 0)
	end
	if h.key ~= ns.MyKey() and c.lastSeen then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Última conexión: " .. date("%d/%m %H:%M", c.lastSeen), 0.6, 0.6, 0.6)
		GameTooltip:AddLine("Mayús + clic derecho para olvidar este personaje", 0.5, 0.5, 0.5)
	end
	GameTooltip:Show()
end

local function CreateHeader()
	local h = CreateFrame("Button", nil, content)
	h:SetHeight(HEADER_H)
	h:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	h.bg = h:CreateTexture(nil, "BACKGROUND")
	h.bg:SetAllPoints()
	h.bg:SetTexture(WHITE)
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetTexture(WHITE)
	h.line:SetHeight(1)
	h.line:SetPoint("BOTTOMLEFT")
	h.line:SetPoint("BOTTOMRIGHT")

	local hl = h:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture(WHITE)
	hl:SetVertexColor(1, 1, 1, 0.05)

	h.toggle = h:CreateTexture(nil, "ARTWORK")
	h.toggle:SetSize(14, 14)
	h.toggle:SetPoint("TOPLEFT", 6, -8)

	h.name = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h.name:SetPoint("LEFT", h.toggle, "RIGHT", 6, 0)

	h.info = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	h.info:SetPoint("LEFT", h.name, "RIGHT", 8, 0)

	h.badge = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	h.badge:SetPoint("TOPRIGHT", -8, -9)

	h.profs = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	h.profs:SetPoint("TOPLEFT", h.toggle, "BOTTOMLEFT", 20, -5)
	h.profs:SetPoint("RIGHT", -8, 0)
	h.profs:SetJustifyH("LEFT")
	h.profs:SetWordWrap(false)

	h:SetScript("OnClick", HeaderOnClick)
	h:SetScript("OnEnter", HeaderOnEnter)
	h:SetScript("OnLeave", HideTooltip)
	return h
end

-- Filas de cooldown ------------------------------------------------------------

local function RowOnEnter(row)
	local e = row.entry
	if not e then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(e.name or "?", 1, 1, 1)
	GameTooltip:AddLine(ns.ProfessionName(e.profession), 1, 0.82, 0)
	local now = time()
	if not e.readyAt then
		GameTooltip:AddLine("Sin datos todavía: abre la ventana de la profesión con este personaje.", 0.7, 0.7, 0.7, true)
	elseif e.readyAt > now then
		GameTooltip:AddDoubleLine("Disponible", date("%d/%m %H:%M", e.readyAt), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Queda", ns.FormatTime(e.readyAt - now), 0.8, 0.8, 0.8, 1, 1, 1)
	else
		GameTooltip:AddLine("Disponible ahora", READY[1], READY[2], READY[3])
	end
	if e.duration then
		GameTooltip:AddDoubleLine("Reutilización", ns.FormatTime(e.duration), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
	end
	GameTooltip:Show()
end

local function CreateRow()
	local row = CreateFrame("Frame", nil, content)
	row:SetHeight(ROW_H)
	row:EnableMouse(true)

	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.bg:SetTexture(WHITE)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", 26, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.glow = row:CreateTexture(nil, "OVERLAY")
	row.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	row.glow:SetBlendMode("ADD")
	row.glow:SetVertexColor(READY[1], READY[2], READY[3])
	row.glow:SetPoint("TOPLEFT", row.icon, -9, 9)
	row.glow:SetPoint("BOTTOMRIGHT", row.icon, 9, -9)
	row.pulse = row.glow:CreateAnimationGroup()
	row.pulse:SetLooping("BOUNCE")
	local a = row.pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.15)
	a:SetDuration(0.8)

	row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.time:SetPoint("RIGHT", -10, 0)
	row.time:SetWidth(66)
	row.time:SetJustifyH("RIGHT")

	row.bar = CreateFrame("StatusBar", nil, row)
	row.bar:SetSize(110, 8)
	row.bar:SetPoint("RIGHT", row.time, "LEFT", -8, 0)
	row.bar:SetStatusBarTexture(BAR)
	row.bar:SetMinMaxValues(0, 1)
	local bbg = row.bar:CreateTexture(nil, "BACKGROUND")
	bbg:SetAllPoints()
	bbg:SetTexture(WHITE)
	bbg:SetVertexColor(1, 1, 1, 0.08)

	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
	row.name:SetPoint("RIGHT", row.bar, "LEFT", -8, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)

	row:SetScript("OnEnter", RowOnEnter)
	row:SetScript("OnLeave", HideTooltip)
	return row
end

local function FillRow(row, e, now)
	row.entry = e
	row.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	row.name:SetText(e.name or "?")
	local left = e.readyAt and (e.readyAt - now)
	if not left then
		row.time:SetText("Sin datos")
		row.time:SetTextColor(0.55, 0.55, 0.55)
		row.bar:SetValue(0)
		row.bg:SetVertexColor(0, 0, 0, 0)
		row.icon:SetDesaturated(true)
		row.pulse:Stop()
		row.glow:Hide()
	elseif left <= 0 then
		row.time:SetText("Listo")
		row.time:SetTextColor(READY[1], READY[2], READY[3])
		row.bar:SetValue(1)
		row.bar:SetStatusBarColor(READY[1], READY[2], READY[3])
		row.bg:SetVertexColor(0.2, 1, 0.4, 0.07)
		row.icon:SetDesaturated(false)
		row.glow:Show()
		if not row.pulse:IsPlaying() then row.pulse:Play() end
	else
		row.time:SetText(ns.FormatTime(left))
		row.time:SetTextColor(1, 1, 1)
		local d = e.duration or left
		row.bar:SetValue(1 - math.min(left / d, 1))
		row.bar:SetStatusBarColor(WAIT[1], WAIT[2], WAIT[3])
		row.bg:SetVertexColor(0, 0, 0, 0)
		row.icon:SetDesaturated(true)
		row.pulse:Stop()
		row.glow:Hide()
	end
	row:Show()
end

local function CreateNote()
	local n = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	n:SetHeight(EMPTY_H)
	n:SetJustifyH("LEFT")
	return n
end

-- Refresco ---------------------------------------------------------------------

local function SortedChars(db)
	local me, list = ns.MyKey(), {}
	for key, c in pairs(db.chars) do
		-- Solo personajes con algo que mostrar: profesiones de fabricación o cooldowns.
		if next(c.cds or {}) or next(c.professions or {}) then list[#list + 1] = key end
	end
	table.sort(list, function(a, b)
		if a == me then return true end
		if b == me then return false end
		return a < b
	end)
	return list
end

local function SortedEntries(c, now, onlyReady)
	local list = {}
	for _, e in pairs(c.cds or {}) do
		if not onlyReady or (e.readyAt and e.readyAt <= now) then list[#list + 1] = e end
	end
	table.sort(list, function(a, b)
		local ra, rb = a.readyAt or math.huge, b.readyAt or math.huge
		if ra ~= rb then return ra < rb end
		return (a.name or "") < (b.name or "")
	end)
	return list
end

local function ProfessionLine(c)
	local parts = {}
	for k, p in pairs(c.professions or {}) do
		local def = ns.Data.byProfession[k]
		if def and not def.secondary then
			parts[#parts + 1] = format("|T%s:14|t %s |cffffd100%d|r", def.icon, ns.ProfessionName(k), p.rank)
		end
	end
	table.sort(parts)
	return #parts > 0 and table.concat(parts, "   ") or "|cff888888Sin profesiones detectadas|r"
end

function UI:Refresh()
	if not frame or not frame.empty or not frame:IsShown() then return end
	local db, now, me = ns.DB(), time(), ns.MyKey()
	local s = db.settings
	local nh, nr, nn, y = 0, 0, 0, 0
	local totalReady, totalWait = 0, 0
	local width = scroll:GetWidth()
	content:SetWidth(width)

	for _, key in ipairs(SortedChars(db)) do
		local c = db.chars[key]
		local entries = SortedEntries(c, now, s.onlyReady)
		local ready = 0
		for _, e in pairs(c.cds) do
			if e.readyAt and e.readyAt <= now then ready = ready + 1 elseif e.readyAt then totalWait = totalWait + 1 end
		end
		totalReady = totalReady + ready

		if not s.onlyReady or #entries > 0 then
			nh = nh + 1
			local h = headers[nh] or CreateHeader()
			headers[nh] = h
			h.key = key
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", 0, -y)
			h:SetPoint("RIGHT", content, "RIGHT")
			local r, g, b, hex = ns.ClassColor(c.class)
			h.bg:SetVertexColor(r, g, b, key == me and 0.16 or 0.08)
			h.line:SetVertexColor(r, g, b, 0.5)
			h.name:SetFormattedText("|c%s%s|r", hex, c.name or key)
			local info = format("Nivel %d", c.level or 0)
			if c.realm and c.realm ~= GetRealmName() then info = info .. " · " .. c.realm end
			if key == me then info = info .. " · conectado" end
			h.info:SetText(info)
			if ready > 0 then
				h.badge:SetFormattedText("|cff33ff66%d listo%s|r", ready, ready == 1 and "" or "s")
			else
				h.badge:SetText("")
			end
			h.profs:SetText(ProfessionLine(c))
			local collapsed = s.collapsed[key]
			h.toggle:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
			h:Show()
			y = y + HEADER_H + 2

			if not collapsed then
				if #entries == 0 then
					nn = nn + 1
					local n = notes[nn] or CreateNote()
					notes[nn] = n
					n:ClearAllPoints()
					n:SetPoint("TOPLEFT", 30, -y)
					n:SetPoint("RIGHT", content, "RIGHT", -8, 0)
					n:SetText("Sin cooldowns largos. Abre la ventana de cada profesión para detectarlos.")
					n:Show()
					y = y + EMPTY_H
				end
				for i, e in ipairs(entries) do
					nr = nr + 1
					local row = rows[nr] or CreateRow()
					rows[nr] = row
					row:ClearAllPoints()
					row:SetPoint("TOPLEFT", 0, -y)
					row:SetPoint("RIGHT", content, "RIGHT")
					FillRow(row, e, now)
					if e.readyAt and e.readyAt <= now then
						-- color ya puesto
					elseif i % 2 == 0 then
						row.bg:SetVertexColor(1, 1, 1, 0.025)
					end
					y = y + ROW_H
				end
			end
			y = y + 8
		end
	end
	for i = nh + 1, #headers do headers[i]:Hide() end
	for i = nr + 1, #rows do rows[i]:Hide(); rows[i].pulse:Stop() end
	for i = nn + 1, #notes do notes[i]:Hide() end
	content:SetHeight(math.max(y, 1))

	frame.empty:SetShown(nh == 0)
	frame.empty:SetText(s.onlyReady and "No hay ningún cooldown listo ahora mismo."
		or "Aún no hay datos.\nAbre la ventana de tus profesiones para detectar sus cooldowns.")

	if totalReady > 0 then
		frame.summary:SetFormattedText("|cff33ff66%d listo%s|r · %d en espera", totalReady,
			totalReady == 1 and "" or "s", totalWait)
	else
		frame.summary:SetFormattedText("%d en espera", totalWait)
	end
	frame.filter:SetText(s.onlyReady and "Solo listos" or "Todos")
	for _, cb in ipairs(frame.checks) do cb:SetChecked(cb.get()) end
end

-- Construcción -----------------------------------------------------------------

local function Check(parent, label, get, set)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", cb, "RIGHT", 2, 1)
	fs:SetText(label)
	cb.label = fs
	cb.get = get
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		ns.Refresh()
	end)
	return cb
end

local function Build()
	local s = ns.DB().settings
	local w = s.window
	frame = CreateFrame("Frame", "ProfessionsReminderFrame", UIParent, "BackdropTemplate")
	frame:SetSize(w.w, w.h)
	frame:SetPoint(w.point, UIParent, w.relPoint, w.x, w.y)
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetResizable(true)
	if frame.SetResizeBounds then
		frame:SetResizeBounds(380, 260, 900, 1000)
	else
		frame:SetMinResize(380, 260)
	end
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(f) f:StopMovingOrSizing(); SaveGeometry() end)
	frame:SetBackdrop({
		bgFile = WHITE,
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(0.04, 0.04, 0.06, 0.93)
	frame:SetBackdropBorderColor(0.45, 0.45, 0.5, 1)
	tinsert(UISpecialFrames, "ProfessionsReminderFrame") -- Escape la cierra

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(28, 28)
	icon:SetPoint("TOPLEFT", PAD, -PAD + 2)
	icon:SetTexture(ns.Data.ICON)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -1)
	title:SetText("Professions Reminder")

	frame.summary = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.summary:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)

	frame.filter = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.filter:SetSize(96, 20)
	frame.filter:SetPoint("TOPRIGHT", -32, -8)
	frame.filter:SetScript("OnClick", function()
		s.onlyReady = not s.onlyReady
		UI:Refresh()
	end)

	local sep = frame:CreateTexture(nil, "ARTWORK")
	sep:SetTexture(WHITE)
	sep:SetVertexColor(1, 0.82, 0, 0.35)
	sep:SetHeight(1)
	sep:SetPoint("TOPLEFT", PAD, -46)
	sep:SetPoint("TOPRIGHT", -PAD, -46)

	-- Pie: opciones rápidas.
	local footer = CreateFrame("Frame", nil, frame)
	footer:SetPoint("BOTTOMLEFT", PAD, PAD - 2)
	footer:SetPoint("BOTTOMRIGHT", -PAD - 14, PAD - 2)
	footer:SetHeight(24)
	local fsep = footer:CreateTexture(nil, "ARTWORK")
	fsep:SetTexture(WHITE)
	fsep:SetVertexColor(1, 0.82, 0, 0.35)
	fsep:SetHeight(1)
	fsep:SetPoint("TOPLEFT", 0, 2)
	fsep:SetPoint("TOPRIGHT", 14, 2)

	frame.checks = {
		Check(footer, "Avisos", function() return s.notify end, function(v) s.notify = v end),
		Check(footer, "Sonido", function() return s.sound end, function(v) s.sound = v end),
		Check(footer, "Chat", function() return s.chat end, function(v) s.chat = v end),
		Check(footer, "Minimapa", function() return not s.minimap.hide end, function(v) s.minimap.hide = not v end),
	}
	local prev
	for _, cb in ipairs(frame.checks) do
		if prev then cb:SetPoint("LEFT", prev.label, "RIGHT", 10, -1) else cb:SetPoint("LEFT", 0, -2) end
		prev = cb
	end
	local hint = footer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("RIGHT", 0, -1)
	hint:SetText("/pr ayuda")

	-- Lista con scroll.
	scroll = CreateFrame("ScrollFrame", "ProfessionsReminderScroll", frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", PAD, -52)
	scroll:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 6)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	scroll:SetScript("OnSizeChanged", function() UI:Refresh() end)

	frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	frame.empty:SetPoint("CENTER", scroll, "CENTER")
	frame.empty:SetWidth(300)

	-- Asa para redimensionar.
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); SaveGeometry() end)

	-- Los contadores avanzan cada segundo solo con la ventana abierta.
	frame:SetScript("OnShow", function()
		ns.ScanCooldowns()
		UI:Refresh()
		if ticker then ticker:Cancel() end
		ticker = C_Timer.NewTicker(1, function() UI:Refresh() end)
	end)
	frame:SetScript("OnHide", function()
		if ticker then ticker:Cancel() ticker = nil end
	end)

	-- Si un addon oculta toda la interfaz, al volver el juego cierra las ventanas
	-- de UISpecialFrames. Si estaba abierta, la reabrimos.
	local reopen = false
	UIParent:HookScript("OnHide", function() reopen = frame:IsShown() end)
	UIParent:HookScript("OnShow", function()
		if not reopen then return end
		C_Timer.After(0, function()
			if reopen then
				reopen = false
				frame:Show()
			end
		end)
	end)

	frame:Hide()
end

function UI:Toggle()
	if not ns.DB() then return ns.Print("todavía no está listo (se inicia al entrar con el personaje)") end
	if not frame then Build() end
	frame:SetShown(not frame:IsShown())
end

function UI:Show()
	if not ns.DB() then return end
	if not frame then Build() end
	frame:Show()
end

function UI:IsShown()
	return frame and frame:IsShown()
end
