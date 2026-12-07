-- ============================================================
--  Crossings — Core
--  Noyau commun avec l'overlay Les Contes Malveillants. Ce qui est
--  propre à Omega est dans ZG.Host.
--
--  Pays (classeur de rangement) › Région (= Zone) › Lieux.
--  Une région porte ses lieux (nom, bannière, effets, découverte)
--  et ses passages (zone.subZones) : de la géométrie seule —
--  passage droit ("line") ou périmètre ("polygon", voir
--  AddRegionPoint / FinishRegion ; les anciens cercles y sont
--  convertis, voir CircleToPerimeter). Un passage mène à un lieu
--  en entrant et, facultativement, à un autre lieu (de n'importe
--  quelle région) en sortant : la bannière affiche alors
--  "Région / Lieu" du lieu atteint. Les noms ne sont visibles que
--  pour l'auteur tant qu'il ne les a pas débloqués pour un joueur.
--  Diffusé en groupe/raid, en guilde, ET sur un canal global
--  "OmegaZoneGate" rejoint discrètement par tout client actif
--  (SendAddonMessage) — ce canal touche TOUT joueur ayant
--  l'addon, connecté ou non au même groupe/guilde (voir
--  BroadcastChannels).
-- ============================================================

ZoneGate = ZoneGate or {}
local ZG = ZoneGate
_G.ZoneGate = ZG

ZG.name = "ZoneGate"

-- Ce que le noyau (commun avec Les Contes Malveillants) demande a son addon.
-- Tout ce qui est propre a Omega est ici : le reste se met a jour d'un bloc.
local Host = {}
ZG.Host = Host

function Host.Info(text) OmegaHub.Print(text) end

-- MJ : la liste des MJ du module Journal de quete.
function Host.IsMaster()
    if not (Quest and Quest.IsMJ and Quest.mjDB) then return false end
    local ok, mj = pcall(Quest.IsMJ, Quest)
    return ok and mj == true
end

function Host.Son(id, channel)
    if not PlaySound then return false end
    local ok, played = pcall(PlaySound, id, channel)
    return ok and played and true or false
end

function Host.SonFichier(file, channel)
    if PlaySoundFile then pcall(PlaySoundFile, file, channel) end
end

-- Position donnee par le serveur Epsilon (x nord, y ouest, altitude, carte).
-- L'altitude d'UnitPosition vaut toujours zero : sans elle, pas d'etages.
local function ServerPosition()
    if not (C_Epsilon and C_Epsilon.GetPosition) then return nil end
    local ok, x, y, z, map = pcall(C_Epsilon.GetPosition)
    if not ok or type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y, tonumber(z), tonumber(map)
end

Host.DeplacementForce = {
    Position = function() return ServerPosition() end,
    Altitude = function() return (select(3, ServerPosition())) end,
    CarteGPS = function() return (select(4, ServerPosition())) end,
}

local TICK_INTERVAL = 0.25   -- cohérent avec les tickers de Survive (Lantern/Torch)
local WIDTH_MARGIN   = 1.0   -- yards de tolérance (pas de poll / bord de la région)
local DEFAULT_WIDTH   = 6
local MAX_WIDTH        = 500  -- yards — de quoi couvrir l'entrée d'un village entier
local MAX_REGION_POINTS = 1500 -- grandes régions : jusqu'à ≈ 20 Ko par périmètre, envoyés par la file commune (voir QueueSend)

-- ── Thèmes de bannière ──────────────────────────────────────────────────────
-- Trois polices Blizzard natives ("classique", "abîmé/combat" Skurri,
-- "fantastique/parchemin" Morpheus — les seules du dossier Fonts\ du client
-- utilisables pour du texte français ; les autres fichiers sont des jeux de
-- glyphes cyrillique/chinois/coréen, inutilisables ici) + quatre polices
-- externes embarquées dans Modules/ZoneGate/Fonts/ (Google Fonts, licence
-- SIL Open Font License — voir les fichiers OFL-*.txt à côté), choisies pour
-- leur registre "épique RPG" et vérifiées "latin-ext" (couvre les accents
-- français). "custom" (voir customFont) permet en plus de pointer vers
-- n'importe quel autre fichier de police déjà présent chez vous.
local ADDON_FONT_DIR = "Interface\\AddOns\\Omega_Hub\\Modules\\ZoneGate\\Fonts\\"

ZG.FontPaths = {
    frizqt        = "Fonts\\FRIZQT__.TTF",
    skurri        = "Fonts\\SKURRI.TTF",
    morpheus      = "Fonts\\MORPHEUS.TTF",
    cinzel        = ADDON_FONT_DIR .. "Cinzel-Regular.ttf",
    metamorphous  = ADDON_FONT_DIR .. "Metamorphous-Regular.ttf",
    pirataone     = ADDON_FONT_DIR .. "PirataOne-Regular.ttf",
    medievalsharp = ADDON_FONT_DIR .. "MedievalSharp-Regular.ttf",
    marcellus     = ADDON_FONT_DIR .. "Marcellus-Regular.ttf",
    cormorantsc   = ADDON_FONT_DIR .. "CormorantSC-Regular.ttf",
    almendra      = ADDON_FONT_DIR .. "Almendra-Regular.ttf",
    amiri         = ADDON_FONT_DIR .. "Amiri-Regular.ttf",
    tajawal       = ADDON_FONT_DIR .. "Tajawal-Regular.ttf",
    rajdhani      = ADDON_FONT_DIR .. "Rajdhani-Regular.ttf",
    rye           = ADDON_FONT_DIR .. "Rye-Regular.ttf",
    forum         = ADDON_FONT_DIR .. "Forum-Regular.ttf",
    barlowcondensed = ADDON_FONT_DIR .. "BarlowCondensed-Regular.ttf",
    philosopher   = ADDON_FONT_DIR .. "Philosopher-Regular.ttf",
    caudex        = ADDON_FONT_DIR .. "Caudex-Regular.ttf",
}
ZG.FontLabels = {
    frizqt        = "Standard (FrizQT)",
    skurri        = "Rugueux (Skurri)",
    morpheus      = "Fantastique (Morpheus)",
    cinzel        = "Épique (Cinzel)",
    metamorphous  = "Runique (Metamorphous)",
    pirataone     = "Gothique (Pirata One)",
    medievalsharp = "Manuscrit (MedievalSharp)",
    marcellus     = "Sanctuaire (Marcellus)",
    cormorantsc   = "Poétique (Cormorant SC)",
    almendra      = "Conte ancien (Almendra)",
    amiri         = "Lettré (Amiri)",
    tajawal       = "Épuré (Tajawal)",
    rajdhani      = "Futuriste (Rajdhani)",
    rye           = "Western (Rye)",
    forum         = "Antique (Forum)",
    barlowcondensed = "Survie (Barlow Condensed)",
    philosopher   = "Voyage (Philosopher)",
    caudex        = "Chronique (Caudex)",
    custom        = "Personnalisée (chemin de fichier)",
}
ZG.FontOrder = {
    "frizqt", "skurri", "morpheus",
    "cinzel", "metamorphous", "pirataone", "medievalsharp",
    "marcellus", "cormorantsc", "almendra", "amiri", "tajawal",
    "rajdhani", "rye", "forum", "barlowcondensed", "philosopher", "caudex",
    "custom",
}

ZG.SepStyles = { "single", "double", "none" }
ZG.SepLabels = { single = "Simple", double = "Double", ["none"] = "Aucun" }

-- Cadre autour de toute la bannière — indépendant des séparateurs
-- (sepStyle/midSepEnabled) et du bandeau de fond (bgEnabled) : les trois se
-- cumulent librement. "box" = rectangle plein (aucune image, juste des
-- traits colorés — toujours disponible). "ornate" = coins en filigrane
-- (Media/FrameCorner.tga, dessiné pour ce thème — voir la section "Cadre"
-- dans UI_Theme.lua) reliés par les mêmes traits.
ZG.FrameStyles = { "none", "box", "ornate" }
ZG.FrameLabels = { ["none"] = "Aucun", box = "Simple", ornate = "Orné" }

-- ── Musiques (dossier Music/) ──────────────────────────────────────────────
-- WoW ne permet à aucun addon de lister le contenu d'un dossier au moment de
-- l'exécution (pas d'API Lua pour ça) — la liste vient donc d'un fichier
-- généré à l'avance, Music/Manifest.lua (ZoneGateMusicManifest, un nom de
-- fichier par entrée), à régénérer quand le contenu du dossier change (voir
-- Music/README.txt). GetMusicList() se contente d'y accoler le chemin.
ZG.MusicDir = "Interface\\AddOns\\Omega_Hub\\Modules\\ZoneGate\\Music\\"

function ZG:GetMusicList()
    local list = {}
    for _, fileName in ipairs(ZoneGateMusicManifest or {}) do
        local info=(ZoneGateSoundCatalog or {})[fileName]
        table.insert(list, { name = info and info.name or fileName, family = info and info.family,
            path = ZG.MusicDir .. fileName })
    end
    return list
end

-- Thème appliqué quand une Zone/Sous-zone n'a rien choisi — reproduit
-- exactement l'ancienne bannière codée en dur (aucune régression visuelle
-- pour qui n'utilise jamais les thèmes).
ZG.DefaultTheme = {
    design = "classic", motion = "fade", placement = "top", bannerWidth = 600,
    id = nil, name = "Défaut", creator = nil,
    font = "frizqt", customFont = "", titleSize = 28,
    titleColor = { 1.00, 0.90, 0.55 }, subColor = { 0.72, 0.68, 0.55 },
    outline = false, uppercase = false, letterSpacing = false,
    sepStyle = "single", sepColor = { 0.25, 0.25, 0.25, 1.00 }, midSepEnabled = false,
    bgEnabled = false, bgColor = { 0, 0, 0, 0.55 },
    frameStyle = "none", frameColor = { 0.82, 0.66, 0.20, 0.90 },
    fadeIn = 0.4, hold = 2.5, fadeOut = 0.8,
    soundEnter = "", soundExit = "",
}

local PREFIX     = "OmegaZoneGate"
local SEP        = ":"
local CHUNK_SIZE  = 200      -- comme INITIATIVE_CHUNK_SIZE dans Character/Core.lua

-- ── Identité / réseau (mêmes idiomes que Character/Core.lua et
--    Dice/Modules/Network.lua) ──────────────────────────────────────────────

local function MyName() return UnitName("player") or "" end

-- Un nom de personnage WoW ne contient jamais de "-" : celui-ci ne peut donc
-- provenir que d'un suffixe "-Royaume", qu'on retire pour comparer avec
-- MyName() qui n'en porte jamais.
local function StripRealm(name)
    return (name or ""):match("^([^%-]+)") or ""
end

local function GroupChat()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- ── Canal global (portée : TOUT joueur ayant l'addon, pas seulement groupe/
--    guilde) ──────────────────────────────────────────────────────────────
-- Un canal de discussion "custom" (comme utilisé par nombre d'addons —
-- Method Raid Tools, oQueue, etc. — pour leur propre bus de diffusion) que
-- CHAQUE client ZoneGate rejoint tout seul à l'activation, en silencieux
-- (hidden=true : pas d'onglet, pas de message système visible). C'est le
-- SEUL canal qui touche vraiment "tout le monde" sans connaître qui que ce
-- soit à l'avance et sans dépendre d'un groupe ou d'une guilde commune.
local BROADCAST_CHANNEL = "OmegaZoneGate"

local function EnsureBroadcastChannel()
    local id = GetChannelName and GetChannelName(BROADCAST_CHANNEL)
    if id and id > 0 then return id end
    if JoinChannelByName then
        JoinChannelByName(BROADCAST_CHANNEL, "", 0, true)
    end
    id = GetChannelName and GetChannelName(BROADCAST_CHANNEL)
    return (id and id > 0) and id or nil
end

-- Tous les canaux sur lesquels ce joueur peut diffuser SANS connaître la
-- cible à l'avance : groupe (RAID/PARTY), guilde, ET le canal global —
-- cumulés (pas un simple repli), chacun renvoyé comme { channel, target }
-- prêt à passer à SendAddon(payload, channel, target).
local function BroadcastChannels()
    local channels = {}
    local group = GroupChat()
    if group then table.insert(channels, { channel = group }) end
    if IsInGuild and IsInGuild() then table.insert(channels, { channel = "GUILD" }) end
    local chanId = EnsureBroadcastChannel()
    if chanId then table.insert(channels, { channel = "CHANNEL", target = chanId }) end
    return channels
end

local function SendAddon(payload, channel, target)
    if not payload or payload == "" or not channel then return false end
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        return C_ChatInfo.SendAddonMessage(PREFIX, payload, channel, target)
    end
    if SendAddonMessage then
        return SendAddonMessage(PREFIX, payload, channel, target)
    end
    return false
end

-- Remplace les caractères qui serviraient de séparateurs dans le protocole.
local function Enc(s) return (tostring(s or ""):gsub("[:\n\r]", "_")) end

local netFrame = CreateFrame("Frame")

-- ── DB ───────────────────────────────────────────────────────────────────────

local function EnsureDB()
    ZoneGateDB = ZoneGateDB or {}
    ZoneGateDB.zones = ZoneGateDB.zones or {}
    ZoneGateDB.themes = ZoneGateDB.themes or {}
    ZoneGateDB.countries = ZoneGateDB.countries or {}
    ZoneGateDB.continents = ZoneGateDB.continents or {}
    ZoneGateDB.univers = ZoneGateDB.univers or {}
    for _, zone in pairs(ZoneGateDB.zones) do
        zone.subZones = zone.subZones or {}
        zone.places = zone.places or {}
    end
    return ZoneGateDB
end

function ZG:GetDB() return EnsureDB() end

-- Connaissance des joueurs : par personnage, pas par compte.
-- Deux connaissances INDÉPENDANTES par personnage : le nom de la région et
-- le nom du lieu (learnedSubZones, clé = id du lieu). Elles se débloquent
-- séparément (voir SendZoneGrant / SendPlaceGrant) — d'où les 4 combinaisons
-- possibles à l'affichage (voir ResolveBannerText).
local function EnsureCharDB()
    ZoneGateCharDB = ZoneGateCharDB or {}
    ZoneGateCharDB.learnedZones    = ZoneGateCharDB.learnedZones or {}
    ZoneGateCharDB.learnedSubZones = ZoneGateCharDB.learnedSubZones or {}
    return ZoneGateCharDB
end

-- ── Profils d'auteur (7 décembre 2026) ──────────────────────────────────────
-- Une carte (région, pays, continent, univers, thème) n'appartient plus à un
-- personnage mais à un PROFIL, que chaque personnage choisit : tous ceux qui
-- partagent un profil modifient et diffusent les mêmes cartes. Le champ
-- `creator` porte désormais la CLÉ du profil.
--
-- Un personnage qui arrive sans profil reprend le sien, à son nom : la clé
-- est alors son nom, et ce qu'il a créé avant, chez lui comme chez les
-- autres, reste à lui sans rien convertir. Un profil créé ensuite a pour clé
-- « Nom@Personnage » : un nom de personnage n'a jamais d'@, et deux joueurs
-- ne fabriquent donc jamais la même clé.
-- Sans EnsureDB : Auteur() est appelé à chaque test de propriété, souvent
-- dans une boucle sur les régions, et EnsureDB les parcourt toutes.
local function Profils()
    ZoneGateDB = ZoneGateDB or {}
    ZoneGateDB.profils = ZoneGateDB.profils or {}
    return ZoneGateDB.profils
end

local function Auteur()
    local moi = MyName()
    if moi == "" then return "" end
    ZoneGateCharDB = ZoneGateCharDB or {}
    local char = ZoneGateCharDB
    local profils = Profils()
    local cle = char.profil
    if cle and profils[cle] then return cle end
    profils[moi] = profils[moi] or { nom = moi }
    char.profil = moi
    return moi
end

local function NombreCartes(cle)
    local db, n = EnsureDB(), 0
    for _, t in ipairs({ db.zones, db.themes, db.countries, db.continents, db.univers }) do
        for _, e in pairs(t) do if e.creator == cle then n = n + 1 end end
    end
    return n
end

-- Ni séparateur du protocole, ni @ (réservé à la clé), ni blancs aux bords.
local function NomDeProfil(nom)
    nom = tostring(nom or ""):gsub("[:|@\n\r]", ""):match("^%s*(.-)%s*$")
    return nom ~= "" and nom:sub(1, 40) or nil
end

function ZG:Auteur() return Auteur() end
function ZG:EstMien(creator) return creator ~= nil and creator ~= "" and creator == Auteur() end

-- Le nom à montrer pour l'auteur d'une carte : le nom du profil si on le
-- connaît, sinon la clé (« Campagne@Lorkk » se lit « Campagne (Lorkk) »).
function ZG:NomAuteur(creator)
    if not creator then return "" end
    local p = Profils()[creator]
    if p and p.nom then return p.nom end
    local recu = EnsureDB().nomsAuteurs
    if recu and recu[creator] and recu[creator] ~= creator then
        local perso = creator:match("@(.+)$")
        return perso and (recu[creator] .. " (" .. perso .. ")") or recu[creator]
    end
    local nom, perso = creator:match("^(.-)@(.+)$")
    if nom then return nom .. " (" .. perso .. ")" end
    return creator
end

-- { {cle=, nom=, cartes=, actif=} } trié par nom.
function ZG:GetProfils()
    local actif, liste = Auteur(), {}
    for cle, p in pairs(Profils()) do
        liste[#liste + 1] = { cle = cle, nom = p.nom or cle, cartes = NombreCartes(cle), actif = cle == actif }
    end
    table.sort(liste, function(a, b) return a.nom:lower() < b.nom:lower() end)
    return liste
end

function ZG:ProfilActif()
    local cle = Auteur()
    local p = Profils()[cle]
    return cle, p and p.nom or cle
end

function ZG:UtiliserProfil(cle)
    if not cle or not Profils()[cle] then return false end
    EnsureCharDB().profil = cle
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then ZoneGatePanel:RefreshAll() end
    -- Ce personnage diffuse désormais les cartes de ce profil.
    if ZG.ScheduleBroadcast then ZG:ScheduleBroadcast(0) end
    return true
end

function ZG:CreerProfil(nom)
    nom = NomDeProfil(nom)
    local moi = MyName()
    if not nom or moi == "" then return nil end
    local profils = Profils()
    local cle = nom .. "@" .. moi
    if profils[cle] then return nil end
    profils[cle] = { nom = nom }
    ZG:UtiliserProfil(cle)
    return cle
end

-- Seul le nom affiché change : la clé, qui voyage avec les cartes, reste.
function ZG:RenommerProfil(cle, nom)
    nom = NomDeProfil(nom)
    local p = Profils()[cle]
    if not p or not nom then return false end
    p.nom = nom
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then ZoneGatePanel:RefreshAll() end
    return true
end

-- Un profil qui porte encore des cartes ne se supprime pas : ce serait les
-- rendre orphelines, que plus personne ne peut modifier.
function ZG:SupprimerProfil(cle)
    local profils = Profils()
    if not profils[cle] or NombreCartes(cle) > 0 then return false end
    profils[cle] = nil
    if EnsureCharDB().profil == cle then EnsureCharDB().profil = nil; Auteur() end
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then ZoneGatePanel:RefreshAll() end
    return true
end

-- ── Position / facing joueur ───────────────────────────────────────────────

-- Renvoie x, y, facing (radians), instanceID, z — ou rien si indisponible.
-- Attention à l'ordre de retour de UnitPosition : y avant x.
--
-- `z` (l'altitude) vient en dernier parce qu'elle ne sert qu'aux INTÉRIEURS :
-- une zone à ciel ouvert a une hauteur infinie, exprès — survoler sa région,
-- c'est encore y être. Seuls les bâtiments ont une tranche d'altitude, et
-- quand l'altitude est introuvable on ne la fait pas valoir (voir
-- DansLaTranche) : une zone qu'on ne sait pas situer en hauteur ne doit pas
-- se refermer sur le joueur.
--
-- Sur une carte d'instance (nos cartes de campagne), UnitPosition ne repond
-- pas. On prend alors la position serveur que LCM sait lire
-- (DeplacementForce : C_Epsilon.GetPosition, sinon la derniere reponse de
-- `.gps`). Elle compte dans le MEME repere que UnitPosition — X serveur vers
-- le nord, Y vers l'ouest, la carte serveur en guise d'instance — donc un
-- passage pose par une source se mesure avec l'autre. La position « carte »
-- (fraction x taille de carte) n'est volontairement PAS utilisee : elle ne
-- compte pas dans la meme unite.
--
-- L'ALTITUDE, elle, ne vient PAS de UnitPosition : son troisième retour vaut
-- toujours zéro. C'est ce qui faisait que les tranches des bâtiments ne
-- servaient à rien en jeu alors qu'elles marchaient au banc (3 novembre
-- 2026) : le banc, lui, posait une vraie altitude, le jeu posait zéro
-- partout, et tous les sols se retrouvaient au même étage. Elle vient donc
-- du serveur, par le même chemin que la position d'instance. Introuvable,
-- elle vaut nil — ce que DansLaTranche sait traiter, là où un faux zéro
-- mentirait.
local function AltitudeServeur()
    local DF = Host.DeplacementForce
    if not DF then return nil end
    if DF.Altitude then return DF.Altitude() end
    if not DF.Position then return nil end
    local _, _, gz = DF.Position("gps")
    return gz
end

function ZG:GetPlayerPose()
    local facing = (GetPlayerFacing and GetPlayerFacing()) or 0
    local py, px, pz, instanceID = UnitPosition("player")
    if px then
        local gz = AltitudeServeur()
        -- Un client qui renseignerait vraiment ce z garde raison : on ne
        -- l'écarte que lorsqu'il vaut le zéro qui ne veut rien dire.
        if gz == nil and pz and pz ~= 0 then gz = pz end
        return px, py, facing, instanceID, gz
    end
    local DF = Host.DeplacementForce
    if not (DF and DF.Position) then return nil end
    local gx, gy, gz = DF.Position("gps")
    if not gx then return nil end
    return gy, gx, facing, DF.CarteGPS and DF.CarteGPS() or nil, gz
end

-- ── CRUD Pays (classeurs) ─────────────────────────────────────────────────
-- Un pays sert uniquement à ranger les régions dans le panneau : il
-- n'apparaît jamais dans la bannière.

local function NewId(prefix) return prefix .. time() .. "_" .. math.random(1000, 9999) end
local function Clean(s) return (tostring(s or ""):match("^%s*(.-)%s*$")) or "" end

-- ── CRUD Continents (classeurs de classeurs) ─────────────────────────────
-- Un continent range des PAYS comme un pays range des régions : c'est un
-- cran de plus dans l'arbre, et rien d'autre. Il ne porte ni tracé, ni aura,
-- ni bannière — il n'a pas de géographie à lui, seulement celle de ce qu'il
-- contient.

function ZG:CreateContinent(name)
    name = Clean(name)
    if name == "" then name = "Nouveau continent" end
    local db = EnsureDB()
    local id = NewId("ct_")
    db.continents[id] = { id = id, name = name, creator = Auteur() }
    ZG:ScheduleBroadcast()
    return db.continents[id]
end

function ZG:GetContinent(id)
    return id and EnsureDB().continents[id] or nil
end

function ZG:GetContinentList()
    local list = {}
    for _, continent in pairs(EnsureDB().continents) do list[#list + 1] = continent end
    table.sort(list, function(a, b) return (a.name or ""):lower() < (b.name or ""):lower() end)
    return list
end

function ZG:RenameContinent(id, name)
    local continent = ZG:GetContinent(id)
    if not continent or continent.creator ~= Auteur() then return end
    continent.name = name or ""
    ZG:ScheduleBroadcast()
end

-- Les pays du continent supprimé restent intacts, simplement sans continent —
-- comme les régions d'un pays supprimé.
function ZG:RemoveContinent(id)
    local db = EnsureDB()
    local continent = db.continents[id]
    if not continent or continent.creator ~= Auteur() then return end
    db.continents[id] = nil
    for _, country in pairs(db.countries) do
        if country.continentId == id and country.creator == Auteur() then
            country.continentId = nil
        end
    end
    ZG:ScheduleBroadcast()
end

-- ── CRUD Univers (le MJ, 25 novembre 2026) ──────────────────────────────
-- Le cran au-dessus du continent : la carte « Monde ». Un univers range des
-- CONTINENTS et aussi des PAYS poses directement, sans continent (« pas
-- forcement besoin de mettre dans un continent »). Comme le continent, il
-- n'a pas de geographie a lui : sa carte est une planche ou l'auteur pose ce
-- qu'il contient.
--
-- Ce qu'il contient et ou c'est pose vivent DANS L'UNIVERS (u.contenu[id] =
-- true, u.places[id] = { x, y, e }), pas dans la fiche du pays : un univers
-- rassemble les pays de plusieurs auteurs (Aelskar est au binome, le
-- Val'Razkah au MJ), et seul l'auteur d'une fiche la modifie. L'auteur de
-- l'univers range donc ce qu'il veut, sans toucher aux fiches des autres.
-- Ancienne forme (le meme jour) : continent.universId / pays.universId et
-- placeUnivers ; elle se lit encore, et s'efface quand on retire l'element.

function ZG:CreateUnivers(name)
    name = Clean(name)
    if name == "" then name = "Nouvel univers" end
    local db = EnsureDB()
    local id = NewId("u_")
    db.univers[id] = { id = id, name = name, creator = Auteur(), contenu = {}, places = {} }
    ZG:ScheduleBroadcast()
    return db.univers[id]
end

function ZG:GetUnivers(id)
    return id and EnsureDB().univers[id] or nil
end

function ZG:GetUniversList()
    local list = {}
    for _, u in pairs(EnsureDB().univers) do list[#list + 1] = u end
    table.sort(list, function(a, b) return (a.name or ""):lower() < (b.name or ""):lower() end)
    return list
end

function ZG:RenameUnivers(id, name)
    local u = ZG:GetUnivers(id)
    if not u or u.creator ~= Auteur() then return end
    u.name = name or ""
    ZG:ScheduleBroadcast()
end

-- L'element (continent ou pays) de cet identifiant.
local function ElementMonde(id)
    return ZG:GetContinent(id) or ZG:GetCountry(id)
end

-- L'univers contient-il cet element ?
function ZG:UniversContient(u, id)
    if type(u) ~= "table" then u = ZG:GetUnivers(u) end
    if not u or not id then return false end
    if type(u.contenu) == "table" and u.contenu[id] then return true end
    local e = ElementMonde(id)
    return e ~= nil and e.universId == u.id
end

-- Ce que contient un univers : ses continents, puis ses pays.
function ZG:ContenuUnivers(u)
    if type(u) ~= "table" then u = ZG:GetUnivers(u) end
    local continents, pays = {}, {}
    if not u then return continents, pays end
    for _, c in ipairs(ZG:GetContinentList()) do if ZG:UniversContient(u, c.id) then continents[#continents + 1] = c end end
    for _, c in ipairs(ZG:GetCountryList()) do if ZG:UniversContient(u, c.id) then pays[#pays + 1] = c end end
    return continents, pays
end

-- La place d'un element sur la planche de l'univers.
function ZG:PlaceUnivers(u, id)
    if type(u) ~= "table" then u = ZG:GetUnivers(u) end
    if not u then return nil end
    local p = type(u.places) == "table" and u.places[id]
    if p then return p end
    local e = ElementMonde(id)
    return e and e.universId == u.id and e.placeUnivers or nil
end

function ZG:SetPlaceUnivers(universId, id, x, y)
    local u = ZG:GetUnivers(universId)
    if not u or u.creator ~= Auteur() or not ZG:UniversContient(u, id) then return false end
    local avant = ZG:PlaceUnivers(u, id) or {}
    u.places = type(u.places) == "table" and u.places or {}
    u.places[id] = { x = x, y = y, e = tonumber(avant.e) or 1 }
    ZG:ScheduleBroadcast()
    return true
end

-- Ranger un continent ou un pays (de n'importe quel auteur) dans l'univers.
function ZG:AddToUnivers(universId, id)
    local u = ZG:GetUnivers(universId)
    if not u or u.creator ~= Auteur() or not ElementMonde(id) then return end
    u.contenu = type(u.contenu) == "table" and u.contenu or {}
    u.contenu[id] = true
    ZG:ScheduleBroadcast()
end

function ZG:RemoveFromUnivers(universId, id)
    local u = ZG:GetUnivers(universId)
    if not u or u.creator ~= Auteur() then return end
    if type(u.contenu) == "table" then u.contenu[id] = nil end
    if type(u.places) == "table" then u.places[id] = nil end
    -- L'ancienne forme, sur une fiche a soi.
    local e = ElementMonde(id)
    if e and e.universId == u.id and e.creator == Auteur() then e.universId, e.placeUnivers = nil, nil end
    ZG:ScheduleBroadcast()
end

-- Ce qu'il rangeait reste intact, simplement hors de cet univers.
function ZG:RemoveUnivers(id)
    local db = EnsureDB()
    local u = db.univers[id]
    if not u or u.creator ~= Auteur() then return end
    db.univers[id] = nil
    for _, c in pairs(db.continents) do
        if c.universId == id and c.creator == Auteur() then c.universId, c.placeUnivers = nil, nil end
    end
    for _, c in pairs(db.countries) do
        if c.universId == id and c.creator == Auteur() then c.universId, c.placeUnivers = nil, nil end
    end
    ZG:ScheduleBroadcast()
end

-- Un element dans un seul de MES univers : le retirer des autres, puis
-- l'ajouter a celui-ci (vide : nulle part).
local function RangerDansUnivers(id, universId)
    for _, u in ipairs(ZG:GetUniversList()) do
        if u.id ~= universId and u.creator == Auteur() and ZG:UniversContient(u, id) then ZG:RemoveFromUnivers(u.id, id) end
    end
    if universId and universId ~= "" then ZG:AddToUnivers(universId, id) end
end
function ZG:SetContinentUnivers(continentId, universId) RangerDansUnivers(continentId, universId) end
function ZG:SetCountryUnivers(countryId, universId) RangerDansUnivers(countryId, universId) end

-- Le premier univers qui contient cet element.
function ZG:UniversDe(id)
    for _, u in ipairs(ZG:GetUniversList()) do
        if ZG:UniversContient(u, id) then return u.id end
    end
    return nil
end

-- L'univers ou un pays se trouve : le sien, sinon celui de son continent.
function ZG:UniversDuPays(country)
    if type(country) ~= "table" then country = ZG:GetCountry(country) end
    if not country then return nil end
    return ZG:UniversDe(country.id) or (country.continentId and ZG:UniversDe(country.continentId)) or nil
end

-- Ranger un pays sous un continent, ou l'en sortir (continentId vide).
function ZG:SetCountryContinent(countryId, continentId)
    local country = ZG:GetCountry(countryId)
    if not country or country.creator ~= Auteur() then return end
    local continent = ZG:GetContinent(continentId)
    country.continentId = (continent and continent.creator == Auteur()) and continentId or nil
    ZG:ScheduleBroadcast()
end

-- Les pays d'un continent. `continentId` nil : tous ; "" : ceux qui n'en ont
-- aucun — la même convention que les lieux rangés sous un lieu.
function ZG:GetCountryList(continentId)
    local list = {}
    for _, country in pairs(EnsureDB().countries) do
        if continentId == nil
            or (continentId == "" and not country.continentId)
            or country.continentId == continentId then
            list[#list + 1] = country
        end
    end
    table.sort(list, function(a, b) return (a.name or ""):lower() < (b.name or ""):lower() end)
    return list
end

function ZG:CreateCountry(name, continentId)
    name = Clean(name)
    if name == "" then name = "Nouveau pays" end
    local db = EnsureDB()
    local id = NewId("c_")
    db.countries[id] = { id = id, name = name, creator = Auteur(),
                         continentId = (continentId and continentId ~= "") and continentId or nil }
    ZG:ScheduleBroadcast()
    return db.countries[id]
end

function ZG:GetCountry(id)
    return id and EnsureDB().countries[id] or nil
end

-- Les régions d'un pays, triées comme ZG:GetZoneList.
function ZG:GetCountryZones(countryId)
    local list = {}
    if not countryId then return list end
    for _, zone in ipairs(ZG:GetZoneList()) do
        if zone.countryId == countryId then list[#list + 1] = zone end
    end
    return list
end

function ZG:RenameCountry(id, name)
    local country = ZG:GetCountry(id)
    if not country or country.creator ~= Auteur() then return end
    country.name = name or ""
    ZG:ScheduleBroadcast()
end

-- Les régions du pays supprimé restent intactes, simplement sans pays.
function ZG:RemoveCountry(id)
    local db = EnsureDB()
    local country = db.countries[id]
    if not country or country.creator ~= Auteur() then return end
    db.countries[id] = nil
    for _, zone in pairs(db.zones) do
        if zone.countryId == id and zone.creator == Auteur() then zone.countryId = nil end
    end
    ZG:ScheduleBroadcast()
end

-- ── CRUD Régions (= Zones) ───────────────────────────────────────────────────

function ZG:CreateZone(name, countryId)
    name = Clean(name)
    if name == "" then name = "Nouvelle région" end

    local db = EnsureDB()
    local id = NewId("z_")
    db.zones[id] = {
        id = id, name = name, creator = Auteur(), subZones = {}, places = {},
        countryId = countryId,
        grantedTo = {},   -- [nom du joueur] = true — a appris le NOM DE LA RÉGION (local, jamais diffusé)
    }
    ZG:ScheduleBroadcast()
    return db.zones[id]
end

function ZG:RemoveZone(id)
    local db = EnsureDB()
    local zone = db.zones[id]
    if not zone or zone.creator ~= Auteur() then return end
    db.zones[id] = nil
    -- Les passages d'autres régions qui menaient vers ses lieux mènent à "aucun".
    for placeId in pairs(zone.places) do ZG:ForgetPlaceLinks(placeId) end
    ZG:ScheduleBroadcast()
end

function ZG:RenameZone(id, name)
    local zone = ZG:GetZone(id)
    if not zone or zone.creator ~= Auteur() then return end
    local ancien = zone.name
    zone.name = name or ""
    -- Le contour de la région porte son nom : il suit, sans quoi la carte du
    -- pays garderait l'ancien (voir CreateRegionArea).
    for _, place in pairs(zone.places) do
        if place.pourRegion then
            place.name = zone.name
            for _, sub in pairs(zone.subZones) do
                if sub.enterPlace == place.id and (sub.name == ancien or (sub.name or "") == "") then
                    sub.name = zone.name
                end
            end
        end
    end
    ZG:ScheduleBroadcast()
end

function ZG:SetZoneCountry(zoneId, countryId)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return end
    local country = ZG:GetCountry(countryId)
    zone.countryId = (country and country.creator == Auteur()) and countryId or nil
    ZG:ScheduleBroadcast()
end

-- ── Couleurs des zones ────────────────────────────────────────────────────
-- Une région porte SA couleur, et chacun de ses lieux en reçoit une variante :
-- la région se lit d'un coup d'œil, ses lieux se distinguent entre eux sans en
-- sortir. Un lieu peut imposer la sienne par-dessus.
--
-- Sans rien de réglé, on garde l'ancienne teinte tirée de l'identifiant : le
-- contenu déjà dessiné ne change pas de couleur du jour au lendemain.
ZG.Palette = {
    { .45, .70, .40 }, { .75, .55, .30 }, { .40, .60, .80 }, { .70, .45, .65 },
    { .80, .75, .40 }, { .40, .72, .68 }, { .78, .45, .40 }, { .55, .55, .80 },
}

local function Empreinte(id)
    local h = 0
    for i = 1, #(id or "") do h = (h * 31 + id:byte(i)) % 2147483647 end
    return h
end

function ZG:TeinteDeDefaut(id)
    return ZG.Palette[Empreinte(id) % #ZG.Palette + 1]
end

local function Borne(v) return math.max(0, math.min(1, tonumber(v) or 0)) end

-- La variante d'un lieu : même teinte, luminosité et virage décalés d'un cran
-- choisi par son identifiant. Deux lieux voisins ne se confondent pas, et la
-- région reste reconnaissable.
function ZG:Variante(base, id)
    if not base then return nil end
    local h = Empreinte(id)
    local f = 0.80 + (h % 7) * 0.065
    local d = (math.floor(h / 7) % 5 - 2) * 0.05
    return { Borne(base[1] * f + d), Borne(base[2] * f), Borne(base[3] * f - d) }
end

function ZG:ZoneColor(zone)
    if not zone then return { .6, .6, .6 } end
    return zone.couleur or ZG:TeinteDeDefaut(zone.id)
end

-- `place` peut être nil (une zone qui ne mène à aucun lieu) : on rend alors la
-- couleur de la région.
function ZG:PlaceColor(place, zone)
    if place and place.couleur then return place.couleur end
    if place and zone and zone.couleur then
        -- Le contour de la région EST la région : sa couleur, pas une variante.
        if place.pourRegion then return zone.couleur end
        return ZG:Variante(zone.couleur, place.id)
    end
    if place then return ZG:TeinteDeDefaut(place.id) end
    return ZG:ZoneColor(zone)
end

function ZG:SetZoneColor(zoneId, r, g, b)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return false end
    zone.couleur = r and { Borne(r), Borne(g), Borne(b) } or nil
    ZG:ScheduleBroadcast()
    return true
end

function ZG:SetPlaceColor(placeId, r, g, b)
    -- Pas MyPlace : il est déclaré plus bas dans le fichier, hors de portée ici.
    local place, zone = ZG:FindPlace(placeId)
    if not place or not zone or zone.creator ~= Auteur() then return false end
    place.couleur = r and { Borne(r), Borne(g), Borne(b) } or nil
    ZG:ScheduleBroadcast()
    return true
end

-- ── Dossier des tuiles de minimap ─────────────────────────────────────────
-- Le jeu range la minimap de chaque carte en BLP, une par bloc ADT, sous
-- world\minimaps\<dossier>\mapXX_YY.blp. L'éditeur les lit pour poser le
-- terrain sous un tracé (voir map:PoserTuiles). Le nom du dossier n'est pas
-- exposé aux addons : on le devine depuis le nom de la carte, et on le règle
-- à la main quand la devinette tombe à côté.
--
-- Gardé en local, par carte du jeu : c'est le client qui a les fichiers, pas
-- la séance, et le binôme a le même patch de son côté.
function ZG:GetMinimapDir(mapID)
    if not mapID then return nil end
    local db = EnsureDB()
    return db.minimapDirs and db.minimapDirs[mapID] or nil
end

function ZG:SetMinimapDir(mapID, nom)
    if not mapID then return false end
    local db = EnsureDB()
    db.minimapDirs = db.minimapDirs or {}
    nom = Clean(nom):gsub("[^%w_%-]", ""):lower()
    db.minimapDirs[mapID] = nom ~= "" and nom or nil
    return true
end

function ZG:GetZoneList()
    local db = EnsureDB()
    local ids = {}
    for zid in pairs(db.zones) do table.insert(ids, zid) end
    table.sort(ids)

    local list = {}
    for _, zid in ipairs(ids) do table.insert(list, db.zones[zid]) end
    return list
end

function ZG:GetZone(id)
    return id and EnsureDB().zones[id] or nil
end

-- ── CRUD Lieux (= sous-zones) ────────────────────────────────────────────────
-- Un lieu appartient à une région : nom, bannière (sinon celle de la région),
-- effets (message / aura, sort Arcanum) et découverte de son nom. Il n'a
-- aucune géométrie : ce sont les passages qui y mènent.

local function NewPlace(id, zoneId, name)
    return {
        id = id, zoneId = zoneId, name = name,
        aliases = {},            -- anciens ids fusionnés (noms déjà appris par les joueurs)
        grantedTo = {},          -- [nom du joueur] = true — a appris le NOM DU LIEU (local, jamais diffusé)
        actionMessage = "",           -- texte imprimé localement (jamais visible d'autrui)
        actionCommand = "",           -- voir RunPlaceAction — ID d'aura (nombre) ou commande brute
        actionEnterEnabled = false,   -- action en arrivant dans le lieu (opt-in)
        actionLeaveEnabled = false,   -- action en quittant le lieu
        arcEnterSpell = "",      -- ArcSpell ID lancé en arrivant (voir ArcEnter)
        arcExitSpell  = "",      -- ArcSpell ID lancé en partant, pour défaire l'effet
        arcVault      = "phase", -- "phase" (partagé par la phase) ou "personal"
        arcToggle     = true,    -- le joueur peut retirer / remettre l'effet sur place
    }
end

-- Renvoie place, zone — cherche dans toutes les régions connues localement.
function ZG:FindPlace(placeId)
    if not placeId then return nil end
    for _, zone in pairs(EnsureDB().zones) do
        local place = zone.places and zone.places[placeId]
        if place then return place, zone end
    end
    return nil
end

local function MyPlace(id)
    local place, zone = ZG:FindPlace(id)
    if place and zone.creator == Auteur() then return place, zone end
end

-- Le lieu qui EST la région (voir « Contour de la région ») n'est pas un
-- lieu : il n'apparaît dans aucune liste, dans aucun menu, dans aucune fiche.
-- `avecRegion` le fait revenir, pour le seul code qui le cherche exprès.
function ZG:GetPlaceList(zoneId, avecRegion)
    local zone = ZG:GetZone(zoneId)
    local list = {}
    if not zone then return list end
    for _, place in pairs(zone.places) do
        if avecRegion or not place.pourRegion then list[#list + 1] = place end
    end
    table.sort(list, function(a, b)
        local x, y = (a.name or ""):lower(), (b.name or ""):lower()
        if x == y then return a.id < b.id end
        return x < y
    end)
    return list
end

function ZG:CreatePlace(zoneId, name)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return nil end
    name = Clean(name)
    if name == "" then
        local n = 0
        for _, autre in pairs(zone.places) do
            if not autre.pourRegion then n = n + 1 end
        end
        name = "Lieu " .. (n + 1)
    end
    local id = NewId("pl_")
    zone.places[id] = NewPlace(id, zoneId, name)
    -- Sa zone naît avec lui, sous son nom. Un lieu sans étendue n'existe pas
    -- en pratique, et la créer à la main coûtait trois clics et un nom à
    -- retaper. Elle démarre vide : on lui pose ses sommets en marchant.
    ZG:CreateSubZone(zoneId, name, id, "polygon")
    ZG:ScheduleBroadcast()
    return zone.places[id]
end

-- ── Contour de la région ─────────────────────────────────────────────────
-- Une région a sa propre étendue, dessinée comme celle d'un lieu, qui
-- contient ses lieux. Hors de tout lieu mais dedans, c'est elle qui donne la
-- bannière — « Forêt des astres », et non le vide.
--
-- Dans les données, c'est un lieu comme un autre, marqué `pourRegion` : tout
-- ce qui sait franchir, baisser une bannière, imposer une aura ou souder une
-- frontière la traite sans rien savoir d'elle. Seules les listes la cachent,
-- parce qu'elle n'est pas un lieu : elle est la région. Un vrai « lieu de
-- région » dans le moteur aurait voulu une seconde sorte de destination dans
-- le franchissement, les auras, l'arcane et la découverte — quatre endroits à
-- tenir d'accord pour rien.
function ZG:EstRegionPlace(place) return place ~= nil and place.pourRegion == true end

function ZG:GetRegionPlace(zoneId)
    local zone = ZG:GetZone(zoneId)
    if not zone then return nil end
    for _, place in pairs(zone.places) do
        if place.pourRegion then return place end
    end
end

-- Rend sub, place — le contour de la région, s'il est tracé.
function ZG:GetRegionArea(zoneId)
    local place = ZG:GetRegionPlace(zoneId)
    if not place then return nil end
    local zone = ZG:GetZone(zoneId)
    for _, sub in pairs(zone.subZones) do
        if sub.enterPlace == place.id and sub.shape == "polygon" then return sub, place end
    end
    return nil, place
end

-- Crée le contour s'il manque, le rend s'il existe déjà. Rend sub, place.
function ZG:CreateRegionArea(zoneId)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return nil end
    local sub, place = ZG:GetRegionArea(zoneId)
    if sub then return sub, place end
    if not place then
        local id = NewId("pl_")
        place = NewPlace(id, zoneId, zone.name or "")
        place.pourRegion = true
        zone.places[id] = place
    end
    -- Elle démarre vide : on lui pose ses sommets en marchant, comme un lieu.
    sub = ZG:CreateSubZone(zoneId, zone.name or "", place.id, "polygon")
    ZG:ScheduleBroadcast()
    return sub, place
end

-- ── Portes ───────────────────────────────────────────────────────────────
-- Une PORTE est un lieu comme un autre — nom, bannière, effets, découverte —
-- à ceci près que sa géométrie est une porte droite et non une étendue
-- dessinée, et qu'elle se range SOUS le lieu qu'elle dessert.
--
-- Elle vit dans la même table que les lieux (`zone.places`), marquée
-- `porte = true` : tout ce qui sait traiter un lieu la traite sans rien
-- savoir d'elle. Seules les listes font le tri.

function ZG:EstPorte(place) return place ~= nil and place.porte == true end

-- Les lieux d'une région, sans les portes. `racineSeulement` : ceux qui ne
-- sont rangés sous aucun autre lieu.
function ZG:GetLieuList(zoneId, racineSeulement)
    local zone = ZG:GetZone(zoneId)
    local list = {}
    for _, place in ipairs(ZG:GetPlaceList(zoneId)) do
        if not place.porte then
            -- Un parent disparu ne doit pas rendre son lieu invisible : il
            -- remonte à la racine.
            local orphelin = place.parent and not (zone and zone.places[place.parent])
            if not racineSeulement or not place.parent or orphelin then
                list[#list + 1] = place
            end
        end
    end
    return list
end

-- Les portes d'une région. `parentId` : celles d'un lieu précis ; la chaîne
-- vide, celles qui ne sont rangées sous aucun lieu.
function ZG:GetPorteList(zoneId, parentId)
    local list = {}
    for _, place in ipairs(ZG:GetPlaceList(zoneId)) do
        if place.porte then
            if parentId == nil
                or (parentId == "" and not place.parent)
                or place.parent == parentId then
                list[#list + 1] = place
            end
        end
    end
    return list
end

-- parentPlaceId (facultatif) : le lieu sous lequel la ranger.
function ZG:CreateDoorPlace(zoneId, parentPlaceId, name)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return nil end
    name = Clean(name)
    if name == "" then name = "Porte " .. (#ZG:GetPorteList(zoneId) + 1) end

    local id = NewId("pl_")
    local place = NewPlace(id, zoneId, name)
    place.porte = true
    place.parent = (parentPlaceId and parentPlaceId ~= "") and parentPlaceId or nil
    zone.places[id] = place
    -- Sa géométrie naît avec elle, à la position et au regard du joueur.
    ZG:CreateSubZone(zoneId, name, id, "line")
    ZG:ScheduleBroadcast()
    return place
end

-- ── Bâtiments (intérieurs) ───────────────────────────────────────────────
-- Un BÂTIMENT est un lieu dont l'étendue se referme en hauteur : une tranche
-- d'altitude (voir DansLaTranche), là où une zone à ciel ouvert monte et
-- descend sans fin. C'est ce qui permet une cave sous une place, un étage
-- au-dessus d'une salle.
--
-- Il est à ses PIÈCES ce qu'une région est à ses lieux : un nom, une
-- bannière, des auras, et des pièces rangées dessous qui ont les leurs. Sur
-- la carte de la région il ne s'étale pas — il s'y marque d'un point, et sa
-- propre carte s'ouvre quand on clique dessus ou quand on y entre.
function ZG:EstBatiment(place) return place ~= nil and place.batiment == true end

-- Le bâtiment auquel ce lieu appartient — lui-même s'il en est un, sinon le
-- premier qu'on trouve en remontant ses parents. nil s'il est à l'air libre.
function ZG:BatimentDe(place)
    if not place then return nil end
    local zone = ZG:GetZone(place.zoneId)
    local vu, courant = {}, place
    while courant do
        if courant.batiment then return courant end
        local suivant = courant.parent and zone and zone.places[courant.parent]
        if not suivant or vu[suivant.id] then return nil end
        vu[suivant.id] = true
        courant = suivant
    end
    return nil
end

-- Les bâtiments d'une région. `parentId` comme pour les portes.
function ZG:GetBatimentList(zoneId, parentId)
    local list = {}
    for _, place in ipairs(ZG:GetPlaceList(zoneId)) do
        if place.batiment then
            if parentId == nil
                or (parentId == "" and not place.parent)
                or place.parent == parentId then
                list[#list + 1] = place
            end
        end
    end
    return list
end

-- Les pièces d'un bâtiment : ses enfants directs qui ne sont pas des portes.
function ZG:GetPieceList(batimentId)
    local batiment, zone = ZG:FindPlace(batimentId)
    local list = {}
    if not batiment or not zone then return list end
    for _, place in ipairs(ZG:GetPlaceList(zone.id)) do
        if place.parent == batimentId and not place.porte then list[#list + 1] = place end
    end
    return list
end

-- Vrai pour une zone qui est DANS un bâtiment : une pièce, pas l'empreinte du
-- bâtiment lui-même. C'est ce qui décide de ce qu'on montre sur la carte de
-- la région — l'empreinte s'y marque d'un point, les pièces n'y sont pas.
function ZG:EstInterieur(sub)
    local place = sub and sub.enterPlace and ZG:FindPlace(sub.enterPlace)
    if not place then return false end
    local batiment = ZG:BatimentDe(place)
    return batiment ~= nil and batiment.id ~= place.id
end

-- L'empreinte au sol d'un bâtiment : sa zone à lui. Rend sub.
function ZG:GetBatimentArea(batimentId)
    local entry = ZG:GetPlaceAreas(batimentId)[1]
    return entry and entry.sub or nil
end

-- Vrai pour l'EMPREINTE d'un bâtiment : la zone du bâtiment lui-même, celle
-- qui tient ses pièces. Elle n'a rien à faire sur la carte de la région : son
-- intérieur est souvent construit ailleurs sur la carte du monde — sous elle,
-- le plus souvent, pour les images par seconde — et l'y dessiner poserait le
-- temple à des lieues de son village. C'est l'EMPLACEMENT qui dit où le
-- bâtiment se tient pour qui le regarde du dehors.
function ZG:EstEmpreinteBatiment(sub)
    local place = sub and sub.enterPlace and ZG:FindPlace(sub.enterPlace)
    return place ~= nil and place.batiment == true
end

-- ── L'emplacement d'un bâtiment ─────────────────────────────────────────
-- Où le bâtiment se tient DANS sa région : le carré qu'on pose sur la carte,
-- sans rapport avec l'endroit du monde où son intérieur est bâti. Un lieu
-- ordinaire n'en a pas — il EST son étendue.
--
-- Rend mapID, x, y, ou rien. Faute d'emplacement posé, l'empreinte fait foi
-- (son centre, sinon son point de pose) : les bâtiments d'avant ce jour
-- gardent ainsi la place qu'ils avaient.
function ZG:GetEmplacement(place)
    if type(place) == "string" then place = ZG:FindPlace(place) end
    if not place then return nil end
    local e = place.emplacement
    if e and e.x and e.y then return e.mapID, e.x, e.y end
    local sub = ZG:GetBatimentArea(place.id)
    if not sub then return nil end
    local n, sx, sy = 0, 0, 0
    for _, p in ipairs(sub.points or {}) do n, sx, sy = n + 1, sx + p.x, sy + p.y end
    if n > 0 then return sub.mapID, sx / n, sy / n end
    if sub.x then return sub.mapID, sub.x, sub.y end
    return nil
end

-- Pose l'emplacement à la main (le glissement du carré sur la carte).
-- `silencieux` : pendant le glissement, on ne diffuse pas à chaque pixel.
function ZG:SetEmplacement(placeId, mapID, x, y, silencieux)
    local place = MyPlace(placeId)
    if not place or not tonumber(x) or not tonumber(y) then return false end
    place.emplacement = { mapID = tonumber(mapID), x = tonumber(x), y = tonumber(y) }
    if not silencieux then ZG:ScheduleBroadcast() end
    return true
end

-- Pose l'emplacement là où je me tiens : le geste courant, puisqu'on marche
-- jusqu'à la porte du temple avant de la marquer.
function ZG:PoserEmplacementIci(placeId)
    local px, py, _, instanceID = ZG:GetPlayerPose()
    if not px then
        Host.Info("Crossings : position introuvable.")
        return false
    end
    return ZG:SetEmplacement(placeId, instanceID, px, py)
end

-- L'oublier : l'empreinte redevient le repère, comme avant qu'on en pose un.
function ZG:ClearEmplacement(placeId)
    local place = MyPlace(placeId)
    if not place then return false end
    place.emplacement = nil
    ZG:ScheduleBroadcast()
    return true
end

-- parentPlaceId (facultatif) : le lieu — ou le bâtiment — sous lequel le
-- ranger. `bas`/`haut` : la tranche de départ, en yards.
function ZG:CreateBuildingPlace(zoneId, parentPlaceId, name, bas, haut)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return nil end
    name = Clean(name)
    if name == "" then name = "Bâtiment " .. (#ZG:GetBatimentList(zoneId) + 1) end

    local id = NewId("pl_")
    local place = NewPlace(id, zoneId, name)
    place.batiment = true
    place.parent = (parentPlaceId and parentPlaceId ~= "") and parentPlaceId or nil
    zone.places[id] = place
    -- Son emplacement naît là où l'on se tient : on pose le bâtiment en se
    -- plaçant devant, et son intérieur se construira où l'on voudra.
    local px, py, _, instanceID = ZG:GetPlayerPose()
    if px then place.emplacement = { mapID = instanceID, x = px, y = py } end
    -- Son empreinte naît avec lui, vide : on en pose les sommets en marchant,
    -- puis on dit de combien elle monte et descend.
    local sub = ZG:CreateSubZone(zoneId, name, id, "polygon")
    if sub then ZG:SetSubZoneHeights(sub.id, bas or 6, haut or 12) end
    ZG:ScheduleBroadcast()
    return place
end

-- ── Les étages ──────────────────────────────────────────────────────────
-- Une pièce porte son NIVEAU : le rez-de-chaussée vaut 0, les caves comptent
-- en négatif. Il ne sert qu'à l'affichage — on ne montre d'un bâtiment que
-- l'étage où l'on se tient, sans quoi ses cloisons se superposeraient toutes
-- sur le même plan et ne se liraient plus. C'est la TRANCHE d'altitude, elle,
-- qui décide où l'on est vraiment (voir DansLaTranche) : un étage mal numéroté
-- se lit de travers, il n'enferme personne.
local NIVEAU_MAX = 8000

function ZG:GetNiveau(place)
    if type(place) == "string" then place = ZG:FindPlace(place) end
    return place and tonumber(place.niveau) or 0
end

function ZG:SetNiveau(placeId, niveau)
    local place = MyPlace(placeId)
    if not place then return false end
    niveau = math.floor(tonumber(niveau) or 0)
    niveau = math.max(-NIVEAU_MAX, math.min(NIVEAU_MAX, niveau))
    -- Zéro ne s'écrit pas : c'est le rez-de-chaussée, et une pièce reçue d'un
    -- auteur plus ancien y est déjà.
    place.niveau = niveau ~= 0 and niveau or nil
    ZG:ScheduleBroadcast()
    return true
end

-- Les étages d'un bâtiment : ceux de ses pièces, du plus bas au plus haut.
-- Toujours au moins le rez-de-chaussée — un bâtiment vide a un sol.
function ZG:GetNiveauxBatiment(batimentId)
    local vus, list = {}, {}
    for _, piece in ipairs(ZG:GetPieceList(batimentId)) do
        local n = ZG:GetNiveau(piece)
        if not vus[n] then vus[n] = true; list[#list + 1] = n end
    end
    if #list == 0 then list[1] = 0 end
    table.sort(list)
    return list
end

-- L'étage où se tient le joueur, s'il est dans une pièce. nil autrement :
-- l'appelant choisit alors ce qu'il montre.
function ZG:NiveauDuJoueur()
    for placeId in pairs(ZG.here or {}) do
        local place = ZG:FindPlace(placeId)
        if place and place.parent and ZG:BatimentDe(place) then return ZG:GetNiveau(place) end
    end
    return nil
end

-- Une PIÈCE : un lieu rangé dans un bâtiment, qui hérite de sa tranche —
-- même sol, même plafond — tant qu'on ne la règle pas autrement. Un étage se
-- fait en reprenant la hauteur de la pièce là où l'on se tient, puis en
-- disant son NIVEAU, qui range le plan parmi les autres.
function ZG:CreateRoomPlace(batimentId, name, niveau)
    local batiment, zone = ZG:FindPlace(batimentId)
    if not batiment or not zone or zone.creator ~= Auteur() then return nil end
    name = Clean(name)
    if name == "" then name = "Pièce " .. (#ZG:GetPieceList(batimentId) + 1) end

    local place = ZG:CreatePlace(zone.id, name)
    if not place then return nil end
    place.parent = batimentId
    local n = math.floor(tonumber(niveau) or 0)
    place.niveau = (n ~= 0) and math.max(-NIVEAU_MAX, math.min(NIVEAU_MAX, n)) or nil
    local empreinte = ZG:GetBatimentArea(batimentId)
    local sienne = ZG:GetPlaceAreas(place.id)[1]
    if sienne and empreinte then
        sienne.sub.z = empreinte.z
        sienne.sub.bas, sienne.sub.haut = empreinte.bas, empreinte.haut
    end
    ZG:ScheduleBroadcast()
    return place
end

-- Ranger un lieu — ou une porte — sous un autre lieu, ou l'en sortir
-- (parentPlaceId vide). Un lieu peut en contenir d'autres : un village dans
-- une forêt, une crypte sous un mausolée. Ce n'est QUE du rangement, la
-- géométrie ne s'en mêle pas.
--
-- Le refus d'une boucle n'est pas un détail : un lieu rangé sous son propre
-- descendant disparaîtrait de l'arbre, et son parcours ne finirait jamais.
function ZG:SetPlaceParent(id, parentPlaceId)
    local place, zone = MyPlace(id)
    if not place then return false end
    parentPlaceId = (parentPlaceId and parentPlaceId ~= "") and parentPlaceId or nil
    if parentPlaceId then
        if parentPlaceId == id then return false end
        local parent = zone.places[parentPlaceId]
        if not parent or parent.porte then return false end
        -- Remonter la chaîne : si on y retrouve `id`, c'est une boucle.
        local vu, courant = {}, parent
        while courant and courant.parent do
            if courant.parent == id or vu[courant.parent] then return false end
            vu[courant.parent] = true
            courant = zone.places[courant.parent]
        end
    end
    place.parent = parentPlaceId
    ZG:ScheduleBroadcast()
    return true
end

-- Gardé sous son ancien nom : une porte se range comme un lieu.
function ZG:SetPorteParent(id, parentPlaceId)
    local place = MyPlace(id)
    if not place or not place.porte then return false end
    return ZG:SetPlaceParent(id, parentPlaceId)
end

-- Les lieux rangés directement sous celui-ci (sans les portes).
function ZG:GetChildPlaces(zoneId, parentId)
    local list = {}
    for _, place in ipairs(ZG:GetPlaceList(zoneId)) do
        if not place.porte and place.parent == parentId then list[#list + 1] = place end
    end
    return list
end

-- Renommer un lieu renomme la zone qui porte ENCORE son ancien nom : celle
-- qui est née avec lui suit, celle qu'on a nommée soi-même ne bouge pas.
function ZG:RenamePlace(id, name)
    local place, zone = MyPlace(id)
    if not place then return end
    local ancien = place.name
    place.name = name or ""
    if zone and ancien and ancien ~= "" and ancien ~= place.name then
        for _, sub in pairs(zone.subZones) do
            if sub.enterPlace == id and sub.name == ancien then sub.name = place.name end
        end
    end
    ZG:ScheduleBroadcast()
end

-- Retire un lieu des passages qui y menaient (mes régions uniquement).
function ZG:ForgetPlaceLinks(placeId)
    for _, zone in pairs(EnsureDB().zones) do
        if zone.creator == Auteur() then
            for _, sub in pairs(zone.subZones) do
                if sub.enterPlace == placeId then sub.enterPlace = nil end
                if sub.leavePlace == placeId then sub.leavePlace = nil end
            end
        end
    end
end

-- Ce qu'un lieu emporterait en disparaissant : ses zones à lui, celles qui ne
-- mènent QUE chez lui. Rend le nombre de zones et de sommets, pour que la
-- confirmation dise ce qu'elle efface.
function ZG:PlaceEmporterait(id)
    local place, zone = MyPlace(id)
    if not place then return 0, 0 end
    local zones, sommets = 0, 0
    for _, sub in pairs(zone.subZones) do
        if sub.enterPlace == id and not sub.leavePlace then
            zones = zones + 1
            sommets = sommets + #(sub.points or {})
        end
    end
    return zones, sommets
end

function ZG:RemovePlace(id)
    local place, zone = MyPlace(id)
    if not place then return end
    zone.places[id] = nil
    -- Les zones du lieu s'en vont AVEC lui. Elles restaient là, sans lieu où
    -- aller : un fantôme qui se dessinait encore sur la carte, portait encore
    -- ses auras, et qu'on ne pouvait plus régler nulle part. Ce qu'un lieu a
    -- fait naître disparaît avec lui, et la confirmation l'annonce (voir
    -- ZG:PlaceEmporterait).
    --
    -- Sauf celles qui servent AUSSI à quelqu'un d'autre : une porte dont on
    -- sort chez ce lieu garde son tracé, elle appartient à son autre bout.
    for sid, sub in pairs(zone.subZones) do
        if sub.enterPlace == id then
            if sub.leavePlace then
                sub.enterPlace = nil
            else
                zone.subZones[sid] = nil
                ZG.state[sid] = nil
            end
        end
    end
    ZG:ForgetPlaceLinks(id)
    ZG:PruneWelds()
    -- Les portes rangées sous ce lieu ne disparaissent pas avec lui : elles
    -- remontent d'un cran. Une porte perdue en supprimant son lieu serait une
    -- perte silencieuse, et son tracé est du travail.
    for _, autre in pairs(zone.places) do
        if autre.parent == id then autre.parent = nil end
    end
    ZG:ScheduleBroadcast()
end

-- Range un lieu dans une autre de mes régions. Son id ne change pas : les
-- passages qui y mènent et les noms déjà appris restent valables.
function ZG:MovePlace(id, targetZoneId)
    local place, zone = MyPlace(id)
    local target = ZG:GetZone(targetZoneId)
    if not place or not target or target.creator ~= Auteur() or target.id == zone.id then return false end
    zone.places[id] = nil
    place.zoneId = target.id
    target.places[id] = place
    ZG:ScheduleBroadcast()
    return true
end

-- Passages (toutes régions) qui mènent à ce lieu : { sub, zone, which }.
function ZG:GetPlacePassages(placeId)
    local list = {}
    for _, zone in pairs(EnsureDB().zones) do
        for _, sub in pairs(zone.subZones) do
            if sub.enterPlace == placeId then list[#list + 1] = { sub = sub, zone = zone, which = "enter" } end
            if sub.leavePlace == placeId then list[#list + 1] = { sub = sub, zone = zone, which = "leave" } end
        end
    end
    table.sort(list, function(a, b) return a.sub.id < b.sub.id end)
    return list
end

-- ── Action au passage (aura / commande / message) ──────────────────────────
-- Portée par le lieu : jouée en y arrivant et / ou en le quittant, quel que
-- soit le passage emprunté — voir RunPlaceAction.

function ZG:SetPlaceActionMessage(id, text)
    local place = MyPlace(id)
    if not place then return end
    place.actionMessage = text or ""
    ZG:ScheduleBroadcast()
end

function ZG:SetPlaceActionCommand(id, text)
    local place = MyPlace(id)
    if not place then return end
    place.actionCommand = text or ""
    ZG:ScheduleBroadcast()
end

-- which = "enter" | "leave"
function ZG:SetPlaceActionEnabled(id, which, enabled)
    local place = MyPlace(id)
    if not place then return end
    if which == "leave" then place.actionLeaveEnabled = enabled and true or false
    else place.actionEnterEnabled = enabled and true or false end
    ZG:ScheduleBroadcast()
end

-- ── Sort Arcanum lié au lieu (voir ArcEnter / ArcLeave) ──────────────────
-- which = "enter" | "exit". Espaces retirés : un ArcSpell ID n'en contient pas.
function ZG:SetPlaceArcSpell(id, which, commID)
    local place = MyPlace(id)
    if not place then return end
    local field = (which == "exit") and "arcExitSpell" or "arcEnterSpell"
    place[field] = Clean(commID)
    ZG:ScheduleBroadcast()
end

function ZG:SetPlaceArcVault(id, vault)
    local place = MyPlace(id)
    if not place then return end
    place.arcVault = (vault == "personal") and "personal" or "phase"
    ZG:ScheduleBroadcast()
end

function ZG:SetPlaceArcToggle(id, enabled)
    local place = MyPlace(id)
    if not place then return end
    place.arcToggle = enabled and true or false
    ZG:ScheduleBroadcast()
end

-- ── CRUD Passages (= checkpoints, stockés dans zone.subZones) ────────────
-- Un passage n'est que de la géométrie (passage droit ou périmètre) posée
-- dans une région. Il mène à un lieu en entrant (côté vert / intérieur) et,
-- facultativement, à un autre lieu en sortant — de n'importe quelle région.

-- Renvoie sub, zone (ou rien si introuvable) — cherche dans toutes les
-- régions connues localement (les miennes + celles reçues par sync).
function ZG:FindSubZone(subZoneId)
    if not subZoneId then return nil end
    local db = EnsureDB()
    for _, zone in pairs(db.zones) do
        local sub = zone.subZones[subZoneId]
        if sub then return sub, zone end
    end
    return nil
end

function ZG:GetSubZone(id)
    local sub = ZG:FindSubZone(id)
    return sub
end

local function MyPassage(id)
    local sub, zone = ZG:FindSubZone(id)
    if sub and zone.creator == Auteur() then return sub, zone end
end

function ZG:GetPassageList(zoneId)
    local zone = ZG:GetZone(zoneId)
    local list = {}
    if not zone then return list end
    for _, sub in pairs(zone.subZones) do list[#list + 1] = sub end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

-- Les deux formes portent deux noms, parce qu'elles ne servent pas à la même
-- chose : une ZONE est une étendue dessinée (shape="polygon", on est dedans ou
-- dehors), un PASSAGE est une porte droite (shape="line", on la traverse dans
-- un sens ou dans l'autre). Elles vivent dans la même table.
function ZG:IsArea(sub) return sub ~= nil and sub.shape == "polygon" end

function ZG:GetAreaList(zoneId)
    local list = {}
    for _, sub in ipairs(ZG:GetPassageList(zoneId)) do
        if sub.shape == "polygon" then list[#list + 1] = sub end
    end
    return list
end

function ZG:GetDoorList(zoneId)
    local list = {}
    for _, sub in ipairs(ZG:GetPassageList(zoneId)) do
        if sub.shape ~= "polygon" then list[#list + 1] = sub end
    end
    return list
end

-- Les zones qui mènent à ce lieu, toutes régions confondues.
function ZG:GetPlaceAreas(placeId)
    local list = {}
    for _, entry in ipairs(ZG:GetPlacePassages(placeId)) do
        if entry.sub.shape == "polygon" then list[#list + 1] = entry end
    end
    return list
end

-- enterPlace (facultatif) : lieu proposé d'office en entrant.
-- shape (facultatif) : "polygon" pour une zone dessinée, sinon une porte.
function ZG:CreateSubZone(zoneId, name, enterPlace, shape)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return nil end

    local px, py, facing, instanceID, pz = ZG:GetPlayerPose()
    if not px then
        Host.Info("Crossings : position introuvable.")
        return nil
    end

    local polygone = shape == "polygon"
    name = Clean(name)
    if name == "" then
        -- Numéroté parmi ceux de sa forme : « Zone 3 » compte les zones, pas
        -- les portes.
        local n = 0
        for _, sub in pairs(zone.subZones) do
            if (sub.shape == "polygon") == polygone then n = n + 1 end
        end
        name = (polygone and "Zone " or "Passage ") .. (n + 1)
    end

    local id = NewId("sz_")
    zone.subZones[id] = {
        id = id, zoneId = zoneId, name = name, creator = Auteur(),
        passage = true,
        enabled = true,
        mapID = instanceID, x = px, y = py, facing = facing,
        z = pz,                  -- altitude au moment de la pose — repère des tranches
        bas = nil, haut = nil,   -- tranche d'un INTÉRIEUR, en yards sous/sur z ;
                                 -- nil des deux côtés = hauteur infinie (voir DansLaTranche)
        width = DEFAULT_WIDTH,   -- largeur de porte (line), en yards
        shape = polygone and "polygon" or "line",
        points = {},             -- [i] = {x=,y=} — uniquement pour shape="polygon", voir AddRegionPoint
        regionReady = false,     -- polygone "fermé" (voir FinishRegion) — inerte tant que faux
        enterPlace = enterPlace, -- lieu atteint en entrant (côté vert / intérieur)
        leavePlace = nil,        -- lieu atteint en sortant, ou aucun
    }
    ZG:ScheduleBroadcast()
    return zone.subZones[id]
end

-- Clone un passage (mêmes lieux, largeur, forme) à la position / orientation
-- ACTUELLES du joueur — pratique pour les entrées multiples d'un village.
function ZG:CloneSubZone(id)
    local sub, zone = MyPassage(id)
    if not sub then return nil end

    local px, py, facing, instanceID = ZG:GetPlayerPose()
    if not px then
        Host.Info("Crossings : position introuvable.")
        return nil
    end

    -- Un périmètre n'est pas UN point : ses points sont recopiés tels quels
    -- (non exposé dans l'UI pour cette forme).
    local points = {}
    for i, p in ipairs(sub.points or {}) do points[i] = { x = p.x, y = p.y } end

    local newId = NewId("sz_")
    zone.subZones[newId] = {
        id = newId, zoneId = zone.id, name = sub.name, creator = Auteur(),
        passage = true, enabled = true,
        mapID = instanceID, x = px, y = py, facing = facing,
        width = sub.width, shape = sub.shape,
        points = points, regionReady = sub.regionReady or false,
        enterPlace = sub.enterPlace, leavePlace = sub.leavePlace,
        auras = CopyTable(sub.auras or {}),
    }
    ZG:ScheduleBroadcast()
    return zone.subZones[newId]
end

function ZG:RemoveSubZone(id)
    local sub, zone = MyPassage(id)
    if not sub then return end
    local pourRegion = sub.enterPlace and zone.places[sub.enterPlace]
    pourRegion = pourRegion and pourRegion.pourRegion and sub.enterPlace or nil
    zone.subZones[id] = nil
    ZG.state[id] = nil
    -- Effacer le contour de la région efface aussi le lieu caché qui le
    -- portait : sans tracé il ne sert plus à rien, et le garder empêcherait
    -- d'en redessiner un propre.
    if pourRegion then
        zone.places[pourRegion] = nil
        ZG:ForgetPlaceLinks(pourRegion)
    end
    ZG:PruneWelds()
    ZG:ScheduleBroadcast()
end

function ZG:RenameSubZone(id, name)
    local sub = MyPassage(id)
    if not sub then return end
    sub.name = name or ""
    ZG:ScheduleBroadcast()
end

-- La tranche d'altitude d'un intérieur, en yards sous et sur le `z` relevé en
-- posant la zone. Les deux à nil : hauteur infinie, comme une zone à ciel
-- ouvert. On ne dessine pas un volume sommet par sommet — on dessine son sol,
-- puis on dit jusqu'où il monte et descend.
function ZG:SetSubZoneHeights(id, bas, haut)
    local sub = MyPassage(id)
    if not sub then return false end
    bas, haut = tonumber(bas), tonumber(haut)
    sub.bas = (bas and bas > 0) and bas or nil
    sub.haut = (haut and haut > 0) and haut or nil
    -- Une tranche sans repère ne veut rien dire : on prend celui d'ici. Et
    -- si l'altitude est introuvable, on le DIT : une tranche posée sur rien
    -- se laisse régler sans jamais rien refermer, ce qui ressemble à s'y
    -- méprendre à un réglage qui ne marche pas.
    if (sub.bas or sub.haut) and not sub.z then
        local _, _, _, _, pz = ZG:GetPlayerPose()
        sub.z = pz
        if not pz then
            Host.Info("Crossings : altitude introuvable ici — la tranche est enregistrée, mais elle ne se refermera qu'une fois le sol relevé.")
        end
    end
    ZG:ScheduleBroadcast()
    return true
end

-- Recale le repère d'altitude sur l'endroit où je me tiens, sans toucher au
-- tracé : on monte d'un étage, on reprend le sol.
function ZG:RecaptureSubZoneHeight(id)
    local sub = MyPassage(id)
    if not sub then return false end
    local _, _, _, _, pz = ZG:GetPlayerPose()
    if not pz then
        Host.Info("Crossings : altitude introuvable ici — le sol ne peut pas être relevé.")
        return false
    end
    sub.z = pz
    ZG:ScheduleBroadcast()
    return true
end

-- which = "enter" | "leave" ; placeId nil = aucun lieu. Seuls mes lieux
-- sont acceptés (n'importe laquelle de mes régions).
function ZG:SetPassagePlace(id, which, placeId)
    local sub = MyPassage(id)
    if not sub then return end
    if placeId and not MyPlace(placeId) then return end
    if which == "leave" then sub.leavePlace = placeId else sub.enterPlace = placeId end
    ZG:ScheduleBroadcast()
end

-- Recapture la position/orientation/instance courantes (déplace la porte là
-- où se trouve le joueur, sans toucher au reste).
function ZG:RecaptureSubZone(id)
    local sub = MyPassage(id)
    if not sub then return false end

    local px, py, facing, instanceID = ZG:GetPlayerPose()
    if not px then
        Host.Info("Crossings : position introuvable.")
        return false
    end

    sub.x, sub.y, sub.facing, sub.mapID = px, py, facing, instanceID
    ZG.state[id] = nil
    ZG:ScheduleBroadcast()
    return true
end

function ZG:SetSubZoneWidth(id, width)
    local sub = MyPassage(id)
    if not sub then return end
    sub.width = math.max(1, math.min(MAX_WIDTH, tonumber(width) or DEFAULT_WIDTH))
    ZG:ScheduleBroadcast()
end

function ZG:SetSubZoneShape(id, shape)
    local sub = MyPassage(id)
    if not sub then return end
    local newShape = (shape == "polygon") and "polygon" or "line"
    if newShape == "polygon" and sub.shape ~= "polygon" then
        -- Nouveau périmètre : il démarre vide. Le premier point est posé avec
        -- AddRegionPoint, ou repris d'une frontière voisine (AddBorderPath).
        sub.points = {}
        sub.regionReady = false
    end
    sub.shape = newShape
    ZG.state[id] = nil   -- la géométrie change, on réarme la détection
    ZG:ScheduleBroadcast()
end

-- ── Périmètre (shape="polygon") : N points posés autour du joueur ─────────
-- Le polygone est TOUJOURS traité comme fermé (dernier point relié au
-- premier) dès qu'il a au moins 3 points ET que regionReady est vrai.

local function RecomputeRegionCenter(sub)
    local points = sub.points
    if not points or #points == 0 then return end
    local sx, sy = 0, 0
    for _, p in ipairs(points) do sx, sy = sx + p.x, sy + p.y end
    sub.x, sub.y = sx / #points, sy / #points
end

-- Ajoute un point à la position actuelle du joueur. Le premier point fixe
-- aussi l'instance (mapID) — les suivants doivent rester dans la MÊME instance.
function ZG:AddRegionPoint(subZoneId)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" then return false end

    local px, py, _, instanceID = ZG:GetPlayerPose()
    if not px then
        Host.Info("Crossings : position introuvable.")
        return false
    end

    sub.points = sub.points or {}
    if #sub.points == 0 then
        sub.mapID = instanceID
    elseif sub.mapID ~= instanceID then
        Host.Info("Crossings : restez dans la même zone/instance pour ce périmètre.")
        return false
    elseif #sub.points >= MAX_REGION_POINTS then
        Host.Info("Crossings : maximum " .. MAX_REGION_POINTS .. " points par périmètre.")
        return false
    end

    table.insert(sub.points, { x = px, y = py })
    RecomputeRegionCenter(sub)
    sub.regionReady = false   -- toute modif des points rouvre le périmètre
    ZG.state[subZoneId] = nil
    ZG:ScheduleBroadcast()
    return true
end

-- Frontières déclarées dont un point n'existe plus : retirées.
local function PruneBorders(sub)
    if not sub.borders then return end
    local n = sub.points and #sub.points or 0
    for i = #sub.borders, 1, -1 do
        local b = sub.borders[i]
        if b.from > n or b.to > n then table.remove(sub.borders, i) end
    end
end

function ZG:RemoveLastRegionPoint(subZoneId)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" or not sub.points or #sub.points == 0 then return false end
    table.remove(sub.points)
    PruneBorders(sub)
    RecomputeRegionCenter(sub)
    sub.regionReady = false
    ZG.state[subZoneId] = nil
    ZG:PruneWelds()
    ZG:ScheduleBroadcast()
    return true
end

-- ── Points de frontière ──────────────────────────────────────────────────
-- Tout sommet d'un périmètre est un point de frontière ; il peut porter un
-- nom (« Gué du Nord ») pour être retrouvé. Reprendre une frontière recopie
-- deux points d'un périmètre voisin aux coordonnées exactes : les deux
-- contours se touchent sans trou ni chevauchement.

-- Le tilde est réservé : il sépare le nom d'un sommet de sa soudure dans la
-- forme pliée des points (voir PackPoints).
local function CleanPointName(name)
    return (Clean(name):gsub("[;,:|~\n\r]", " "))
end

function ZG:SetRegionPointName(subZoneId, index, name)
    local sub = MyPassage(subZoneId)
    local point = sub and sub.points and sub.points[index]
    if not point then return end
    name = CleanPointName(name)
    point.name = name ~= "" and name or nil
    ZG:ScheduleBroadcast()
end

-- Nom affiché d'un sommet : son nom, sinon « Point 4 de <passage> ».
function ZG:RegionPointLabel(sub, index)
    local point = sub.points and sub.points[index]
    if not point then return "" end
    return point.name or ("Point " .. index .. " de " .. (sub.name or "?"))
end

-- Mes autres périmètres de la même instance, sources d'une frontière à reprendre.
-- Contour encore vide : l'instance est celle où se trouve le joueur.
function ZG:GetBorderSources(subZoneId)
    local sub = MyPassage(subZoneId)
    local list = {}
    if not sub then return list end
    local mapID = sub.mapID
    if not sub.points or #sub.points == 0 then
        local _, _, _, instanceID = ZG:GetPlayerPose()
        mapID = instanceID or mapID
    end
    for _, zone in pairs(EnsureDB().zones) do
        if zone.creator == Auteur() then
            for _, other in pairs(zone.subZones) do
                if other.id ~= sub.id and other.shape == "polygon" and other.mapID == mapID and other.points and #other.points >= 2 then
                    list[#list + 1] = { sub = other, zone = zone }
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.sub.id < b.sub.id end)
    return list
end

-- Sommets parcourus de "from" à "to" en suivant le contour, dans un sens ou
-- dans l'autre, y compris par la fermeture (47 → 1 → … → 6). nil si le
-- chemin n'existe pas.
function ZG:BorderPath(source, from, to, forward)
    local points = source.points or {}
    local n = #points
    if not points[from] or not points[to] or from == to then return nil end
    -- Un contour en cours sera refermé du dernier point au premier : dès 3
    -- points, on peut déjà passer par cette fermeture.
    local closed = n >= 3
    local path, i = {}, from
    while true do
        path[#path + 1] = i
        if i == to then return path end
        i = i + (forward and 1 or -1)
        if i > n or i < 1 then
            if not closed then return nil end
            i = (i > n) and 1 or n
        end
    end
end

-- Ajoute à la suite du contour en cours la frontière d'un périmètre voisin,
-- du point "from" au point "to", avec les noms des sommets.
function ZG:AddBorderPath(subZoneId, sourceId, from, to, forward)
    local sub = MyPassage(subZoneId)
    local source = MyPassage(sourceId)
    if not sub or not source or sub.shape ~= "polygon" or source.shape ~= "polygon" then return false end
    local path = ZG:BorderPath(source, from, to, forward)
    if not path then return false end
    sub.points = sub.points or {}
    if #sub.points == 0 then sub.mapID = source.mapID end
    if sub.mapID ~= source.mapID then
        Host.Info("Crossings : cette frontière est dans une autre zone/instance.")
        return false
    end
    if #sub.points + #path > MAX_REGION_POINTS then
        Host.Info("Crossings : maximum " .. MAX_REGION_POINTS .. " points par périmètre.")
        return false
    end
    -- Les points repris sont désormais SOUDÉS à ceux dont ils viennent : ils
    -- étaient jusqu'ici deux fois aux mêmes coordonnées, et déplacer l'un
    -- laissait l'autre derrière — un trou entre les deux zones, qu'aucun des
    -- deux contours n'annonçait.
    local nouveaux = {}
    for _, index in ipairs(path) do
        local p = source.points[index]
        table.insert(sub.points, { x = p.x, y = p.y, name = p.name })
        nouveaux[#nouveaux + 1] = { ici = #sub.points, la = index }
    end
    RecomputeRegionCenter(sub)
    sub.regionReady = false
    ZG.state[subZoneId] = nil
    for _, couple in ipairs(nouveaux) do
        ZG:WeldPoints(sourceId, couple.la, subZoneId, couple.ici)
    end
    ZG:ScheduleBroadcast()
    return true
end

function ZG:ClearRegionPoints(subZoneId)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" then return end
    sub.points = {}
    PruneBorders(sub)
    sub.regionReady = false
    ZG.state[subZoneId] = nil
    ZG:PruneWelds()
    ZG:ScheduleBroadcast()
end

-- ── Soudures : deux sommets qui se confondent ────────────────────────────
-- Deux sommets qui portent la MÊME soudure (point.weld) ne font qu'un :
-- déplacer l'un déplace l'autre, pour toujours. C'est ce que dit « ils se
-- confondent », et c'est ce qui manquait à la reprise de tronçon
-- (AddBorderPath) : celle-ci ne sait qu'ajouter des points à la SUITE du
-- tracé en cours, donc une troisième zone ne pouvait pas se coller à deux
-- voisines à la fois. Une soudure, elle, se pose entre deux contours déjà
-- dessinés, dans n'importe quel ordre et autant de fois qu'on veut.
--
-- Seuls MES sommets sont soudés : une soudure ne traverse pas les auteurs.
-- Deux auteurs peuvent donc engendrer le même identifiant sans se gêner,
-- puisque personne ne regarde jamais les deux ensembles à la fois.

-- Un identifiant de soudure NEUF : jamais un de ceux que portent deja des
-- sommets, de qui que ce soit. Le compteur seul ne suffisait pas : l'overlay
-- recharge la base des lieux a chaque geste sans lui (pont_lieux.lua,
-- Charger), il repartait de zero, et « w1 » deja porte confondait les deux
-- sommets choisis avec des sommets etrangers (constate le 19 novembre 2026,
-- banc : lcm_test_crossings_soudure).
local function NewWeldId()
    local db = EnsureDB()
    local pris = {}
    for _, zone in pairs(db.zones or {}) do
        for _, sub in pairs(zone.subZones or {}) do
            for _, point in ipairs(sub.points or {}) do
                if point.weld then pris[point.weld] = true end
            end
        end
    end
    local n = tonumber(db.weldSeq) or 0
    repeat n = n + 1 until not pris["w" .. n]
    db.weldSeq = n
    return "w" .. n
end

-- Mes sommets soudés, rangés par soudure : { [weld] = { {sub=,zone=,index=} } }.
local function WeldGroups()
    local groups = {}
    for _, zone in pairs(EnsureDB().zones) do
        if zone.creator == Auteur() then
            for _, sub in pairs(zone.subZones) do
                for index, point in ipairs(sub.points or {}) do
                    if point.weld then
                        local group = groups[point.weld]
                        if not group then group = {}; groups[point.weld] = group end
                        group[#group + 1] = { sub = sub, zone = zone, index = index }
                    end
                end
            end
        end
    end
    return groups
end
function ZG:WeldGroups() return WeldGroups() end

-- Les autres sommets qui ne font qu'un avec celui-ci.
function ZG:WeldMates(subZoneId, index)
    local sub = ZG:FindSubZone(subZoneId)
    local point = sub and sub.points and sub.points[index]
    local out = {}
    if not point or not point.weld then return out end
    for _, entry in ipairs(WeldGroups()[point.weld] or {}) do
        if not (entry.sub.id == subZoneId and entry.index == index) then out[#out + 1] = entry end
    end
    return out
end

-- Un sommet retiré laisse parfois une soudure à un seul membre : elle ne
-- confond plus rien, on l'efface.
function ZG:PruneWelds()
    local changed = false
    for _, group in pairs(WeldGroups()) do
        if #group < 2 then
            for _, entry in ipairs(group) do
                entry.sub.points[entry.index].weld = nil
                changed = true
            end
        end
    end
    return changed
end

-- Déplace un sommet, et avec lui tous ceux qui s'y confondent.
--
-- Le périmètre NE se rouvre PAS : le nombre de points ne change pas, la
-- fermeture reste la fermeture. Rouvrir comme le fait AddRegionPoint rendrait
-- la carte inutilisable — il faudrait revalider après chaque glissement.
--
-- `silencieux` : ne rien diffuser. C'est ce qu'appelle la carte des zones à
-- chaque image d'un glissement ; elle rappelle la fonction sans l'option
-- quand on lâche le sommet, et c'est ce dernier appel qui part sur le réseau.
function ZG:MoveRegionPoint(subZoneId, index, x, y, silencieux)
    local sub = MyPassage(subZoneId)
    local point = sub and sub.shape == "polygon" and sub.points and sub.points[index]
    if not point then return false end
    x, y = tonumber(x), tonumber(y)
    if not x or not y then return false end
    local touched = { [sub] = true }
    point.x, point.y = x, y
    for _, mate in ipairs(ZG:WeldMates(subZoneId, index)) do
        local twin = mate.sub.points[mate.index]
        twin.x, twin.y = x, y
        touched[mate.sub] = true
    end
    for other in pairs(touched) do
        RecomputeRegionCenter(other)
        ZG.state[other.id] = nil
    end
    if not silencieux then ZG:ScheduleBroadcast() end
    return true
end

-- Insère un sommet SUR le segment qui va du sommet `index` au suivant (la
-- fermeture comprise, quand on clique entre le dernier et le premier). Le
-- nouveau prend le rang `index + 1` et tout ce qui suit glisse d'un cran.
--
-- La zone ne se rouvre pas : on ajoute un sommet sur une arête existante, le
-- contour reste fermé et garde sa forme.
function ZG:InsertRegionPoint(subZoneId, index, x, y)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" or not sub.points then return false end
    local n = #sub.points
    index = math.floor(tonumber(index) or 0)
    x, y = tonumber(x), tonumber(y)
    if n < 2 or index < 1 or index > n or not x or not y then return false end
    if n >= MAX_REGION_POINTS then
        Host.Info("Crossings : maximum " .. MAX_REGION_POINTS .. " sommets par zone.")
        return false
    end

    table.insert(sub.points, index + 1, { x = x, y = y })
    -- Les frontières déclarées désignent leurs sommets par leur RANG : tout
    -- ce qui suit l'insertion se décale avec eux.
    for _, b in ipairs(sub.borders or {}) do
        if b.from > index then b.from = b.from + 1 end
        if b.to > index then b.to = b.to + 1 end
    end
    RecomputeRegionCenter(sub)
    ZG.state[subZoneId] = nil
    ZG:ScheduleBroadcast()
    return true
end

-- Retire le sommet de rang `index`. C'est le retour en arrière d'une
-- insertion : « Annuler le point » ne sait enlever que le dernier.
function ZG:RemoveRegionPointAt(subZoneId, index)
    local sub = MyPassage(subZoneId)
    if not sub or not sub.points or not sub.points[index] then return false end
    table.remove(sub.points, index)
    for _, b in ipairs(sub.borders or {}) do
        if b.from > index then b.from = b.from - 1 end
        if b.to > index then b.to = b.to - 1 end
    end
    PruneBorders(sub)
    RecomputeRegionCenter(sub)
    ZG.state[subZoneId] = nil
    ZG:PruneWelds()
    ZG:ScheduleBroadcast()
    return true
end

-- Soude deux sommets : celui de « b » rejoint celui de « a », aux mêmes
-- coordonnées. Si l'un des deux était déjà soudé ailleurs, les deux groupes
-- n'en font plus qu'un — un sommet partagé par trois zones est le cas
-- normal au coin de trois régions.
function ZG:WeldPoints(aId, aIndex, bId, bIndex)
    if aId == bId and aIndex == bIndex then return false end
    local a = MyPassage(aId)
    local b = MyPassage(bId)
    local pa = a and a.shape == "polygon" and a.points and a.points[aIndex]
    local pb = b and b.shape == "polygon" and b.points and b.points[bIndex]
    if not pa or not pb then return false end
    if a.mapID ~= b.mapID then
        Host.Info("Crossings : ces deux sommets ne sont pas sur la même carte.")
        return false
    end

    local weld = pa.weld or pb.weld or NewWeldId()
    for _, ancienne in ipairs({ pa.weld, pb.weld }) do
        if ancienne and ancienne ~= weld then
            for _, entry in ipairs(WeldGroups()[ancienne] or {}) do
                entry.sub.points[entry.index].weld = weld
            end
        end
    end
    pa.weld, pb.weld = weld, weld
    -- « a » fait foi : c'est lui qu'on a désigné en premier. Le déplacement
    -- sur place suffit à tirer « b » (et tout son groupe) jusqu'à lui.
    ZG:MoveRegionPoint(aId, aIndex, pa.x, pa.y)
    return true, weld
end

-- Remet des sommets dans l'état où ils étaient : coordonnées ET soudure.
-- C'est le retour en arrière de la carte des zones (« Annuler »). Une seule
-- fonction pour les trois gestes qui touchent la géométrie — glisser, souder,
-- séparer — parce qu'ils laissent tous la même trace : une liste de sommets
-- et ce qu'ils valaient avant.
--
-- `avant` : { { subId =, index =, x =, y =, weld = } }. Rend le nombre de
-- sommets effectivement remis.
function ZG:RestorePoints(avant)
    local touched, remis = {}, 0
    for _, trace in ipairs(avant or {}) do
        local sub = MyPassage(trace.subId)
        local point = sub and sub.points and sub.points[trace.index]
        if point then
            point.x, point.y, point.weld = trace.x, trace.y, trace.weld
            touched[sub] = true
            remis = remis + 1
        end
    end
    for sub in pairs(touched) do
        RecomputeRegionCenter(sub)
        ZG.state[sub.id] = nil
    end
    -- Une soudure restée seule après le retour en arrière ne confond rien.
    if remis > 0 then
        ZG:PruneWelds()
        ZG:ScheduleBroadcast()
    end
    return remis
end

-- Ce que valent des sommets AVANT qu'on y touche, dans la forme qu'attend
-- RestorePoints. Les sommets qui se confondent avec eux sont pris aussi :
-- ils vont bouger ensemble, ils doivent revenir ensemble.
function ZG:SnapshotPoints(cibles)
    local avant, vus = {}, {}
    local function Prendre(subId, index)
        local cle = subId .. ":" .. index
        if vus[cle] then return end
        local sub = ZG:FindSubZone(subId)
        local point = sub and sub.points and sub.points[index]
        if not point then return end
        vus[cle] = true
        avant[#avant + 1] = { subId = subId, index = index, x = point.x, y = point.y, weld = point.weld }
    end
    for _, cible in ipairs(cibles or {}) do
        Prendre(cible.subId, cible.index)
        for _, mate in ipairs(ZG:WeldMates(cible.subId, cible.index)) do
            Prendre(mate.sub.id, mate.index)
        end
    end
    return avant
end

function ZG:UnweldPoint(subZoneId, index)
    local sub = MyPassage(subZoneId)
    local point = sub and sub.points and sub.points[index]
    if not point or not point.weld then return false end
    point.weld = nil
    ZG:PruneWelds()
    ZG:ScheduleBroadcast()
    return true
end

-- La frontière : deux suites de sommets qui se confondent deux à deux. Les
-- sommets de « b » rejoignent ceux de « a ».
--
-- L'appariement suit le contour (les indices triés), dans un sens ou dans
-- l'autre : on garde celui qui déplace le moins. Sans ça il faudrait désigner
-- les sommets dans le « bon » ordre — et le bon ordre n'est pas celui qu'on a
-- en tête en cliquant, puisque deux contours voisins se parcourent en sens
-- inverse l'un de l'autre.
--
-- Rend la liste des couples { a = index, b = index }, ou nil.
function ZG:WeldSeam(aId, aIndexes, bId, bIndexes)
    if aId == bId then return nil end
    local a = MyPassage(aId)
    local b = MyPassage(bId)
    if not a or not b or a.shape ~= "polygon" or b.shape ~= "polygon" then return nil end
    if a.mapID ~= b.mapID then
        Host.Info("Crossings : ces deux zones ne sont pas sur la même carte.")
        return nil
    end

    local ia, ib = {}, {}
    for _, i in ipairs(aIndexes or {}) do if a.points and a.points[i] then ia[#ia + 1] = i end end
    for _, i in ipairs(bIndexes or {}) do if b.points and b.points[i] then ib[#ib + 1] = i end end
    if #ia == 0 or #ia ~= #ib then return nil end
    table.sort(ia); table.sort(ib)

    local function Ecart(renverse)
        local total = 0
        for k = 1, #ia do
            local pa = a.points[ia[k]]
            local pb = b.points[ib[renverse and (#ib - k + 1) or k]]
            total = total + (pa.x - pb.x) ^ 2 + (pa.y - pb.y) ^ 2
        end
        return total
    end
    local renverse = Ecart(true) < Ecart(false)

    local couples = {}
    for k = 1, #ia do
        couples[#couples + 1] = { a = ia[k], b = ib[renverse and (#ib - k + 1) or k] }
    end
    for _, couple in ipairs(couples) do
        if not ZG:WeldPoints(aId, couple.a, bId, couple.b) then return nil end
    end
    return couples
end

-- ── Frontières déclarées ──────────────────────────────────────────────────
-- Un tronçon nommé de son propre contour (« Frontière Nord », du point 47 au
-- point 6), déclaré avant même qu'un voisin existe : le périmètre voisin le
-- reprendra ensuite tel quel (voir AddBorderPath).
function ZG:DeclareBorder(subZoneId, name, from, to, forward)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" then return false end
    name = CleanPointName(name)
    if name == "" or not ZG:BorderPath(sub, from, to, forward) then return false end
    sub.borders = sub.borders or {}
    table.insert(sub.borders, { name = name, from = from, to = to, forward = forward and true or false })
    ZG:ScheduleBroadcast()
    return true
end

function ZG:UpdateBorder(subZoneId, index, name, from, to, forward)
    local sub = MyPassage(subZoneId)
    local border = sub and sub.borders and sub.borders[index]
    if not border then return false end
    name = CleanPointName(name)
    if name == "" or not ZG:BorderPath(sub, from, to, forward) then return false end
    border.name, border.from, border.to, border.forward = name, from, to, forward and true or false
    ZG:ScheduleBroadcast()
    return true
end

function ZG:RemoveBorder(subZoneId, index)
    local sub = MyPassage(subZoneId)
    if not sub or not sub.borders or not sub.borders[index] then return end
    table.remove(sub.borders, index)
    ZG:ScheduleBroadcast()
end

-- Frontières déclarées sur mes autres périmètres de la même instance.
function ZG:GetDeclaredBorders(subZoneId)
    local list = {}
    for _, entry in ipairs(ZG:GetBorderSources(subZoneId)) do
        for _, border in ipairs(entry.sub.borders or {}) do
            if ZG:BorderPath(entry.sub, border.from, border.to, border.forward) then
                list[#list + 1] = { sub = entry.sub, zone = entry.zone, border = border }
            end
        end
    end
    return list
end

-- "Valide" le périmètre : au moins 3 points nécessaires (aire non nulle).
function ZG:FinishRegion(subZoneId)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" or not sub.points or #sub.points < 3 then return false end
    sub.regionReady = true
    ZG.state[subZoneId] = nil
    ZG:ScheduleBroadcast()
    return true
end

-- Rouvre l'édition (ajouter/retirer des points) sans perdre ceux déjà posés.
function ZG:ReopenRegion(subZoneId)
    local sub = MyPassage(subZoneId)
    if not sub or sub.shape ~= "polygon" then return end
    sub.regionReady = false
    ZG.state[subZoneId] = nil
    ZG:ScheduleBroadcast()
end

function ZG:SetSubZoneEnabled(id, enabled)
    local sub = MyPassage(id)
    if not sub then return end
    sub.enabled = enabled and true or false
    ZG:ScheduleBroadcast()
end

-- ── Auras imposées par un passage ─────────────────────────────────────────
-- sub.auras = { {id = spellID, source = "personal" | "phase" | "manual"} }.
-- source ne sert qu'à l'affichage : d'où vient l'aura dans Aura Manager.

function ZG:GetPassageAuras(id)
    local sub = ZG:FindSubZone(id)
    return sub and sub.auras or {}
end

function ZG:AddPassageAura(id, spellID, source)
    local sub = MyPassage(id)
    spellID = tonumber(spellID)
    if not sub or not spellID or spellID <= 0 then return false end
    sub.auras = sub.auras or {}
    for _, aura in ipairs(sub.auras) do
        if aura.id == spellID then return false end
    end
    sub.auras[#sub.auras + 1] = { id = spellID, source = source or "manual" }
    ZG:ScheduleBroadcast()
    return true
end

function ZG:RemovePassageAura(id, spellID)
    local sub = MyPassage(id)
    if not sub or not sub.auras then return end
    for i, aura in ipairs(sub.auras) do
        if aura.id == spellID then table.remove(sub.auras, i); break end
    end
    ZG:ScheduleBroadcast()
end

-- ── CRUD Thèmes ──────────────────────────────────────────────────────────────
-- Un thème est autonome et réutilisable : posé sur une Zone (hérité par
-- TOUTES ses Sous-zones qui n'ont rien choisi elles-mêmes) et/ou sur une
-- Sous-zone précise (l'emporte alors sur celui de la Zone — voir
-- ResolveTheme). Personnel au créateur, comme les Zones — GetThemeList ne
-- renvoie que les miens, les autres arrivent par sync et restent utilisables
-- sur les Zones/Sous-zones qui les référencent déjà (voir ApplyStateLine).

function ZG:CreateTheme(name)
    name = (name or ""):match("^%s*(.-)%s*$") or ""
    if name == "" then name = "Nouveau thème" end

    local db = EnsureDB()
    local id = "th_" .. time() .. "_" .. math.random(1000, 9999)
    local theme = {}
    for k, v in pairs(ZG.DefaultTheme) do
        theme[k] = (type(v) == "table") and { unpack(v) } or v
    end
    theme.id, theme.name, theme.creator = id, name, Auteur()
    db.themes[id] = theme
    ZG:ScheduleBroadcast()
    return theme
end

function ZG:RemoveTheme(id)
    local db = EnsureDB()
    local theme = db.themes[id]
    if not theme or theme.creator ~= Auteur() then return end
    db.themes[id] = nil
    ZG:ScheduleBroadcast()
    -- Pas de nettoyage en cascade des Zones/Sous-zones qui le référencent :
    -- ResolveTheme retombe proprement sur ZG.DefaultTheme si l'id ne
    -- résout plus rien (même logique que les checkpoints orphelins).
end

function ZG:GetTheme(id)
    if not id then return nil end
    return EnsureDB().themes[id]
end

function ZG:GetThemeList()
    local db = EnsureDB()
    local me = Auteur()
    local ids = {}
    for tid, theme in pairs(db.themes) do
        if theme.creator == me then table.insert(ids, tid) end
    end
    table.sort(ids)

    local list = {}
    for _, tid in ipairs(ids) do table.insert(list, db.themes[tid]) end
    return list
end

function ZG:RenameTheme(id, name)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.name = (name or ""):match("^%s*(.-)%s*$") or theme.name
    self:ScheduleBroadcast()
end

function ZG:SetThemeFont(id, font)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.font = (ZG.FontPaths[font] or font == "custom") and font or "frizqt"
    self:ScheduleBroadcast()
end

-- Chemin utilisé quand font == "custom" — n'importe quel fichier de police
-- déjà présent chez vous (fourni par un autre addon, par exemple), voir le
-- commentaire sur ZG.FontPaths. Aucune vérification que le fichier existe
-- réellement : un chemin invalide retombe silencieusement sur la police par
-- défaut au rendu (voir ResolveFontPath dans UI_Banner.lua).
function ZG:SetThemeCustomFont(id, path)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.customFont = (path or ""):match("^%s*(.-)%s*$") or ""
    self:ScheduleBroadcast()
end

function ZG:SetThemeTitleSize(id, size)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.titleSize = math.max(10, math.min(60, math.floor((tonumber(size) or theme.titleSize) + 0.5)))
    self:ScheduleBroadcast()
end

-- which = "title" | "sub" | "sep" | "bg" | "frame" — un seul setter couleur
-- pour les 5 emplacements du thème plutôt que 5 fonctions quasi identiques.
-- sepColor/bgColor/frameColor ont un canal alpha (a peut être nil →
-- conservé tel quel).
local THEME_COLOR_FIELDS = {
    title = "titleColor", sub = "subColor", sep = "sepColor", bg = "bgColor", frame = "frameColor",
}
function ZG:SetThemeColor(id, which, r, g, b, a)
    local theme = self:GetTheme(id)
    local field = THEME_COLOR_FIELDS[which]
    if not theme or not field or theme.creator ~= Auteur() then return end
    local c = theme[field] or {}
    c[1], c[2], c[3] = r or c[1] or 1, g or c[2] or 1, b or c[3] or 1
    if a ~= nil then c[4] = a end
    theme[field] = c
    self:ScheduleBroadcast()
end

function ZG:SetThemeOutline(id, enabled)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.outline = enabled and true or false
    self:ScheduleBroadcast()
end

function ZG:SetThemeUppercase(id, enabled)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.uppercase = enabled and true or false
    self:ScheduleBroadcast()
end

function ZG:SetThemeLetterSpacing(id, enabled)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.letterSpacing = enabled and true or false
    self:ScheduleBroadcast()
end

function ZG:SetThemeSeparatorStyle(id, style)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.sepStyle = ZG.SepLabels[style] and style or "single"
    self:ScheduleBroadcast()
end

function ZG:SetThemeFrameStyle(id, style)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.frameStyle = ZG.FrameLabels[style] and style or "none"
    self:ScheduleBroadcast()
end

-- Ligne entre le titre et le sous-titre (indépendante des lignes haut/bas,
-- qui restent gérées par sepStyle) — même couleur (sepColor), toujours en
-- trait simple quel que soit sepStyle.
function ZG:SetThemeMidSeparator(id, enabled)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.midSepEnabled = enabled and true or false
    self:ScheduleBroadcast()
end

function ZG:SetThemeBackgroundEnabled(id, enabled)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    theme.bgEnabled = enabled and true or false
    self:ScheduleBroadcast()
end

function ZG:SetThemeTiming(id, fadeIn, hold, fadeOut)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    if fadeIn  then theme.fadeIn  = math.max(0, math.min(5,  tonumber(fadeIn)  or theme.fadeIn)) end
    if hold    then theme.hold    = math.max(0, math.min(30, tonumber(hold)    or theme.hold)) end
    if fadeOut then theme.fadeOut = math.max(0, math.min(5,  tonumber(fadeOut) or theme.fadeOut)) end
    self:ScheduleBroadcast()
end

-- value : soit un ID numérique (SoundKit Blizzard, via PlaySound), soit un
-- chemin de fichier ("Sound\..." natif OU un .ogg/.mp3 déposé par vous dans
-- le dossier de l'addon, via PlaySoundFile) — voir ResolveSoundValue.
-- direction : "enter" (franchissement "avant") ou "exit" ("arrière").
function ZG:SetThemeSound(id, direction, value)
    local theme = self:GetTheme(id)
    if not theme or theme.creator ~= Auteur() then return end
    local field = (direction == "exit") and "soundExit" or "soundEnter"
    theme[field] = (value or ""):match("^%s*(.-)%s*$") or ""
    self:ScheduleBroadcast()
end

-- Zone/Sous-zone → thème choisi ("" ou nil = aucun/hérite, voir ResolveTheme).
function ZG:SetZoneTheme(zoneId, themeId)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return end
    zone.themeId = (themeId ~= "" and themeId) or nil
    ZG:ScheduleBroadcast()
end

function ZG:SetPlaceTheme(placeId, themeId)
    local place, zone = ZG:FindPlace(placeId)
    if not place or zone.creator ~= Auteur() then return end
    place.themeId = (themeId ~= "" and themeId) or nil
    ZG:ScheduleBroadcast()
end

-- Résout le thème effectif d'un lieu : le sien s'il en a choisi un, sinon
-- celui de sa région (tous ses lieux en héritent), sinon le thème par défaut.
function ZG:ResolveTheme(place, zone)
    if place and place.themeId then
        local t = ZG:GetTheme(place.themeId)
        if t then return t end
    end
    if zone and zone.themeId then
        local t = ZG:GetTheme(zone.themeId)
        if t then return t end
    end
    return ZG.DefaultTheme
end

-- ── Migration de l'ancien schéma (checkpoints séparés + liaison manuelle) ──

-- Ancien schéma (une itération précédente) : Sous-zones "texte seul" liées
-- par id à des checkpoints séparés (ZoneGateDB.checkpoints). On fusionne
-- tout ça en Sous-zones autonomes, une par checkpoint lié (clone si une
-- même sous-zone avait plusieurs checkpoints — village à plusieurs entrées).
-- La forme "circle" a disparu : un ancien cercle devient un périmètre fermé
-- de même centre et de même rayon (16 points), détecté comme toute région.
local CIRCLE_POINTS = 16
local function CircleToPerimeter(sub)
    if sub.shape ~= "circle" then return end
    local radius = sub.width or DEFAULT_WIDTH
    local cx, cy = sub.x or 0, sub.y or 0
    sub.points = {}
    for i = 0, CIRCLE_POINTS - 1 do
        local a = i * 2 * math.pi / CIRCLE_POINTS
        sub.points[#sub.points + 1] = { x = cx + math.cos(a) * radius, y = cy + math.sin(a) * radius }
    end
    sub.shape, sub.regionReady = "polygon", true
    sub.x, sub.y = cx, cy
    sub.width = DEFAULT_WIDTH
end

local function MigrateCircles()
    for _, zone in pairs(EnsureDB().zones) do
        for _, sub in pairs(zone.subZones) do CircleToPerimeter(sub) end
    end
end

-- Ancien modèle : chaque checkpoint portait lui-même son nom, ses noms
-- d'entrée / de sortie, sa bannière et ses effets. Il devient un passage
-- qui mène à un lieu (nom d'entrée, sinon son nom) et, si un nom de sortie
-- était rempli, à un second lieu en sortant. Les checkpoints d'un même
-- village (même nom, même bannière) partagent un seul lieu ; les anciens
-- ids restent des alias pour ne pas perdre les noms déjà appris.
local function Filled(s) return (tostring(s or ""):match("^%s*(.-)%s*$") or "") ~= "" end

local function LegacyPlace(zone, id, name, themeId, grantedTo)
    for _, place in pairs(zone.places) do
        if place.name == name and place.themeId == themeId then
            if place.id ~= id then place.aliases[id] = true end
            for who in pairs(grantedTo or {}) do place.grantedTo[who] = true end
            return place
        end
    end
    local place = NewPlace(id, zone.id, name)
    place.themeId = themeId
    for who in pairs(grantedTo or {}) do place.grantedTo[who] = true end
    zone.places[id] = place
    return place
end

local function ConvertLegacySub(zone, sub)
    if sub.passage then return end
    zone.places = zone.places or {}
    local enterName = Filled(sub.forwardName) and sub.forwardName or (Filled(sub.name) and sub.name or "Lieu")
    local enter = LegacyPlace(zone, sub.id, enterName, sub.themeId, sub.grantedTo)
    if not Filled(enter.actionMessage) and not Filled(enter.actionCommand) then
        enter.actionMessage, enter.actionCommand = sub.actionMessage or "", sub.actionCommand or ""
        enter.actionEnterEnabled = sub.actionForwardEnabled or false
        enter.actionLeaveEnabled = sub.actionBackwardEnabled or false
    end
    if not Filled(enter.arcEnterSpell) and Filled(sub.arcEnterSpell) then
        enter.arcEnterSpell, enter.arcExitSpell = sub.arcEnterSpell, sub.arcExitSpell or ""
        enter.arcVault, enter.arcToggle = sub.arcVault or "phase", sub.arcToggle ~= false
    end
    local leave = Filled(sub.backwardName) and LegacyPlace(zone, sub.id .. "_b", sub.backwardName, sub.themeId) or nil
    sub.enterPlace, sub.leavePlace = enter.id, leave and leave.id or nil
    sub.name = "Passage vers " .. enter.name
    for _, key in ipairs({ "forwardName", "backwardName", "forwardEnabled", "backwardEnabled", "themeId", "grantedTo",
        "actionMessage", "actionCommand", "actionForwardEnabled", "actionBackwardEnabled",
        "arcEnterSpell", "arcExitSpell", "arcVault", "arcToggle" }) do sub[key] = nil end
    sub.passage = true
end

local function MigratePlaces()
    for _, zone in pairs(EnsureDB().zones) do
        local ids = {}
        for id in pairs(zone.subZones) do ids[#ids + 1] = id end
        table.sort(ids)   -- ordre stable : le plus ancien checkpoint donne son id au lieu
        for _, id in ipairs(ids) do ConvertLegacySub(zone, zone.subZones[id]) end
    end
end

-- Les modèles de l'Atelier imposaient "center" : les bannières déjà créées
-- remontent en haut de l'écran, une seule fois (l'auteur peut rechoisir ensuite).
local function MigrateBannerPlacement()
    local db = EnsureDB()
    if db.placementTopMigrated then return end
    db.placementTopMigrated = true
    for _, theme in pairs(db.themes) do
        if theme.placement == "center" and theme.creator == Auteur() then theme.placement = "top" end
    end
end

local function MigrateOldCheckpoints()
    local db = EnsureDB()
    local oldCheckpoints = ZoneGateDB.checkpoints
    if not oldCheckpoints then return end

    for _, zone in pairs(db.zones) do
        for subId, sub in pairs(zone.subZones) do
            if sub.x == nil then
                local links = {}
                for _, cp in pairs(oldCheckpoints) do
                    if cp.forward and cp.forward.subZoneId == subId then
                        table.insert(links, { cp = cp, direction = "forward" })
                    end
                    if cp.backward and cp.backward.subZoneId == subId then
                        table.insert(links, { cp = cp, direction = "backward" })
                    end
                end

                if #links > 0 then
                    local first = links[1].cp
                    sub.creator = first.creator or zone.creator
                    sub.enabled = first.enabled ~= false
                    sub.mapID, sub.x, sub.y, sub.facing = first.mapID, first.x, first.y, first.facing
                    sub.width = first.width or DEFAULT_WIDTH
                    sub.shape = first.shape or "line"
                    sub.forwardEnabled, sub.backwardEnabled = false, false
                    for _, link in ipairs(links) do
                        if link.direction == "forward" then sub.forwardEnabled = true
                        else sub.backwardEnabled = true end
                    end

                    for i = 2, #links do
                        local link = links[i]
                        local cp = link.cp
                        local newId = "sz_" .. time() .. "_" .. math.random(1000, 9999)
                        zone.subZones[newId] = {
                            id = newId, zoneId = zone.id, name = sub.name,
                            creator = cp.creator or zone.creator,
                            enabled = cp.enabled ~= false,
                            mapID = cp.mapID, x = cp.x, y = cp.y, facing = cp.facing,
                            width = cp.width or DEFAULT_WIDTH, shape = cp.shape or "line",
                            forwardEnabled  = link.direction == "forward",
                            backwardEnabled = link.direction == "backward",
                        }
                    end
                else
                    -- Jamais liée à un checkpoint : reste inerte tant qu'elle
                    -- n'est pas recapturée manuellement (pas de position).
                    sub.enabled = false
                    sub.forwardEnabled, sub.backwardEnabled = true, true
                end
            end
        end
    end

    ZoneGateDB.checkpoints = nil
end

-- ── Texte masqué / résolution de visibilité ───────────────────────────────

-- Remplace chaque caractère (hors espace/tiret/apostrophe) par "?", en
-- respectant la longueur des séquences UTF-8 (pas de librairie utf8.* en
-- Lua 5.1/WoW) — garde la silhouette du mot ("Le sous-bois" → "?? ????-????").
local MASK_KEEP = { [" "] = true, ["-"] = true, ["'"] = true, ["’"] = true, ["_"] = true }

function ZG:MaskText(text)
    if not text or text == "" then return text end
    local out = {}
    local i, len = 1, #text
    while i <= len do
        local b = text:byte(i)
        local n = 1
        if b >= 240 then n = 4
        elseif b >= 224 then n = 3
        elseif b >= 192 then n = 2
        end
        local ch = text:sub(i, i + n - 1)
        table.insert(out, MASK_KEEP[ch] and ch or "?")
        i = i + n
    end
    return table.concat(out)
end

-- Découpe en unités "un caractère affiché" en respectant les séquences
-- UTF-8 (même logique que MaskText ci-dessus — pas de librairie utf8.* en
-- Lua 5.1/WoW).
local function SplitChars(text)
    local out = {}
    local i, len = 1, #text
    while i <= len do
        local b = text:byte(i)
        local n = 1
        if b >= 240 then n = 4
        elseif b >= 224 then n = 3
        elseif b >= 192 then n = 2
        end
        table.insert(out, text:sub(i, i + n - 1))
        i = i + n
    end
    return out
end

-- Applique majuscule/espacement d'un thème à un texte de bannière. La
-- majuscule est un "best effort" : string.upper() de Lua 5.1 ne connaît que
-- l'ASCII, donc un caractère accentué (é, è, à…) reste inchangé au lieu
-- d'être cassé — visuellement imparfait sur du français, jamais corrompu.
function ZG:StyleThemeText(text, theme)
    if not text or text == "" then return text end
    if theme.uppercase then text = text:upper() end
    if theme.letterSpacing then
        text = table.concat(SplitChars(text), " ")
    end
    return text
end

-- ── Qui sait quoi ───────────────────────────────────────────────────────────
-- Par personnage, dans ZoneGateCharDB. Les MJ voient tout ; un auteur connait
-- toujours les noms qu'il a crees.
local function MJVoitTout() return Host.IsMaster() end

local function Savoir() return EnsureCharDB() end
local SavoirPourEcrire = Savoir

local function Mien(item) return item ~= nil and item.creator == Auteur() end

-- La liste de l'auteur (7 décembre 2026). L'auteur tient, sur chaque région
-- et chaque lieu, la liste des joueurs à qui il en a appris le nom
-- (grantedTo), et la diffuse avec ses cartes (voir PackState). Reçue,
-- elle fait FOI : le joueur sait exactement ce que la fiche de l'auteur dit
-- qu'il sait. Avant, chaque nom voyageait seul dans un message que le jeu
-- pouvait jeter, et la copie locale du joueur divergeait de la liste de
-- l'auteur, dans les deux sens. Une carte venue d'un auteur plus ancien n'a
-- pas de liste (listeConnaissances absent) : on retombe sur ce qui a été
-- appris par message, comme avant.
local function Accorde(item)
    local liste = item and item.grantedTo
    if not liste then return false end
    local moi = MyName()
    if liste[moi] then return true end
    moi = moi:lower()
    for nom in pairs(liste) do
        if type(nom) == "string" and nom:lower() == moi then return true end
    end
    return false
end

local function Sait(champ, id)
    if champ == "learnedZones" then
        local zone = ZG:GetZone(id)
        if Mien(zone) then return true end
        if zone and zone.listeConnaissances then return Accorde(zone) end
    elseif champ == "learnedSubZones" then
        local place = ZG:FindPlace(id)
        if place and place.listeConnaissances then return Accorde(place) end
    end
    if champ == "learnedCountries" and Mien(ZG:GetCountry(id)) then return true end
    if champ == "learnedContinents" and Mien(ZG:GetContinent(id)) then return true end
    local connus = Savoir()[champ]
    return connus ~= nil and connus[id] == true
end

local function ApprendreNom(champ, id)
    if not id or id == "" then return end
    local c = SavoirPourEcrire()
    c[champ] = c[champ] or {}
    c[champ][id] = true
    ZG:SavoirChange()
end

-- Connaissance du NOM DE LA ZONE, indépendante de celle de la Sous-zone.
function ZG:HasLearnedZoneName(zoneId)
    if zoneId == nil then return false end
    if MJVoitTout() then return true end
    return Sait("learnedZones", zoneId)
end

function ZG:MarkLearnedZoneName(zoneId,grant)
    ApprendreNom("learnedZones",zoneId,grant)
end

-- Connaissance du NOM DU PAYS. Un joueur peut connaître une région sans
-- savoir de quel royaume elle relève : le MJ lui a nommé la vallée, pas la
-- couronne. Le nom reste masqué jusqu'à ce qu'on y ait mis les pieds.
function ZG:HasLearnedCountryName(countryId) return countryId ~= nil and countryId ~= "" end

function ZG:MarkLearnedCountryName(countryId,grant)
    ApprendreNom("learnedCountries",countryId,grant)
end

-- Connaissance du NOM DU CONTINENT, un cran au-dessus et tout aussi
-- indépendante : on peut avoir parcouru un royaume sans savoir sur quelle
-- terre il repose.
function ZG:HasLearnedContinentName(continentId) return continentId ~= nil and continentId ~= "" end

function ZG:MarkLearnedContinentName(continentId,grant)
    ApprendreNom("learnedContinents",continentId,grant)
end

-- Vrai quand on voit tout sans rien avoir appris : le MJ, hors mode joueur.
-- Exposé parce que les cartes s'en servent pour décider ce qu'elles DESSINENT,
-- et plus seulement ce qu'elles nomment.
-- Un auteur de région doit voir ce qu'il dessine.
local function EstAuteur()
    local me = Auteur()
    for _, zone in pairs(EnsureDB().zones) do if zone.creator == me then return true end end
    return false
end
function ZG:VoitTout() return not ZG.BROUILLARD or MJVoitTout() or EstAuteur() end

-- Connaissance du NOM DE LA SOUS-ZONE, indépendante de celle de la Zone.
function ZG:HasLearnedSubZoneName(subZoneId)
    if subZoneId == nil then return false end
    if MJVoitTout() then return true end
    return Sait("learnedSubZones", subZoneId)
end

function ZG:MarkLearnedSubZoneName(subZoneId,grant)
    ApprendreNom("learnedSubZones",subZoneId,grant)
end

-- Un lieu fusionné garde ses anciens ids : un nom appris sous l'un d'eux reste connu.
function ZG:KnowsPlaceName(place)
    if place and Mien(ZG:GetZone(place.zoneId)) then return true end
    if not place then return false end
    -- La liste de l'auteur fait foi, anciens ids compris : ce qu'on aurait
    -- appris sous un alias ne la contredit pas.
    if place.listeConnaissances then return MJVoitTout() or Accorde(place) end
    if ZG:HasLearnedSubZoneName(place.id) then return true end
    for alias in pairs(place.aliases or {}) do
        if ZG:HasLearnedSubZoneName(alias) then return true end
    end
    return false
end

-- Renvoie title, subtitle prêts pour la bannière (et pour l'affichage dans
-- le panneau). Les deux noms sont débloqués INDÉPENDAMMENT l'un de l'autre
-- (voir SendZoneGrant / SendPlaceGrant), d'où 4 combinaisons possibles :
--   1. aucun connu      → "?????"          / "?????"
--   2. Région seule     → "<région>"       / "??????"
--   3. Lieu seul        → "?????"          / "<lieu>"
--   4. les deux connus  → "<région>"       / "<lieu>"
-- Seul le mode MJ voit tout ; être auteur ne débloque pas les noms en joueur.
function ZG:ResolveBannerText(place, zone)
    if not place or not zone then return nil end
    local zoneKnown = ZG:HasLearnedZoneName(zone.id)
    local placeKnown = ZG:KnowsPlaceName(place)
    local title = zoneKnown and zone.name or ZG:MaskText(zone.name)
    -- Le contour de la région porte le nom de la région : l'écrire deux fois,
    -- en titre et en sous-titre, n'apprend rien.
    if place.pourRegion then return title, nil end
    local subtitle = placeKnown and place.name or ZG:MaskText(place.name)
    -- DANS un bâtiment, la région n'apprend plus rien : on sait bien dans quel
    -- bois se tient la tour, c'est la pièce qu'on vient d'atteindre qui
    -- compte, et le bâtiment qui la situe (3 novembre 2026).
    local batiment = ZG:BatimentDe(place)
    if batiment and batiment.id ~= place.id then
        return subtitle, (ZG:KnowsPlaceName(batiment) and batiment.name
            or ZG:MaskText(batiment.name))
    end
    return title, subtitle
end

-- Le même couple, mais dans l'ordre de la CARTE : ce qu'on vise d'abord, ce
-- qui le situe ensuite. Sur un plan, c'est le lieu qu'on cherche et la région
-- qui le replace ; la bannière, elle, annonce d'abord qu'on entre quelque
-- part. Deux lectures d'une même chose, et c'est voulu.
function ZG:ResolveMapText(place, zone)
    if not place or not zone then return nil end
    if place.pourRegion then
        return ZG:HasLearnedZoneName(zone.id) and zone.name or ZG:MaskText(zone.name), nil
    end
    local batiment = ZG:BatimentDe(place)
    if batiment and batiment.id ~= place.id then
        -- Dans un bâtiment, les deux ordres se rejoignent : la pièce, puis le
        -- bâtiment.
        return ZG:ResolveBannerText(place, zone)
    end
    local titre, sous = ZG:ResolveBannerText(place, zone)
    return sous, titre
end

-- ── Détection de franchissement ───────────────────────────────────────────

ZG.state = ZG.state or {}   -- [subZoneId] = -1 | 1 | nil (côté courant)

-- Après un écran de chargement, la position se rétablit en silence quelques secondes.
local QUIET_AFTER_LOADING = 5

function ZG:ResetState()
    wipe(ZG.state)
    ZG.quietUntil = GetTime() + QUIET_AFTER_LOADING
end

-- Ligne : distance signée le long de "facing" (along) + latérale (across).
local function Project(sub, px, py)
    local fx, fy = math.sin(sub.facing), math.cos(sub.facing)
    local rx, ry = -fy, fx
    local dx, dy = px - sub.x, py - sub.y
    local along  = dx * fx + dy * fy
    local across = dx * rx + dy * ry
    return along, across
end

-- Distance point → segment [a,b] (projection clampée sur le segment).
local function DistToSegment(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local lenSq = dx * dx + dy * dy
    if lenSq == 0 then
        return math.sqrt((px - ax) ^ 2 + (py - ay) ^ 2)
    end
    local t = math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / lenSq))
    local cx, cy = ax + t * dx, ay + t * dy
    return math.sqrt((px - cx) ^ 2 + (py - cy) ^ 2)
end

-- Ray casting standard : dedans/dehors par comptage d'intersections avec un
-- rayon horizontal. Le dernier point est TOUJOURS relié au premier (boucle
-- fermée implicite — pas besoin de dupliquer le point de départ en fin de
-- liste).
local function PointInPolygon(points, px, py)
    local inside = false
    local n = #points
    local j = n
    for i = 1, n do
        local xi, yi = points[i].x, points[i].y
        local xj, yj = points[j].x, points[j].y
        if ((yi > py) ~= (yj > py)) and
           (px < (xj - xi) * (py - yi) / (yj - yi) + xi) then
            inside = not inside
        end
        j = i
    end
    return inside
end

local function MinDistToPolygonEdges(points, px, py)
    local n = #points
    local minDist = math.huge
    local j = n
    for i = 1, n do
        local d = DistToSegment(px, py, points[j].x, points[j].y, points[i].x, points[i].y)
        if d < minDist then minDist = d end
        j = i
    end
    return minDist
end

-- Renvoie 1 (côté "avant"/dedans), -1 (côté "arrière"/dehors), ou nil si on
-- est hors de portée (hors bande pour une ligne, ou près du contour pour
-- une région).
-- La tranche d'altitude d'un INTÉRIEUR. Une zone ordinaire n'en a pas : sa
-- hauteur est infinie, exprès — survoler une région, c'est encore y être.
-- Un bâtiment, lui, se referme : `bas` et `haut` comptent en yards depuis le
-- `z` relevé en le posant.
--
-- Altitude introuvable (carte d'instance sans `.gps`) : on ne fait pas valoir
-- la tranche. Un intérieur qu'on ne sait pas situer en hauteur se comporte
-- comme une zone ordinaire, ce qui est bavard mais jamais bloquant ; l'
-- inverse enfermerait le joueur dehors sans rien dire.
local function DansLaTranche(sub, pz)
    if not sub.bas and not sub.haut then return true end
    if not pz or not sub.z then return true end
    local dz = pz - sub.z
    if sub.bas and dz < -sub.bas then return false end
    if sub.haut and dz > sub.haut then return false end
    return true
end
ZG.DansLaTranche = DansLaTranche

-- Rend aussi la DISTANCE au contour, en yards : c'est elle qui décide de la
-- découverte (voir ZG:RayonDeVue), et elle est déjà calculée ici — la compter
-- une seconde fois dans le tick doublerait le travail sur 2000 sommets.
local function ClassifySide(sub, px, py, pz)
    if sub.shape == "polygon" then
        if not sub.regionReady or not sub.points or #sub.points < 3 then return nil end
        -- Hors de la tranche : dehors, franchement. Pas de zone morte en
        -- hauteur — un plancher se franchit net, contrairement à un contour
        -- qu'on longe.
        if not DansLaTranche(sub, pz) then return -1 end
        local ecart = MinDistToPolygonEdges(sub.points, px, py)
        if ecart < WIDTH_MARGIN then return nil, ecart end
        return (PointInPolygon(sub.points, px, py) and 1 or -1), ecart
    end

    local along, across = Project(sub, px, py)
    local halfWidth = (sub.width or DEFAULT_WIDTH) / 2 + WIDTH_MARGIN
    if math.abs(across) > halfWidth then return nil end
    return (along >= 0) and 1 or -1
end

-- ── Jusqu'où l'on découvre ────────────────────────────────────────────────
-- On ne voit sur la carte que ce qu'on a approché en jeu. Passer BROUILLARD à
-- false rend toute la carte visible, comme avant la version 1.8.0.
ZG.BROUILLARD = true
ZG.RAYON_DE_VUE = 60 -- yards
function ZG:RayonDeVue() return ZG.RAYON_DE_VUE end

-- ── Brouillard persistant, indépendant du cadrage et des régions ──────────
-- Une ligne par yard du monde, avec une union triée d'intervalles X visibles.
-- La résolution concerne le masque uniquement, pas les couleurs de la carte.
-- Aucun journal de pas n'est ajouté : revisiter ne grossit pas la sauvegarde.
local MAILLE = 50 -- lecture de l'ancien format uniquement
ZG.MAILLE = MAILLE
local function Brouillard(mapID, pourEcrire)
    if not mapID then return nil end
    local p = pourEcrire and SavoirPourEcrire() or Savoir()
    if not p then return nil end
    if pourEcrire then
        p.brouillard=p.brouillard or {}
        p.brouillard[mapID]=p.brouillard[mapID] or {}
    end
    return p.brouillard and p.brouillard[mapID]
end

local function Union(row,lo,hi)
    if hi<=lo then return false end
    -- Recherche binaire du premier intervalle qui touche l'ajout.
    local left,right=1,#row/2
    while left<=right do
        local m=math.floor((left+right)/2)
        if row[2*m]<lo then left=m+1 else right=m-1 end
    end
    local i=left*2-1
    if row[i] and row[i]<=lo and row[i+1]>=hi then return false end
    local j=i
    while row[j] and row[j]<=hi do
        lo=math.min(lo,row[j]);hi=math.max(hi,row[j+1]);j=j+2
    end
    local removed=j-i
    if removed==0 then
        table.insert(row,i,hi);table.insert(row,i,lo)
    else
        row[i],row[i+1]=lo,hi
        for k=i+2,#row-removed+2 do row[k]=row[k+removed-2] end
        for k=#row,#row-removed+3,-1 do row[k]=nil end
    end
    row.revision=(row.revision or 0)+1
    return true
end
local function RevealRow(state,y,lo,hi)
    local row=state.rows[y]
    if not row then row={};state.rows[y]=row end
    if not Union(row,lo,hi) then return false end
    state.revision=state.revision+1
    ZG.revisionBrouillard=(ZG.revisionBrouillard or 0)+1
    return true
end
local function Disk(state,x,y,r,yieldRow)
    local changed=false
    for line=math.floor(y-r),math.floor(y+r) do
        local dy=line+.5-y
        if math.abs(dy)<r then
            local half=math.sqrt(r*r-dy*dy)
            if RevealRow(state,line,x-half,x+half) then changed=true end
        end
        if yieldRow then yieldRow() end
    end
    return changed
end

-- Conversion une seule fois ; les sources restent intactes pour compatibilité.
-- Le curseur de migration est sauvegardé, une conversion interrompue se reprend.
local migrations={}
local scheduled=setmetatable({}, {__mode="k"})
local function Prepare(grille)
    if not grille then return nil end
    local state=grille.surface
    if not state then
        state={version=2,rows={},revision=0,circleIndex=0}
        grille.surface=state
    end
    if state.ready or scheduled[state] then return state end
    local hasLegacy=false
    for key in pairs(grille) do if type(key)=="number" then hasLegacy=true;break end end
    if not hasLegacy and (state.circleIndex or 0)>=#(grille.cercles or {}) then state.ready=true;return state end
    scheduled[state]=true
    migrations[#migrations+1]=coroutine.create(function()
        for i=(state.circleIndex or 0)+1,#(grille.cercles or {}) do
            local c=grille.cercles[i]
            Disk(state,c.x,c.y,c.r,coroutine.yield)
            state.circleIndex=i
        end
        if not state.legacyDone then
            for key in pairs(grille) do
                if type(key)=="number" then
                    local x=(math.floor(key/4096)-2048)*MAILLE
                    local y=(key%4096-2048)*MAILLE
                    for line=y,y+MAILLE-1 do RevealRow(state,line,x,x+MAILLE);coroutine.yield() end
                end
            end
            state.legacyDone=true
        end
        state.ready=true;scheduled[state]=nil
        ZG.revisionBrouillard=(ZG.revisionBrouillard or 0)+1
    end)
    return state
end
-- Un lieu dont on connaît le nom se voit sur la carte (7 décembre 2026) :
-- le MJ qui l'apprend à un joueur lui montre où il est, sans qu'il ait à y
-- marcher. Son étendue s'ouvre dans le brouillard, ligne par ligne, comme
-- un pas ouvre un disque. Ouvert une fois, il le reste, comme ce qu'on a
-- parcouru ; une étendue redessinée par l'auteur s'ouvre à nouveau.
local function Polygone(state, pts)
    local bas, haut = math.huge, -math.huge
    for _, p in ipairs(pts) do bas = math.min(bas, p.y); haut = math.max(haut, p.y) end
    local n = #pts
    for ligne = math.floor(bas), math.floor(haut) do
        local yc, xs = ligne + .5, {}
        for i = 1, n do
            local a, b = pts[i], pts[i % n + 1]
            if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc) then
                xs[#xs + 1] = a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x)
            end
        end
        table.sort(xs)
        for i = 1, #xs - 1, 2 do RevealRow(state, ligne, xs[i], xs[i + 1]) end
    end
end

local function Empreinte(sub)
    local p1 = sub.points[1]
    return string.format("%d:%.1f:%.1f", #sub.points, p1.x, p1.y)
end

local dejaDevoile = {}   -- [mapID] = révision du savoir déjà appliquée
local function DevoilerLieuxConnus(mapID, state)
    if not state or ZG:VoitTout() then return end
    local revision = ZG.revisionSavoir or 0
    if dejaDevoile[mapID] == revision then return end
    dejaDevoile[mapID] = revision
    local p = SavoirPourEcrire()
    p.lieuxDevoiles = p.lieuxDevoiles or {}
    for _, zone in pairs(EnsureDB().zones) do
        for _, place in pairs(zone.places or {}) do
            if not place.pourRegion and ZG:KnowsPlaceName(place) then
                for _, entry in ipairs(ZG:GetPlaceAreas(place.id)) do
                    local sub = entry.sub
                    if sub.mapID == mapID and sub.regionReady and sub.points and #sub.points >= 3 then
                        local empreinte = Empreinte(sub)
                        if p.lieuxDevoiles[sub.id] ~= empreinte then
                            Polygone(state, sub.points)
                            p.lieuxDevoiles[sub.id] = empreinte
                        end
                    end
                end
            end
        end
    end
end

-- /oche clean : la carte repart vraiment vide. Les lieux qu'on connaît
-- encore (la fiche d'un MJ) sont notés « déjà ouverts » SANS les ouvrir :
-- ils restent dans le brouillard, et seul ce qu'un MJ apprendra ENSUITE
-- s'ouvrira de nouveau (8 décembre 2026).
function ZG:TenirLieuxConnusCaches()
    local p = SavoirPourEcrire()
    p.lieuxDevoiles = {}
    for _, zone in pairs(EnsureDB().zones) do
        for _, place in pairs(zone.places or {}) do
            if not place.pourRegion and ZG:KnowsPlaceName(place) then
                for _, entry in ipairs(ZG:GetPlaceAreas(place.id)) do
                    local sub = entry.sub
                    if sub.points and #sub.points >= 3 then p.lieuxDevoiles[sub.id] = Empreinte(sub) end
                end
            end
        end
    end
    for k in pairs(dejaDevoile) do dejaDevoile[k] = nil end
end

-- À appeler quand ce que le joueur sait change : la carte réouvre alors
-- les lieux connus (voir DevoilerLieuxConnus).
function ZG:SavoirChange()
    ZG.revisionSavoir = (ZG.revisionSavoir or 0) + 1
end

function ZG:PreparerBrouillard(mapID)
    local state = Prepare(Brouillard(mapID,true))
    DevoilerLieuxConnus(mapID, state)
    return state
end
-- Travail limité en lignes ET en temps, indépendant du nombre de pas sauvegardés.
function ZG:AvancerMigrationBrouillard(limite)
    local debut=debugprofilestop and debugprofilestop()
    local n=0
    while #migrations>0 and n<(limite or 2048) do
        local job=migrations[1]
        local ok,err=coroutine.resume(job)
        if not ok then error(err) end
        n=n+1
        if coroutine.status(job)=="dead" then table.remove(migrations,1) end
        if debut and debugprofilestop()-debut>=1.5 then break end
    end
    return n
end
local fogWorker=CreateFrame("Frame")
fogWorker:SetScript("OnUpdate",function() if #migrations>0 then ZG:AvancerMigrationBrouillard() end end)

function ZG:EstVu(mapID,x,y)
    if ZG:VoitTout() then return true end
    local grille=Brouillard(mapID,false)
    local state=grille and grille.surface
    local row=state and state.rows[math.floor(y)]
    for i=1,#(row or {}),2 do if x>=row[i] and x<=row[i+1] then return true end end
    -- Pendant la migration, les appels ponctuels conservent l'ancien savoir.
    if grille and (not state or not state.ready) then
        for _,c in ipairs(grille.cercles or {}) do if (x-c.x)^2+(y-c.y)^2<=c.r^2 then return true end end
        local key=(math.floor(x/MAILLE)+2048)*4096+math.floor(y/MAILLE)+2048
        return grille[key]~=nil
    end
    return false
end
local lastPose=setmetatable({}, {__mode="k"})
function ZG:MarquerVu(mapID,x,y,rayon)
    if ZG:VoitTout() then return false end
    rayon=math.max(0,tonumber(rayon) or 0)
    local state=self:PreparerBrouillard(mapID)
    if not state or rayon==0 then return false end
    local last=lastPose[state]
    if last and last.r==rayon and (x-last.x)^2+(y-last.y)^2<1 then return false end
    lastPose[state]={x=x,y=y,r=rayon}
    return Disk(state,x,y,rayon)
end

-- Tout oublier d'une carte : le MJ rend un joueur à son ignorance.
function ZG:OublierBrouillard(mapID)
    self.revisionBrouillard=(self.revisionBrouillard or 0)+1
    local p = SavoirPourEcrire()
    if not p.brouillard then return end
    if mapID then p.brouillard[mapID] = nil else p.brouillard = {} end
    p.lieuxDevoiles = nil; ZG:SavoirChange()
end

-- Oublier TOUT : le brouillard et les noms appris. Sert à éprouver la
-- découverte sans refaire un personnage — et à rendre sa page blanche à qui
-- recommence. Rend le nombre de cases effacées, pour le dire.
function ZG:OublierDecouvertes()
    self.revisionBrouillard=(self.revisionBrouillard or 0)+1
    local p = SavoirPourEcrire()
    local cases = 0
    for _, grille in pairs(p.brouillard or {}) do
        for _ in pairs(grille) do cases = cases + 1 end
    end
    p.brouillard = {}
    p.lieuxDevoiles = nil; ZG:SavoirChange()
    p.learnedZones, p.learnedSubZones, p.learnedCountries = {}, {}, {}
    p.playerKnowledge=nil
    p.receivedKnowledge=nil
    -- Ce qui avait été appris AVANT le découpage par personnage vit sous « _ »
    -- et vaut pour tous : l'oublier aussi, sinon la carte garderait des noms
    -- que plus rien n'explique.
    local c = ZoneGateCharDB
    local partage = type(c) == "table" and type(c.parPerso) == "table" and c.parPerso["_"]
    if type(partage) == "table" then
        partage.learnedZones, partage.learnedSubZones = {}, {}
        partage.learnedCountries, partage.brouillard = {}, {}
    end
    wipe(ZG.state)
    return cases
end

-- Exposé pour le radar d'édition (UI_Radar.lua) : où se trouve le joueur par
-- rapport à une sous-zone donnée, sans toucher à ZG.state / au ticker.
-- Renvoie inBand (bool), direction ("forward"/"backward"), ou nil si le
-- joueur n'est pas dans la même zone/instance.
function ZG:GetCheckpointStatus(sub)
    local px, py, _, instanceID, pz = ZG:GetPlayerPose()
    if not px or sub.mapID ~= instanceID then return nil end

    local side = ClassifySide(sub, px, py, pz)
    if side == nil then return false, nil end
    return true, (side == 1) and "forward" or "backward"
end

-- /crossings debug : ce que la détection voit à la position du joueur.
function ZG:DebugPosition()
    local px, py, _, instanceID = ZG:GetPlayerPose()
    if not px then Host.Info("Crossings : position indisponible."); return end
    Host.Info(string.format("Crossings : x %.1f, y %.1f, instance %s", px, py, tostring(instanceID)))
    local function name(placeId)
        local place = ZG:FindPlace(placeId)
        return place and place.name or "aucun"
    end
    local count = 0
    for _, zone in pairs(EnsureDB().zones) do
        for id, sub in pairs(zone.subZones) do
            if sub.mapID == instanceID then
                count = count + 1
                local side = ClassifySide(sub, px, py)
                Host.Info(string.format("  %s (%s, %s%s) : %s · mémorisé %s · entrée %s · sortie %s",
                    sub.name or id, sub.shape == "polygon" and "périmètre" or "passage droit",
                    sub.enabled and "actif" or "inactif",
                    sub.shape == "polygon" and (sub.regionReady and ", validé" or ", NON validé") or "",
                    side == 1 and "dedans" or side == -1 and "dehors" or "au bord",
                    tostring(ZG.state[id]), name(sub.enterPlace), name(sub.leavePlace)))
            end
        end
    end
    if count == 0 then Host.Info("  Aucun passage dans cette instance.") end
    local here = {}
    for placeId in pairs(ZG.here) do here[#here + 1] = name(placeId) end
    Host.Info("  Lieux actuels : " .. (#here > 0 and table.concat(here, ", ") or "aucun"))
end

-- ── Lieux où se trouve le joueur + sort Arcanum lié au lieu ──────────────
-- ZG.here[placeId] = id du passage qui y a mené. Un franchissement quitte le
-- lieu de départ et entre dans celui d'arrivée ; un périmètre fermé place
-- aussi le joueur dans son lieu s'il s'y trouve déjà (connexion, /reload).
-- Un passage désactivé, supprimé ou d'une autre instance libère ses lieux.
--
-- Tant que le joueur est DANS un lieu, son sort d'entrée est actif ; en le
-- quittant, le sort de sortie le défait. Arcanum n'a pas d'annulation
-- générique (ARC:STOP coupe aussi les reverts sans les jouer), d'où un sort
-- de sortie explicite. Indépendant de la bannière et de l'action.
-- ZG.arc[placeId] = { place, active (voulu), applied (lancé), name }.

ZG.here = ZG.here or {}
ZG.arc = ZG.arc or {}

local function Trim(s) return (tostring(s or ""):match("^%s*(.-)%s*$")) or "" end

local function HasArc(place)
    return place ~= nil and Trim(place.arcEnterSpell) ~= ""
end

-- Sort introuvable ou coffre de phase encore en chargement : nil (pas de
-- message, SyncArc réessaie au tick suivant).
local function FindArcSpell(commID, vault)
    commID = Trim(commID)
    if commID == "" or type(ARC) ~= "table" or type(ARC.XAPI) ~= "table" or type(ARC.XAPI.GetArcSpell) ~= "function" then return nil end
    local ok, spell = pcall(ARC.XAPI.GetArcSpell, ARC.XAPI, commID, vault ~= "personal")
    if ok and spell then return spell end
end

function ZG:FindArcSpell(commID, vault) return FindArcSpell(commID, vault) end

local function CastArc(commID, vault)
    if not FindArcSpell(commID, vault) then return false end
    commID = Trim(commID)
    local ok, res
    if vault == "personal" then
        ok, res = pcall(ARC.CAST, ARC, commID)
    else
        ok, res = pcall(ARC.PHASE.CAST, ARC.PHASE, commID, true)
    end
    return ok and res ~= false
end

-- Test depuis l'éditeur (bouton "Tester") — même chemin que le jeu.
function ZG:CastArcSpell(commID, vault) return CastArc(commID, vault) end

local function NotifyArc()
    if ZG.RefreshArcWidget then ZG:RefreshArcWidget() end
end

local function ApplyArc(entry)
    local place = entry.place
    local spell = FindArcSpell(place.arcEnterSpell, place.arcVault)
    if not spell then return end
    entry.found = true   -- une seule tentative : un refus (conditions, recharge) n'est pas réessayé
    entry.name = Trim(spell.fullName) ~= "" and spell.fullName or Trim(place.arcEnterSpell)
    entry.applied = CastArc(place.arcEnterSpell, place.arcVault)
end

-- Défait l'effet : interrompt le sort d'entrée encore en cours (boucles,
-- délais) puis lance le sort de sortie. Sans sort de sortie, rien n'est
-- interrompu : l'effet suit sa propre durée / ses reverts.
local function RemoveArc(entry)
    local place = entry.place
    if not entry.applied or Trim(place.arcExitSpell) == "" then return end
    if type(ARC) == "table" and type(ARC.STOP) == "function" then
        pcall(ARC.STOP, ARC, Trim(place.arcEnterSpell))
    end
    CastArc(place.arcExitSpell, place.arcVault)
end

function ZG:ArcEnter(place)
    if ZG.arc[place.id] or not HasArc(place) then return end
    local entry = { place = place, active = true, applied = false, name = Trim(place.arcEnterSpell) }
    ZG.arc[place.id] = entry
    ApplyArc(entry)
    NotifyArc()
end

function ZG:ArcLeave(placeId)
    local entry = ZG.arc[placeId]
    if not entry then return end
    ZG.arc[placeId] = nil
    if entry.active then RemoveArc(entry) end
    NotifyArc()
end

function ZG:ArcLeaveAll()
    for id in pairs(ZG.arc) do ZG:ArcLeave(id) end
end

-- Choix du joueur sur place (voir UI_Arcanum.lua) : retirer l'effet, ou le
-- remettre. "Remettre" relance aussi un effet retiré par d'autres moyens.
function ZG:ArcSetActive(placeId, active)
    local entry = ZG.arc[placeId]
    if not entry or entry.place.arcToggle == false then return end
    if active then
        entry.active = true
        ApplyArc(entry)
    elseif entry.active then
        RemoveArc(entry)
        entry.active, entry.applied, entry.found = false, false, false
    end
    NotifyArc()
end

function ZG:GetArcEffects()
    local list = {}
    for id, entry in pairs(ZG.arc) do
        list[#list + 1] = {
            id = id, name = entry.name, active = entry.active, applied = entry.applied,
            canToggle = entry.place.arcToggle ~= false,
            canRemove = Trim(entry.place.arcExitSpell) ~= "",
        }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

-- Aligne les effets Arcanum sur ZG.here.
local function SyncArc()
    for placeId in pairs(ZG.here) do
        local place = ZG:FindPlace(placeId)
        local entry = ZG.arc[placeId]
        if place and HasArc(place) then
            if not entry then
                ZG:ArcEnter(place)
            else
                entry.place = place   -- la synchro remplace la table du lieu
                -- Sort encore introuvable à l'entrée (coffre de phase en
                -- chargement, ID en cours de saisie) : on réessaie tant que voulu.
                if entry.active and not entry.found then
                    ApplyArc(entry)
                    if entry.applied then NotifyArc() end
                end
            end
        end
    end
    for id in pairs(ZG.arc) do
        if not ZG.here[id] or not HasArc(ZG:FindPlace(id)) then ZG:ArcLeave(id) end
    end
end

-- Lieux où se trouve le joueur, pour l'éditeur.
function ZG:IsInPlace(placeId)
    return ZG.here[placeId] ~= nil
end

local function IsClosed(sub)
    return sub.shape == "polygon" and sub.regionReady and sub.points and #sub.points >= 3
end

local function AirePolygone(points)
    local a = 0
    for i = 1, #points do
        local p, q = points[i], points[i % #points + 1]
        a = a + p.x * q.y - q.x * p.y
    end
    return math.abs(a / 2)
end

-- Le lieu de la plus PETITE zone fermée qui contient ce point, et la zone
-- elle-même. Une zone dessinée DANS une autre — un sanctuaire au milieu
-- d'une forêt — rend le sanctuaire, pas la forêt : c'est la plus petite qui
-- dit où l'on est.
--
-- C'est ce qui permet d'imbriquer sans rien déclarer. Deux zones qui se
-- touchent par le côté se passent la main toutes seules (deux franchissements
-- dans la même seconde, voir ZG:Tick) ; deux zones emboîtées, non — on sort
-- de la petite sans entrer nulle part. Cette fonction comble ce trou.
-- ── Dedans, le dehors ne compte plus ────────────────────────────────────
-- Le bâtiment où se tient un point, ou nil. Un intérieur est bâti où l'on
-- veut sur la carte du monde — SOUS sa région, le plus souvent, pour les
-- images par seconde — et ses cloisons croisent alors des frontières de plein
-- air qui n'ont rien à voir avec lui : on traversait des lieux de la forêt en
-- marchant dans une cave (3 novembre 2026).
--
-- Dès qu'on est dans un bâtiment, les zones du dehors et le contour de la
-- région sont donc ignorés, ici comme dans ZG:Tick.
function ZG:BatimentContenant(px, py, mapID, pz)
    local trouve, aireMin
    for _, zone in pairs(EnsureDB().zones) do
        for _, sub in pairs(zone.subZones) do
            if sub.enabled and sub.mapID == mapID and sub.enterPlace
                and IsClosed(sub) and ZG.DansLaTranche(sub, pz)
                and PointInPolygon(sub.points, px, py) then
                local batiment = ZG:BatimentDe(zone.places[sub.enterPlace])
                if batiment then
                    local aire = AirePolygone(sub.points)
                    if not aireMin or aire < aireMin then trouve, aireMin = batiment, aire end
                end
            end
        end
    end
    return trouve
end

function ZG:LieuContenant(px, py, mapID, exclure, pz)
    local batiment = ZG:BatimentContenant(px, py, mapID, pz)
    local lieu, laZone, aireMin
    for _, zone in pairs(EnsureDB().zones) do
        for id, sub in pairs(zone.subZones) do
            if id ~= exclure and sub.enabled and sub.mapID == mapID and sub.enterPlace
                and IsClosed(sub) and ZG.DansLaTranche(sub, pz)
                and PointInPolygon(sub.points, px, py) then
                -- Dans un bâtiment, seules ses pièces répondent.
                local sien = batiment == nil
                if batiment then
                    local bat = ZG:BatimentDe(zone.places[sub.enterPlace])
                    sien = bat ~= nil and bat.id == batiment.id
                end
                if sien then
                    local aire = AirePolygone(sub.points)
                    if not aireMin or aire < aireMin then lieu, laZone, aireMin = sub.enterPlace, id, aire end
                end
            end
        end
    end
    return lieu, laZone
end

-- ── Auras imposées ────────────────────────────────────────────────────────
-- Tant que le joueur est dans un passage, ses auras sont posées et reposées
-- si elles disparaissent (retirées à la main, mort, connexion). Dehors,
-- celles que Crossings a posées sont retirées. La liste de ce qui a été
-- posé est gardée par personnage : une déconnexion dans la zone puis une
-- reconnexion ailleurs retire bien les auras restées sur le personnage.
local AURA_RETRY = 4       -- secondes entre deux tentatives pour la même aura
local AURA_DELAY = 3       -- attente après un chargement avant la première commande
local auraSent = {}        -- [spellID] = GetTime() du dernier envoi
local auraReadyAt = 0

local function ForcedAuras()
    ZoneGateCharDB = ZoneGateCharDB or {}
    ZoneGateCharDB.forcedAuras = ZoneGateCharDB.forcedAuras or {}
    return ZoneGateCharDB.forcedAuras
end

local function HasPlayerAura(spellID)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(spellID) ~= nil
    end
    for i = 1, 255 do
        local name, _, _, _, _, _, _, _, _, id = UnitAura("player", i, "HELPFUL")
        if not name then break end
        if id == spellID then return true end
    end
    for i = 1, 255 do
        local name, _, _, _, _, _, _, _, _, id = UnitAura("player", i, "HARMFUL")
        if not name then break end
        if id == spellID then return true end
    end
    return false
end

-- `auraMode` : un ID nu devient .aura (apply) ou .unaura (remove).
function ZG.ServerCommand(command, auraMode)
    if OS2 and OS2.ModuleRules and OS2.ModuleRules.ExecuteServerCommand then
        return OS2.ModuleRules.ExecuteServerCommand(command, auraMode)
    end
    return pcall(SendChatMessage, command, "GUILD")
end

local function SendAuraCommand(command)
    return ZG.ServerCommand(command)
end

-- Dedans : périmètre fermé dont le dernier côté stable est l'intérieur, ou
-- passage droit franchi vers son lieu d'entrée.
local function IsInsidePassage(sub)
    if IsClosed(sub) then return ZG.state[sub.id] == 1 end
    return sub.enterPlace ~= nil and ZG.here[sub.enterPlace] == sub.id
end

function ZG:IsInsidePassage(id)
    local sub = ZG:FindSubZone(id)
    return sub ~= nil and IsInsidePassage(sub)
end

-- Interrupteur général, par personnage (/oche auras, ou bouton du panneau) :
-- coupé, plus rien n'est imposé et les auras déjà posées sont retirées.
-- Pratique pour cartographier une région assombrie par une aura.
function ZG:AurasEnabled()
    return not (ZoneGateCharDB and ZoneGateCharDB.aurasOff)
end

function ZG:SetAurasEnabled(enabled)
    ZoneGateCharDB = ZoneGateCharDB or {}
    ZoneGateCharDB.aurasOff = not enabled or nil
    wipe(auraSent)
    Host.Info(enabled and "Crossings : auras des passages |cff66e673activées|r." or "Crossings : auras des passages |cffe6c94ddésactivées|r.")
    if ZoneGatePanel and ZoneGatePanel.RefreshAuraToggle then ZoneGatePanel:RefreshAuraToggle() end
end

function ZG:HoldAuras()
    auraReadyAt = GetTime() + AURA_DELAY
    wipe(auraSent)
end

-- L'aura que pose l'action d'arrivée d'un lieu (sa commande est un simple ID).
local function PlaceAura(place)
    local id = place and place.actionEnterEnabled and tostring(place.actionCommand or ""):match("^%s*(%d+)%s*$")
    return id and tonumber(id) or nil
end

local function SyncAuras(instanceID)
    if GetTime() < auraReadyAt then return end
    local wanted = {}
    for _, zone in pairs(ZG:AurasEnabled() and EnsureDB().zones or {}) do
        for _, sub in pairs(zone.subZones) do
            if sub.enabled and sub.auras and #sub.auras > 0 and sub.mapID == instanceID and IsInsidePassage(sub) then
                for _, aura in ipairs(sub.auras) do wanted[aura.id] = true end
            end
        end
    end
    local forced, now = ForcedAuras(), GetTime()
    -- Lieux où l'on se tient : leur aura est gardée. Si l'action de départ est
    -- décochée, elle reste au joueur quand il s'en va (rien à retirer).
    for placeId in pairs(ZG:AurasEnabled() and ZG.here or {}) do
        local place = ZG:FindPlace(placeId)
        local id = PlaceAura(place)
        if id and place.actionLeaveEnabled then
            wanted[id] = true
        elseif id and not wanted[id] and not HasPlayerAura(id) and now - (auraSent[id] or 0) >= AURA_RETRY then
            auraSent[id] = now
            SendAuraCommand(".aura " .. id .. " self")
        end
    end
    for spellID in pairs(wanted) do
        if not HasPlayerAura(spellID) and now - (auraSent[spellID] or 0) >= AURA_RETRY then
            auraSent[spellID] = now
            SendAuraCommand(".aura " .. spellID .. " self")
        end
        forced[spellID] = true
    end
    for spellID in pairs(forced) do
        if not wanted[spellID] then
            forced[spellID] = nil
            auraSent[spellID] = nil
            if HasPlayerAura(spellID) then SendAuraCommand(".unaura " .. spellID .. " self") end
        end
    end
end

-- Module coupé : plus rien n'est imposé.
function ZG:ReleaseAuras()
    local forced = ForcedAuras()
    for spellID in pairs(forced) do
        if HasPlayerAura(spellID) then SendAuraCommand(".unaura " .. spellID .. " self") end
        forced[spellID] = nil
    end
    wipe(auraSent)
end

function ZG:Tick()
    local px, py, _, instanceID, pz = ZG:GetPlayerPose()
    if not px then return end
    local rayon = ZG:RayonDeVue()
    -- La découverte dépend uniquement de la position et de la portée visuelle.
    ZG:MarquerVu(instanceID, px, py, rayon)

    -- Dans un bâtiment, le dehors ne compte plus : son intérieur est bâti
    -- ailleurs sur la carte du monde, et ses cloisons croisent des frontières
    -- de plein air qui n'ont rien à voir avec lui. On GÈLE ces zones-là
    -- plutôt que de les oublier : en ressortant on retrouve l'état qu'on
    -- avait en entrant, sans bannière en double.
    local batimentIci = ZG:BatimentContenant(px, py, instanceID, pz)

    local live, crossings = {}, {}
    for _, zone in pairs(EnsureDB().zones) do
        for id, sub in pairs(zone.subZones) do
            -- Gelée : vivante, mais on ne la regarde pas tant qu'on est
            -- ailleurs qu'elle — dans un bâtiment pour le dehors, dehors pour
            -- les cloisons d'un bâtiment.
            local sienne = true
            if batimentIci then
                local bat = sub.enterPlace and ZG:BatimentDe(zone.places[sub.enterPlace])
                sienne = bat ~= nil and bat.id == batimentIci.id
            end
            if sub.enabled and sub.mapID == instanceID and not sienne then
                live[id] = true
            elseif sub.enabled and sub.mapID == instanceID then
                live[id] = true
                local side, ecart = ClassifySide(sub, px, py, pz)
                -- Voir ou traverser un lieu dévoile son terrain, pas son nom.
                if side then
                    local prev = ZG.state[id]
                    if prev and prev ~= side then
                        -- Vers le côté vert / l'intérieur : on quitte le lieu de
                        -- sortie pour celui d'entrée ; l'inverse en revenant.
                        -- (pas de "a and b or c" : un lieu de sortie vide est un cas normal)
                        -- Périmètre : en sortir ne mène nulle part par lui-même ; le
                        -- lieu d'arrivée vient du périmètre voisin (frontière commune).
                        local from, to = sub.enterPlace, sub.shape ~= "polygon" and sub.leavePlace or nil
                        if prev < 0 and side > 0 then from, to = to, from end
                        if from and from ~= to then ZG.here[from] = nil end
                        if to then ZG.here[to] = id end
                        crossings[#crossings + 1] = { sub = sub, from = from, to = to }
                    elseif not prev and IsClosed(sub) and sub.enterPlace then
                        -- Se découvrir dedans (périmètre tout juste validé, survol) affiche
                        -- la bannière ; juste après un chargement ou une connexion, non.
                        if side > 0 then
                            local fresh = ZG.here[sub.enterPlace] == nil
                            ZG.here[sub.enterPlace] = id
                            if fresh and GetTime() > (ZG.quietUntil or 0) then
                                crossings[#crossings + 1] = { sub = sub, to = sub.enterPlace }
                            end
                        elseif ZG.here[sub.enterPlace] == id then
                            ZG.here[sub.enterPlace] = nil
                        end
                    end
                    ZG.state[id] = side
                elseif not IsClosed(sub) then
                    -- Keep the last stable side through the boundary deadband.
                    -- Otherwise slow crossings lose their origin before reaching
                    -- the opposite side and never trigger their effects.
                    ZG.state[id] = nil
                end
            else
                ZG.state[id] = nil
            end
        end
    end

    -- Frontière commune : sortir de A « vers rien » et entrer dans B « depuis
    -- rien » au même instant, c'est un seul passage direct A → B.
    local exits, entries = {}, {}
    for _, c in ipairs(crossings) do
        if c.from and not c.to then exits[#exits + 1] = c
        elseif c.to and not c.from then entries[#entries + 1] = c end
    end
    for i = 1, math.min(#exits, #entries) do
        local exit, entry = exits[i], entries[i]
        exit.merged, entry.merged = true, true
        ZG:TriggerCrossing(entry.sub, exit.from, entry.to)
    end
    -- Zone emboîtée : sortir de la petite ne mène pas « nulle part », mais
    -- dans celle qui l'entoure. On le cherche APRÈS la fusion, sinon deux
    -- zones voisines ne se reconnaîtraient plus comme un passage direct.
    for _, c in ipairs(crossings) do
        if not c.merged then
            if c.from and not c.to then
                local lieu, laZone = ZG:LieuContenant(px, py, instanceID, c.sub.id, pz)
                if lieu then
                    c.to, c.retour = lieu, true
                    ZG.here[lieu] = laZone
                end
            end
            ZG:TriggerCrossing(c.sub, c.from, c.to, c.retour)
        end
    end

    for placeId, source in pairs(ZG.here) do
        if not live[source] then ZG.here[placeId] = nil end
    end
    SyncArc()
    SyncAuras(instanceID)
end

-- Action d'un lieu au passage : un message local (texte imprimé dans VOTRE
-- chat) et/ou une commande (aura ou brute — gérée via
-- ZG.ServerCommand : ça n'exécute pas de code, juste un message envoyé au
-- serveur qui décide seul quoi en faire). Inconditionnel pour TOUT joueur
-- qui passe, y compris dans un lieu créé par quelqu'un d'autre — volontaire,
-- pour qu'un MJ puisse forcer un message/une aura à un joueur sans que
-- celui-ci ait à autoriser quoi que ce soit.
-- mode = "enter" (arrivée dans le lieu) | "leave" (départ du lieu).
function ZG:RunPlaceAction(place, mode)
    local enabled = (mode == "enter" and place.actionEnterEnabled) or (mode == "leave" and place.actionLeaveEnabled)
    if not enabled then return end

    if place.actionMessage and place.actionMessage ~= "" then
        Host.Info(place.actionMessage)
    end

    if place.actionCommand and place.actionCommand ~= "" then
        -- Un ID numérique = raccourci "aura" : appliquée en arrivant, retirée
        -- en partant (ExecuteServerCommand préfixe .aura/.unaura tout seul si
        -- la commande n'est qu'un nombre).
        local id = PlaceAura(place)
        if id and mode == "enter" then
            if not ZG:AurasEnabled() then return end
            auraSent[id] = GetTime() -- la garde (SyncAuras) ne la redemande pas aussitôt
        end
        ZG.ServerCommand(place.actionCommand, (mode == "enter") and "apply" or "remove")
    end
end

-- Son de passage : value est soit un ID SoundKit Blizzard (nombre), soit un
-- chemin de fichier ("Sound\..." natif ou un .ogg/.mp3 déposé par vous dans
-- le dossier de l'addon) — testé dans cet ordre, silencieux si vide ou si
-- rien ne joue. Toujours protégé (pcall) : un chemin invalide ne doit jamais
-- casser le passage.
local function ResolveSoundValue(value)
    value = (value or ""):match("^%s*(.-)%s*$") or ""
    if value == "" then return end

    local asId = tonumber(value)
    -- Par Host.Son : la case « Couper le son » des parametres les tait aussi.
    if asId and Host.Son(asId, "Master") then return end
    Host.SonFichier(value, "Master")
end

-- direction = "forward" (arrivée : son d'entrée) | "backward" (départ : son de sortie).
function ZG:PlayCrossingSound(theme, direction)
    if not theme then return end
    local value = (direction == "forward") and theme.soundEnter or theme.soundExit
    ResolveSoundValue(value)
end

-- Bannière et son du lieu d'arrivée ; sans lieu d'arrivée, seulement le son
-- de sortie du lieu quitté. Puis les actions : départ, ensuite arrivée.
-- `retour` : on ne fait que retrouver le lieu qui nous entourait déjà (on
-- sort d'une zone dessinée DANS une autre). La bannière s'affiche — c'est
-- tout l'intérêt, on revient dans la grande forêt — mais pas les actions :
-- on n'a jamais quitté ce lieu, son aura est encore posée.
function ZG:TriggerCrossing(sub, fromId, toId, retour)
    local from, fromZone = ZG:FindPlace(fromId)
    local to, toZone = ZG:FindPlace(toId)

    -- Les noms proviennent d'une connaissance reçue, jamais du franchissement.
    if to then
        local theme = ZG:ResolveTheme(to, toZone)
        local title, subtitle = ZG:ResolveBannerText(to, toZone)
        if title and ZG.ShowBanner then
            ZG:ShowBanner(title, subtitle, theme)
        end
        ZG:PlayCrossingSound(theme, "forward")
    elseif from then
        ZG:PlayCrossingSound(ZG:ResolveTheme(from, fromZone), "backward")
    end

    -- Le lieu quitté l'est pour de bon, même si on retombe dans celui qui
    -- l'entourait : son action de départ part, et son aura avec. Seule
    -- l'arrivée est muette — on n'a jamais quitté le grand lieu, son action
    -- d'entrée a déjà tourné et son aura est encore posée. Avec le contour
    -- d'une région, TOUTE sortie de lieu est un retour : couper les deux
    -- aurait laissé les auras de lieu sur le dos du joueur.
    if from and from ~= to then ZG:RunPlaceAction(from, "leave") end
    if retour then return end
    if to and to ~= from then ZG:RunPlaceAction(to, "enter") end
end

-- ── Réseau : diffusion de l'état + rattrapage + octroi ────────────────────
-- Protocole texte, même esprit que Character/Core.lua et
-- Dice/Modules/Network.lua : "TAG|champ|champ|...". Un seul type de message
-- est chunké (l'état complet, potentiellement gros) — voir
-- BroadcastInitiative/HandleInitiativeChunk dans Character/Core.lua.

-- Points d'une région, encodés "x1,y1[,nom][~soudure];x2,y2;..." — pas de
-- Enc() nécessaire (que des chiffres/points/tirets/virgules/points-virgules,
-- jamais de ":"). Le nom est libre, donc il vient en dernier de sa partie et
-- le tilde sépare la soudure : CleanPointName retire les deux séparateurs.
--
-- Une chaîne écrite avant les soudures n'a pas de tilde et se relit telle
-- quelle ; une chaîne qui en porte, relue par un addon plus ancien, verra la
-- soudure finir dans le nom du sommet. C'est laid et sans conséquence : le
-- nom d'un sommet ne sert qu'à le retrouver dans une liste.
local function PackPoints(points)
    if not points or #points == 0 then return "" end
    local parts = {}
    for _, p in ipairs(points) do
        local name = p.name and (p.name:gsub("[;,:|~\n\r]", " ")) or nil
        table.insert(parts, string.format("%.1f,%.1f", p.x, p.y)
            .. (name and name ~= "" and ("," .. name) or "")
            .. (p.weld and ("~" .. p.weld) or ""))
    end
    return table.concat(parts, ";")
end

-- Frontières déclarées : "nom~de~à~sens;…" (noms sans ; ~ : ,).
local function PackBorders(borders)
    local parts = {}
    for _, b in ipairs(borders or {}) do
        parts[#parts + 1] = table.concat({ (b.name:gsub("[;~:,|]", " ")), b.from, b.to, b.forward and 1 or 0 }, "~")
    end
    return table.concat(parts, ";")
end

local function UnpackBorders(str)
    local borders = {}
    for chunk in (str or ""):gmatch("[^;]+") do
        local name, from, to, forward = chunk:match("^(.-)~(%d+)~(%d+)~([01])$")
        if name then borders[#borders + 1] = { name = name, from = tonumber(from), to = tonumber(to), forward = forward == "1" } end
    end
    return borders
end

-- Auras imposées : "id~source;…" (absentes chez un auteur plus ancien).
local function PackAuras(auras)
    local parts = {}
    for _, aura in ipairs(auras or {}) do parts[#parts + 1] = aura.id .. "~" .. (aura.source or "manual") end
    return table.concat(parts, ";")
end

local function UnpackAuras(str)
    local auras = {}
    for id, source in (str or ""):gmatch("(%d+)~(%a+)") do
        auras[#auras + 1] = { id = tonumber(id), source = source }
    end
    return auras
end

local function UnpackPoints(str)
    local points = {}
    if not str or str == "" then return points end
    for chunk in str:gmatch("[^;]+") do
        local corps, weld = chunk:match("^([^~]*)~?(.*)$")
        local x, y, name = (corps or ""):match("^(%-?[%d.]+),(%-?[%d.]+),?(.*)$")
        if x and y then
            table.insert(points, {
                x = tonumber(x), y = tonumber(y),
                name = name ~= "" and name or nil,
                weld = weld ~= "" and weld or nil,
            })
        end
    end
    return points
end

-- La base commune plie les points dans la MÊME forme (voir
-- LesContesMalveillants_MJ/CrossingsBase.lua) : une seule écriture du format,
-- sinon une l'oublie — ce qui est arrivé avec la soudure.
ZG.PackPoints, ZG.UnpackPoints = PackPoints, UnpackPoints

-- L'emplacement d'un bâtiment, encodé "carte,x,y" — mêmes chiffres, même
-- absence de Enc().
local function PackEmplacement(e)
    if not (e and e.x and e.y) then return "" end
    return string.format("%d,%.2f,%.2f", tonumber(e.mapID) or 0, e.x, e.y)
end

local function UnpackEmplacement(str)
    local m, x, y = (str or ""):match("^([%-%d]+),([%-%d.]+),([%-%d.]+)$")
    if not x then return nil end
    return { mapID = tonumber(m), x = tonumber(x), y = tonumber(y) }
end

-- Une couleur, encodée "r,g,b" (ou "r,g,b,a" si withAlpha) — mêmes chiffres
-- que PackPoints, pas de Enc() nécessaire non plus.
local function PackColor(c, withAlpha)
    c = c or {}
    if withAlpha then
        return string.format("%.3f,%.3f,%.3f,%.3f", c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
    end
    return string.format("%.3f,%.3f,%.3f", c[1] or 1, c[2] or 1, c[3] or 1)
end

local function UnpackColor(str, withAlpha)
    local r, g, b, a
    if withAlpha then
        r, g, b, a = (str or ""):match("^([%-%d.]+),([%-%d.]+),([%-%d.]+),([%-%d.]+)$")
    else
        r, g, b = (str or ""):match("^([%-%d.]+),([%-%d.]+),([%-%d.]+)$")
    end
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if not r then return { 1, 1, 1, 1 } end
    return { r, g, b, withAlpha and (tonumber(a) or 1) or nil }
end

-- Sérialise tout ce que CE personnage possède (thèmes, zones + leurs
-- sous-zones, dont il est l'auteur) en un seul bloc, une ligne par
-- enregistrement. Les thèmes d'abord : purement informatif pour l'ordre de
-- lecture (ResolveTheme ne résout qu'au moment du franchissement, donc
-- l'ordre d'arrivée des lignes n'a pas d'incidence réelle).
-- Les joueurs d'une liste grantedTo, triés, séparés par des virgules (un
-- nom de personnage n'en porte jamais).
local function PackNoms(liste)
    local noms = {}
    for nom, oui in pairs(liste or {}) do
        if oui and type(nom) == "string" and nom ~= "" then noms[#noms + 1] = Enc(nom):gsub(",", "") end
    end
    table.sort(noms)
    return table.concat(noms, ",")
end

-- Absent (auteur plus ancien) : pas de liste, nil. Présent, même vide : la
-- liste fait foi.
local function UnpackNoms(champ)
    if champ == nil then return nil end
    local liste = {}
    for nom in champ:gmatch("[^,]+") do liste[nom] = true end
    return liste
end

local function PackState()
    local me = Auteur()
    local db = EnsureDB()
    local lines = {}

    for thid, theme in pairs(db.themes) do
        if theme.creator == me then
            table.insert(lines, table.concat({
                "THEME", Enc(thid), Enc(theme.name), Enc(theme.font), theme.titleSize,
                PackColor(theme.titleColor), PackColor(theme.subColor),
                theme.outline and 1 or 0, theme.uppercase and 1 or 0, theme.letterSpacing and 1 or 0,
                Enc(theme.sepStyle), PackColor(theme.sepColor, true),
                theme.bgEnabled and 1 or 0, PackColor(theme.bgColor, true),
                theme.fadeIn, theme.hold, theme.fadeOut,
                Enc(theme.soundEnter or ""), Enc(theme.soundExit or ""),
                Enc(theme.customFont or ""), theme.midSepEnabled and 1 or 0,
                Enc(theme.frameStyle or "none"), PackColor(theme.frameColor, true),
                Enc(theme.design or "classic"), Enc(theme.motion or "fade"),
                Enc(theme.placement or "top"), theme.bannerWidth or 600,
            }, SEP))
        end
    end

    for uid, u in pairs(db.univers) do
        if u.creator == me then
            local contenu, places = {}, {}
            for id in pairs(u.contenu or {}) do contenu[#contenu + 1] = id end
            for id, p in pairs(u.places or {}) do
                places[#places + 1] = string.format("%s,%.1f,%.1f,%s", id, p.x, p.y, tostring(p.e or 1))
            end
            table.insert(lines, table.concat({ "UNIVERS", Enc(uid), Enc(u.name),
                table.concat(contenu, ","), table.concat(places, ";") }, SEP))
        end
    end

    -- Les continents avant les pays : un pays s'y range.
    for ctid, continent in pairs(db.continents) do
        if continent.creator == me then
            table.insert(lines, table.concat({ "CONTINENT", Enc(ctid), Enc(continent.name) }, SEP))
        end
    end

    for cid, country in pairs(db.countries) do
        if country.creator == me then
            -- Le continent en queue : un auteur plus ancien ne l'envoie pas,
            -- et son pays revient sans continent, ce qu'il était.
            table.insert(lines, table.concat({ "COUNTRY", Enc(cid), Enc(country.name),
                Enc(country.continentId or "") }, SEP))
        end
    end

    -- Ordre : la région, ses lieux, puis ses passages (qui les référencent).
    for zid, zone in pairs(db.zones) do
        if zone.creator == me then
            -- La couleur en queue : un auteur plus ancien ne l'envoie pas, et
            -- la région reprend alors la teinte tirée de son identifiant.
            table.insert(lines, table.concat({ "ZONE", Enc(zid), Enc(zone.name), Enc(zone.themeId or ""), Enc(zone.countryId or ""),
                zone.couleur and PackColor(zone.couleur) or "",
                -- Qui sait le nom, en queue : voir Accorde.
                PackNoms(zone.grantedTo) }, SEP))
            for pid, place in pairs(zone.places) do
                local aliases = {}
                for alias in pairs(place.aliases or {}) do aliases[#aliases + 1] = Enc(alias) end
                table.sort(aliases)
                table.insert(lines, table.concat({
                    "PLACE", Enc(pid), Enc(zid), Enc(place.name), Enc(place.themeId or ""),
                    Enc(place.actionMessage or ""), Enc(place.actionCommand or ""),
                    place.actionEnterEnabled and 1 or 0, place.actionLeaveEnabled and 1 or 0,
                    Enc(place.arcEnterSpell or ""), Enc(place.arcExitSpell or ""),
                    Enc(place.arcVault or "phase"), (place.arcToggle == false) and 0 or 1,
                    table.concat(aliases, ","),
                    -- Les deux champs de la porte, ajoutés en queue : un
                    -- auteur plus ancien ne les envoie pas, et le lieu reçu
                    -- est alors un lieu ordinaire, ce qu'il est. Le contour
                    -- de la région suit la même règle : reçu d'un auteur plus
                    -- ancien, c'est un lieu nommé comme sa région.
                    place.porte and 1 or 0, Enc(place.parent or ""),
                    place.pourRegion and 1 or 0, place.batiment and 1 or 0,
                    place.couleur and PackColor(place.couleur) or "",
                    -- L'emplacement du bâtiment, en queue à son tour : reçu
                    -- d'un auteur plus ancien, il n'y en a pas, et c'est
                    -- l'empreinte qui dit où le point se pose. Puis l'étage
                    -- d'une pièce, même règle : absent, c'est le rez.
                    PackEmplacement(place.emplacement),
                    place.niveau or "",
                    PackNoms(place.grantedTo),
                }, SEP))
            end
            for sid, sub in pairs(zone.subZones) do
                table.insert(lines, table.concat({
                    "PASS", Enc(sid), Enc(zid), Enc(sub.name), sub.enabled and 1 or 0,
                    sub.mapID or 0, sub.x or 0, sub.y or 0, sub.facing or 0, sub.width or DEFAULT_WIDTH,
                    Enc(sub.shape or "line"), sub.regionReady and 1 or 0, PackPoints(sub.points),
                    Enc(sub.enterPlace or ""), Enc(sub.leavePlace or ""), PackBorders(sub.borders),
                    PackAuras(sub.auras),
                    -- La tranche d'un intérieur, en queue : un auteur plus
                    -- ancien ne l'envoie pas, et sa zone est alors de hauteur
                    -- infinie, ce qu'elle était.
                    sub.z or "", sub.bas or "", sub.haut or "",
                }, SEP))
            end
        end
    end

    -- En tête, le profil dont ces cartes relèvent : un autre personnage du
    -- même profil les diffuse aussi, et le destinataire doit les ranger sous
    -- le profil, pas sous le personnage qui parle. Un client plus ancien
    -- ignore cette ligne et range sous l'expéditeur, comme avant.
    if #lines > 0 then
        local _, nom = ZG:ProfilActif()
        table.insert(lines, 1, table.concat({ "AUTEUR", Enc(me), Enc(nom) }, SEP))
    end
    return table.concat(lines, "\n")
end

local function ApplyStateLine(line, sender)
    local fields = { strsplit(SEP, line) }
    local tag = fields[1]

    if tag == "THEME" then
        local id, name, font, titleSize = fields[2], fields[3], fields[4], fields[5]
        if id and id ~= "" then
            ZoneGateDB.themes[id] = {
                id = id, name = name, creator = sender,
                font = (ZG.FontPaths[font] or font == "custom") and font or "frizqt",
                titleSize = tonumber(titleSize) or ZG.DefaultTheme.titleSize,
                titleColor = UnpackColor(fields[6]), subColor = UnpackColor(fields[7]),
                outline = fields[8] == "1", uppercase = fields[9] == "1", letterSpacing = fields[10] == "1",
                sepStyle = ZG.SepLabels[fields[11]] and fields[11] or "single",
                sepColor = UnpackColor(fields[12], true),
                bgEnabled = fields[13] == "1",
                bgColor = UnpackColor(fields[14], true),
                fadeIn = tonumber(fields[15]) or ZG.DefaultTheme.fadeIn,
                hold = tonumber(fields[16]) or ZG.DefaultTheme.hold,
                fadeOut = tonumber(fields[17]) or ZG.DefaultTheme.fadeOut,
                soundEnter = fields[18] or "", soundExit = fields[19] or "",
                customFont = fields[20] or "", midSepEnabled = fields[21] == "1",
                frameStyle = ZG.FrameLabels[fields[22]] and fields[22] or "none",
                frameColor = UnpackColor(fields[23], true),
                design = fields[24] or "classic", motion = fields[25] or "fade",
                placement = fields[26] or "top",
                bannerWidth = math.max(400,math.min(900,tonumber(fields[27]) or 600)),
            }
        end
    elseif tag == "UNIVERS" then
        local id = fields[2]
        if id and id ~= "" then
            local u = { id = id, name = fields[3] or "", creator = sender, contenu = {}, places = {} }
            for element in (fields[4] or ""):gmatch("[^,]+") do u.contenu[element] = true end
            for element, x, y, e in (fields[5] or ""):gmatch("([^,;]+),([^,;]+),([^,;]+),([^,;]+)") do
                u.places[element] = { x = tonumber(x), y = tonumber(y), e = tonumber(e) or 1 }
            end
            ZoneGateDB.univers = ZoneGateDB.univers or {}
            ZoneGateDB.univers[id] = u
        end
    elseif tag == "CONTINENT" then
        local id, name = fields[2], fields[3]
        if id and id ~= "" then
            ZoneGateDB.continents = ZoneGateDB.continents or {}
            ZoneGateDB.continents[id] = { id = id, name = name or "", creator = sender }
        end
    elseif tag == "COUNTRY" then
        local id, name = fields[2], fields[3]
        if id and id ~= "" then
            ZoneGateDB.countries = ZoneGateDB.countries or {}
            ZoneGateDB.countries[id] = { id = id, name = name or "", creator = sender,
                continentId = (fields[4] and fields[4] ~= "") and fields[4] or nil }
        end
    elseif tag == "ZONE" then
        local id, name, themeId, countryId = fields[2], fields[3], fields[4], fields[5]
        if id and id ~= "" then
            local zone = ZoneGateDB.zones[id]
            if not zone then
                zone = { id = id, subZones = {}, places = {} }
                ZoneGateDB.zones[id] = zone
            end
            zone.name, zone.creator = name, sender
            zone.themeId = (themeId and themeId ~= "") and themeId or nil
            zone.countryId = (countryId and countryId ~= "") and countryId or nil
            zone.couleur = (fields[6] and fields[6] ~= "") and UnpackColor(fields[6]) or nil
            zone.grantedTo = UnpackNoms(fields[7])
            zone.listeConnaissances = zone.grantedTo ~= nil or nil
            zone.subZones = zone.subZones or {}
            zone.places = zone.places or {}
        end
    elseif tag == "PLACE" then
        local id, zoneId = fields[2], fields[3]
        local zone = ZoneGateDB.zones[zoneId]
        if zone and id and id ~= "" then
            local place = NewPlace(id, zoneId, fields[4] or "")
            place.themeId = (fields[5] and fields[5] ~= "") and fields[5] or nil
            place.actionMessage, place.actionCommand = fields[6] or "", fields[7] or ""
            place.actionEnterEnabled, place.actionLeaveEnabled = fields[8] == "1", fields[9] == "1"
            place.arcEnterSpell, place.arcExitSpell = fields[10] or "", fields[11] or ""
            place.arcVault = (fields[12] == "personal") and "personal" or "phase"
            place.arcToggle = fields[13] ~= "0"
            for alias in (fields[14] or ""):gmatch("[^,]+") do place.aliases[alias] = true end
            place.porte = fields[15] == "1" or nil
            place.parent = (fields[16] and fields[16] ~= "") and fields[16] or nil
            place.pourRegion = fields[17] == "1" or nil
            place.batiment = fields[18] == "1" or nil
            place.couleur = (fields[19] and fields[19] ~= "") and UnpackColor(fields[19]) or nil
            place.emplacement = UnpackEmplacement(fields[20])
            local niveau = tonumber(fields[21])
            place.niveau = (niveau and niveau ~= 0) and math.floor(niveau) or nil
            local noms = UnpackNoms(fields[22])
            place.grantedTo = noms or place.grantedTo
            place.listeConnaissances = noms ~= nil or nil
            zone.places[id] = place
        end
    elseif tag == "PASS" then
        local id, zoneId = fields[2], fields[3]
        local zone = ZoneGateDB.zones[zoneId]
        if zone and id and id ~= "" then
            zone.subZones[id] = {
                id = id, zoneId = zoneId, name = fields[4] or "", creator = sender, passage = true,
                enabled = fields[5] == "1",
                mapID = tonumber(fields[6]), x = tonumber(fields[7]), y = tonumber(fields[8]),
                facing = tonumber(fields[9]), width = tonumber(fields[10]),
                shape = (fields[11] == "polygon") and "polygon" or "line",
                regionReady = fields[12] == "1",
                points = UnpackPoints(fields[13]),
                enterPlace = (fields[14] and fields[14] ~= "") and fields[14] or nil,
                leavePlace = (fields[15] and fields[15] ~= "") and fields[15] or nil,
                borders = UnpackBorders(fields[16]),
                auras = UnpackAuras(fields[17]),
                z = tonumber(fields[18]),
                bas = tonumber(fields[19]), haut = tonumber(fields[20]),
            }
        end
    elseif tag == "SUB" then
        -- Auteur avec une version antérieure aux lieux : converti à la volée.
        local id, zoneId, name, enabled, mapID, x, y, facing, width, shape, fwdEn, backEn, regionReady, pointsStr,
              fwdName, backName, actionMessage, actionCommand, actFwdEn, actBackEn, themeId,
              arcEnter, arcExit, arcVault, arcToggle =
            fields[2], fields[3], fields[4], fields[5], fields[6],
            fields[7], fields[8], fields[9], fields[10], fields[11], fields[12], fields[13],
            fields[14], fields[15], fields[16], fields[17], fields[18], fields[19], fields[20], fields[21], fields[22],
            fields[23], fields[24], fields[25], fields[26]
        local zone = ZoneGateDB.zones[zoneId]
        if zone and id and id ~= "" then
            zone.subZones[id] = {
                id = id, zoneId = zoneId, name = name, creator = sender,
                enabled = enabled == "1",
                mapID = tonumber(mapID), x = tonumber(x), y = tonumber(y),
                facing = tonumber(facing), width = tonumber(width),
                shape = (shape == "circle" and "circle") or (shape == "polygon" and "polygon") or "line",
                -- "circle" : envoyé par un auteur plus ancien, converti ci-dessous.
                forwardEnabled  = fwdEn == "1",
                backwardEnabled = backEn == "1",
                forwardName = fwdName or "",
                backwardName = backName or "",
                regionReady = regionReady == "1",
                points = UnpackPoints(pointsStr),
                actionMessage = actionMessage or "",
                actionCommand = actionCommand or "",
                actionForwardEnabled  = actFwdEn == "1",
                actionBackwardEnabled = actBackEn == "1",
                themeId = (themeId and themeId ~= "") and themeId or nil,
                -- Absents chez un auteur plus ancien : aucun sort lié.
                arcEnterSpell = arcEnter or "", arcExitSpell = arcExit or "",
                arcVault = (arcVault == "personal") and "personal" or "phase",
                arcToggle = arcToggle ~= "0",
            }
            CircleToPerimeter(zone.subZones[id])
            zone.places = zone.places or {}
            ConvertLegacySub(zone, zone.subZones[id])
        end
    end
end

-- Resynchro complète : on retire d'abord tout ce que ce sender possédait
-- avant de réappliquer, pour que les suppressions se propagent aussi (pas
-- seulement les ajouts/modifs).
local function ApplyState(payload, sender)
    local db = EnsureDB()
    -- Le profil annoncé en tête (voir PackState) devient l'auteur ; sans
    -- en-tête, c'est l'expéditeur, comme avant les profils.
    local cle, nom = payload:match("^AUTEUR" .. SEP .. "([^" .. SEP .. "\n]+)" .. SEP .. "?([^\n]*)")
    if cle and cle ~= "" then
        -- Jamais une de MES clés : ce que je possède ne se réécrit que chez moi.
        if db.profils and db.profils[cle] then return end
        sender = cle
        db.nomsAuteurs = db.nomsAuteurs or {}
        db.nomsAuteurs[cle] = (nom and nom ~= "") and nom or nil
    end
    for zid, zone in pairs(db.zones) do
        if zone.creator == sender then db.zones[zid] = nil end
    end
    for thid, theme in pairs(db.themes) do
        if theme.creator == sender then db.themes[thid] = nil end
    end
    for cid, country in pairs(db.countries) do
        if country.creator == sender then db.countries[cid] = nil end
    end
    for uid, u in pairs(db.univers) do
        if u.creator == sender then db.univers[uid] = nil end
    end
    for ctid, continent in pairs(db.continents) do
        if continent.creator == sender then db.continents[ctid] = nil end
    end
    for line in payload:gmatch("[^\n]+") do
        ApplyStateLine(line, sender)
    end
    -- Les listes de l'auteur viennent peut-être de changer (voir Accorde).
    ZG:SavoirChange()
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then
        ZoneGatePanel:RefreshAll()
    end
end

-- Exposés comme PackPoints/UnpackPoints : la base commune et le banc ont
-- besoin de l'écriture exacte qui part sur le réseau, pas d'une copie qui
-- finirait par en différer d'un champ.
ZG.PackState, ZG.ApplyState = PackState, ApplyState
ZG.ApplyStateLine = ApplyStateLine

local stateMsgSeq = 0

-- File d'envoi : le jeu limite le débit des messages d'extension (une
-- dizaine d'un coup, puis environ un par seconde). Un grand périmètre fait
-- une centaine de morceaux : on les expédie un par un, on réessaie un
-- morceau refusé, et un nouvel état remplace celui encore en attente pour
-- le même destinataire (inutile d'envoyer une version déjà dépassée).
local SEND_INTERVAL = 0.2
local SEND_RETRY    = 1.0
local sendQueue = {}   -- { key, channel, target, packets, part, failures }
local sendFrame, sendWait = nil, 0

local function Sent(result)
    if result == true or result == 0 then return true end
    return Enum and Enum.SendAddonMessageResult and result == Enum.SendAddonMessageResult.Success or false
end

local function PumpSend(_, elapsed)
    sendWait = sendWait - elapsed
    if sendWait > 0 then return end
    local job = sendQueue[1]
    if not job then sendFrame:SetScript("OnUpdate", nil); return end
    if Sent(SendAddon(job.packets[job.part], job.channel, job.target)) then
        job.part, job.failures, sendWait = job.part + 1, 0, SEND_INTERVAL
        if job.part > #job.packets then table.remove(sendQueue, 1) end
    else
        job.failures, sendWait = job.failures + 1, SEND_RETRY
        if job.failures >= 20 then table.remove(sendQueue, 1) end
    end
end

-- Une seule voie de diffusion (7 décembre 2026). Chaque client rejoint le
-- canal global : y diffuser touche déjà le groupe et la guilde. Diffuser
-- aussi sur ces deux-là triplait chaque envoi, alors que le jeu ne laisse
-- passer qu'un message d'extension par seconde environ, après une rafale
-- d'une dizaine. Groupe et guilde ne servent que si le canal manque.
local function CanauxDiffusion()
    local chanId = EnsureBroadcastChannel()
    if chanId then return { { channel = "CHANNEL", target = chanId } } end
    local list = {}
    local group = GroupChat()
    if group then list[#list + 1] = { channel = group } end
    if IsInGuild and IsInGuild() then list[#list + 1] = { channel = "GUILD" } end
    return list
end

-- kind : "Z" (l'état des cartes) ou "K" (les connaissances). Un envoi du même
-- genre encore en attente pour le même destinataire est remplacé, SAUF s'il
-- porte exactement le même contenu : il continue là où il en est, au lieu
-- de repartir du premier morceau. Les connaissances passent devant : elles
-- tiennent en quelques messages, l'état en compte des centaines.
local function QueueSend(channel, target, packets, kind, payload)
    kind = kind or "Z"
    local key = kind .. ":" .. channel .. ":" .. tostring(target or "")
    for i, job in ipairs(sendQueue) do
        if job.key == key then
            if payload and job.payload == payload then return end
            table.remove(sendQueue, i); break
        end
    end
    local job = { key = key, channel = channel, target = target, packets = packets, part = 1, failures = 0, payload = payload }
    table.insert(sendQueue, kind == "K" and 1 or #sendQueue + 1, job)
    sendFrame = sendFrame or CreateFrame("Frame")
    sendFrame:SetScript("OnUpdate", PumpSend)
end

local function SendChunked(kind, payload, channel, target)
    if not channel or not payload or payload == "" then return end
    stateMsgSeq = stateMsgSeq + 1
    local msgId = stateMsgSeq
    local total = math.max(1, math.ceil(#payload / CHUNK_SIZE))
    local packets = {}
    for i = 1, total do
        local chunk = payload:sub((i - 1) * CHUNK_SIZE + 1, i * CHUNK_SIZE)
        packets[i] = string.format("%s|%d|%d|%d|%s", kind, msgId, i, total, chunk)
    end
    QueueSend(channel, target, packets, kind, payload)
end

local function SendChunkedState(channel, target)
    SendChunked("Z", PackState(), channel, target)
end

-- ── Connaissances : un masque de bits par joueur ───────────────────────────
-- Les listes « qui sait quoi » de l'auteur (voir Accorde), sans géométrie
-- et sans identifiants. Le joueur a déjà reçu les régions et les lieux de
-- l'auteur : les deux côtés peuvent donc les NUMÉROTER de la même façon
-- (triés par identifiant). Chaque joueur qui sait quelque chose tient alors
-- en une ligne : son nom, puis un bit par région ou lieu, six bits par
-- caractère. Cinquante lieux, c'est neuf caractères par joueur.
--
-- Une empreinte de la liste numérotée accompagne le paquet. Un joueur qui
-- n'a pas exactement les mêmes lieux (un état pas encore reçu, un lieu
-- ajouté depuis) l'ignore plutôt que de lire un bit pour un autre : il
-- attend l'état complet, qui porte les mêmes listes en clair.
--
--   AUTEUR:<clé>:<nom du profil>
--   V:<empreinte>:<nombre>
--   N:<joueur>:<masque>
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Les régions et lieux d'un auteur, dans l'ordre que les deux côtés
-- retrouvent, et leur empreinte.
local function Numerotation(cle)
    local elements = {}
    for zid, zone in pairs(EnsureDB().zones) do
        if zone.creator == cle then
            elements[#elements + 1] = { id = "Z" .. zid, item = zone }
            for pid, place in pairs(zone.places or {}) do
                elements[#elements + 1] = { id = "S" .. zid .. "/" .. pid, item = place }
            end
        end
    end
    table.sort(elements, function(a, b) return a.id < b.id end)
    -- Somme polynomiale, exacte en nombres flottants (reste sous 2^53).
    local h = 0
    for _, e in ipairs(elements) do
        for i = 1, #e.id do h = (h * 31 + e.id:byte(i)) % 2147483647 end
        h = (h * 31 + 10) % 2147483647
    end
    return elements, string.format("%x", h)
end

local function Masque(bits, n)
    local out = {}
    for debut = 1, n, 6 do
        local v = 0
        for k = 0, 5 do
            if bits[debut + k] then v = v + 2 ^ k end
        end
        out[#out + 1] = B64:sub(v + 1, v + 1)
    end
    return table.concat(out)
end

local function LireMasque(masque, n)
    local bits = {}
    for c = 1, #masque do
        local v = (B64:find(masque:sub(c, c), 1, true) or 1) - 1
        for k = 0, 5 do
            local i = (c - 1) * 6 + k + 1
            if i <= n and v % 2 == 1 then bits[i] = true end
            v = math.floor(v / 2)
        end
    end
    return bits
end

local function PackKnowledge()
    local me = Auteur()
    if me == "" then return "" end
    local elements, empreinte = Numerotation(me)
    if #elements == 0 then return "" end
    local parJoueur = {}
    for i, e in ipairs(elements) do
        for nom, oui in pairs(e.item.grantedTo or {}) do
            if oui and type(nom) == "string" and nom ~= "" then
                nom = Enc(nom)
                parJoueur[nom] = parJoueur[nom] or {}
                parJoueur[nom][i] = true
            end
        end
    end
    local _, nomProfil = ZG:ProfilActif()
    local lines = {
        table.concat({ "AUTEUR", Enc(me), Enc(nomProfil) }, SEP),
        table.concat({ "V", empreinte, #elements }, SEP),
    }
    local noms = {}
    for nom in pairs(parJoueur) do noms[#noms + 1] = nom end
    table.sort(noms)
    for _, nom in ipairs(noms) do
        lines[#lines + 1] = table.concat({ "N", nom, Masque(parJoueur[nom], #elements) }, SEP)
    end
    return table.concat(lines, "\n")
end

local function ApplyKnowledge(payload, sender)
    local db = EnsureDB()
    local cle = payload:match("^AUTEUR" .. SEP .. "([^" .. SEP .. "\n]+)")
    cle = (cle and cle ~= "") and cle or sender
    if db.profils and db.profils[cle] then return false end
    local empreinte, n = payload:match("\nV" .. SEP .. "(%x+)" .. SEP .. "(%d+)")
    n = tonumber(n)
    local elements, locale = Numerotation(cle)
    if not n or n ~= #elements or empreinte ~= locale then return false end
    for _, e in ipairs(elements) do e.item.grantedTo, e.item.listeConnaissances = {}, true end
    for nom, masque in payload:gmatch("\nN" .. SEP .. "([^" .. SEP .. "\n]+)" .. SEP .. "([^\n]*)") do
        for i in pairs(LireMasque(masque, n)) do elements[i].item.grantedTo[nom] = true end
    end
    ZG:SavoirChange()
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then ZoneGatePanel:RefreshAll() end
    return true
end
ZG.PackKnowledge, ZG.ApplyKnowledge = PackKnowledge, ApplyKnowledge

local knowledgeAt
function ZG:ScheduleKnowledge(delay)
    local first = knowledgeAt == nil
    knowledgeAt = GetTime() + (delay or 1)
    if not first then return end
    C_Timer.After(delay or 1, function()
        local function tick()
            if GetTime() < knowledgeAt then C_Timer.After(knowledgeAt - GetTime(), tick); return end
            knowledgeAt = nil
            local payload = PackKnowledge()
            for _, ct in ipairs(CanauxDiffusion()) do SendChunked("K", payload, ct.channel, ct.target) end
        end
        tick()
    end)
end

-- Apprendre ou faire oublier ne coûte plus un message par nom : la fiche de
-- l'auteur change, et une seule diffusion des connaissances suit la série.
-- Les clients plus anciens ne la comprennent pas : ils doivent se mettre à
-- jour (ils gardent ce qu'ils avaient appris).
local function QueueGrant()
    ZG:ScheduleKnowledge(1)
    return true
end

-- Messages encore à envoyer, connaissances d'abord, pour dire combien de
-- temps attendre (un par seconde environ).
function ZG:PendingGrants()
    local n = 0
    for _, job in ipairs(sendQueue) do
        if job.key:sub(1, 1) == "K" then n = n + #job.packets - job.part + 1 end
    end
    return n
end

-- Diffusion débouncée (0.45s) pour ne pas spammer le groupe pendant qu'on
-- tape dans un champ — même principe que ScheduleBroadcast dans
-- Character/Core.lua.
local broadcastFrame
local pendingBroadcast = false
local broadcastAt = 0

function ZG:ScheduleBroadcast(delay)
    broadcastAt = GetTime() + (delay or 0.45)
    if pendingBroadcast then return end
    pendingBroadcast = true

    broadcastFrame = broadcastFrame or CreateFrame("Frame")
    broadcastFrame:SetScript("OnUpdate", function(self)
        if GetTime() >= broadcastAt then
            self:SetScript("OnUpdate", nil)
            pendingBroadcast = false
            local knowledge = PackKnowledge()
            for _, ct in ipairs(CanauxDiffusion()) do
                SendChunked("K", knowledge, ct.channel, ct.target)
                SendChunkedState(ct.channel, ct.target)
            end
        end
    end)
end

local incomingBuffers = {}   -- [genre .. expéditeur] = { msgId, total, chunks, count }

local function HandleChunk(kind, sender, msgIdStr, indexStr, totalStr, chunk)
    local msgId, index, total = tonumber(msgIdStr), tonumber(indexStr), tonumber(totalStr)
    if not (msgId and index and total) then return end

    local cle = kind .. sender
    local buf = incomingBuffers[cle]
    if not buf or buf.msgId ~= msgId then
        buf = { msgId = msgId, total = total, chunks = {}, count = 0 }
        incomingBuffers[cle] = buf
    end
    if buf.chunks[index] == nil then
        buf.chunks[index] = chunk or ""
        buf.count = buf.count + 1
    end
    if buf.count >= buf.total then
        local parts = {}
        for i = 1, buf.total do parts[i] = buf.chunks[i] or "" end
        incomingBuffers[cle] = nil
        if kind == "K" then ApplyKnowledge(table.concat(parts), sender)
        else ApplyState(table.concat(parts), sender) end
    end
end

-- Un client qui vient d'ouvrir le panneau demande le rattrapage. On répond
-- par UNE diffusion sur le canal, un peu retardée : plusieurs joueurs qui
-- arrivent ensemble sont servis par le même envoi, au lieu d'un état
-- complet chuchoté à chacun. Une diffusion identique déjà en route n'est
-- pas recommencée (voir QueueSend).
local function HandleSyncRequest(sender)
    if not sender or sender == MyName() then return end
    ZG:ScheduleBroadcast(2)
end
function ZG:RequestSync()
    for _, ct in ipairs(BroadcastChannels()) do
        SendAddon("SYNC", ct.channel, ct.target)
    end
end

local syncedThisSession = false
function ZG:MaybeRequestSync()
    if syncedThisSession then return end
    syncedThisSession = true
    ZG:RequestSync()
end

-- Octroi manuel : le créateur débloque, INDÉPENDAMMENT, le nom de la Zone
-- ou le nom d'une Sous-zone pour un joueur précis (voir ResolveBannerText
-- pour les 4 combinaisons résultantes). La liste "qui a appris quoi"
-- (grantedTo) est tenue chez l'auteur et diffusée en un petit paquet
-- (voir PackKnowledge) : c'est elle qui fait foi chez les joueurs. Les
-- messages "G|..." et "U|..." d'un auteur plus ancien restent compris.
function ZG:SendZoneGrant(zoneId, targetName)
    targetName = (targetName or ""):match("^%s*(.-)%s*$") or ""
    if targetName == "" or not zoneId or zoneId == "" then return false end

    local sent = QueueGrant()

    if sent then
        local zone = ZG:GetZone(zoneId)
        if zone then
            zone.grantedTo = zone.grantedTo or {}
            zone.grantedTo[StripRealm(targetName)] = true
        end
    end

    return sent
end

function ZG:SendPlaceGrant(placeId, targetName)
    targetName = (targetName or ""):match("^%s*(.-)%s*$") or ""
    if targetName == "" or not placeId or placeId == "" then return false end

    local sent = QueueGrant()

    if sent then
        local place = ZG:FindPlace(placeId)
        if place then
            place.grantedTo = place.grantedTo or {}
            place.grantedTo[StripRealm(targetName)] = true
        end
    end

    return sent
end

-- Liste triée ({name=...}) des joueurs à qui CE personnage a débloqué le nom
-- de ce lieu (enregistrement local, jamais diffusé — voir SendPlaceGrant).
function ZG:GetPlaceGrantedList(placeId)
    local place = ZG:FindPlace(placeId)
    if not place or not place.grantedTo then return {} end
    local list = {}
    for name in pairs(place.grantedTo) do table.insert(list, { name = name }) end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Même chose au niveau Zone : joueurs à qui le NOM DE LA ZONE elle-même a
-- été débloqué (indépendant des noms de sous-zones — voir SendZoneGrant).
function ZG:GetZoneGrantedList(zoneId)
    local zone = ZG:GetZone(zoneId)
    if not zone or not zone.grantedTo then return {} end
    local list = {}
    for name in pairs(zone.grantedTo) do table.insert(list, { name = name }) end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Révoque : retire l'entrée locale + prévient le client visé pour qu'il
-- oublie sa propre connaissance de ce nom. Protocole symétrique de
-- SendZoneGrant/SendPlaceGrant : "U|<scope>|<id>|<cible>".
function ZG:RevokePlaceGrant(placeId, targetName)
    local place, zone = ZG:FindPlace(placeId)
    if not place or zone.creator ~= Auteur() then return false end

    if place.grantedTo then place.grantedTo[StripRealm(targetName)] = nil end

    return QueueGrant()
end

function ZG:RevokeZoneGrant(zoneId, targetName)
    local zone = ZG:GetZone(zoneId)
    if not zone or zone.creator ~= Auteur() then return false end

    if zone.grantedTo then zone.grantedTo[StripRealm(targetName)] = nil end

    return QueueGrant()
end

function ZG:ForgetLearnedZoneName(zoneId)
    local s = Savoir()
    if zoneId and s and s.learnedZones then s.learnedZones[zoneId] = nil end
    if zoneId and s and s.receivedKnowledge and s.receivedKnowledge.learnedZones then s.receivedKnowledge.learnedZones[zoneId]=nil end
end

function ZG:ForgetLearnedSubZoneName(subZoneId)
    local s = Savoir()
    if subZoneId and s and s.learnedSubZones then s.learnedSubZones[subZoneId] = nil end
    if subZoneId and s and s.receivedKnowledge and s.receivedKnowledge.learnedSubZones then s.receivedKnowledge.learnedSubZones[subZoneId]=nil end
end

local function HandleGrant(rest)
    local scope, id, targetName = rest:match("^([^|]*)|([^|]*)|(.*)$")
    if not scope or not id or id == "" then return end
    if StripRealm(targetName or ""):lower() ~= MyName():lower() then return end
    if scope == "Z" then
        ZG:MarkLearnedZoneName(id,true)
    elseif scope == "C" then
        ZG:MarkLearnedCountryName(id,true)
    elseif scope == "S" then
        ZG:MarkLearnedSubZoneName(id,true)
    else
        return
    end
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then
        ZoneGatePanel:RefreshAll()
    end
end

local function HandleRevoke(rest)
    local scope, id, targetName = rest:match("^([^|]*)|([^|]*)|(.*)$")
    if not scope or not id or id == "" then return end
    if StripRealm(targetName or ""):lower() ~= MyName():lower() then return end
    if scope == "Z" then
        ZG:ForgetLearnedZoneName(id)
    elseif scope == "S" then
        ZG:ForgetLearnedSubZoneName(id)
    else
        return
    end
    if ZoneGatePanel and ZoneGatePanel.RefreshAll then
        ZoneGatePanel:RefreshAll()
    end
end

netFrame:SetScript("OnEvent", function(_, event, prefix, payload, _, sender)
    if event ~= "CHAT_MSG_ADDON" or prefix ~= PREFIX then return end
    sender = StripRealm(sender or "")
    if sender == "" or sender == MyName() then return end

    if payload == "SYNC" then
        HandleSyncRequest(sender)
        return
    end

    local tag, rest = payload:match("^(%a+)|(.*)$")
    if tag == "Z" or tag == "K" then
        local msgId, index, total, chunk = rest:match("^(%d+)|(%d+)|(%d+)|(.*)$")
        if msgId then HandleChunk(tag, sender, msgId, index, total, chunk) end
    elseif tag == "G" then
        HandleGrant(rest)
    elseif tag == "U" then
        HandleRevoke(rest)
    end
end)

function ZG:RegisterNetwork()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    elseif RegisterAddonMessagePrefix then
        RegisterAddonMessagePrefix(PREFIX)
    end
    netFrame:RegisterEvent("CHAT_MSG_ADDON")
    -- Rejoint le canal global tout de suite (pas d'attente d'un premier
    -- broadcast) pour qu'il ait le temps d'être prêt côté serveur avant le
    -- premier SYNC (voir ZG.Apres dans Enable).
    EnsureBroadcastChannel()
end

function ZG:UnregisterNetwork()
    netFrame:UnregisterEvent("CHAT_MSG_ADDON")
end

-- ── Ticker ───────────────────────────────────────────────────────────────────

local ticker

function ZG:StartTicker()
    if ticker then return end
    ticker = C_Timer.NewTicker(TICK_INTERVAL, function() ZG:Tick() end)
end

function ZG:StopTicker()
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- ── Enable / Disable ──────────────────────────────────────────────────────────

function ZG:Enable()
    SLASH_OZONEGATE1 = "/oche"
    SLASH_OZONEGATE2 = "/ocheck"
    SLASH_OZONEGATE3 = "/crossings"
    SlashCmdList["OZONEGATE"] = function(msg)
        local arg=(msg or ""):match("^%s*(%S+)") or ""
        if arg=="debug" then
            ZG:DebugPosition()
        elseif arg=="carte" then
            if ZG.ToggleRegionMap then ZG:ToggleRegionMap() end
        elseif arg=="savoir" or arg=="connaissances" then
            if ZG.ToggleKnowledge then ZG:ToggleKnowledge() end
        elseif arg=="auras" then
            ZG:SetAurasEnabled(not ZG:AurasEnabled())
        elseif arg=="clean" then
            -- Le joueur repart de zéro sur la carte (M) : brouillard et noms
            -- appris de CE personnage, et la carte reste noire, même sur les
            -- lieux que la fiche d'un MJ lui apprend (voir
            -- TenirLieuxConnusCaches). Les NOMS de cette fiche restent
            -- connus : ce n'est pas au joueur de les oublier, c'est au MJ.
            ZG:OublierDecouvertes()
            ZG:TenirLieuxConnusCaches()
            -- Silence de chargement : repartir de zéro ne doit pas rejouer la
            -- bannière, l'action ou l'aura du lieu où l'on se tient.
            ZG:ResetState()
            if ZG.SavoirChange then ZG:SavoirChange() end
            if ZoneGatePanel and ZoneGatePanel.RefreshAll then ZoneGatePanel:RefreshAll() end
            if ZoneGateRegionMap and ZoneGateRegionMap:IsShown() and ZoneGateRegionMap.Draw then ZoneGateRegionMap:Draw() end
            OmegaHub.Print("Crossings : carte remise à zéro. Les noms qu'un MJ vous a appris restent connus, mais leurs lieux ne se rouvrent qu'en y passant.")
        elseif arg=="cleanthemes" then
            -- Ancien « /oche clean » : retirer les thèmes de galerie de la bibliothèque.
            local count=ZG.CleanPresetThemes and ZG:CleanPresetThemes() or 0
            OmegaHub.Print(count>0 and (count.." thème(s) de galerie supprimé(s).") or "Bibliothèque déjà propre.")
        else
            if ZoneGatePanel then ZoneGatePanel:Toggle() end
        end
    end

    ZG:ResetState()
    ZG:StartTicker()
    ZG:RegisterNetwork()
    if ZG.BindMapKey then ZG:BindMapKey() end
    -- Dès la connexion : je demande l'état de ceux déjà en ligne (SYNC,
    -- diffusé groupe + guilde + canal global — donc TOUT joueur avec
    -- l'addon actif) ET je pousse le mien (utile si c'est MOI le créateur
    -- qui viens de me connecter et que d'autres étaient déjà en ligne, sans
    -- SYNC à attendre de leur part). Pas de doublon si je n'ai aucune zone :
    -- PackState()/SendChunkedState n'envoient rien dans ce cas. Délai de 3s
    -- (pas 2) pour laisser le temps au canal global de se rejoindre côté
    -- serveur (voir EnsureBroadcastChannel dans RegisterNetwork).
    C_Timer.After(3, function()
        ZG:MaybeRequestSync()
        ZG:ScheduleBroadcast(0)
    end)

    OmegaHub:SetModuleLoaded("ZoneGate", true)
    if not OmegaHub._startingUp then
        OmegaHub.Print("Crossings activé.  |cffAAAAAA/oche|r")
    end
end

function ZG:Disable()
    SLASH_OZONEGATE1 = nil
    SLASH_OZONEGATE2 = nil
    SlashCmdList["OZONEGATE"] = nil

    ZG:StopTicker()
    ZG:ArcLeaveAll()
    ZG:ReleaseAuras()
    if ZG.UnbindMapKey then ZG:UnbindMapKey() end
    ZG:UnregisterNetwork()
    ZG:ResetState()
    if ZoneGatePanel then ZoneGatePanel:Hide() end
    if ZoneGateThemePanel then ZoneGateThemePanel:Hide() end
    if ZG.HideBanner then ZG:HideBanner() end

    OmegaHub:SetModuleLoaded("ZoneGate", false)
    OmegaHub.Print("Crossings désactivé.")
end

-- ── Réinitialisation d'état au changement de zone/instance ────────────────

local resetFrame = CreateFrame("Frame")
resetFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
resetFrame:SetScript("OnEvent", function()
    ZG:ResetState()
    ZG:HoldAuras()
end)

-- ── Init ─────────────────────────────────────────────────────────────────────

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    OmegaHub:RegisterModule({
        name    = "ZoneGate",
        title   = "Crossings",
        desc    = "Pays, régions, lieux et passages",
        version = ZONEGATE_VERSION,
        module  = ZG,
    })
    EnsureDB()
    EnsureCharDB()
    MigrateOldCheckpoints()
    MigrateCircles()
    MigrateBannerPlacement()
    MigratePlaces()
    if OmegaHub:IsModuleEnabled("ZoneGate") then ZG:Enable() end
    f:UnregisterAllEvents()
end)
