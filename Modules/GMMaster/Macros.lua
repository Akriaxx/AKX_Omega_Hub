-- ============================================================
--  GM Master — Macros techniques et barre MJ
--  Une macro technique = une ou plusieurs commandes serveur, une par
--  ligne, écrites librement (« mod speed 20 », « .ph f n scale 2 »).
--  Chaque ligne est résolue avec la liste des commandes du serveur
--  (Abbrev.generated.lua, issue d'EpsilonLib) : on retrouve la
--  commande complète, sa syntaxe documentée et le nombre d'arguments
--  attendus, puis on l'envoie sous sa forme abrégée sans ambiguïté.
--
--  Variables : {cible} / {target} = nom de la cible, {moi} / {me} =
--  votre nom. Une ligne qui commence par # est un commentaire, une
--  ligne qui commence par / est une commande du client (/run, /reload).
-- ============================================================

GMMaster = GMMaster or {}
local GM = GMMaster
local Trim = function(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local MACRO_LINES_MAX = 10
GM.MACRO_LINES_MAX = MACRO_LINES_MAX

-- ── Résolution d'une ligne ────────────────────────────────────────────────
-- Même règle que le serveur : un mot désigne la commande dont le nom est
-- identique, sinon l'unique commande sœur qui commence par ce mot.
-- Renvoie une table :
--   path      = { "modify", "speed" }     (mots complets reconnus)
--   args      = { "20" }                  (le reste, jamais abrégé)
--   node      = nœud de l'arbre (syn, req, run)
--   short     = « mod sp 20 »             (forme envoyée, sans point)
--   status    = "ok" | "warn" | "error"
--   problem   = message lisible si status ~= "ok"

local function Candidates(level, word)
    local list = {}
    for name in pairs(level) do
        if name:sub(1, #word) == word then list[#list + 1] = name end
    end
    table.sort(list)
    return list
end

function GM.ResolveLine(line)
    -- Commande du client (/run, /reload, /dance, /omh…) : exécutée telle
    -- quelle par le jeu, sans passer par le serveur ni être abrégée.
    local slash = Trim(line)
    if slash:match("^/%S") then
        return { path = {}, args = {}, raw = slash, short = slash, full = slash,
                 slash = true, status = "ok" }
    end
    local text = Trim(line):gsub("^%.+", "")
    local words = {}
    for w in text:gmatch("%S+") do words[#words + 1] = w end
    local res = { path = {}, args = {}, raw = text }
    if #words == 0 then
        res.status, res.problem = "error", "Ligne vide"
        return res
    end

    local level, node, i = GM.CommandTree or {}, nil, 1
    local shortWords = {}
    while i <= #words and level do
        local word = words[i]:lower()
        local key = level[word] and word
        if not key then
            local list = Candidates(level, word)
            if #list == 1 then
                key = list[1]
            elseif #list > 1 then
                -- Comme le serveur : un mot qui commence plusieurs
                -- sous-commandes est refusé (« .n s » : say, scale, set…),
                -- même après une commande qui accepte des arguments.
                res.ambiguous = { word = words[i], options = list }
                break
            else
                break
            end
        end
        node = level[key]
        res.path[#res.path + 1] = key
        shortWords[#shortWords + 1] = node.s
        level = node.sub
        i = i + 1
    end
    for j = i, #words do
        res.args[#res.args + 1] = words[j]
        shortWords[#shortWords + 1] = words[j]
    end
    res.node = node

    if res.ambiguous then
        local opts = table.concat(res.ambiguous.options, ", ", 1, math.min(6, #res.ambiguous.options))
        if #res.ambiguous.options > 6 then opts = opts .. "…" end
        res.status, res.problem = "error", "« " .. res.ambiguous.word .. " » est ambigu : " .. opts
        res.short = text
    elseif not node then
        res.status, res.problem = "warn", "Commande absente de la doc EpsilonLib : envoyée telle quelle"
        res.short = text
    elseif not node.run then
        local subs = {}
        for name in pairs(node.sub or {}) do subs[#subs + 1] = name end
        table.sort(subs)
        local list = table.concat(subs, ", ", 1, math.min(6, #subs))
        if #subs > 6 then list = list .. "…" end
        res.status, res.problem = "error", "Sous-commande attendue : " .. list
        res.short = table.concat(shortWords, " ")
    else
        res.short = table.concat(shortWords, " ")
        if (node.req or 0) > #res.args then
            res.status = "warn"
            res.problem = "La doc attend " .. node.req .. " argument" .. (node.req > 1 and "s" or "")
                .. " (" .. #res.args .. " fourni" .. (#res.args > 1 and "s" or "") .. ")"
        else
            res.status = "ok"
        end
    end
    res.full = table.concat(res.path, " ")
    if #res.args > 0 then res.full = (res.full ~= "" and res.full .. " " or "") .. table.concat(res.args, " ") end
    if #res.short + 1 > 255 then
        res.status, res.problem = "error", "Commande trop longue : " .. (#res.short + 1) .. " / 255 caractères"
    end
    return res
end

-- ── Variables ─────────────────────────────────────────────────────────────

local function TargetName()
    if UnitExists and UnitExists("target") then
        return GetUnitName and GetUnitName("target", true) or UnitName("target")
    end
end

--- Remplace {cible} et {moi}. Renvoie le texte ou nil + erreur.
function GM.ExpandVariables(line)
    local err
    local out = line:gsub("{(%a+)}", function(name)
        name = name:lower()
        if name == "cible" or name == "target" then
            local t = TargetName()
            if not t then err = "Aucune cible pour {" .. name .. "}" return "" end
            return t
        elseif name == "moi" or name == "me" then
            return UnitName("player") or ""
        end
    end)
    if err then return nil, err end
    return out
end

--- Lignes utiles d'une macro (sans vides ni commentaires).
function GM.MacroLines(text)
    local lines = {}
    for line in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do
        line = Trim(line)
        if line ~= "" and not line:match("^#") then lines[#lines + 1] = line end
    end
    return lines
end

-- ── Interrupteurs ─────────────────────────────────────────────────────────
-- « [on/off] » dans une ligne est remplacé par on ou off selon l'état.

local SWITCH_TOKEN = "%[[oO][nN]/[oO][fF][fF]%]"

function GM.HasSwitchToken(text)
    return tostring(text or ""):find(SWITCH_TOKEN) ~= nil
end

function GM.ApplySwitchToken(text, on)
    return (tostring(text or ""):gsub(SWITCH_TOKEN, on and "on" or "off"))
end

--- Analyse complète d'une macro, sans rien envoyer (variables non
--- remplacées : la cible du moment n'est pas connue à l'édition).
function GM.CheckMacro(text)
    local report, worst = {}, "ok"
    local lines = GM.MacroLines(text)
    if #lines == 0 then return report, "empty" end
    for i, line in ipairs(lines) do
        local res = GM.ResolveLine(GM.ApplySwitchToken(line, true))
        report[i] = res
        if res.status == "error" then worst = "error"
        elseif res.status == "warn" and worst == "ok" then worst = "warn" end
    end
    if #lines > MACRO_LINES_MAX then worst = "error" end
    return report, worst
end

-- ── Commandes du client ───────────────────────────────────────────────────
-- Une ligne qui commence par / est une commande du jeu ou d'un addon.
-- On cherche d'abord son gestionnaire dans SlashCmdList (/run, /reload,
-- commandes d'addons) ; sinon (émotes, commandes sécurisées) on la fait
-- passer par la zone de saisie du chat, exactement comme si on la tapait.

local function FindSlashHandler(command)
    command = command:lower()
    for key, handler in pairs(SlashCmdList or {}) do
        for i = 1, 20 do
            local alias = _G["SLASH_" .. key .. i]
            if alias and alias:lower() == command then return handler end
        end
    end
end

function GM.RunSlash(line)
    local command, rest = Trim(line):match("^(/%S+)%s*(.-)$")
    if not command then return false end
    local handler = FindSlashHandler(command)
    if handler then
        handler(rest, DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
        return true
    end
    local editBox = (ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend())
        or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    if editBox and ChatEdit_SendText then
        editBox:SetText(Trim(line))
        ChatEdit_SendText(editBox, 0)
        return true
    end
    return false
end

--- Exécute une macro technique. Renvoie ok, message.
function GM:RunMacro(text)
    local lines = GM.MacroLines(text)
    if #lines == 0 then return false, "Case vide" end
    if #lines > MACRO_LINES_MAX then
        self.lastError = "Macro trop longue : " .. MACRO_LINES_MAX .. " lignes au plus"
        self.Notify()
        return false, self.lastError
    end
    local cmds = {}
    for i, line in ipairs(lines) do
        local expanded, err = GM.ExpandVariables(line)
        if not expanded then
            self.lastError = err; self.Notify()
            return false, err
        end
        local res = GM.ResolveLine(expanded)
        if res.status == "error" then
            self.lastError = res.problem; self.Notify()
            return false, res.problem
        end
        cmds[i] = res.short
    end
    self.lastError = nil
    self:Emit(cmds)
    return true, self.lastCommand
end

-- ── Recettes de case ──────────────────────────────────────────────────────
-- Une recette = un type de case tout prêt : on choisit « Aura de PNJ »,
-- on tape l'ID, et la case se construit (commandes, libellé, icône).
-- Les modèles utilisent les mots complets ; l'envoi les abrège.
--   fields : id (entier), number, text, ou pick (liste de boutons ; une
--            option peut porter ses propres cmds / second / mode).
--   mode   : simple | toggle | alt (second = désactivation ou Alt + clic).
-- Toutes les commandes sont vérifiées par le test contre la doc EpsilonLib.

local SPELL = { key = "id", label = "ID du sort", kind = "id", spell = true }

GM.SlotRecipes = {
    -- Une seule recette d'aura (26 novembre 2026) : on la choisit dans la
    -- banque d'auras ouverte à droite (avec l'aperçu), puis joueur ou PNJ.
    -- TOUJOURS clic = poser, Alt + clic = retirer.
    { key = "aura", title = "Auras",
      desc = "Choisissez l'aura dans la banque à droite (clic : aperçu), puis Joueur ou PNJ. Clic : pose l'aura. Alt + clic : la retire.",
      fields = { SPELL, { key = "cible", label = "Sur", kind = "pick", default = "joueur", options = {
          { value = "joueur", label = "Joueur", cmds = "aura {id}", second = "unaura {id}", mode = "alt" },
          { value = "pnj",    label = "PNJ",    cmds = "npc set aura {id}", second = "npc set unaura {id}", mode = "alt" },
      } } }, mode = "alt", cmds = "aura {id}", second = "unaura {id}", label = "{spell}" },
    { key = "cast", title = "Lancer un sort",
      desc = "Lance le sort sur votre cible (sur vous sans cible).",
      fields = { SPELL }, cmds = "cast {id}", label = "{spell}" },
    { key = "speed", title = "Vitesse",
      desc = "Fixe votre vitesse (1 = normale).",
      fields = { { key = "value", label = "Vitesse", kind = "number", default = "20" } },
      cmds = "modify speed {value}", label = "Vitesse {value}" },
    { key = "scale", title = "Taille",
      desc = "Fixe votre taille, ou celle de la cible (1 = normale).",
      fields = { { key = "value", label = "Taille", kind = "number", default = "1" } },
      cmds = "modify scale {value}", label = "Taille {value}" },
    { key = "cheat", title = "Triche on / off",
      desc = "Interrupteur : l'état réel est lu sur le serveur (EpsilonLib).",
      fields = { { key = "cheat", label = "Triche", kind = "pick", options = {
          { value = "fly",       label = "Vol" },
          { value = "god",       label = "Invulnérable" },
          { value = "cooldown",  label = "Sans recharge" },
          { value = "casttime",  label = "Sort instant" },
          { value = "power",     label = "Sans coût" },
          { value = "duration",  label = "Auras infinies" },
          { value = "waterwalk", label = "Marche sur l'eau" },
      } } },
      mode = "toggle", cmds = "cheat {cheat} [on/off]", label = "{pick}" },
    { key = "morph", title = "Morph",
      desc = "Clic : prendre l'apparence. Alt + clic : démorpher.",
      fields = { { key = "id", label = "ID d'affichage", kind = "id" } }, mode = "alt",
      cmds = "morph {id}", second = "demorph", label = "Morph {id}" },
    { key = "npcemote", title = "Émote de PNJ",
      desc = "Clic : le PNJ ciblé joue l'émote. Alt + clic : l'arrête.",
      fields = { { key = "id", label = "ID d'émote", kind = "id" } }, mode = "alt",
      cmds = "npc emote {id}", second = "npc emote 0", label = "Émote {id}" },
    { key = "npccast", title = "Sort lancé par PNJ",
      desc = "Clic : le PNJ ciblé lance le sort sur lui-même. Alt + clic : le lance à votre position.",
      fields = { SPELL }, mode = "alt",
      cmds = "npc cast {id}", second = "npc cast area {id}", label = "{spell}" },
    { key = "npcanim", title = "Animation de cible",
      desc = "Joue une animation sur la cible. Chercher son ID avec .lookup emote.",
      fields = { { key = "id", label = "ID d'animation", kind = "id" } },
      cmds = "modify anim {id}", label = "Animation {id}" },
    { key = "npcspawn", title = "Faire apparaître un PNJ",
      desc = "Fait apparaître la créature devant vous.",
      fields = { { key = "id", label = "ID créature", kind = "id" } },
      cmds = "npc spawn {id}", label = "PNJ {id}" },
    { key = "gobspawn", title = "Poser un objet",
      desc = "Pose l'objet de décor à votre position.",
      fields = { { key = "id", label = "ID objet", kind = "id" } },
      cmds = "gobject spawn {id}", label = "Objet {id}" },
    { key = "tele", title = "Téléportation",
      desc = "Vous téléporte au lieu indiqué.",
      fields = { { key = "text", label = "Lieu", kind = "text" } },
      cmds = "tele {text}", label = "{text}" },
    { key = "npc", title = "PNJ ciblé",
      desc = "Une action sur le PNJ ciblé, sans rien taper.",
      fields = { { key = "act", label = "Action", kind = "pick", options = {
          { value = "info",      label = "Infos",       cmds = "npc info" },
          { value = "move",      label = "Amener ici",  cmds = "npc move" },
          { value = "turn",      label = "Vers moi",    cmds = "npc turn here" },
          { value = "follow",    label = "Me suit",     cmds = "npc follow", second = "npc follow stop", mode = "alt" },
          { value = "delete",    label = "Supprimer",   cmds = "npc delete" },
          { value = "near",      label = "PNJ proches", cmds = "npc near 20" },
          { value = "stopemote", label = "Stop émote",  cmds = "npc emote 0" },
      } } } },
    { key = "forge", title = "Forge (.ph f n)",
      desc = "Une action de forge sur le PNJ forgé ciblé.",
      fields = { { key = "act", label = "Action", kind = "pick", options = {
          { value = "create",   label = "Forger",      cmds = "phase forge npc create" },
          { value = "copy",     label = "Dupliquer",   cmds = "phase forge npc copy" },
          { value = "list",     label = "Mes forgés",  cmds = "phase forge npc list" },
          { value = "click",    label = "Cliquable",   cmds = "phase forge npc clickable on", second = "phase forge npc clickable off", mode = "alt" },
          { value = "blue",     label = "Nom bleu",    cmds = "phase forge npc fakeplayer on", second = "phase forge npc fakeplayer off", mode = "alt" },
          { value = "gossip",   label = "Dialogue",    cmds = "phase forge npc gossip enable", second = "phase forge npc gossip disable", mode = "alt" },
          { value = "debug",    label = "Débogage",    cmds = "phase forge npc gossip debug" },
          { value = "outfit",   label = "Tenue +",     cmds = "phase forge npc outfit add" },
          { value = "strip",    label = "Déshabiller", cmds = "phase forge npc outfit unequip all" },
          { value = "displays", label = "Displays",    cmds = "phase forge npc displays list" },
      } } } },
    { key = "phase", title = "Phase et lieux",
      desc = "Mode MJ, sortie de phase, position, joueurs.",
      fields = { { key = "act", label = "Action", kind = "pick", options = {
          { value = "dm",     label = "Mode MJ",     cmds = "phase dm [on/off]", mode = "toggle" },
          { value = "exit",   label = "Quitter",     cmds = "phase exit" },
          { value = "gps",    label = "Ma position", cmds = "gps" },
          { value = "appear", label = "Rejoindre",   cmds = "appear {cible}" },
          { value = "summon", label = "Invoquer",    cmds = "summon {cible}" },
          { value = "normal", label = "Tout normal", cmds = "modify scale 1\nmodify speed 1\ndemorph" },
          { value = "combat", label = "Fin combat",  cmds = "combatstop" },
      } } } },
    { key = "free", title = "Commande libre", free = true,
      desc = "Écrire soi-même une ou plusieurs commandes." },
}

GM.RecipeByKey = {}
for _, recipe in ipairs(GM.SlotRecipes) do
    GM.RecipeByKey[recipe.key] = recipe
    recipe.fields = recipe.fields or {}
end

--- Construit une case à partir d'une recette et des valeurs saisies.
--- Renvoie { mode, cmds, second, label, icon } ou nil + message.
function GM.BuildRecipe(recipe, values)
    values = values or {}
    local subs, out = {}, { mode = recipe.mode or "simple" }
    local cmds, second = recipe.cmds, recipe.second
    for _, f in ipairs(recipe.fields) do
        local v = Trim(values[f.key] or f.default or "")
        if f.spell and v ~= "" and not tonumber(v) then
            local _, _, spellID = GM.SpellInfo(v)
            if not spellID then return nil, "Sort inconnu : " .. v end
            v = tostring(spellID)
        end
        if f.kind == "pick" then
            local opt
            for _, o in ipairs(f.options) do if o.value == v then opt = o end end
            if not opt then return nil, "Choisir : " .. f.label end
            subs.pick = opt.label
            if opt.cmds then
                cmds, second, out.mode = opt.cmds, opt.second, opt.mode or "simple"
            end
        elseif v == "" then
            return nil, "Renseigner : " .. f.label
        elseif f.kind == "id" and not v:match("^%d+$") then
            return nil, f.label .. " : nombre entier attendu"
        elseif f.kind == "number" and not tonumber(v) then
            return nil, f.label .. " : nombre attendu"
        end
        subs[f.key] = v
        if f.spell then
            local name, icon = GM.SpellInfo(v)
            subs.spell = name or ("Sort " .. v)
            out.icon = icon and tostring(icon) or nil
        end
    end
    local function Fill(t)
        return t and (t:gsub("{(%w+)}", function(k) return subs[k] end)) or nil
    end
    out.cmds, out.second = Fill(cmds), Fill(second)
    out.label = GM.Utf8Cut(Fill(recipe.label or "{pick}") or recipe.title, 24)
    return out
end

--- Options de SetSlot correspondant au résultat d'une recette.
function GM.RecipeSlotOptions(recipe, values, built)
    local params = {}
    for _, f in ipairs(recipe.fields) do params[f.key] = Trim(values[f.key] or f.default or "") end
    return { mode = built.mode, cmdsOff = built.second, cmdsAlt = built.second,
             recipe = recipe.key, params = params }
end

-- ── Barre ─────────────────────────────────────────────────────────────────

GM.BAR_LIMITS = {
    cols = { 1, 24 }, rows = { 1, 12 }, size = { 24, 72 }, gap = { 0, 12 },
}

local DEFAULT_SLOTS = {
    { label = "Vitesse 1",  cmds = "mod speed 1" },
    { label = "Vitesse 20", cmds = "mod speed 20" },
    { label = "Vitesse 50", cmds = "mod speed 50" },
    { label = "Vol",        cmds = "cheat fly [on/off]" },
    { label = "Invulnérable", cmds = "cheat god [on/off]" },
    { label = "Normal",     cmds = "mod scale 1\nmod speed 1\ndemorph" },
}

-- ── Profils de barre (26 novembre 2026) ───────────────────────────────────
-- Les barres vivent dans GMMasterDB.barProfiles (compte), une par profil ;
-- chaque personnage retient le sien (GMMasterCharDB.barProfil). L'ancienne
-- barre unique (GMMasterDB.bar) devient le profil « Défaut ». Un personnage
-- qui n'a rien choisi utilise « Défaut ».
GM.PROFIL_DEFAUT = "Défaut"

local function NouvelleBarre(vide)
    local b = { cols = 6, rows = 2, size = 40, gap = 4, shown = true, locked = false,
                labels = true, slots = {} }
    if not vide then
        for i, slot in ipairs(DEFAULT_SLOTS) do b.slots[i] = { label = slot.label, cmds = slot.cmds } end
    end
    return b
end

local function Profils()
    local db = GM.EnsureDB()
    db.barProfiles = db.barProfiles or {}
    if db.bar then
        if not db.barProfiles[GM.PROFIL_DEFAUT] then db.barProfiles[GM.PROFIL_DEFAUT] = db.bar end
        db.bar = nil
    end
    if not next(db.barProfiles) then db.barProfiles[GM.PROFIL_DEFAUT] = NouvelleBarre(false) end
    return db.barProfiles
end

function GM.BarProfileName()
    local profils = Profils()
    local char = GM.EnsureCharDB()
    local nom = char.barProfil
    if not nom or not profils[nom] then
        nom = profils[GM.PROFIL_DEFAUT] and GM.PROFIL_DEFAUT or next(profils)
        char.barProfil = nom
    end
    return nom
end

function GM.BarProfileNames()
    local noms = {}
    for nom in pairs(Profils()) do noms[#noms + 1] = nom end
    table.sort(noms, function(a, b)
        if a == GM.PROFIL_DEFAUT then return true end
        if b == GM.PROFIL_DEFAUT then return false end
        return a:lower() < b:lower()
    end)
    return noms
end

function GM:UseBarProfile(nom)
    if not Profils()[nom] then return false end
    GM.EnsureCharDB().barProfil = nom
    if GM.Notify then GM.Notify() end
    return true
end

-- Un nom libre, d'après le personnage : « Nytherah », « Nytherah 2 »…
local function NomLibre(base)
    local profils = Profils()
    base = (base and base ~= "") and base or "Profil"
    if not profils[base] then return base end
    local n = 2
    while profils[base .. " " .. n] do n = n + 1 end
    return base .. " " .. n
end

-- Nouveau profil pour ce personnage : vide, ou copie du profil courant.
function GM:NewBarProfile(copier)
    local profils = Profils()
    local nom = NomLibre(UnitName and UnitName("player") or nil)
    local barre
    if copier then
        local source = profils[GM.BarProfileName()]
        barre = CopyTable and CopyTable(source) or NouvelleBarre(true)
    else
        barre = NouvelleBarre(true)
        local courant = profils[GM.BarProfileName()]
        if courant then barre.point = courant.point end
    end
    profils[nom] = barre
    return self:UseBarProfile(nom) and nom
end

-- Supprimer le profil courant (jamais le dernier). Les personnages qui
-- l'utilisaient reviennent à « Défaut » (ou au premier restant).
function GM:DeleteBarProfile()
    local profils = Profils()
    local nom = GM.BarProfileName()
    local reste = 0
    for _ in pairs(profils) do reste = reste + 1 end
    if reste <= 1 then return false end
    profils[nom] = nil
    GM.EnsureCharDB().barProfil = nil
    GM.BarProfileName()
    if GM.Notify then GM.Notify() end
    return true
end

function GM.EnsureBar()
    local bar = Profils()[GM.BarProfileName()]
    bar.slots = bar.slots or {}
    for i, slot in pairs(bar.slots) do
        if GM.IsSwitch(slot) and not slot.id then slot.id = "slot" .. i .. "-" .. math.random(100000, 999999) end
    end
    for key, lim in pairs(GM.BAR_LIMITS) do
        bar[key] = math.max(lim[1], math.min(lim[2], math.floor(tonumber(bar[key]) or lim[1])))
    end
    return bar
end

function GM:GetSlot(i) return self.EnsureBar().slots[i] end

local function TrimBlock(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Types de case :
---   simple : le clic envoie les commandes ;
---   toggle : interrupteur on / off (opts.cmdsOff, ou [on/off] dans les lignes) ;
---   alt    : clic = commandes, Alt + clic = opts.cmdsAlt (poser / retirer).
GM.SLOT_MODES = { "simple", "toggle", "alt" }
GM.SLOT_MODE_LABELS = { simple = "Simple", toggle = "Interrupteur on / off", alt = "Clic / Alt + clic" }

function GM.SlotMode(slot)
    if not slot then return "simple" end
    if slot.toggle or GM.HasSwitchToken(slot.cmds) then return "toggle" end
    if slot.cmdsAlt then return "alt" end
    return "simple"
end

function GM:SetSlot(i, label, cmds, icon, opts)
    local bar = self.EnsureBar()
    label, cmds, icon = Trim(label), TrimBlock(cmds), Trim(icon)
    opts = opts or {}
    if cmds == "" then
        bar.slots[i] = nil
    else
        local old = bar.slots[i]
        local slot = { label = label ~= "" and label or nil, cmds = cmds, icon = icon ~= "" and icon or nil }
        local mode = opts.mode or (opts.toggle and "toggle") or "simple"
        if GM.HasSwitchToken(cmds) then mode = "toggle" end
        if mode == "toggle" then
            local off = TrimBlock(opts.cmdsOff)
            slot.toggle = true
            slot.cmdsOff = off ~= "" and off or nil
            slot.id = old and old.id or (tostring(time and time() or 0) .. "-" .. math.random(100000, 999999))
        elseif mode == "alt" then
            local alt = TrimBlock(opts.cmdsAlt)
            slot.cmdsAlt = alt ~= "" and alt or nil
        end
        if opts.recipe and GM.RecipeByKey[opts.recipe] then
            slot.recipe = opts.recipe
            slot.params = {}
            for k, v in pairs(opts.params or {}) do slot.params[k] = v end
        end
        bar.slots[i] = slot
    end
    self.Notify()
end

-- ── État d'un interrupteur ────────────────────────────────────────────────

function GM.IsSwitch(slot)
    return slot ~= nil and (slot.toggle or GM.HasSwitchToken(slot.cmds)) and true or false
end

--- Commandes qui mènent à l'état voulu (on = true : activer).
function GM.SwitchCommands(slot, on)
    if not on and slot.cmdsOff and slot.cmdsOff ~= "" then return slot.cmdsOff end
    return GM.ApplySwitchToken(slot.cmds, on)
end

local function SwitchMemory()
    local db = GM.EnsureCharDB()
    db.switches = db.switches or {}
    return db.switches
end

--- Seconde partie manquante selon le type de case (nil si tout va bien).
function GM.SlotModeProblem(mode, cmds, second)
    if mode == "toggle" and not GM.HasSwitchToken(cmds) and TrimBlock(second) == "" then
        return "Interrupteur : écrire [on/off] dans une ligne, ou les commandes pour désactiver"
    elseif mode == "alt" and TrimBlock(second) == "" then
        return "Écrire les commandes envoyées avec Alt + clic"
    end
end

--- État actuel : true (activé) / false, et sa source :
---   "server" : triche suivie par EpsilonLib (réponses du serveur) ;
---   "aura"   : « aura <id> self », lue sur vos auras ;
---   "memory" : dernier état envoyé par cette case, pour ce personnage.
function GM:SwitchState(slot)
    local first = GM.MacroLines(GM.ApplySwitchToken(slot.cmds, true))[1]
    if first then
        local res = GM.ResolveLine(first)
        local cheat = EpsilonLib and EpsilonLib.Cheat
        if res.path[1] == "cheat" and res.path[2] and cheat and cheat.GetCheatStatus then
            local state = cheat.GetCheatStatus(res.path[2])
            if type(state) == "boolean" then return state, "server" end
        end
        local spell = tonumber(res.args[1])
        if res.full and res.path[1] == "aura" and #res.path == 1 and spell
            and (res.args[2] or ""):lower() == "self"
            and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
            return C_UnitAuras.GetPlayerAuraBySpellID(spell) ~= nil, "aura"
        end
    end
    return SwitchMemory()[slot.id or ""] == true, "memory"
end

GM.SWITCH_SOURCES = {
    server = "d'après le serveur (EpsilonLib)",
    aura   = "d'après vos auras",
    memory = "dernier état envoyé par cette case",
}

--- Bascule : envoie les commandes de l'état inverse.
function GM:RunSwitch(slot)
    local on = self:SwitchState(slot)
    local ok, msg = self:RunMacro(GM.SwitchCommands(slot, not on))
    if ok and slot.id then SwitchMemory()[slot.id] = not on end
    if ok then self.Notify() end
    return ok, msg
end

function GM:SwapSlots(a, b)
    local slots = self.EnsureBar().slots
    slots[a], slots[b] = slots[b], slots[a]
    self.Notify()
end

--- Première case vide visible (ou au-delà si la barre est pleine).
function GM:FirstFreeSlot()
    local bar = self.EnsureBar()
    for i = 1, bar.cols * bar.rows do
        if not bar.slots[i] then return i end
    end
end

--- Libellé affiché : le nom choisi, sinon la première commande.
function GM.SlotLabel(slot)
    if not slot then return "" end
    if slot.label then return slot.label end
    return (GM.MacroLines(slot.cmds)[1] or "")
end

--- alt = true : Alt était enfoncée au clic.
function GM:RunSlot(i, alt)
    local slot = self:GetSlot(i)
    if not slot then return false, "Case vide" end
    if GM.IsSwitch(slot) then return self:RunSwitch(slot) end
    if alt and slot.cmdsAlt then return self:RunMacro(slot.cmdsAlt) end
    return self:RunMacro(slot.cmds)
end

function GM:SetBarOption(key, value)
    local bar = self.EnsureBar()
    bar[key] = value
    self.EnsureBar()
    self.Notify()
end

function GM:ToggleBar(show)
    local bar = self.EnsureBar()
    if show == nil then show = not bar.shown end
    bar.shown = show and true or false
    if GMMasterBar then GMMasterBar:SetShown(self.enabled and bar.shown) end
end

-- ── Banque d'auras ────────────────────────────────────────────────────────
-- Auras favorites, chacune avec sa cible : vous, votre cible, ou le PNJ
-- ciblé (aura permanente de PNJ). Chaque aura peut devenir une case :
--   sur moi        : interrupteur (l'état est lu sur vos auras) ;
--   cible / PNJ    : clic = poser, Alt + clic = retirer.

GM.AURA_TARGETS = {
    { value = "self",   label = "Moi" },
    { value = "target", label = "Ma cible" },
    { value = "npc",    label = "PNJ ciblé" },
}
local AURA_CMDS = {
    self   = { on = "aura %d self",     off = "unaura %d self" },
    target = { on = "aura %d",          off = "unaura %d" },
    npc    = { on = "npc set aura %d",  off = "npc set unaura %d" },
}
local AURA_BANK_MAX = 200

--- Coupe une chaîne UTF-8 sans couper un caractère.
function GM.Utf8Cut(s, max)
    s = tostring(s or "")
    if #s <= max then return s end
    s = s:sub(1, max)
    -- retire un caractère multioctet incomplet en fin de chaîne
    local i = #s
    while i > 0 and s:byte(i) >= 0x80 and s:byte(i) < 0xC0 do i = i - 1 end
    if i > 0 and s:byte(i) >= 0xC0 then
        local need = s:byte(i) >= 0xF0 and 4 or s:byte(i) >= 0xE0 and 3 or 2
        if #s - i + 1 < need then s = s:sub(1, i - 1) end
    end
    return s
end

function GM.EnsureAuraBank()
    local db = GM.EnsureDB()
    db.auraBank = db.auraBank or {}
    return db.auraBank
end

function GM:FindAura(id)
    for i, entry in ipairs(GM.EnsureAuraBank()) do
        if entry.id == id then return i, entry end
    end
end

--- Ajoute une aura en tête de la banque. Renvoie ok, message.
function GM:AddAura(id, who, note)
    id = tonumber(Trim(id))
    if not id or id <= 0 or id % 1 ~= 0 then return false, "ID de sort : nombre entier attendu" end
    if self:FindAura(id) then return false, "Déjà dans la banque : " .. id end
    local bank = GM.EnsureAuraBank()
    if #bank >= AURA_BANK_MAX then return false, "Banque pleine (" .. AURA_BANK_MAX .. ")" end
    note = Trim(note)
    table.insert(bank, 1, { id = id, who = AURA_CMDS[who] and who or "self", note = note ~= "" and note or nil })
    self.Notify()
    return true
end

function GM:RemoveAura(index)
    table.remove(GM.EnsureAuraBank(), index)
    self.Notify()
end

function GM:CycleAuraTarget(entry)
    for i, t in ipairs(GM.AURA_TARGETS) do
        if t.value == entry.who then
            entry.who = GM.AURA_TARGETS[i % #GM.AURA_TARGETS + 1].value
            break
        end
    end
    self.Notify()
end

function GM.AuraTargetLabel(who)
    for _, t in ipairs(GM.AURA_TARGETS) do if t.value == who then return t.label end end
    return "?"
end

--- Commandes de pose et de retrait d'une entrée.
function GM.AuraCommands(entry)
    local c = AURA_CMDS[entry.who] or AURA_CMDS.self
    return c.on:format(entry.id), c.off:format(entry.id)
end

--- Nom affiché : la note, sinon le nom du sort, sinon l'ID.
function GM.AuraLabel(entry)
    if entry.note then return entry.note end
    local name = GM.SpellDisplayName and GM.SpellDisplayName(entry.id)
    return name or ("Aura " .. entry.id)
end

function GM:ApplyAura(entry, remove)
    local on, off = GM.AuraCommands(entry)
    return self:RunMacro(remove and off or on)
end

--- Crée une case de la barre pour cette aura. Renvoie l'index de la case.
-- Recette « aura » (clic = poser, Alt + clic = retirer) : un PNJ ciblé, ou
-- un joueur (vous, ou votre cible). Les anciennes recettes d'aura des cases
-- déjà posées se relisent ainsi (GM.AURA_CIBLE_ANCIENNE).
GM.AURA_CIBLE_ANCIENNE = { npcaura = "pnj", selfaura = "joueur", targetaura = "joueur" }

function GM:AuraToBar(entry)
    local recipe = GM.RecipeByKey.aura
    local values = { id = tostring(entry.id), cible = entry.who == "npc" and "pnj" or "joueur" }
    local built = GM.BuildRecipe(recipe, values)
    local label = GM.Utf8Cut(GM.AuraLabel(entry), 24)
    return self:AddToBar(label, built.cmds, built.icon, GM.RecipeSlotOptions(recipe, values, built))
end

-- Émotes, animations et casts favoris. La banque d'auras historique reste intacte.
GM.NPC_ACTIONS = {
    emote = { label = "Émote", command = "npc emote %d", alternate = "npc emote %d repeat", lookup = "lookup emote" },
    anim  = { label = "Animation", command = "modify anim %d", lookup = "lookup emote" },
    cast  = { label = "Cast", command = "npc cast %d", alternate = "npc cast area %d", lookup = "lookup spell" },
}

--- Nom lisible d'une émote, tiré d'Emotes.db2 (EmoteSlashCommand) :
-- « STATE_WORK_SHEATHED » -> « Work sheathed · boucle ». nil si inconnue.
function GM.EmoteName(id)
    local raw = GM.EmoteNames and GM.EmoteNames[tonumber(id)]
    if not raw then return nil end
    local name = raw:gsub("%(DNR%)", ""):gsub("^zzOLD_", ""):gsub("^Stand State: ", "")
    local loop = name:find("^[Ss][Tt][Aa][Nn][Dd]_[Ss][Tt][Aa][Tt][Ee]_") or name:find("^[Ss][Tt][Aa][Tt][Ee]_")
    name = name:gsub("^[Ss][Tt][Aa][Nn][Dd]_[Ss][Tt][Aa][Tt][Ee]_", ""):gsub("^[Ss][Tt][Aa][Tt][Ee]_", "")
        :gsub("^[Oo][Nn][Ee][Ss][Hh][Oo][Tt]_", ""):gsub("_", " ")
    name = Trim(name):lower()
    if name == "" then return nil end
    name = name:sub(1, 1):upper() .. name:sub(2)
    return loop and (name .. " · boucle") or name
end

-- Mots français -> mots des noms internes (anglais), pour la recherche d'émotes.
GM.EMOTE_SEARCH_FR = {
    parler = "talk", saluer = "salute", salut = "wave", coucou = "wave", ["révérence"] = "bow",
    acclamer = "cheer", ["hourra"] = "cheer", question = "question", manger = "eat", boire = "drink",
    danser = "dance", danse = "dance", rire = "laugh", dormir = "sleep", sommeil = "sleep",
    assis = "sit", asseoir = "sit", chaise = "chair", sol = "ground", grossier = "rude",
    rugir = "roar", genou = "kneel", agenouiller = "kneel", bisou = "kiss", embrasser = "kiss",
    pleurer = "cry", poulet = "chicken", supplier = "beg", mendier = "beg", applaudir = "applaud",
    crier = "shout", muscles = "flex", timide = "shy", montrer = "point", pointer = "point",
    debout = "stand", ["prêt"] = "ready", travail = "work", travailler = "work", forge = "smith",
    forger = "smith", marteau = "hammer", miner = "mining", mine = "mining", bois = "chopwood",
    ["bûcheron"] = "chopwood", ["blessé"] = "wound", attaque = "attack", attaquer = "attack",
    parer = "parry", esquiver = "dodge", bouclier = "shield", arc = "bow", fusil = "rifle",
    sort = "spell", incanter = "cast", canaliser = "channel", ["étourdi"] = "stun", mort = "dead",
    mourir = "death", oui = "yes", non = "no", ["pêche"] = "fishing", ["pêcher"] = "fishing",
    ramasser = "loot", fouiller = "loot", lire = "read", livre = "book", ivre = "drunk",
    garde = "guard", chanter = "chant", invoquer = "summon", transe = "trance", ["ligoté"] = "bound",
    ["accoudé"] = "lean", frotter = "scrub", nettoyer = "scrub", balayer = "sweep", ["tonneau"] = "barrel",
    ["caisse"] = "crate", sac = "sack", ramer = "rowing", mendiant = "beggar", crieur = "crier",
    barman = "bartend", ["méditer"] = "meditate", ["recroquevillé"] = "cower", peur = "cower",
    renifler = "sniff", ["piétiner"] = "stomp", nager = "swim", noyer = "drown", voler = "fly",
    tomber = "fall", marcher = "walk", ouvrir = "open", fermer = "close", furtif = "stealth",
    ["dépecer"] = "skinning", joaillerie = "jewelcrafting", viande = "chopmeat", fauconnier = "falconeer",
    ["étrangler"] = "strangulate", cannibaliser = "cannibalize", souffle = "breath", feu = "fire",
}

--- Recherche d'émotes par nom (anglais ou mot français) ou par ID. Liste triée par ID.
function GM.SearchEmotes(query)
    query = Trim(query or ""):lower()
    local results = {}
    if query == "" or not GM.EmoteNames then return results end
    local words = { query }
    for fr, en in pairs(GM.EMOTE_SEARCH_FR) do
        if fr:sub(1, #query) == query then words[#words + 1] = en end
    end
    for id in pairs(GM.EmoteNames) do
        local name = (GM.EmoteName(id) or ""):lower()
        local raw = GM.EmoteNames[id]:lower():gsub("_", " ")
        local hit = tostring(id) == query
        for _, word in ipairs(words) do
            if hit then break end
            hit = name:find(word, 1, true) or raw:find(word, 1, true)
        end
        if hit then results[#results + 1] = { id = id } end
    end
    table.sort(results, function(a, b) return a.id < b.id end)
    return results
end

--- Libellé d'un favori émote / animation / cast : note, sinon nom connu, sinon type + ID.
function GM.NpcActionLabel(kind, entry)
    if entry.note then return entry.note end
    local name = kind == "emote" and GM.EmoteName(entry.id) or kind == "cast" and GM.SpellDisplayName and GM.SpellDisplayName(entry.id)
    local spec = GM.NPC_ACTIONS[kind]
    return name or ((spec and spec.label or "") .. " " .. entry.id)
end

function GM.EnsureNpcActionBank(kind)
    local db = GM.EnsureDB()
    db.npcActionBank = db.npcActionBank or {}
    db.npcActionBank[kind] = db.npcActionBank[kind] or {}
    return db.npcActionBank[kind]
end

function GM:AddNpcAction(kind, id, note)
    if not GM.NPC_ACTIONS[kind] then return false, "Type inconnu" end
    id = tonumber(Trim(id))
    if not id or id <= 0 or id % 1 ~= 0 then return false, "ID entier positif attendu" end
    local list = GM.EnsureNpcActionBank(kind)
    for _, entry in ipairs(list) do if entry.id == id then return false, "Déjà dans la banque : " .. id end end
    if #list >= 200 then return false, "Banque pleine (200)" end
    note = Trim(note)
    table.insert(list, 1, { id = id, note = note ~= "" and note or nil })
    self.Notify()
    return true
end

function GM:RemoveNpcAction(kind, index)
    if not GM.NPC_ACTIONS[kind] then return end
    table.remove(GM.EnsureNpcActionBank(kind), index)
    self.Notify()
end

function GM:NpcActionCommand(kind, id, alternate)
    local spec = GM.NPC_ACTIONS[kind]
    if not spec then return nil end
    return (alternate and spec.alternate or spec.command):format(id)
end

function GM:RunNpcAction(kind, id, alternate)
    local command = self:NpcActionCommand(kind, id, alternate)
    if not command then return false, "Action indisponible" end
    return self:RunMacro(command)
end

function GM:NpcActionToBar(kind, entry)
    local key = ({ emote = "npcemote", anim = "npcanim", cast = "npccast" })[kind]
    local recipe = key and GM.RecipeByKey[key]
    if not recipe then return nil end
    local values = { id = tostring(entry.id) }
    local built = GM.BuildRecipe(recipe, values)
    local known = (entry.note or kind == "emote" and GM.EmoteName(entry.id)) and GM.NpcActionLabel(kind, entry)
    local label = GM.Utf8Cut(known or built.label, 24)
    return self:AddToBar(label, built.cmds, built.icon, GM.RecipeSlotOptions(recipe, values, built))
end

-- Raccourcis clavier des 12 premières cases (Bindings.xml).
for i = 1, 12 do
    _G["BINDING_NAME_OMEGA_GMMASTER_SLOT" .. i] = "GM Master : case " .. i .. " de la barre"
end
