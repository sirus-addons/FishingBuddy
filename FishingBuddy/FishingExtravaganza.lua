-- Support for the Extravaganza
--
-- Map support liberally borrowed from GuildMap, by Bru on Blackhand

FishingBuddy.Extravaganza = {};

local Crayon = LibStub("LibCrayon-3.0");
local FL = LibStub("LibFishing-1.0");
local LT = LibStub("LibTourist-3.0");
local BZ = LibStub("LibBabble-Zone-3.0"):GetLookupTable();
local Astrolabe = DongleStub("FishingBuddy-Astrolabe-0.4");

local UPDATETIME_SCHOOLS = 0.2;
local UPDATETIME_COUNTER = 20.0;
local NUMMINIPOIS = 10;
local ICONPATH = "Interface\\AddOns\\FishingBuddy\\Icons\\";

local UpdateTimer = 0;

-- the actual names don't matter, except to help make sure I've got 'em all
local ExtravaganzaFish = {};
ExtravaganzaFish[19807] = "Speckled Tastyfish";
ExtravaganzaFish[19806] = "Dezian Queenfish";
ExtravaganzaFish[19805] = "Keefer's Angelfish";
-- makes you wonder what item 19804 is, doesn't it...
ExtravaganzaFish[19803] = "Brownell's Blue Striped Racer";

FishingBuddy.Extravaganza.Fish = ExtravaganzaFish;

local ContestIsOver;

local CurrentContest;
local Contests = {};
Contests[1] = {
   ["day"] = 1,
   ["hour"] = 14,
   ["dur"] = 2,
   ["fishid"] = 19807,
   ["count"] = 40,
   ["continent"] = BZ["Eastern Kingdoms"],
   ["zone"] = BZ["Stranglethorn Vale"],
   ["kind"] = FL.SCHOOL_TASTY,
   ["setting"] = "STVTimer",
   ["name"] = FBConstants.EXTRAVAGANZA,
};

Contests[2] = {
   ["day"] = 7,
   ["hour"] = 14,
   ["dur"] = 1,
   ["fishid"] = 50289,
   ["count"] = 1,
   ["continent"] = BZ["Northrend"],
   -- ["zone"] -- any zone in Northrend
   ["kind"] = FL.SCHOOL_FISH,  -- normal fish pools
   ["setting"] = "DerbyTimer",
   ["name"] = FBConstants.DERBY,
};

local FBGetSettingBool = FishingBuddy.GetSettingBool;
local function GetSettingBool(setting)
   if (FBGetSettingBool("ContestSupport")) then
      return FBGetSettingBool(setting);
   end
   -- return nil;
end

-- let an external entity forcibly mark a school
FishingBuddy.Extravaganza.MarkSchool = function()
   local zone, subzone = FishingBuddy.GetZoneInfo();
   if ( zone == FBConstants.STVZONENAME ) then
      FishingBuddy.Schools.AddFishingSchool(FL.SCHOOL_TASTY, 19807, zone);
   end
end

local function ExtravaganzaHijackCheck()
   if ( FishingBuddy.NormalHijackCheck() ) then
      -- also check to make sure we're over a pool
      return FL:IsFishingPool();
   end
end

local function IsContestZone()
   if ( CurrentContest ) then
      local zone,_ = FishingBuddy.GetZoneInfo();
      local landmass = LT:GetContinent(zone);
      return ( landmass == CurrentContest.continent and
               (not CurrentContest.zone or CurrentContest.zone == zone) );
   end
   -- return nil;
end


-- keep track of the pools we want to see
local iconcache = {};
local function GetFreePoolIcon()
   local pdx;
   for idx=#iconcache,1,-1 do
      if (not iconcache[idx].inuse ) then
         pdx = idx;
      end
   end
   if ( not pdx ) then
      pdx = #iconcache + 1;
      local pool = CreateFrame("BUTTON", "FBIcon"..pdx, Minimap);
      pool:SetWidth(20);
      pool:SetHeight(20);
      local tex = pool:CreateTexture("FBIcon"..pdx.."Texture", "OVERLAY");
      tex:SetTexture("Interface\\Minimap\\ObjectIcons");
      tex:SetTexCoord(0.75, 0.875, 0.5, 1.0);
      tex:SetAllPoints();
      pool:SetNormalTexture(tex);
      pool.tex = tex;
      tinsert(iconcache, pool);
      pdx = #iconcache;
   end
   iconcache[pdx].inuse = true;
   return iconcache[pdx];
end

local lx, ly;
local contestpools = {};
local function CollectContestPools()
   for _, pool in ipairs(contestpools) do
      if ( pool.icon ) then
         Astrolabe:RemoveIconFromMinimap(pool.icon);
         pool.icon.inuse = nil;
      end
   end
   lx, ly = nil, nil;
   contestpools = {};
   if ( CurrentContest ) then
      local kind = CurrentContest.kind;
      local zone,_ = FishingBuddy.GetZoneInfo();
      local schools = FishingBuddy.Schools.GetSchools(zone);
      for idx=1,table.getn(schools) do
         local t = schools[idx];
         if ( t.kind == kind and type(t.x) == "number" and type(t.y) == "number" and
              (not t.mapID or t.mapID == C_Map.GetBestMapForUnit("player")) ) then
            local info = {};
            info.x = t.x;
            info.y = t.y;
            info.dist = 9999;
            info.icon = nil;
            tinsert(contestpools, info);
         end
      end
   end
end

local function GetNearestTen()
   if ( IsContestZone() ) then
      local kind = CurrentContest.kind;
      local zone,_ = FishingBuddy.GetZoneInfo();
      local schools = FishingBuddy.Schools.GetSchools(zone);
      local C, Z, x, y = Astrolabe:GetCurrentPlayerPosition();
      if ( not C ) then return end
      if ( lx ) then
         local dist,_,_ = Astrolabe:ComputeDistance(C, Z, lx, ly, C, Z, x, y);
         if ( dist and dist < 10 ) then
            return contestpools, C, Z, false;
         end
      end

      for idx,t in ipairs(contestpools) do
         local d,_,_ = Astrolabe:ComputeDistance(C, Z, x, y, C, Z, t.x, t.y);
         t.dist = d or math.huge;
      end
      table.sort(contestpools, function(a, b) return a.dist < b.dist; end);
      lx = x;
      ly = y;
      return contestpools, C, Z, true;
   end
   -- return nil;
end

local function RemovePool(pool)
   Astrolabe:RemoveIconFromMinimap(pool);
   pool.inuse = nil;
end

local function HidePools()
   for _, t in ipairs(contestpools) do t.icon = nil; end
   for _,pool in ipairs(iconcache) do
      RemovePool(pool);
   end
   lx = nil;
end

local function CleanPools(start, pools)
   for idx=start,#pools do
      local t = pools[idx];
      if ( t.icon ) then
         RemovePool(t.icon);
         t.icon = nil;
      end
   end
end

local function ShowPools()
   if ( IsContestZone() and GetSettingBool("ShowPools") ) then
      local pools, C, Z, changed = GetNearestTen();
      if ( not pools ) then
         HidePools();
      elseif ( changed ) then
         CleanPools(11, pools);
         local limit = 10;
         if ( limit > #pools ) then
            limit = #pools;
         end
         for idx=1,limit do
            local t = pools[idx];
            local icon = t.icon or GetFreePoolIcon();
            Astrolabe:PlaceIconOnMinimap( icon, C, Z, t.x, t.y );
            if ( Astrolabe:IsIconOnEdge(icon) ) then
               icon.tex:SetVertexColor(1, 1, 1, 0.1);
            else
               icon.tex:SetVertexColor(1, 1, 1, 0.2);
            end
            t.icon = icon;
         end
         CleanPools(limit+1, pools);
      end
   end
end

-- Should we display the extravaganza message?
local function IsTime(activate)
   local last = CurrentContest;
   CurrentContest = nil;
   if ( FishingBuddy.IsLoaded() ) then
      local hour,minute = GetGameTime();
      local weekday, _, _, _ = CalendarGetDate();
      for idx=1,#Contests do
         local c = Contests[idx];
         if ( GetSettingBool(c.setting) ) then
            if ( weekday == c.day ) then
               local s = c.hour - 2;
               local e = c.hour + c.dur;
               if ( hour >= s and hour < e ) then
                  CurrentContest = c;
               end
            end
         end
      end
   end
   if ( last ~= CurrentContest ) then ContestIsOver = nil; end
   if ( CurrentContest ) then
      if ( activate ) then
         UpdateTimer = 0;
         if ( IsContestZone() ) then
            FishingExtravaganzaFrame:RegisterEvent("CHAT_MSG_MONSTER_YELL");
         else
            FishingExtravaganzaFrame:UnregisterEvent("CHAT_MSG_MONSTER_YELL");
         end
         FishingExtravaganzaFrame:Show();
         CollectContestPools();
         ShowPools();
      end
      if ( GetSettingBool("STVPoolsOnly") and IsContestZone() ) then
         FishingBuddy.SetHijackCheck(ExtravaganzaHijackCheck);
      else
         FishingBuddy.SetHijackCheck();
      end
      if ( not GetSettingBool("ShowPools") ) then
         HidePools();
      end
      return true;
   else
      HidePools();
      FishingBuddy.SetHijackCheck();
      FishingExtravaganzaFrame:UnregisterEvent("CHAT_MSG_MONSTER_YELL");
      FishingExtravaganzaFrame:Hide();
   end
   -- return nil;
end
FishingBuddy.Extravaganza.IsTime = IsTime;

-- Check for mouse down event for dragging frame.
FishingBuddy.Extravaganza.OnDragStart = function(self, button)
   if (button == "LeftButton") then
      self:StartMoving();
      self.isMoving = true;
   end
end

-- Check for drag stop event to stop dragging.
FishingBuddy.Extravaganza.OnDragStop = function(self, button)
   if (self.isMoving) then
      self:StopMovingOrSizing();
      self.isMoving = false;
   end
end

local ExtravaganzaEvents = {}
ExtravaganzaEvents[FBConstants.ADD_FISHIE_EVT] = function(id, name, ...)
   if ( CurrentContest and CurrentContest.fishid == id ) then
      UpdateTimer = 0;
      for _,contest in ipairs(Contests) do
         local _,_,_,_,_,n = FishingBuddy.GetFishie(contest.fishid);
         if ( n ) then
            contest.fishname = n;
         end
      end
   end
end

ExtravaganzaEvents[FBConstants.ADD_SCHOOL_EVT] = function(kind, fishid, zidx, x, y)
   if ( CurrentContest and kind == CurrentContest.kind ) then
      CollectContestPools();
   end
end

ExtravaganzaEvents[FBConstants.OPT_UPDATE_EVT] = function(changed)
   IsTime(true);
end

-- Handle watching the loot
FishingBuddy.Extravaganza.OnLoad = function(self)
   self:RegisterEvent("PLAYER_LOGIN");
   self:RegisterEvent("ZONE_CHANGED_NEW_AREA");
   self:RegisterEvent("VARIABLES_LOADED");

   C_Timer.NewTicker(60, function()
      if ( not self:IsShown() and GetSettingBool("ContestSupport") ) then IsTime(true); end
   end);
   self:RegisterForDrag("LeftButton");
   self:Hide();

   FishingBuddy.API.RegisterHandlers(ExtravaganzaEvents);
end

FishingBuddy.Extravaganza.OnShow = function(self)
   -- check each of the bags on the player
   UpdateTimer = 0;
   FishingBuddy.Extravaganza.OnUpdate(self, 0);
end

FishingBuddy.Extravaganza.OnHide = function(self)
   if ( FishingExtravaganzaPOIUpdate and
        FishingExtravaganzaPOIUpdate:IsVisible() ) then
      FishingExtravaganzaPOIUpdate:Hide();
   end
end

FishingBuddy.Extravaganza.OnEvent = function(self, event, ...)
   if ( event == "CHAT_MSG_MONSTER_YELL" ) then
      local text = ...;
      local pattern = FBConstants.RIGGLE_BASSBAIT:match(": (.+)") or FBConstants.RIGGLE_BASSBAIT;
      pattern = pattern:gsub("%%a", "%%S");
      if ( text and text:find(pattern) ) then
         ContestIsOver = true;
         UpdateTimer = 0;
      end
   elseif ( event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_LOGIN" ) then
      IsTime(true);
      if ( not IsContestZone() ) then HidePools(); end
   elseif ( event == "VARIABLES_LOADED" ) then
      for _,contest in ipairs(Contests) do
         local _,_,_,_,_,n = FishingBuddy.GetFishie(contest.fishid);
         if ( n ) then
            contest.fishname = n;
         end
      end
      
      IsTime(true);
      self:UnregisterEvent("VARIABLES_LOADED");
   end
end

FishingBuddy.Extravaganza.OnUpdate = function(self, elapsed)
   UpdateTimer = UpdateTimer - elapsed;
   if ( UpdateTimer > 0 ) then return end
   if ( IsTime() ) then
      if ( not self:IsShown() ) then
         self:Show();
      end
      if ( UpdateTimer <= 0 ) then
             local numCaught = GetItemCount(CurrentContest.fishid);
         local hour,minute = GetGameTime();
         local minleft;
         local checkhour = CurrentContest.hour;
         local cname = CurrentContest.name;
         local line;
         local contestNow = false;
         if ( hour >= checkhour ) then
            if ( ContestIsOver ) then
               line = FBConstants.FATLADYSINGS;
            else
               line = FBConstants.TIMELEFT;
            end
            line = line..FBConstants.DASH.." |cff";
            line = line..Crayon:GetThresholdHexColor(numCaught/CurrentContest.count);
            line = line..FBConstants.FISHCAUGHT.."|r";
            checkhour = checkhour + CurrentContest.dur;
            contestNow = true;
         else
            line = FBConstants.TIMETOGO;
         end
         minleft = (checkhour - hour)*60 - minute;
         if ( minleft >= 0 ) then
            if ( minleft < 10 ) then
               FishingExtravaganzaFrameText:SetTextColor(1.0, 0.1, 0.1);
            else
               FishingExtravaganzaFrameText:SetTextColor(0.1, 1.0, 0.1);
            end
            local mod = math.fmod;
            local fishname = CurrentContest.fishname;
            if ( not fishname ) then
               fishname = FBConstants.FISH;
            end
            line = string.format(line, cname, minleft/60, mod(minleft, 60), numCaught, fishname);
            FishingExtravaganzaFrameText:SetText(line);
            local width = FishingExtravaganzaFrameText:GetWidth();
            self:SetWidth(width + 16);
         end
         if ( IsContestZone() ) then
            UpdateTimer = UPDATETIME_SCHOOLS;
            ShowPools();
         else
            UpdateTimer = UPDATETIME_COUNTER;
            HidePools();
         end
      end
   else
      HidePools();
      self:Hide();
   end
end

local function tonil(x)
   if ( x == nil) then
      return "nil";
   else
      return ""..x;
   end
end

local start = 0;
-- debugging routines
FishingBuddy.Extravaganza.Debug = function(day, hour, zone, continent)
FishingBuddy.Debug("Contest debug: %q %q %s %s", tonil(continent), tonil(zone), tonil(day), tonil(hour));
   -- Contests[1].zone = zone;
   -- Contests[1].continent = continent;
   Contests[1].day = day;
   Contests[1].hour = hour;
   Contests[2].day = day;
   Contests[2].hour = hour;
   IsTime(true);
end

-- eventually, display what fish you caught here
FishingBuddy.Extravaganza.MiniMap_OnEnter = function(self)
end

FishingBuddy.Commands[FBConstants.TIMER] = {};
FishingBuddy.Commands[FBConstants.TIMER].help = FBConstants.TIMERRESET_HELP;
FishingBuddy.Commands[FBConstants.TIMER].func =
   function(what)
      if ( what == FBConstants.RESET ) then
         FishingExtravaganzaFrame:ClearAllPoints();
         FishingExtravaganzaFrame:SetPoint("CENTER", "UIParent", "CENTER", 0, 0);
      end
      return true;
   end;

-- test the extravaganze school marking functions
-- need to expand this for 1.9 if we can tell automatically
FishingBuddy.Commands["mark"] = {};
FishingBuddy.Commands["mark"].func =
   function(what, ...)
      if ( what == "reset" ) then
         FishingBuddy_Info["FishSchools"] = nil;
      elseif ( what == "debug" ) then
         local hour,_ = GetGameTime();
         local weekday, _, _, _ = CalendarGetDate();
         local zone,_ = FishingBuddy.GetZoneInfo();
         local landmass = LT:GetContinent(zone);
         FishingBuddy.Extravaganza.Debug(weekday, hour, zone, landmass);
      elseif ( what == "test" ) then
         local mapID, x, y = FishingBuddy.Schools.GetCastPosition();
         if ( mapID ) then
            Astrolabe:PlaceIconOnMinimap(GetFreePoolIcon(), mapID, 0, x, y);
         end
      else
         FishingBuddy.Extravaganza.MarkSchool();
      end
      return true;
   end;

