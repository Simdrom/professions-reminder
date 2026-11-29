local _, ns = ...

-- Avisos: tostadas al estilo de las alertas de logros (aparecen, se quedan unos
-- segundos y se desvanecen), un mensaje en el chat y un sonido. Hasta 3 a la vez;
-- el resto espera en cola. Clic en una tostada abre la ventana; arrastrar la
-- primera mueve todas.

local Notify = {}
ns.Notify = Notify

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MAX_VISIBLE, HOLD, GAP = 3, 7, 6
local W, H = 320, 64

local anchor
local active, queue, pool = {}, {}, {}

local function Sound()
	if not ns.DB().settings.sound then return end
	PlaySound(SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878, "Master")
end

local function SaveAnchor()
	local t = ns.DB().settings.toast
	local point, _, relPoint, x, y = anchor:GetPoint(1)
	t.point, t.relPoint, t.x, t.y = point, relPoint, x, y
end

local function Anchor()
	if anchor then return anchor end
	local t = ns.DB().settings.toast
	anchor = CreateFrame("Frame", "ProfessionsReminderToastAnchor", UIParent)
	anchor:SetSize(W, H)
	anchor:SetPoint(t.point, UIParent, t.relPoint, t.x, t.y)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	return anchor
end

local function Layout()
	for i, toast in ipairs(active) do
		toast:ClearAllPoints()
		toast:SetPoint("TOP", anchor, "TOP", 0, -(i - 1) * (H + GAP))
	end
end

local function Release(toast)
	if not toast:IsShown() then return end
	toast:Hide()
	toast.pulse:Stop()
	for i, t in ipairs(active) do
		if t == toast then table.remove(active, i) break end
	end
	pool[#pool + 1] = toast
	Layout()
	if #queue > 0 then Notify:Show(table.remove(queue, 1)) end
end

-- Programa la salida; "now" la quita sin animación (clic).
local function Expire(toast, now)
	if toast.timer then toast.timer:Cancel() toast.timer = nil end
	if now then
		toast.fadeOut:Stop()
		Release(toast)
	else
		toast.fadeOut:Play()
	end
end

local function Schedule(toast, delay)
	if toast.timer then toast.timer:Cancel() end
	toast.timer = C_Timer.NewTimer(delay, function()
		toast.timer = nil
		Expire(toast)
	end)
end

local function CreateToast()
	local t = CreateFrame("Button", nil, Anchor(), "BackdropTemplate")
	t:SetSize(W, H)
	t:SetFrameStrata("DIALOG")
	t:SetBackdrop({
		bgFile = WHITE,
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	t:SetBackdropColor(0.05, 0.05, 0.07, 0.94)
	t:SetBackdropBorderColor(1, 0.82, 0, 0.9)

	-- Franja de acento a la izquierda y brillo que barre la tostada al aparecer.
	local accent = t:CreateTexture(nil, "ARTWORK")
	accent:SetTexture(WHITE)
	accent:SetPoint("TOPLEFT", 4, -4)
	accent:SetPoint("BOTTOMLEFT", 4, 4)
	accent:SetWidth(3)
	t.accent = accent

	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(42, 42)
	t.icon:SetPoint("LEFT", 14, 0)
	t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local ib = t:CreateTexture(nil, "OVERLAY")
	ib:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	ib:SetPoint("TOPLEFT", t.icon, -11, 11)
	ib:SetPoint("BOTTOMRIGHT", t.icon, 11, -11)

	t.glow = t:CreateTexture(nil, "OVERLAY")
	t.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	t.glow:SetBlendMode("ADD")
	t.glow:SetPoint("TOPLEFT", t.icon, -16, 16)
	t.glow:SetPoint("BOTTOMRIGHT", t.icon, 16, -16)

	t.title = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 10, -2)
	t.title:SetPoint("RIGHT", -12, 0)
	t.title:SetJustifyH("LEFT")
	t.title:SetWordWrap(false)

	t.text = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	t.text:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -4)
	t.text:SetPoint("RIGHT", -12, 0)
	t.text:SetJustifyH("LEFT")
	t.text:SetWordWrap(false)

	t.hint = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	t.hint:SetPoint("BOTTOMRIGHT", -10, 7)
	t.hint:SetText("Clic para ver")

	-- Entrada y salida con AnimationGroup (sin OnUpdate); la espera es un temporizador.
	local fadeIn = t:CreateAnimationGroup()
	local a = fadeIn:CreateAnimation("Alpha")
	a:SetFromAlpha(0)
	a:SetToAlpha(1)
	a:SetDuration(0.25)
	t.fadeIn = fadeIn

	local fadeOut = t:CreateAnimationGroup()
	a = fadeOut:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0)
	a:SetDuration(0.8)
	fadeOut:SetScript("OnFinished", function() Release(t) end)
	t.fadeOut = fadeOut

	local pulse = t.glow:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local pa = pulse:CreateAnimation("Alpha")
	pa:SetFromAlpha(0.9)
	pa:SetToAlpha(0.2)
	pa:SetDuration(0.7)
	t.pulse = pulse

	t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	t:SetScript("OnClick", function(self, button)
		Expire(self, true)
		if button == "LeftButton" then ns.UI:Show() end
	end)
	-- Con el ratón encima se queda quieta; al salir vuelve a contar.
	t:SetScript("OnEnter", function(self)
		if self.timer then self.timer:Cancel() end
		self.fadeOut:Stop()
		self:SetAlpha(1)
	end)
	t:SetScript("OnLeave", function(self) Schedule(self, 2) end)
	t:RegisterForDrag("LeftButton")
	t:SetScript("OnDragStart", function() anchor:StartMoving() end)
	t:SetScript("OnDragStop", function()
		anchor:StopMovingOrSizing()
		SaveAnchor()
	end)
	return t
end

-- data = { title, text, icon, r, g, b }
function Notify:Show(data)
	if #active >= MAX_VISIBLE then
		queue[#queue + 1] = data
		return
	end
	local t = table.remove(pool) or CreateToast()
	t.title:SetText(data.title)
	t.text:SetText(data.text)
	t.icon:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	t.accent:SetVertexColor(data.r or 0.2, data.g or 1, data.b or 0.4, 1)
	active[#active + 1] = t
	Layout()
	t:SetAlpha(1)
	t:Show()
	t.fadeIn:Play()
	t.pulse:Play()
	Schedule(t, HOLD)
end

-- Un cooldown concreto acaba de quedar listo.
function Notify:Ready(charKey, char, e)
	local s = ns.DB().settings
	local r, g, b, hex = ns.ClassColor(char.class)
	local who = char.name or charKey
	if charKey == ns.MyKey() then who = who .. " (conectado)" end
	if s.chat then
		ns.Print(format("|cff33ff66%s|r listo en |c%s%s|r", e.name or "?", hex, char.name or charKey))
	end
	if not s.notify then return end
	Sound()
	self:Show({
		title = format("%s disponible", e.name or "?"),
		text = format("|c%s%s|r · %s", hex, who, ns.ProfessionName(e.profession)),
		icon = e.icon,
		r = r, g = g, b = b,
	})
end

-- Resumen al entrar: un aviso con todo lo que hay disponible.
function Notify:Summary(list)
	local s = ns.DB().settings
	local names, seen = {}, {}
	for _, it in ipairs(list) do
		if not seen[it.key] then
			seen[it.key] = true
			local _, _, _, hex = ns.ClassColor(it.char.class)
			names[#names + 1] = format("|c%s%s|r", hex, it.char.name or it.key)
		end
	end
	local text = table.concat(names, ", ")
	if s.chat then
		ns.Print(format("%d cooldown%s listo%s: %s", #list, #list == 1 and "" or "s", #list == 1 and "" or "s", text))
	end
	if not s.notify then return end
	Sound()
	self:Show({
		title = format("%d cooldown%s de profesión listo%s", #list, #list == 1 and "" or "s", #list == 1 and "" or "s"),
		text = text,
		icon = #list == 1 and list[1].entry.icon or "Interface\\Icons\\INV_Misc_Note_01",
	})
end
