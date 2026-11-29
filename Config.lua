local _, ns = ...

-- Panel de opciones en Opciones -> AddOns -> Professions Reminder.
-- También se abre con /pr config o con clic derecho en el botón del minimapa.

local Config = {}
ns.Config = Config

local panel, category
local checks = {}

local OPTIONS = {
	{ label = "Mostrar el icono en el minimapa",
		tip = "Botón junto al minimapa con el número de cooldowns listos. Clic para abrir la ventana.",
		get = function(s) return not s.minimap.hide end,
		set = function(s, v) s.minimap.hide = not v end },
	{ label = "Avisos en pantalla",
		tip = "Muestra una alerta cuando un cooldown de cualquiera de tus personajes queda listo.",
		get = function(s) return s.notify end,
		set = function(s, v) s.notify = v end },
	{ label = "Sonido con los avisos",
		get = function(s) return s.sound end,
		set = function(s, v) s.sound = v end },
	{ label = "Mensaje en el chat",
		get = function(s) return s.chat end,
		set = function(s, v) s.chat = v end },
	{ label = "Resumen al entrar al juego",
		tip = "Al conectar, un único aviso con todos los cooldowns que ya están disponibles.",
		get = function(s) return s.loginSummary end,
		set = function(s, v) s.loginSummary = v end },
}

local function Build()
	panel = CreateFrame("Frame")
	panel.name = "Professions Reminder"

	local icon = panel:CreateTexture(nil, "ARTWORK")
	icon:SetSize(40, 40)
	icon:SetPoint("TOPLEFT", 16, -16)
	icon:SetTexture(ns.Data.ICON)

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
	title:SetText("Professions Reminder")

	local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	sub:SetText("Cooldowns largos de profesión de todos tus personajes.")

	local prev
	for i, opt in ipairs(OPTIONS) do
		local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		cb:SetSize(26, 26)
		if prev then
			cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -4)
		else
			cb:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -20)
		end
		local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		fs:SetPoint("LEFT", cb, "RIGHT", 4, 1)
		fs:SetText(opt.label)
		cb.opt = opt
		cb:SetScript("OnClick", function(self)
			opt.set(ns.DB().settings, self:GetChecked() and true or false)
			ns.Refresh()
		end)
		if opt.tip then
			cb:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(opt.label, 1, 1, 1)
				GameTooltip:AddLine(opt.tip, 1, 0.82, 0, true)
				GameTooltip:Show()
			end)
			cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		end
		checks[i] = cb
		prev = cb
	end

	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(150, 22)
	open:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 2, -16)
	open:SetText("Abrir ventana")
	open:SetScript("OnClick", function() ns.UI:Show() end)

	local test = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	test:SetSize(150, 22)
	test:SetPoint("LEFT", open, "RIGHT", 8, 0)
	test:SetText("Probar aviso")
	test:SetScript("OnClick", function() SlashCmdList.PROFESSIONSREMINDER("test") end)

	panel:SetScript("OnShow", function() Config:Refresh() end)
end

function Config:Init()
	Build()
	if Settings and Settings.RegisterCanvasLayoutCategory then
		category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

function Config:Refresh()
	if not panel or not panel:IsVisible() then return end
	local s = ns.DB().settings
	for _, cb in ipairs(checks) do cb:SetChecked(cb.opt.get(s)) end
end

function Config:Open()
	if category and Settings.OpenToCategory then
		Settings.OpenToCategory(category:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory then
		-- Se llama dos veces: la primera a veces solo abre el marco.
		InterfaceOptionsFrame_OpenToCategory(panel)
		InterfaceOptionsFrame_OpenToCategory(panel)
	end
end
