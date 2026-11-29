-- ============================================================
--  Omega Speak — parole PNJ intégrée à l'onglet General
--
--  Un bouton vertical sous le bouton "E" d'Epsilon (visible
--  uniquement quand l'onglet General est affiché) fait tourner
--  trois modes :
--    N.S. : ce qui est écrit dans General est dit par le PNJ ciblé (.n sa)
--    N.Y. : idem en cri (.n y)
--    M.J. : chat normal, on écrit en tant que joueur (/w, /raid…)
--
--  Exceptions toujours laissées passer, même en N.S./N.Y. :
--  les commandes serveur (texte commençant par ".") et les
--  chuchotements (/w, /r, BattleTag).
-- ============================================================

OmegaSpeak = OmegaSpeak or {}
local OS = OmegaSpeak

OS.OLD_TAB_NAME   = "PNJ" -- ancien onglet (v2.0), supprimé au chargement
OS.maxTotalLength = 255
OS.sendDelay      = 0.35
OS.outputChannel  = "RAID"

-- passthrough = true : mode M.J., rien n'est intercepté.
OS.channels = {
    { key = "SAY",  label = "Say",  short = "N.S.", desc = "PNJ Say",  prefix = ".n sa ", color = { 1.00, 1.00, 0.62 } },
    { key = "YELL", label = "Yell", short = "N.Y.", desc = "PNJ Yell", prefix = ".n y ",  color = { 1.00, 0.25, 0.25 } },
    { key = "GM",   label = "MJ",   short = "M.J.", desc = "MJ / joueur (chat normal)", passthrough = true, color = { 0.45, 0.80, 1.00 } },
}

OS.db = OS.db or { channelKey = "GM" }

OS.state = {
    isSending = false,
    queue     = {},
    enabled   = false,
}

local PASSTHROUGH_TYPES = { WHISPER = true, BN_WHISPER = true }

local toggleButton
local hooksInstalled = false
local UpdateToggleVisibility -- défini plus bas (section bouton)

-- //////////////////////////////////////////////////////////
-- Helpers
-- //////////////////////////////////////////////////////////

local function Trim(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("[\r\n]", " ")
    text = text:gsub("%s+", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function GetChannelData(channelKey)
    for i = 1, #OS.channels do
        if OS.channels[i].key == channelKey then
            return OS.channels[i]
        end
    end
    return OS.channels[1]
end

local function SplitMessageForCommand(text, prefix, maxTotalLength)
    text = Trim(text)
    local results = {}
    if text == "" then return results end

    local maxContentLength = maxTotalLength - #prefix
    if maxContentLength <= 0 then return results end

    local currentChunk = ""
    for word in text:gmatch("%S+") do
        local candidate = (currentChunk == "") and word or (currentChunk .. " " .. word)
        if #candidate <= maxContentLength then
            currentChunk = candidate
        else
            if currentChunk ~= "" then
                table.insert(results, currentChunk)
            end
            if #word <= maxContentLength then
                currentChunk = word
            else
                local startIndex = 1
                while startIndex <= #word do
                    table.insert(results, word:sub(startIndex, startIndex + maxContentLength - 1))
                    startIndex = startIndex + maxContentLength
                end
                currentChunk = ""
            end
        end
    end

    if currentChunk ~= "" then
        table.insert(results, currentChunk)
    end
    return results
end

local function DequeueAndSendNext()
    if #OS.state.queue == 0 then
        OS.state.isSending = false
        return
    end

    OS.state.isSending = true
    SendChatMessage(table.remove(OS.state.queue, 1), OS.outputChannel)

    if #OS.state.queue > 0 then
        C_Timer.After(OS.sendDelay, DequeueAndSendNext)
    else
        OS.state.isSending = false
    end
end

local function SendNpcSpeech(text)
    local data = GetChannelData(OS.db.channelKey)
    -- En mode M.J., /ospeak <texte> fait quand même parler le PNJ (Say).
    local prefix = data.prefix or OS.channels[1].prefix
    local chunks = SplitMessageForCommand(text, prefix, OS.maxTotalLength)
    if #chunks == 0 then return end

    for i = 1, #chunks do
        table.insert(OS.state.queue, prefix .. chunks[i])
    end
    if not OS.state.isSending then
        DequeueAndSendNext()
    end
end
OS.SendNpcSpeech = SendNpcSpeech

-- //////////////////////////////////////////////////////////
-- Onglet General
-- //////////////////////////////////////////////////////////

local function GetGeneralFrame()
    return ChatFrame1
end

local function GetSelectedDockFrame()
    if FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK then
        return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    end
end

-- Vrai si l'onglet General est celui affiché à l'écran.
local function IsGeneralTabActive()
    local general = GetGeneralFrame()
    if not general then return false end
    local selected = GetSelectedDockFrame()
    if selected == nil then return general:IsShown() end
    return selected == general
end

-- Supprime l'onglet "PNJ" créé par la v2.0 du module.
local function RemoveOldPnjTab()
    if not FCF_Close then return end
    for i = 3, NUM_CHAT_WINDOWS do
        local name = GetChatWindowInfo(i)
        local frame = _G["ChatFrame" .. i]
        if name == OS.OLD_TAB_NAME and frame and frame ~= DEFAULT_CHAT_FRAME
            and (frame.isDocked or frame:IsShown()) then
            FCF_Close(frame)
        end
    end
end

-- Vrai si cette boîte de saisie écrit "dans" l'onglet General, et que
-- General est bien l'onglet affiché.
local function IsGeneralEditBox(editBox)
    if not editBox or not IsGeneralTabActive() then return false end
    return editBox.chatFrame == GetGeneralFrame()
end

local function ShouldIntercept(editBox)
    if not OS.state.enabled then return false end
    if GetChannelData(OS.db.channelKey).passthrough then return false end
    if not IsGeneralEditBox(editBox) then return false end
    local chatType = editBox:GetAttribute("chatType")
    return not PASSTHROUGH_TYPES[chatType]
end

-- En-tête de la boîte de saisie : "PNJ Say :" / "PNJ Yell :"
local function UpdatePnjHeader(editBox)
    if not ShouldIntercept(editBox) then return end
    local header = editBox.header or _G[editBox:GetName() .. "Header"]
    if not header then return end

    local data = GetChannelData(OS.db.channelKey)
    header:SetText("PNJ " .. data.label .. " : ")
    header:SetTextColor(data.color[1], data.color[2], data.color[3])
    header:SetWidth(0)

    local suffix = editBox.headerSuffix or _G[editBox:GetName() .. "HeaderSuffix"]
    if suffix then suffix:Hide() end
    editBox:SetTextInsets(15 + header:GetWidth(), 13, 0, 0)
end

-- L'addon ChatBubble pose une bulle (aura) sur NOTRE personnage pendant
-- qu'on tape en Say. En mode PNJ ce n'est pas nous qui parlons : on coupe
-- temporairement ChatBubble, et on rétablit sa valeur dès que la saisie
-- se ferme, qu'on change d'onglet ou qu'on repasse en M.J.
local chatBubbleSavedEnabled = nil

local function SetChatBubbleSuppressed(suppress)
    if type(chatBubbleOptions) ~= "table" then return end
    if suppress then
        if chatBubbleSavedEnabled == nil then
            chatBubbleSavedEnabled = chatBubbleOptions.enabled
            chatBubbleOptions.enabled = false
        end
    elseif chatBubbleSavedEnabled ~= nil then
        chatBubbleOptions.enabled = chatBubbleSavedEnabled
        chatBubbleSavedEnabled = nil
    end
end

local function UpdateChatBubbleSuppression(editBox)
    SetChatBubbleSuppressed(editBox ~= nil and editBox:IsShown() and ShouldIntercept(editBox))
end

local function RefreshActiveEditBoxHeader()
    local editBox = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if editBox and ChatEdit_UpdateHeader then
        ChatEdit_UpdateHeader(editBox)
    end
end

local function InstallChatHooks()
    if hooksInstalled then return end
    hooksInstalled = true

    -- Même technique que Total RP 3 : on passe après le parsing de
    -- Blizzard (les commandes /xxx ont déjà été exécutées), on récupère
    -- le texte, puis on vide la boîte pour que l'envoi normal n'ait
    -- plus rien à envoyer.
    hooksecurefunc("ChatEdit_ParseText", function(editBox, send)
        if send ~= 1 or not ShouldIntercept(editBox) then return end

        local raw = editBox:GetText() or ""
        local text = Trim(raw)
        if text == "" or text:sub(1, 1) == "." or text:sub(1, 1) == "/" then
            return
        end

        SendNpcSpeech(text)
        if editBox.AddHistoryLine then
            editBox:AddHistoryLine(raw)
        end
        editBox:SetText("")
    end)

    if ChatEdit_UpdateHeader then
        hooksecurefunc("ChatEdit_UpdateHeader", function(editBox)
            UpdatePnjHeader(editBox)
            UpdateChatBubbleSuppression(editBox)
        end)
    end

    for i = 1, NUM_CHAT_WINDOWS do
        local editBox = _G["ChatFrame" .. i .. "EditBox"]
        if editBox then
            editBox:HookScript("OnEditFocusGained", UpdateChatBubbleSuppression)
            editBox:HookScript("OnHide", function() SetChatBubbleSuppressed(false) end)
        end
    end

    -- Changement d'onglet : en-tête de saisie et visibilité du bouton.
    if FCFDock_SelectWindow then
        hooksecurefunc("FCFDock_SelectWindow", function()
            RefreshActiveEditBoxHeader()
            UpdateToggleVisibility()
        end)
    end
end

-- //////////////////////////////////////////////////////////
-- Bouton N.S. / N.Y. / M.J.
-- //////////////////////////////////////////////////////////

local function UpdateToggleButton()
    if not toggleButton then return end
    local data = GetChannelData(OS.db.channelKey)
    local a, b = data.short:match("^(%a%.)(%a%.)$")
    toggleButton.label:SetText((a or data.short) .. "\n" .. (b or ""))
    toggleButton.label:SetTextColor(data.color[1], data.color[2], data.color[3])
    toggleButton.accent:SetColorTexture(data.color[1], data.color[2], data.color[3], 0.85)
end

-- Le bouton n'est visible que lorsque l'onglet General est affiché.
UpdateToggleVisibility = function()
    if not toggleButton then return end
    toggleButton:SetShown(OS.state.enabled and IsGeneralTabActive() or false)
end

local function CycleChannel()
    local currentIndex = 1
    for i = 1, #OS.channels do
        if OS.channels[i].key == OS.db.channelKey then
            currentIndex = i
            break
        end
    end
    if not OS.channels[currentIndex].passthrough then
        OS.db.lastNpcKey = OS.channels[currentIndex].key
    end
    currentIndex = (currentIndex % #OS.channels) + 1
    OS.db.channelKey = OS.channels[currentIndex].key
    UpdateToggleButton()
    RefreshActiveEditBoxHeader()
end
OS.CycleChannel = CycleChannel

-- /pnj : bascule M.J. <-> PNJ (en reprenant le dernier mode PNJ utilisé,
-- Say ou Yell).
local function TogglePnjMode()
    local data = GetChannelData(OS.db.channelKey)
    if data.passthrough then
        local last = OS.db.lastNpcKey
        OS.db.channelKey = (last and not GetChannelData(last).passthrough) and last or "SAY"
    else
        OS.db.lastNpcKey = data.key
        OS.db.channelKey = "GM"
    end
    UpdateToggleButton()
    RefreshActiveEditBoxHeader()
    OmegaHub.Print("Omega Speak : " .. GetChannelData(OS.db.channelKey).desc)
end
OS.TogglePnjMode = TogglePnjMode

local function AnchorToggleButton()
    if not toggleButton then return end
    toggleButton:ClearAllPoints()
    local anchor = _G.EpsilonChatToggleButton or _G.ChatFrameChannelButton
    if anchor then
        toggleButton:SetPoint("TOP", anchor, "BOTTOM", 0, -2)
    else
        toggleButton:SetPoint("BOTTOMLEFT", DEFAULT_CHAT_FRAME, "TOPLEFT", -32, 0)
    end
end

local function CreateToggleButton()
    local btn = CreateFrame("Button", "OmegaSpeakNpcToggleButton", UIParent)
    btn:SetSize(24, 44)
    btn:RegisterForClicks("LeftButtonUp")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.85)

    local border = btn:CreateTexture(nil, "BORDER")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.82, 0.66, 0.20, 0.55)
    border:SetDrawLayer("BACKGROUND", -1)

    local accent = btn:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("BOTTOMLEFT", 2, 2)
    accent:SetPoint("BOTTOMRIGHT", -2, 2)
    accent:SetHeight(2)
    btn.accent = accent

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1.0, 0.88, 0.30, 0.15)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER", 0, 1)
    label:SetJustifyH("CENTER")
    label:SetSpacing(2)
    btn.label = label

    btn:SetScript("OnClick", function(self)
        CycleChannel()
        PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        if GameTooltip:IsOwned(self) then
            self:GetScript("OnEnter")(self)
        end
    end)

    btn:SetScript("OnEnter", function(self)
        local data = GetChannelData(OS.db.channelKey)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Parole PNJ", 1, 1, 1)
        GameTooltip:AddLine("Mode : " .. data.desc, data.color[1], data.color[2], data.color[3])
        if data.passthrough then
            GameTooltip:AddLine("Le chat General fonctionne normalement : tu écris en tant que joueur.", 0.8, 0.8, 0.8, true)
        else
            GameTooltip:AddLine("Ce que tu écris dans General est dit par le PNJ ciblé.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:AddLine("Clic : N.S. → N.Y. → M.J.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    toggleButton = btn
    OS.ToggleButton = btn
    AnchorToggleButton()
    UpdateToggleButton()
end

-- //////////////////////////////////////////////////////////
-- Enable / Disable (API Hub)
-- //////////////////////////////////////////////////////////

function OS:Enable()
    OS.state.enabled = true

    if not toggleButton then CreateToggleButton() end
    AnchorToggleButton()
    UpdateToggleButton()
    UpdateToggleVisibility()

    InstallChatHooks()

    -- Les fenêtres de chat sauvegardées ne sont restaurées qu'après le
    -- chargement : on attend un peu avant de nettoyer l'ancien onglet.
    C_Timer.After(2, function()
        RemoveOldPnjTab()
        UpdateToggleVisibility()
    end)

    SLASH_OMEGASPEAK1 = "/ospeak"
    SlashCmdList["OMEGASPEAK"] = function(msg)
        msg = Trim(msg or "")
        if msg == "" then
            CycleChannel()
            OmegaHub.Print("Omega Speak : mode " .. GetChannelData(OS.db.channelKey).short)
            return
        end
        SendNpcSpeech(msg)
    end

    SLASH_OMEGASPEAKPNJ1 = "/pnj"
    SlashCmdList["OMEGASPEAKPNJ"] = function() TogglePnjMode() end

    OmegaHub:SetModuleLoaded("Omega_Speak", true)
    if not OmegaHub._startingUp then
        OmegaHub.Print("Omega Speak activé. Bouton |cffffd100N.S. / N.Y. / M.J.|r sous le E du chat.")
    end
end

function OS:Disable()
    OS.state.enabled = false
    SetChatBubbleSuppressed(false)

    if toggleButton then toggleButton:Hide() end
    RefreshActiveEditBoxHeader()

    SLASH_OMEGASPEAK1 = nil
    SlashCmdList["OMEGASPEAK"] = nil
    SLASH_OMEGASPEAKPNJ1 = nil
    SlashCmdList["OMEGASPEAKPNJ"] = nil

    OmegaHub:SetModuleLoaded("Omega_Speak", false)
    OmegaHub.Print("Omega Speak désactivé.")
end

-- //////////////////////////////////////////////////////////
-- Init
-- //////////////////////////////////////////////////////////

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then
        -- Ne jamais sauvegarder ChatBubble dans l'état "coupé".
        SetChatBubbleSuppressed(false)
        return
    end

    OmegaSpeakDB = OmegaSpeakDB or {}
    -- Par défaut : M.J. (chat normal), pour ne jamais faire parler un PNJ
    -- par surprise à la première connexion.
    if OmegaSpeakDB.channelKey == nil then OmegaSpeakDB.channelKey = "GM" end

    -- Nettoyage de l'ancien lanceur / fenêtre (v1.x)
    OmegaSpeakDB.launcherX = nil
    OmegaSpeakDB.launcherY = nil
    OmegaSpeakDB.panelOpen = nil
    OmegaSpeakDB.settings  = nil

    OS.db = OmegaSpeakDB

    OmegaHub:RegisterModule({ name = "Omega_Speak", module = OS, version = OMEGA_SPEAK_VERSION })

    if OmegaHub:IsModuleEnabled("Omega_Speak") then
        OS:Enable()
    end
end)
