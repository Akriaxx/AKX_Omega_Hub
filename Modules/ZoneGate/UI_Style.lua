-- Local editor skin: does not alter other modules or the in-world banners.
local Base=OS2.UI
local UI=setmetatable({}, {__index=Base})
ZoneGate.EditorUI=UI
UI.colors=setmetatable({
    rowBg={.025,.038,.052,.95},rowSelection={.22,.32,.39,.65},
    separator={.55,.44,.27,.9},separatorSoft={.34,.31,.24,.6},
}, {__index=Base.colors})
function UI.Surface(frame,soft)
    if frame.editorSurface then return end
    frame.editorSurface=true
    if not frame.bgN and not frame.bg then
        local bg=frame:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints();bg:SetColorTexture(.025,.038,.052,soft and .92 or .98)
        frame.surfaceBg=bg
    end
    for _,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local t=frame:CreateTexture(nil,"BORDER")
        t:SetColorTexture(.57,.46,.28,soft and .4 or .85)
        if edge=="TOP" or edge=="BOTTOM" then
            t:SetPoint(edge.."LEFT");t:SetPoint(edge.."RIGHT");t:SetHeight(1)
        else
            t:SetPoint("TOP"..edge);t:SetPoint("BOTTOM"..edge);t:SetWidth(1)
        end
    end
end
function UI.ApplyWindowBackground(texture,alpha)
    texture:SetColorTexture(.019,.028,.041,alpha or .97)
end
function UI.CreatePanelButton(parent,w,h,label)
    local b=Base.CreatePanelButton(parent,w,h,label)
    if b.bgN then b.bgN:SetColorTexture(.035,.053,.073,.98) end
    if b.bgP then b.bgP:SetColorTexture(.12,.17,.21,1) end
    UI.Surface(b,true)
    return b
end
function UI.CreateStyledEditBox(parent,w,h,multi)
    local box=Base.CreateStyledEditBox(parent,w,h,multi)
    if box.bg then box.bg:SetColorTexture(.012,.020,.031,.98) end
    UI.Surface(box,true)
    return box
end

-- Menu déroulant maison (pas de menu Blizzard) : un champ cliquable et une
-- liste partagée au style de l'éditeur. select.items() renvoie
-- { {text=, value=, title=} } ; select.onSelect(value) reçoit le choix.
local MENU_ROW,MENU_MAX=28,10
local menu
local function Chevron(parent,right)
    local strokes={}
    for i=1,2 do
        local t=parent:CreateTexture(nil,"OVERLAY")
        t:SetSize(7,1.5);t:SetPoint("RIGHT",right-(i==1 and 5 or 0),0)
        t:SetRotation(i==1 and -math.pi/4 or math.pi/4)
        t:SetColorTexture(.91,.78,.5,1);strokes[i]=t
    end
    return strokes
end
local function Menu()
    if menu then return menu end
    menu=CreateFrame("Frame","ZoneGateSelectMenu",UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG");menu:SetClampedToScreen(true)
    menu:EnableMouse(true);menu:EnableMouseWheel(true);UI.Surface(menu);menu:Hide()
    -- Un clic n'importe où ailleurs referme la liste.
    local catcher=CreateFrame("Button",nil,UIParent)
    catcher:SetAllPoints(UIParent);catcher:SetFrameStrata("FULLSCREEN");catcher:Hide()
    catcher:SetScript("OnClick",function() menu:Hide() end)
    menu.catcher,menu.rows,menu.list,menu.offset=catcher,{},{},0
    menu.more=menu:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    menu.more:SetPoint("BOTTOMRIGHT",-10,6);UI.ApplyMutedText(menu.more)
    menu:SetScript("OnHide",function(self) catcher:Hide();self.owner,self.pick,self.current,self.width=nil,nil,nil,nil end)
    menu:SetScript("OnMouseWheel",function(self,delta)
        self.offset=math.max(0,math.min(math.max(0,#self.list-MENU_MAX),self.offset-delta))
        self:Render()
    end)
    function menu:Render()
        local owner=self.owner
        if not owner then return end
        local width=self.width or owner:GetWidth()
        for i=1,MENU_MAX do
            local row=self.rows[i]
            if not row then
                row=CreateFrame("Button",nil,self)
                row:SetHeight(MENU_ROW);row:SetPoint("TOPLEFT",4,-4-(i-1)*MENU_ROW)
                local hl=row:CreateTexture(nil,"HIGHLIGHT");hl:SetAllPoints();hl:SetColorTexture(.90,.78,.30,.14)
                row.mark=row:CreateTexture(nil,"ARTWORK");row.mark:SetSize(3,16);row.mark:SetPoint("LEFT",2,0)
                row.mark:SetColorTexture(.91,.78,.5,1)
                row.text=row:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
                row.text:SetPoint("LEFT",12,0);row.text:SetPoint("RIGHT",-8,0)
                row.text:SetJustifyH("LEFT");row.text:SetWordWrap(false)
                self.rows[i]=row
            end
            row:SetWidth(width-8)
            local item=self.list[i+self.offset]
            if item then
                row.text:SetText(item.text or "")
                local current=not item.title and self.current~=nil and item.text==self.current
                row.mark:SetShown(current)
                if item.title then UI.ApplyLabel(row.text) elseif current then UI.ApplyStrongLabel(row.text) else UI.ApplyBodyText(row.text) end
                row:EnableMouse(not item.title)
                row:SetScript("OnClick",function()
                    local pick=self.pick
                    self:Hide()
                    if pick then pick(item) end
                end)
                row:Show()
            else
                row:Hide()
            end
        end
        local shown=math.min(#self.list,MENU_MAX)
        self.more:SetText(#self.list>MENU_MAX and string.format("Molette · %d-%d sur %d",self.offset+1,self.offset+shown,#self.list) or "")
        self:SetSize(width,math.max(1,shown)*MENU_ROW+8+(#self.list>MENU_MAX and 18 or 0))
    end
    UISpecialFrames=UISpecialFrames or {};table.insert(UISpecialFrames,"ZoneGateSelectMenu")
    return menu
end
function UI.CreateSelect(parent,w,h)
    local s=CreateFrame("Button",nil,parent)
    s:SetSize(w,h or 30);UI.Surface(s,true)
    local hl=s:CreateTexture(nil,"HIGHLIGHT");hl:SetAllPoints();hl:SetColorTexture(.90,.78,.30,.08)
    s.label=s:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    s.label:SetPoint("LEFT",10,0);s.label:SetPoint("RIGHT",-34,0)
    s.label:SetJustifyH("LEFT");s.label:SetWordWrap(false);UI.ApplyBodyText(s.label)
    local divider=s:CreateTexture(nil,"ARTWORK")
    divider:SetSize(1,14);divider:SetPoint("RIGHT",-26,0);divider:SetColorTexture(.65,.51,.29,.4)
    local strokes=Chevron(s,-10)
    s.enabled=true
    function s:SetText(text) self.label:SetText(text or "") end
    function s:GetText() return self.label:GetText() end
    function s:SetEnabled(on)
        self.enabled=on and true or false
        self:EnableMouse(self.enabled)
        self.label:SetAlpha(self.enabled and 1 or .45)
        for _,t in ipairs(strokes) do t:SetAlpha(self.enabled and 1 or .3) end
    end
    s:SetScript("OnClick",function(self)
        local m=Menu()
        if m:IsShown() and m.owner==self then m:Hide();return end
        m.owner,m.list,m.offset=self,self.items and self.items() or {},0
        m.current=self.label:GetText()
        m.pick=function(item)
            self:SetText(item.text)
            if self.onSelect then self.onSelect(item.value) end
        end
        -- La liste vit sur UIParent : on reprend l'échelle du champ (fenêtre réduite).
        m:SetScale(self:GetEffectiveScale()/UIParent:GetEffectiveScale())
        m:ClearAllPoints();m:SetPoint("TOPLEFT",self,"BOTTOMLEFT",0,-2)
        m.catcher:Show();m:Show();m:Render()
    end)
    s:SetScript("OnHide",function(self) if menu and menu.owner==self then menu:Hide() end end)
    return s
end

-- Menu contextuel (clic droit) à la position du curseur, même liste que les
-- menus déroulants. items : { {text=, func=, title=} }.
function UI.OpenContextMenu(owner,items,width)
    local m=Menu()
    m:Hide()
    m.owner,m.list,m.offset,m.width=owner,items,0,width or 200
    m.pick=function(item) if item.func then item.func() end end
    m:SetScale(1)
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    m:ClearAllPoints();m:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/scale,y/scale)
    m.catcher:Show();m:Show();m:Render()
    return m
end

-- ── Fenêtres ───────────────────────────────────────────────────────────────
-- Une fenêtre au style d'Omega : en-tête (titre, sous-titre, croix), place
-- retenue par personnage, touche Échap. Le contenu se pose dans f.contenu.
local EN_TETE = 52
function UI.Fenetre(cle, titre, largeur, hauteur)
    local nom = "ZoneGateFenetre_" .. cle:gsub("[^%w]", "_")
    local f = CreateFrame("Frame", nom, UIParent)
    f:SetSize(largeur, hauteur)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetMovable(true); f:SetClampedToScreen(true); f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    UI.Surface(f)
    f.insetHaut, f.insetBas = EN_TETE, 6

    f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.titre:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -9)
    UI.ApplyTitle(f.titre)
    f.sousTitre = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.sousTitre:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -32)
    UI.ApplyMutedText(f.sousTitre)
    local filet = f:CreateTexture(nil, "ARTWORK")
    filet:SetPoint("TOPLEFT", 4, -(EN_TETE - 2)); filet:SetPoint("TOPRIGHT", -4, -(EN_TETE - 2))
    filet:SetHeight(1); UI.ApplySeparator(filet)
    function f:Titre(t) self.titre:SetText(t or "") end
    function f:SousTitre(t) self.sousTitre:SetText(t or "") end
    f:Titre(titre)

    f.contenu = CreateFrame("Frame", nil, f)
    f.contenu:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -EN_TETE)
    f.contenu:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 6)
    -- Au-dessus du contenu : il peut remonter sous l'en-tête (voir UI.Habiller).
    local croix = UI.CreateCloseButton(f, function() f:Hide() end)
    if croix then croix:SetFrameLevel(f:GetFrameLevel() + 20) end

    local function Places()
        ZoneGateCharDB = ZoneGateCharDB or {}
        ZoneGateCharDB.fenetres = ZoneGateCharDB.fenetres or {}
        return ZoneGateCharDB.fenetres
    end
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        Places()[cle] = { point, relPoint, x, y }
    end)
    f:HookScript("OnShow", function(self)
        local p = not self.placee and Places()[cle]
        self.placee = true
        if p then self:ClearAllPoints(); self:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    end)
    f:Hide()
    UISpecialFrames = UISpecialFrames or {}; table.insert(UISpecialFrames, nom)
    return f
end

-- L'infobulle de la carte : celle du jeu.
function UI.Infobulle() return GameTooltip end

function UI.Habiller(frame, cle, titre, rogne)
    rogne = rogne or 0
    local largeur, hauteur = frame:GetWidth(), frame:GetHeight()
    local f = UI.Fenetre(cle, titre, largeur + 24, hauteur)
    local function Haut(h) return h - rogne + (f.insetHaut or 0) + (f.insetBas or 0) end
    f:SetHeight(Haut(hauteur))
    f:SetFrameStrata(frame:GetFrameStrata() or "HIGH")
    f.crossings = frame
    frame.fenetre = f

    -- Les methodes d'origine, prises AVANT de les recouvrir.
    local Show, SetPoint, ClearAllPoints = frame.Show, frame.SetPoint, frame.ClearAllPoints
    frame:SetParent(f.contenu)
    ClearAllPoints(frame)
    SetPoint(frame, "TOPLEFT", f.contenu, "TOPLEFT", 0, rogne)
    frame:SetSize(largeur, hauteur)
    Show(frame)

    function frame:Show() f:Show() end
    function frame:Hide() f:Hide() end
    function frame:IsShown() return f:IsShown() end
    function frame:IsVisible() return f:IsVisible() end
    function frame:SetShown(v) if v then f:Show() else f:Hide() end end
    function frame:SetScale(e) f:SetScale(e) end
    function frame:GetScale() return f:GetScale() end
    function frame:SetPoint(...)
        -- Les ancrages relatifs a la fenetre elle-meme n'ont plus de sens.
        local _, rel = ...
        if rel == frame then return end
        f:SetPoint(...)
    end
    function frame:ClearAllPoints() f:ClearAllPoints() end
    function frame:StartMoving() f:StartMoving() end
    -- Lacher passe par le OnDragStop de la fenetre LCM : c'est lui qui retient
    -- la place.
    function frame:StopMovingOrSizing()
        local script = f:GetScript("OnDragStop")
        if script then script(f) else f:StopMovingOrSizing() end
    end
    function frame:SetFrameStrata(s) f:SetFrameStrata(s) end
    -- Une fenetre qui change de taille (l'atelier passe a 1280 x 760 apres
    -- coup) emmene son cadre avec elle.
    local SetSize, SetWidth, SetHeight = frame.SetSize, frame.SetWidth, frame.SetHeight
    function frame:SetSize(l, h)
        SetSize(frame, l, h)
        f:SetSize(l + 24, Haut(h))
    end
    function frame:SetWidth(l) SetWidth(frame, l) f:SetWidth(l + 24) end
    function frame:SetHeight(h)
        SetHeight(frame, h)
        f:SetHeight(Haut(h))
    end
    function frame:SetClampedToScreen(v) f:SetClampedToScreen(v) end
    -- Le glisser d'origine a capture la methode StartMoving de la fenetre
    -- Crossings AVANT l'habillage : il deplacerait le contenu dans son cadre.
    -- On le rebranche sur la fenetre LCM, qui retient sa place.
    if frame:GetScript("OnDragStart") then
        frame:SetScript("OnDragStart", function() f:StartMoving() end)
        frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    end
    -- Le titre de la couronne, pour qui veut le changer en cours de route.
    function frame:Titre(t) f:Titre(t) end
    return f
end
