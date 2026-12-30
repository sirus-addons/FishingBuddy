-- FishingBuddy
--
-- Everything you wanted support for in your fishing endeavors

local gotSetupDone = false;
local lastVersion;
local playerName;
local realmName;

local zmto = FishingBuddy.ZoneMarkerTo;
local zmex = FishingBuddy.ZoneMarkerEx;

local function tablecount(tab)
   local n = 0;
   for k,v in pairs(tab) do
      n = n + 1;
   end
   return n;
end
FishingBuddy.tablecount = tablecount;

FishingBuddy.IsLoaded = function()
   return gotSetupDone;
end

-- if the old information is still there, then we might not have per
-- character saved info, so let's save it away just in case. It'll go
-- away the second time we load the add-on
FishingBuddy.SavePlayerInfo = function()
   if ( FishingBuddy_Info[realmName] and
        FishingBuddy_Info[realmName]["Settings"] and
        FishingBuddy_Info[realmName]["Settings"][playerName] ) then
      local tabs = { "Settings", "Outfit", "WasWearing" };
      for _,tab in pairs(tabs) do
         if ( FishingBuddy_Player[tab] ) then
            local data = FishingBuddy_Info[realmName];
            data[tab] = data[tab] or {};
            data[tab][playerName] = {};
            for k,v in pairs(FishingBuddy_Player[tab]) do
               data[tab][playerName][k] = v;
            end
         end
      end
   end
end

local FishingInit = {};

local function copytable(tab, level)
   local t = {};
   if (tab) then
      level = level or 10000;
      for k,v in pairs(tab) do
         if ( type(v) == "table" and level > 0 ) then
            t[k] = FishingInit.copytable(v, level - 1);
         else
            t[k] = v;
         end
      end
   end
   return t;
end
FishingInit.copytable = copytable;

FishingInit.CopyFishingHoles = function()
   local sorted = FishingBuddy.SortedZones;
   local zonecount = table.getn(sorted);

   local fh = {};
   local fbfh = FishingBuddy_Info[GetLocale()]["FishingHoles"];
   for i=1,zonecount,1 do
      local zone = sorted[i];
      local subsorted = FishingBuddy.SortedByZone[zone];
      if ( subsorted ) then
         local subcount = table.getn(subsorted);
         for s=1,subcount,1 do
            local subzone = subsorted[s];
            local where = FishingBuddy.GetZoneIndex(zone, subzone, true);
            local _, total = FishingBuddy.FishCount(where);
            if ( fbfh[where] and total > 0) then
               if ( not fh[zone] ) then
                  fh[zone] = {};
               end
               if ( not fh[zone][subzone] ) then
                  fh[zone][subzone] = {};
               end
               for fishid,count in pairs(fbfh[where]) do
                  fh[zone][subzone][fishid] = count;
               end
            end
         end
      end
   end
   return fh;
end

FishingInit.CopyFishSchools = function()
   local schools = {};
   if ( FishingBuddy_Info["FishSchools"] ) then
      for zidx,holes in pairs(FishingBuddy_Info["FishSchools"]) do
         local zone = FishingBuddy_Info["ZoneIndex"][zidx];
         schools[zone] = copytable(holes);
      end
   end
   return schools;
end

-- Fill in the player name and realm
FishingInit.SetupNameInfo = function()
   playerName = UnitName("player");
   realmName = GetRealmName();
   return playerName, realmName;
end

FishingInit.CheckPlayerInfo = function()
   local tabs = { "Settings", "Outfit", "WasWearing" };
   if ( not FishingBuddy_Player ) then
      FishingBuddy_Player = {};
      for _,tab in pairs(tabs) do
         FishingBuddy_Player[tab] = { };
      end
      if ( FishingBuddy_Info[realmName] and
           FishingBuddy_Info[realmName]["Settings"] and
           FishingBuddy_Info[realmName]["Settings"][playerName] ) then
         for _,tab in pairs(tabs) do
            if ( FishingBuddy_Info[realmName][tab] and
                 FishingBuddy_Info[realmName][tab][playerName] ) then
               for k,v in pairs(FishingBuddy_Info[realmName][tab][playerName]) do
                  FishingBuddy_Player[tab][k] = v;
               end
            end
         end
      end
   elseif ( FishingBuddy_Info[realmName] and
           FishingBuddy_Info[realmName]["Settings"] ) then
      -- the saved information is there, kill the old stuff
      for _,tab in pairs(tabs) do
         if ( FishingBuddy_Info[realmName][tab] ) then
            FishingBuddy_Info[realmName][tab][playerName] = nil;
            -- Duh, table.getn doesn't work because there
            -- aren't any integer keys in this table
            if ( next(FishingBuddy_Info[realmName][tab]) == nil ) then
               FishingBuddy_Info[realmName][tab] = nil;
            end
         end
      end
      if ( next(FishingBuddy_Info[realmName]) == nil ) then
         FishingBuddy_Info[realmName] = nil;
      end
   end
end

FishingInit.CheckPlayerSetting = function(setting, defaultvalue)
   if ( not FishingBuddy_Player["Settings"] ) then
      FishingBuddy_Player["Settings"] = { };
   end
   if ( not FishingBuddy_Player["Settings"][setting] ) then
      FishingBuddy_Player["Settings"][setting] = defaultvalue;
   end
end

FishingInit.CheckGlobalSetting = function(setting, defaultvalue)
   if ( not FishingBuddy_Info[setting] ) then
      if ( not defaultvalue ) then
         FishingBuddy_Info[setting] = {};
      else
         FishingBuddy_Info[setting] = defaultvalue;
      end
   end
end

FishingInit.CheckRealm = function()
   local tabs = { "Settings", "Outfit", "WasWearing" };
   for _,tab in pairs(tabs) do
      if ( FishingBuddy_Info[tab] ) then
         local old = FishingBuddy_Info[tab][playerName];
         if ( old ) then
            if ( not FishingBuddy_Info[realmName] ) then
               FishingBuddy_Info[realmName] = { };
               for _,tab in pairs(tabs) do
                  FishingBuddy_Info[realmName][tab] = { };
               end
            end

            local realm = FishingBuddy_Info[realmName];
            realm[tab] = realm[tab] or {};
            realm[tab][playerName] = realm[tab][playerName] or {};
            for k, v in pairs(old) do
               if ( realm[tab][playerName][k] == nil ) then realm[tab][playerName][k] = v; end
            end
            FishingBuddy_Info[tab][playerName] = nil;
         end

         -- clean out cruft, if we have some
         FishingBuddy_Info[tab][UNKNOWNOBJECT] = nil;
         FishingBuddy_Info[tab][UKNOWNBEING] = nil;

         -- Duh, table.getn doesn't work because there
         -- aren't any integer keys in this table
         if ( next(FishingBuddy_Info[tab]) == nil ) then
            FishingBuddy_Info[tab] = nil;
         end
      end
   end
end

FishingInit.SetupZoneMapping = function()
   if ( not FishingBuddy_Info["ZoneIndex"] ) then
      FishingBuddy_Info["ZoneIndex"] = {};
   end
   if ( not FishingBuddy.SubZones ) then
      FishingBuddy.SubZones = {};
   end
end

local function RepairZones()
   local info = FishingBuddy_Info;
   local indices, seen, zones = {}, {}, {};
   for old, name in ipairs(info.ZoneIndex) do
      if ( not seen[name] ) then
         tinsert(zones, name);
         seen[name] = #zones;
      end
      indices[old] = seen[name];
   end
   if ( #zones == #info.ZoneIndex ) then return end

   local repaired = {};
   for loc in pairs(info.Locales) do
      local data = info[loc];
      if ( data and data.SubZones ) then
         local markers, lookup = {}, {};
         local subs, totals, skills, holes = {}, {}, {}, {};
         for old, new in ipairs(indices) do
            local from, to = zmto(old, 0), zmto(new, 0);
            markers[from] = to;
            lookup[new] = lookup[new] or {};
            for i=1,data.SubZones[from] or 0 do
               local sub = data.SubZones[from+i];
               if ( sub ) then
                  if ( not lookup[new][sub] ) then
                     subs[to] = (subs[to] or 0) + 1;
                     if ( subs[to] >= 1000 ) then return end
                     lookup[new][sub] = to + subs[to];
                     subs[lookup[new][sub]] = sub;
                  end
                  markers[from+i] = lookup[new][sub];
               end
            end
         end
         for old, count in pairs(data.FishTotals or {}) do
            local marker = markers[old];
            if ( not marker ) then return end
            totals[marker] = (totals[marker] or 0) + count;
         end
         for old, skill in pairs(data.FishingSkill or {}) do
            local marker = markers[old];
            if ( not marker ) then return end
            if ( not skills[marker] or skills[marker] == 0 or (skill > 0 and skill < skills[marker]) ) then
               skills[marker] = skill;
            end
         end
         for old, fish in pairs(data.FishingHoles or {}) do
            local marker = markers[old];
            if ( not marker ) then return end
            holes[marker] = holes[marker] or {};
            for id, count in pairs(fish) do
               holes[marker][id] = (holes[marker][id] or 0) + count;
            end
         end
         repaired[loc] = { SubZones = subs, FishTotals = totals, FishingSkill = skills, FishingHoles = holes };
      end
   end
   local schools = {};
   for old, entries in pairs(info.FishSchools or {}) do
      local new = indices[old];
      if ( not new ) then return end
      schools[new] = schools[new] or {};
      for _, entry in pairs(entries) do tinsert(schools[new], entry); end
   end
   info.ZoneIndex = zones;
   if ( info.FishSchools ) then info.FishSchools = schools; end
   for loc, data in pairs(repaired) do
      for key, value in pairs(data) do info[loc][key] = value; end
   end
   FishingBuddy.ResetMappings();
end

FishingInit.UpdateFishingDB = function()
   local version = tonumber(FishingBuddy_Info["Version"]);
   if ( not version ) then
      version = 8700; -- be really old
   end

   local loc = GetLocale();
   if ( version < 9701 ) then
      if ( FishingBuddy_Info["SubZones"] and not FishingBuddy_Info[loc] ) then
         FishingBuddy_Info[loc] = {};
         FishingBuddy_Info[loc]["SubZones"] = copytable(FishingBuddy_Info["SubZones"]);
         FishingBuddy_Info[loc]["FishTotals"] = copytable(FishingBuddy_Info["FishTotals"]);
         FishingBuddy_Info[loc]["FishingSkill"] = copytable(FishingBuddy_Info["FishingSkill"]);
         FishingBuddy_Info[loc]["FishingHoles"] = copytable(FishingBuddy_Info["FishingHoles"]);
         FishingBuddy_Info["SubZones"] = nil;
         FishingBuddy_Info["FishTotals"] = nil;
         FishingBuddy_Info["FishingSkill"] = nil;
         FishingBuddy_Info["FishingHoles"] = nil;
      end
      for id,info in pairs(FishingBuddy_Info["Fishies"]) do
         if ( info.name ) then
            info[loc] = info.name;
            info.name = nil;
         end
      end
   end

   if ( version < 9701 ) then
      if ( FishingBuddy_Player["Settings"]["ClickToSwitch"] == true ) then
         FishingBuddy_Player["Settings"]["ClickToSwitch"] = 1;
      end
      if ( FishingBuddy_Player["Settings"]["MinimapClickToSwitch"] == true ) then
         FishingBuddy_Player["Settings"]["MinimapClickToSwitch"] = 1;
      end
   end

   local locales = FishingBuddy_Info.Locales or {};
   for key, value in pairs(FishingBuddy_Info) do
      if ( type(value) == "table" and value.SubZones and value.FishingHoles ) then
         locales[key] = 1;
      end
   end
   FishingBuddy_Info.Locales = locales;

   local data = FishingBuddy_Info[loc] or {};
   FishingBuddy_Info[loc] = data;
   for _, key in ipairs({"SubZones", "FishTotals", "FishingSkill", "FishingHoles"}) do
      data[key] = data[key] or {};
   end
   FishingBuddy_Info.Locales[loc] = 1;
   if ( version < 9817 and FishingBuddy_Info.Fishies[45328] ) then
      FishingBuddy_Info.Fishies[45328].quest = true;
   end
   RepairZones();
   FishingBuddy.SubZones = data.SubZones;
   FishingBuddy.FishTotals = data.FishTotals;
   FishingBuddy.FishingSkill = data.FishingSkill;
   FishingBuddy.FishingHoles = data.FishingHoles;

   lastVersion = version;

   FishingBuddy_Info["Version"] = math.max(version, FBConstants.CURRENTVERSION);
end

FishingBuddy.GetLastVersion = function()
   return lastVersion;
end

-- set up alternate view of fish data. do this as startup to
-- lower overall dynamic hit when loading the window
FishingInit.SetupByFishie = function()
   if ( not FishingBuddy.ByFishie ) then
      local loc = GetLocale();
      local fh = FishingBuddy.FishingHoles;
      local ff = FishingBuddy_Info["Fishies"];
      FishingBuddy.ByFishie = { };
      FishingBuddy.SortedFishies = { };
      for idx,info in pairs(fh) do
         for id,quantity in pairs(info) do
            if ( not FishingBuddy.ByFishie[id] ) then
               FishingBuddy.ByFishie[id] = { };
               ff[id] = ff[id] or {};
               tinsert(FishingBuddy.SortedFishies, { text = FishingBuddy.FishName(id), id = id });
            end
            if ( not FishingBuddy.ByFishie[id][idx] ) then
               FishingBuddy.ByFishie[id][idx] = quantity;
            else
               FishingBuddy.ByFishie[id][idx] = FishingBuddy.ByFishie[id][idx] + quantity;
            end
         end
      end
      FishingBuddy.FishSort(FishingBuddy.SortedFishies, true);
   end
end

FishingInit.InitSortHelpers = function()
   local fh = FishingBuddy.FishingHoles;
   FishingBuddy.SortedZones = {};
   FishingBuddy.SortedByZone = {};
   FishingBuddy.SortedSubZones = {};
   FishingBuddy.UniqueSubZones = {};
   FishingBuddy.SubZoneMap = {};
   for zidx,zone in ipairs(FishingBuddy_Info["ZoneIndex"]) do
      tinsert(FishingBuddy.SortedZones, zone);
      FishingBuddy.SortedByZone[zone] = {};
      local idx = zmto(zidx, 0);
      local count = FishingBuddy.SubZones[idx];
      if ( count ) then
         for s=1,count,1 do
            idx = zmto(zidx,s);
            local subzone = FishingBuddy.SubZones[idx];
            if ( subzone ) then
               tinsert(FishingBuddy.SortedByZone[zone], subzone);
               FishingBuddy.UniqueSubZones[subzone] = 1;
               if ( not FishingBuddy.SubZoneMap[subzone] ) then
                  FishingBuddy.SubZoneMap[subzone] = {};
               end
               FishingBuddy.SubZoneMap[subzone][idx] = 1;
            end
         end
         table.sort(FishingBuddy.SortedByZone[zone]);
      end
   end
   table.sort(FishingBuddy.SortedZones);
   for subzone,_ in pairs(FishingBuddy.UniqueSubZones) do
      tinsert(FishingBuddy.SortedSubZones, subzone);
   end
   table.sort(FishingBuddy.SortedSubZones);
end

FishingInit.InitSettings = function()
   if( not FishingBuddy_Info ) then
      FishingBuddy_Info = { };
   end
   -- global stuff
   FishingInit.SetupZoneMapping();
   FishingInit.CheckRealm();

   FishingInit.CheckGlobalSetting("ImppDBLoaded", 0);
   FishingInit.CheckGlobalSetting("FishInfo2", 0);
   FishingInit.CheckGlobalSetting("DataFish", 0);
   FishingInit.CheckGlobalSetting("FishTotals");
   FishingInit.CheckGlobalSetting("FishingHoles");
   FishingInit.CheckGlobalSetting("FishingSkill");
   FishingInit.CheckGlobalSetting("Fishies");
   FishingInit.CheckGlobalSetting("HiddenFishies");

   FishingInit.CheckPlayerInfo();

   -- per user stuff
   if ( not FishingBuddy_Player["Settings"] ) then
      FishingBuddy_Player["Settings"] = { };
   end
   FishingInit.UpdateFishingDB();
   FishingInit.SetupByFishie();
   FishingInit.InitSortHelpers();
end

FishingInit.RegisterMyAddOn = function()
   -- Register the addon in myAddOns
   if (myAddOnsFrame_Register) then
      local details = {
         name = FBConstants.ID,
         description = FBConstants.DESCRIPTION,
         version = FBConstants.VERSION,
         releaseDate = 'July 21, 2005',
         author = 'Sutorix',
         email = 'Windrunner',
         category = MYADDONS_CATEGORY_PROFESSIONS,
         frame = "FishingBuddy",
         optionsframe = "FishingBuddyFrame",
      };
      myAddOnsFrame_Register(details);
   end
end

FishingInit.RegisterFunctionTraps = function()
   FishingBuddy.TrapWorldMouse();
   FishingBuddy.TrapUIErrors();
end

-- handle key menu
local function SetKeyValue(self, what, value)
   local show = FBConstants.Keys[value];
   FishingBuddy.SetSetting(what, value);
   UIDropDownMenu_SetWidth(self, 90);
   UIDropDownMenu_SetSelectedValue(self, show);
   UIDropDownMenu_SetText(self, show);
end

local function LoadKeyMenu(menu, what)
   local info = {};
   local setting = FishingBuddy.GetSetting(what);
   for value,label in pairs(FBConstants.Keys) do
      local v = value;
      local w = what;
      local m = menu;
      info.text = label;
      info.func = function() SetKeyValue(m, w, v); end;
      if ( setting == value ) then
         info.checked = true;
      else
         info.checked = false;
      end
      UIDropDownMenu_AddButton(info);
   end
end

FishingInit.KeyMenuSetup = function(menu, what)
   UIDropDownMenu_Initialize(menu,
                             function()
                                local w = what;
                                LoadKeyMenu(menu, w);
                             end);
end


FishingBuddy.Initialize = function()
   if ( FishingInit ) then
      -- Set everything up, then dump the code we don't need anymore
      playerName, realmName = FishingInit.SetupNameInfo();
      FishingInit.RegisterFunctionTraps();
      FishingInit.InitSettings();
      -- register with myAddOn
      FishingInit.RegisterMyAddOn();

      gotSetupDone = true;
      FishingBuddy.WatchUpdate();
      -- debugging state
      FishingBuddy.Debugging = FishingBuddy.BaseGetSetting("FishDebug");

      -- Casting key menu
      local f = CreateFrame("Frame", "FishingBuddyOption_EasyCastKeys", nil,
                            "FishingBuddyDropDownMenuTemplate");
      f.SetKeyValue = SetKeyValue;
      FishingInit.KeyMenuSetup(f, "EasyCastKeys");
      
      local label = getglobal("FishingBuddyOption_EasyCastKeysLabel");
      label:SetText(FBConstants.KEYS_LABEL_TEXT);

      -- we don't need these functions anymore, gc 'em
      FishingInit = nil;
   end
end
