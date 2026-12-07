-- Fausse interface : OnShow / OnHide se propagent aux enfants, comme en jeu.
setmetatable(M,{__index=function(_,k) if type(k)=='string' and k:match('^%u') then return function() end end end})
do
  local enfants={}
  local function ajoute(p,f) if p then enfants[p]=enfants[p] or {};table.insert(enfants[p],f) end end
  local creer=CreateFrame
  function CreateFrame(k,n,p) local f=creer(k,n,p);ajoute(p,f);return f end
  function M:SetParent(p)
    for i,f in ipairs(enfants[self.parent] or {}) do if f==self then table.remove(enfants[self.parent],i);break end end
    self.parent=p;ajoute(p,self)
  end
  local function visible(f) while f do if not rawget(f,'shown') then return false end;f=rawget(f,'parent') end;return true end
  local function annonce(f,ev)
    if f.scripts[ev] then f.scripts[ev](f) end
    for _,e in ipairs({unpack(enfants[f] or {})}) do if rawget(e,'shown') then annonce(e,ev) end end
  end
  function M:Show() if not rawget(self,'shown') then self.shown=true;if visible(self) then annonce(self,'OnShow') end end end
  function M:Hide() if rawget(self,'shown') then local v=visible(self);self.shown=false;if v then annonce(self,'OnHide') end end end
  function M:IsVisible() return visible(self) end
end
function M:GetScale() return 1 end

function M:SetEnabled(v) self.enabled=v end
function M:GetEffectiveScale() return 1 end
function M:GetFrameLevel() return 1 end
function M:GetFrameStrata() return 'HIGH' end
function M:GetLeft() return 0 end
function M:GetTop() return 1000 end
function M:IsMouseOver() return false end
function M:HasFocus() return false end
function M:GetVerticalScroll() return self.scroll or 0 end
function M:SetVerticalScroll(v) self.scroll=v end
function M:GetFontString() return nil end
function M:SetVertexOffset(i,x,y) self.vertex=self.vertex or {};self.vertex[i]={x,y} end
function M:SetRotation(v) self.rotation=v end
function UI.ApplyStrongLabel() end
function UI.ApplySoftText() end
math.atan2=math.atan2 or function(y,x) return math.atan(y,x) end
function GetTime() return 0 end
function GetCursorPosition() return 0,0 end
function wipe(t) for k in pairs(t) do t[k]=nil end return t end
function HideUIPanel(f) f:Hide() end
function InCombatLockdown() return false end
function GetBindingKey() end
function ClearOverrideBindings() end
POSE={0,0,0,1,0}
function UnitPosition() return POSE[2],POSE[1],0,POSE[4] end
function GetPlayerFacing() return POSE[3] end
C_Epsilon={GetPosition=function() return POSE[2],POSE[1],POSE[5],POSE[4] end}
OmegaHub={Print=function(m) print('  [chat] '..tostring(m)) end}
for _,f in ipairs({'Modules/ZoneGate/Version.lua','Modules/ZoneGate/Music/Manifest.lua','Modules/ZoneGate/Core.lua','Modules/ZoneGate/UI_Style.lua','Modules/ZoneGate/UI_Radar.lua','Modules/ZoneGate/UI_Banner.lua','Modules/ZoneGate/Studio.lua','Modules/ZoneGate/UI_Theme.lua','Modules/ZoneGate/UI_Studio.lua','Modules/ZoneGate/UI_Discovery.lua','Modules/ZoneGate/UI_Zones.lua','Modules/ZoneGate/UI_Panel.lua','Modules/ZoneGate/UI_Map.lua','Modules/ZoneGate/UI_Arcanum.lua'}) do
  local ok,err=pcall(dofile,f)
  if not ok then error(f..' : '..tostring(err),0) end
end
local ZG=ZoneGate
C_UnitAuras={GetPlayerAuraBySpellID=function() return nil end}
local function carre(sub,x,y,r) sub.points={{x=x-r,y=y-r},{x=x+r,y=y-r},{x=x+r,y=y+r},{x=x-r,y=y+r}};sub.regionReady=true;sub.mapID=1 end
local function etape(nom,fn) local ok,e=xpcall(fn,function(e) return tostring(e)..'\n'..debug.traceback() end);if not ok then error(nom..' : '..e,0) end end

etape('altitude du serveur',function() POSE={3,4,0,1,55};local x,y,_,map,z=ZG:GetPlayerPose();assert(x==3 and y==4 and map==1 and z==55,table.concat({tostring(x),tostring(y),tostring(map),tostring(z)},' ')) end)
local zone,foret,pays
etape('anciennes donnees Omega lues telles quelles',function()
  ZoneGateDB.zones.z_old={id='z_old',name='Vieille region',creator='Tester',places={pl_old={id='pl_old',zoneId='z_old',name='Vieux lieu',aliases={},grantedTo={}}},subZones={}}
  assert(ZG:GetZone('z_old') and #ZG:GetPlaceList('z_old')==1 and #ZG:GetLieuList('z_old')==1)
end)
etape('pays, region, lieu et sa zone',function()
  local c=ZG:CreateContinent('Terre');pays=ZG:CreateCountry('Pays',c.id);zone=ZG:CreateZone('Region',pays.id)
  foret=ZG:CreatePlace(zone.id,'Foret');assert(#ZG:GetPlaceAreas(foret.id)==1,'la zone nait avec le lieu')
  carre(ZG:GetPlaceAreas(foret.id)[1].sub,0,0,50)
end)
etape('contour de region',function() local sub=ZG:CreateRegionArea(zone.id);carre(sub,0,0,200);assert(#ZG:GetPlaceList(zone.id)==1,'le contour n est pas un lieu') end)
etape('batiment, pieces, etages',function()
  local b=ZG:CreateBuildingPlace(zone.id,foret.id,'Tour');carre(ZG:GetBatimentArea(b.id),0,0,20)
  local haut=ZG:CreateRoomPlace(b.id,'Etage',1);local sub=ZG:GetPlaceAreas(haut.id)[1].sub;carre(sub,0,0,10)
  POSE[5]=75;ZG:RecaptureSubZoneHeight(sub.id);ZG:SetSubZoneHeights(sub.id,2,5)
  ZG:ResetState();POSE={300,0,0,1,75};ZG:Tick();POSE={0,0,0,1,75};ZG:Tick()
  assert(ZG:NiveauDuJoueur()==1,'a l etage')
  assert(ZG.DansLaTranche(sub,75) and not ZG.DansLaTranche(sub,55))
end)
etape('frontiere soudee',function()
  local a=ZG:CreatePlace(zone.id,'A');local b=ZG:CreatePlace(zone.id,'B')
  local sa,sb=ZG:GetPlaceAreas(a.id)[1].sub,ZG:GetPlaceAreas(b.id)[1].sub;carre(sa,500,500,10);carre(sb,521,500,10)
  assert(ZG:WeldSeam(sa.id,{2,3},sb.id,{1,4}));ZG:MoveRegionPoint(sa.id,2,512,480);assert(sb.points[1].x==512 and sb.points[1].y==480,'les sommets bougent ensemble')
end)
etape('brouillard',function()
  assert(ZG:EstVu(1,5000,5000),'un auteur voit tout');for _,z in pairs(ZoneGateDB.zones) do z.creator='Autre' end
  assert(not ZG:EstVu(1,5000,5000));POSE={5000,5000,0,1,0};ZG:Tick();assert(ZG:EstVu(1,5000,5000) and not ZG:EstVu(1,5100,5000))
  for _,z in pairs(ZoneGateDB.zones) do z.creator='Tester' end
end)
etape('univers',function()
  local u=ZG:CreateUnivers('Monde');ZG:AddToUnivers(u.id,pays.id);assert(ZG:UniversDe(pays.id)==u.id and ZG:SetPlaceUnivers(u.id,pays.id,10,20))
end)
etape('synchronisation complete',function()
  function strsplit(sep,s) local t={};for v in (s..sep):gmatch('(.-)'..sep) do t[#t+1]=v end;return unpack(t) end
  -- L'auteur a appris la foret a Tester (en minuscules, comme tape a la main).
  ZG:FindPlace(foret.id).grantedTo={tester=true}
  local fil=ZG.PackState();assert(fil:match('^AUTEUR:Tester:Tester\n'),'le profil en tete')
  -- Recu d'un autre joueur : on rejoue le meme etat sous son profil a lui.
  fil=fil:gsub('^AUTEUR:[^\n]*','AUTEUR:Distant@Remote:Distant')
  ZoneGateDB={zones={},themes={},countries={},continents={},univers={}};ZG:GetDB();ZG.ApplyState(fil,'Remote')
  assert(ZG:GetZone(zone.id) and ZG:GetCountry(pays.id).continentId,'region et continent')
  assert(ZG:GetZone(zone.id).creator=='Distant@Remote','range sous le profil, pas sous l expediteur')
  assert(ZG:NomAuteur('Distant@Remote')=='Distant (Remote)',ZG:NomAuteur('Distant@Remote'))
  local tour=0;for _,p in pairs(ZG:GetZone(zone.id).places) do if p.batiment then tour=tour+1 end end;assert(tour==1,'batiment')
  assert(next(ZoneGateDB.univers),'univers recu')
end)
etape('la liste de l auteur fait foi, et la carte montre ce qu on sait',function()
  local recue=ZG:FindPlace(foret.id);assert(recue.listeConnaissances and ZG:GetZone(zone.id).listeConnaissances,'les listes voyagent')
  assert(ZG:KnowsPlaceName(recue),'appris par la liste, sans message')
  assert(not ZG:HasLearnedZoneName(zone.id),'la region ne lui a pas ete apprise')
  ZG:MarkLearnedZoneName(zone.id);assert(not ZG:HasLearnedZoneName(zone.id),'une copie locale ne contredit pas la liste')
  ZG:ForgetLearnedZoneName(zone.id)
  local state=ZG:PreparerBrouillard(1);assert(state and state.ready)
  assert(ZG:EstVu(1,30,30),'le lieu connu s ouvre dans le brouillard')
  assert(not ZG:EstVu(1,120,120),'le reste de la region reste dans le brouillard')
end)
etape('les noms des autres restent masques',function()
  ZG:GetZone(zone.id).listeConnaissances=nil -- auteur plus ancien : pas de liste
  assert(not ZG:HasLearnedZoneName(zone.id));ZG:MarkLearnedZoneName(zone.id);assert(ZG:HasLearnedZoneName(zone.id));ZG:ForgetLearnedZoneName(zone.id);assert(not ZG:HasLearnedZoneName(zone.id))
  assert(ZG:HasLearnedCountryName(pays.id),'les noms de pays restent visibles')
end)
etape('connaissances : un petit paquet a part, qui fait foi',function()
  local minuteries={};C_Timer={After=function(_,fn) minuteries[#minuteries+1]=fn end}
  local z=ZG:CreateZone('Secrete');local lieux={}
  for i=1,4 do lieux[i]=ZG:CreatePlace(z.id,'Lieu '..i) end
  assert(ZG:SendZoneGrant(z.id,'Alice') and ZG:SendZoneGrant(z.id,'Bob'))
  for i=1,3 do assert(ZG:SendPlaceGrant(lieux[i].id,'Tester')) end
  assert(#minuteries==1,'une seule diffusion pour toute la serie : '..#minuteries)
  local k=ZG.PackKnowledge()
  assert(k:match('^AUTEUR:Tester:Tester\nV:%x+:%d+\n'),'en-tete et empreinte : '..k)
  assert(k:find('\nN:Alice:',1,true) and k:find('\nN:Bob:',1,true) and k:find('\nN:Tester:',1,true),'une ligne par joueur')
  assert(not k:find(z.id,1,true),'aucun identifiant ne voyage')
  local n=tonumber(k:match('\nV:%x+:(%d+)'));local masque=k:match('\nN:Alice:([^\n]*)')
  assert(#masque==math.ceil(n/6),'six lieux par caractere : '..#masque..' pour '..n)
  assert(#k<200,'un seul message : '..#k)
  -- Chez un joueur : le meme paquet, venu d'un autre auteur qui a les memes lieux.
  for _,zz in pairs(ZoneGateDB.zones) do if zz.creator=='Tester' then zz.creator='Mj@Ailleurs' end end
  lieux[4].grantedTo={Tester=true} -- une ancienne copie, que l'auteur ne confirme pas
  local recu=(k:gsub('^AUTEUR:[^\n]*','AUTEUR:Mj@Ailleurs:Mj'))
  assert(ZG.ApplyKnowledge(recu,'Ailleurs'),'meme liste, meme empreinte')
  assert(ZG:KnowsPlaceName(lieux[1]) and ZG:KnowsPlaceName(lieux[3]),'appris par le masque')
  assert(not ZG:KnowsPlaceName(lieux[4]),'ce que la fiche de l auteur ne dit pas n est pas su')
  assert(not ZG:HasLearnedZoneName(z.id) and z.grantedTo.Alice and z.grantedTo.Bob,'la region n a ete apprise qu a Alice et Bob')
  -- Un lieu de plus chez le joueur : les numeros ne correspondent plus, le paquet est ignore.
  z.places.intrus={id='intrus',zoneId=z.id,name='Intrus',aliases={}}
  lieux[1].grantedTo={}
  assert(not ZG.ApplyKnowledge(recu,'Ailleurs') and not ZG:KnowsPlaceName(lieux[1]),'empreinte differente : rien n est lu')
  z.places.intrus=nil
  -- Faire oublier : le paquet suivant n'a plus la ligne.
  assert(ZG.ApplyKnowledge((recu:gsub('\nN:[^\n]*','')),'Ailleurs') and not ZG:KnowsPlaceName(lieux[3]),'oublie')
  -- Jamais un de mes profils, d'ou qu'il vienne.
  assert(not ZG.ApplyKnowledge('AUTEUR:Tester:Tester\nV:0:0','Pirate'))
  for _,zz in pairs(ZoneGateDB.zones) do if zz.creator=='Mj@Ailleurs' then zz.creator='Tester' end end
  C_Timer=nil
end)
etape('/oche clean : le joueur repart de zero sur la carte',function()
  local minuteries={};C_Timer={After=function(_,fn) minuteries[#minuteries+1]=fn end,NewTicker=function() return {Cancel=function() end} end}
  SlashCmdList=SlashCmdList or {};OmegaHub.SetModuleLoaded=OmegaHub.SetModuleLoaded or function() end
  ZG:Enable()
  local z=ZG:CreateZone('Nettoyee');local avant={}
  for id,zz in pairs(ZoneGateDB.zones) do avant[id]=zz.creator;zz.creator='Autre' end
  POSE={7000,7000,0,1,0};ZG:Tick();assert(ZG:EstVu(1,7000,7000),'le pas ouvre le brouillard')
  ZG:MarkLearnedZoneName(z.id);assert(ZG:HasLearnedZoneName(z.id))
  -- Un lieu que la fiche du MJ m'apprend : ouvert sur la carte.
  local function lieuConnu(nom,x)
    z.creator='Tester';local l=ZG:CreatePlace(z.id,nom);local a=ZG:GetPlaceAreas(l.id)[1].sub;z.creator='Autre'
    a.points={{x=x,y=x},{x=x+30,y=x},{x=x+30,y=x+30},{x=x,y=x+30}};a.regionReady=true;a.mapID=1
    l.grantedTo,l.listeConnaissances={Tester=true},true;return l
  end
  lieuConnu('Connu du MJ',8000);ZG:SavoirChange();ZG:PreparerBrouillard(1)
  assert(ZG:EstVu(1,8015,8015),'le lieu appris s ouvre')
  POSE={0,-9000,0,1,0} -- loin de tout, pour que le pas suivant n'ouvre rien
  SlashCmdList.OZONEGATE('clean')
  assert(not ZG:EstVu(1,7000,7000),'brouillard efface')
  assert(not ZG:HasLearnedZoneName(z.id),'nom appris efface')
  ZG:PreparerBrouillard(1)
  assert(not ZG:EstVu(1,8015,8015),'apres clean, meme un lieu de la fiche du MJ reste dans le brouillard')
  lieuConnu('Appris ensuite',8100);ZG:SavoirChange();ZG:PreparerBrouillard(1)
  assert(ZG:EstVu(1,8115,8115) and not ZG:EstVu(1,8015,8015),'ce que le MJ apprend ensuite s ouvre, le reste non')
  for id,c in pairs(avant) do if ZoneGateDB.zones[id] then ZoneGateDB.zones[id].creator=c end end
  ZG:Disable();C_Timer=nil
end)
etape('profils d auteur',function()
  ZoneGateCharDB.profil=nil;local cle,nom=ZG:ProfilActif();assert(cle=='Tester' and nom=='Tester','profil repris au nom du personnage')
  local z=ZG:CreateZone('Du perso');assert(z.creator=='Tester')
  local campagne=ZG:CreerProfil('Campagne:Nord');assert(campagne=='CampagneNord@Tester',tostring(campagne))
  assert(not ZG:EstMien(z.creator) and ZG:EstMien(ZG:CreateZone('De campagne').creator),'les cartes suivent le profil')
  assert(not ZG:RenameZone(z.id,'X') and ZG:GetZone(z.id).name=='Du perso','une carte d un autre profil ne se modifie pas')
  assert(ZG:RenommerProfil(campagne,'Campagne du Nord') and ZG:NomAuteur(campagne)=='Campagne du Nord')
  local fil=ZG.PackState();assert(fil:match('^AUTEUR:CampagneNord@Tester:Campagne du Nord\n'),'en-tete du profil actif')
  assert(not fil:find('Du perso',1,true),'seules les cartes du profil actif partent')
  -- Un autre joueur ne reecrit jamais un de mes profils.
  ZG.ApplyState('AUTEUR:Tester:Tester\nCOUNTRY:faux:Faux','Pirate');assert(not ZG:GetCountry('faux'))
  assert(not ZG:SupprimerProfil(campagne),'un profil qui porte des cartes reste')
  assert(ZG:UtiliserProfil('Tester') and ZG:EstMien(z.creator))
  local vide=ZG:CreerProfil('Vide');ZG:UtiliserProfil('Tester');assert(ZG:SupprimerProfil(vide) and #ZG:GetProfils()==2)
end)
etape('ecrans du panneau',function()
  local z=ZG:CreateZone('Mienne');local l=ZG:CreatePlace(z.id,'Lieu');local c=ZG:CreateCountry('Mien')
  local p=ZoneGatePanel;p:Toggle();assert(p:IsShown())
  for _,m in ipairs({{'country','countryId',c.id},{'zone','zoneId',z.id},{'place','placeId',l.id}}) do p.mode=m[1];p[m[2]]=m[3];p:RefreshAll() end
end)
etape('univers dans la fiche continent',function()
  local p=ZoneGatePanel;local c=ZG:CreateContinent('Terres');local u=ZG:CreateUnivers('Cosmos');p.mode='continent';p.continentId=c.id;p:RefreshAll()
  p.cont.univers.onSelect(u.id);assert(ZG:UniversDe(c.id)==u.id and p.cont.univers:GetText()=='Cosmos');p.cont.univers.onSelect('');assert(not ZG:UniversDe(c.id))
end)
etape('carte du joueur',function() ZG:ShowRegionMap();assert(ZoneGateRegionMap:IsShown());ZoneGateRegionMap:Draw();ZoneGateRegionMap.scripts.OnUpdate(ZoneGateRegionMap,.2) end)
etape('bannieres',function() assert(#ZG.StudioPresets==42,#ZG.StudioPresets);ZG:ShowBanner('Titre','Sous',ZG:StudioPresetTheme(ZG.StudioPresets[#ZG.StudioPresets])) end)
print('OK: continents, univers, bâtiments et étages, frontières soudées, brouillard, synchronisation, écrans, bannières')
