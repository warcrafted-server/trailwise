local _, NS = ...

-- Compartir lo apuntado por Learn.lua. Un addon no puede enviar nada: se enseña un enlace con los datos dentro, el jugador lo
-- pega en su navegador y la web los muestra antes de enviarlos.
local Share = {}
NS.Share = Share

local Nav, Learn = _G.Trailwise, NS.Learn
local T = NS.T

-- Web que recibe los datos (repositorio addons-web).
Share.URL = "https://campfire.techmarc.es/"
local DAY = 86400
local EVERY = 5 * DAY       -- como mucho un aviso cada tanto…
local FIRST = 1 * DAY       -- …y el primero, al poco de instalarlo
local ENOUGH = 15           -- …y solo si hay al menos esto que compartir

local frame

-- El nombre va detrás de los datos y aparte: la web lo quita si el jugador no quiere salir en el ranking.
local function signed(code)
    local name = UnitName and UnitName("player")
    if type(name) ~= "string" or issecretvalue and issecretvalue(name) then return code end
    return code .. "!" .. (name:gsub(".", function(c) return string.format("%02x", c:byte()) end))
end

-- Hay algo que pedir y es buen momento: descansando, fuera de combate y pasado el tiempo.
function Share:Due()
    if not Nav:Get("share") or not Nav:Get("shareNotice") then return false end
    local world = Learn.Store()
    if not world.asked then world.asked = time() - EVERY + FIRST end
    -- Un solo aviso por sesión, sea del addon nuestro que sea.
    return not _G.CampfireAsked and time() - world.asked >= EVERY and Learn:Count() >= ENOUGH and IsResting() and not InCombatLockdown()
        and not IsInInstance()
end

local function build()
    frame = CreateFrame("Frame", nil, UIParent, "ButtonFrameTemplate")
    frame:SetSize(400, 190)
    frame:SetPoint("TOP", 0, -140)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.SetTitle then frame:SetTitle("Trailwise") end
    if _G.ButtonFrameTemplate_HidePortrait then _G.ButtonFrameTemplate_HidePortrait(frame) end
    if _G.ButtonFrameTemplate_HideButtonBar then _G.ButtonFrameTemplate_HideButtonBar(frame) end
    if frame.Inset then frame.Inset:Hide() end

    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 22, -40)
    text:SetPoint("TOPRIGHT", -22, -40)
    text:SetJustifyH("LEFT")
    text:SetSpacing(3)
    frame.text = text

    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetPoint("BOTTOMLEFT", 28, 56)
    box:SetPoint("BOTTOMRIGHT", -22, 56)
    box:SetHeight(22)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetScript("OnEscapePressed", function() frame:Hide() end)
    box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(frame.link) self:HighlightText() end end)
    box:SetScript("OnMouseUp", function(self) self:SetFocus() self:HighlightText() end)
    box:SetScript("OnKeyDown", function(_, key) if key == "C" and (IsControlKeyDown() or IsMetaKeyDown()) then Share:Copied() end end)
    frame.box = box

    local never = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    never:SetSize(24, 24)
    never:SetPoint("BOTTOMLEFT", 18, 16)
    never:SetScript("OnClick", function(self) NS.DB().shareNotice = not self:GetChecked() end)
    local label = never:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", never, "RIGHT", 2, 0)
    label:SetText(T("No volver a avisar", "Don't remind me again"))
    frame.never = never

    local function button(width, x, click)
        local one = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        one:SetSize(width, 24)
        one:SetPoint("BOTTOMRIGHT", x, 16)
        one:SetScript("OnClick", click)
        return one
    end
    frame.no = button(100, -18, function() frame:Hide() end)
    frame.yes = button(110, -122, function() Share:Link() end)
end

local function show(link)
    if not frame then build() end
    frame.link = link
    frame.box:SetShown(link ~= nil)
    frame.yes:SetShown(link == nil and Learn:Count() > 0)
    frame.yes:SetText(T("Compartir", "Share"))
    frame.never:SetShown(link == nil)
    frame.never:SetChecked(not Nav:Get("shareNotice"))
    frame.no:SetText(link and T("Cerrar", "Close") or T("Ahora no", "Not now"))
    frame:Show()
    Share.frame = frame
end

function Share:Ask()
    Learn.Store().asked = time()
    _G.CampfireAsked = true
    show()
    frame.text:SetText(string.format(T(
        "Jugando has descubierto |cffffd100%d|r sitios de misiones que al mapa de Trailwise aún le faltan. Compártelos y mejoraremos el addon día a día.\n\n|cff9d9d9dSolo van misiones y coordenadas, y tu nombre si quieres salir en el ranking.|r",
        "While playing you found |cffffd100%d|r quest spots still missing from the Trailwise map. Share them and the addon will get better every day.\n\n|cff9d9d9dOnly quests and coordinates, and your name if you want to be on the ranking.|r"),
        Learn:Count()))
end

-- Enlace listo para copiar. Sin nada nuevo, el último que se copió, por si no llegó a pegarse.
function Share:Link()
    local code, count, batch = Learn:Code()
    self.code, self.batch = code, batch
    local text = code or Learn.Store().last
    show(text and self.URL .. "#" .. signed(text))
    if not text then
        frame.text:SetText(T("Todavía no hay nada que compartir. Sigue jugando: se apunta solo.",
            "Nothing to share yet. Keep playing: it is noted on its own."))
        return
    end
    frame.text:SetText(code and string.format(T("1. Pulsa |cffffd100Ctrl+C|r para copiar el enlace.\n2. Pégalo en tu navegador: verás los %d sitios antes de enviarlos.",
        "1. Press |cffffd100Ctrl+C|r to copy the link.\n2. Paste it in your browser: you will see the %d spots before sending them."), count)
        or T("No hay nada nuevo. Este es el último enlace que copiaste, por si no llegaste a enviarlo.",
            "Nothing new. This is the last link you copied, in case you did not send it."))
    frame.box:SetText(frame.link)
    frame.box:SetCursorPosition(0)
    frame.box:SetFocus()
    frame.box:HighlightText()
end

function Share:Copied()
    if not self.batch then return end
    Learn:Taken(self.code, self.batch)
    Learn.Store().asked = time()
    self.batch = nil
    local left = Learn:Count()
    frame.yes:SetShown(left > 0)
    frame.yes:SetText(T("Siguiente", "Next"))
    frame.text:SetText(T("¡Copiado, gracias! Pégalo en tu navegador y pulsa Enviar.", "Copied, thank you! Paste it in your browser and press Send.")
        .. (left > 0 and "\n" .. string.format(T("Quedan %d sitios más: van en otro enlace.", "%d more spots left: they go in another link."), left) or ""))
end

function Share:Try() if self:Due() then self:Ask() end end

local events = CreateFrame("Frame")
if events.RegisterEvent then
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_UPDATE_RESTING")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent", function(_, event, login)
        if event == "PLAYER_REGEN_DISABLED" then
            if frame then frame:Hide() end
            return
        end
        if event == "PLAYER_ENTERING_WORLD" and login then Learn:Prune() end
        C_Timer.After(8, function() Share:Try() end)
    end)
end
