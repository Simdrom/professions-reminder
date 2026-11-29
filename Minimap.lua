local _, ns = ...

-- Botón del minimapa sin librerías: clic izquierdo abre la ventana, arrastrar lo
-- mueve alrededor del minimapa. Muestra un contador con los cooldowns listos y
-- un resumen en el tooltip.

local MM = {}
ns.Minimap = MM

local button
local format, time = format, time

local function Place()
	local angle = math.rad(ns.DB().settings.minimap.angle)
	local r = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function OnDragUpdate()
	local mx, my = Minimap:GetCenter()
	local cx, cy = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	cx, cy = cx / scale, cy / scale
	ns.DB().settings.minimap.angle = math.deg(math.atan2(cy - my, cx - mx)) % 360
	Place()
end

local function OnEnter(self)
	local db, now = ns.DB(), time()
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("Professions Reminder", 1, 0.82, 0)
	local any = false
	local keys = {}
	for key in pairs(db.chars) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local c = db.chars[key]
		for _, e in pairs(c.cds) do
			any = true
			local _, _, _, hex = ns.ClassColor(c.class)
			local left = e.readyAt and e.readyAt - now
			local status
			if not left then
				status = "|cff888888sin datos|r"
			elseif left <= 0 then
				status = "|cff33ff66listo|r"
			else
				status = ns.FormatTime(left)
			end
			GameTooltip:AddDoubleLine(format("|T%s:14|t |c%s%s|r  %s", e.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
				hex, c.name or key, e.name or "?"), status, 1, 1, 1, 1, 1, 1)
		end
	end
	if not any then GameTooltip:AddLine("Sin cooldowns registrados todavía", 0.6, 0.6, 0.6) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Clic: abrir / cerrar · Clic derecho: opciones · Arrastrar: mover", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

function MM:Init()
	button = CreateFrame("Button", "ProfessionsReminderMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)

	-- Igual que LibDBIcon: icono cuadrado bajo el aro, sin máscara. Se publica
	-- como button.icon para que addons de minimapa (EllesmereUI, etc.) lo
	-- encuentren al recolocar y reestilizar los botones.
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ns.Data.ICON_SMALL)
	icon:SetSize(18, 18)
	icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	button.icon = icon

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	-- Contador de cooldowns listos.
	local badge = CreateFrame("Frame", nil, button)
	badge:SetSize(16, 16)
	badge:SetPoint("BOTTOMRIGHT", 2, -2)
	badge:SetFrameLevel(button:GetFrameLevel() + 2)
	local dot = badge:CreateTexture(nil, "ARTWORK")
	dot:SetAllPoints()
	dot:SetTexture("Interface\\COMMON\\Indicator-Green")
	badge.text = badge:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	badge.text:SetPoint("CENTER", 0, 0)
	button.badge = badge

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then ns.Config:Open() else ns.UI:Toggle() end
	end)
	button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	Place()
	self:Refresh()
end

function MM:Refresh()
	if not button then return end
	if ns.DB().settings.minimap.hide then
		button:Hide()
		return
	end
	button:Show()
	local n = #ns.ReadyList()
	button.badge:SetShown(n > 0)
	button.badge.text:SetText(n)
end
