-- Support for schools

local FL = LibStub("LibFishing-1.0");
local LT = LibStub("LibTourist-3.0");
local Astrolabe = DongleStub("FishingBuddy-Astrolabe-0.4");

FishingBuddy.Schools = {};

local CLOSEENOUGH = 15; -- fifteen yards

-- Let's store fishing holes like this
-- FishingBuddy_Info["Schools"][ZONE]
-- Store everything to two digits?

local function IsPosition(x, y)
   return type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and
      y >= 0 and y <= 1 and (x ~= 0 or y ~= 0);
end

local function GetCastPosition()
   local mapID, _, x, y = Astrolabe:GetCurrentPlayerPosition();
   if ( mapID ) then
      local facing = GetPlayerFacing();
      if ( facing ) then
         local width, height = Astrolabe:GetMapSize(mapID);
         x = x - math.sin(facing) * CLOSEENOUGH / width;
         y = y - math.cos(facing) * CLOSEENOUGH / height;
      end
      if ( IsPosition(x, y) ) then
         return mapID, x, y;
      end
   end
end
FishingBuddy.Schools.GetCastPosition = GetCastPosition;

local function MergeSchool(holes, entry, zone)
   if ( IsPosition(entry.x, entry.y) ) then
      local width, height;
      if ( entry.mapID ) then
         width, height = Astrolabe:GetMapSize(entry.mapID);
      elseif ( zone ) then
         width, height = LT:GetZoneYardSize(zone);
      end
      for _, hole in ipairs(holes) do
         if ( hole.kind == entry.kind and IsPosition(hole.x, hole.y) and
              (not hole.mapID or not entry.mapID or hole.mapID == entry.mapID) ) then
            local dx, dy = hole.x - entry.x, hole.y - entry.y;
            if ( (dx == 0 and dy == 0) or (width and height and width > 0 and height > 0 and
                 (dx * width)^2 + (dy * height)^2 < CLOSEENOUGH^2) ) then
               hole.mapID = hole.mapID or entry.mapID;
               if ( entry.fish ) then
                  hole.count = (hole.count or 0) + entry.count;
                  hole.fish = hole.fish or {};
                  for id, count in pairs(entry.fish) do
                     hole.fish[id] = (hole.fish[id] or 0) + count;
                  end
               end
               return false;
            end
         end
      end
   end
   tinsert(holes, entry);
   return true;
end

local function AddFishingSchool(kind, fishid, zidx, x, y, quantity)
   local mapID;
   if ( not x and not y ) then
      mapID, x, y = GetCastPosition();
   end
   if ( not IsPosition(x, y) ) then return end
   if ( not zidx or type(zidx) == "string" ) then
      zidx = FishingBuddy.AddZoneIndex(zidx);
   end
   if ( not zidx ) then return end

   local entry = { kind = kind, mapID = mapID, x = x, y = y, count = quantity or 1 };
   if ( fishid ) then
      entry.fish = { [fishid] = entry.count };
   end

   FishingBuddy_Info.FishSchools = FishingBuddy_Info.FishSchools or {};
   local holes = FishingBuddy_Info.FishSchools[zidx] or {};
   FishingBuddy_Info.FishSchools[zidx] = holes;
   if ( MergeSchool(holes, entry, FishingBuddy_Info.ZoneIndex[zidx]) ) then
      FishingBuddy.RunHandlers(FBConstants.ADD_SCHOOL_EVT, kind, fishid, zidx, x, y);
      return true;
   end
end
FishingBuddy.Schools.AddFishingSchool = AddFishingSchool;

local function CheckFishingPool(text, fishid, zone, quantity)
   local info = FL:IsFishingPool(text);
   if ( info ) then
      if ( AddFishingSchool(info.kind, fishid, zone, nil, nil, quantity) and
          FishingBuddy.GetSettingBool("ShowNewSchools") ) then
            local zone,_ = FishingBuddy.GetZoneInfo();
            FishingBuddy.Print(FBConstants.ADDSCHOOLMSG, text, zone);
      end
   end
end

local function GetSchools(zidx)
   if ( type(zidx) == "string" ) then
      zidx = FishingBuddy.GetZoneIndex(zidx);
   end
   if ( FishingBuddy_Info["FishSchools"] and FishingBuddy_Info["FishSchools"][zidx] ) then
      return FishingBuddy_Info["FishSchools"][zidx];
   else
      return {};
   end
end
FishingBuddy.Schools.GetSchools = GetSchools;

local function CollapseHoles()
   for zidx, holes in pairs(FishingBuddy_Info.FishSchools or {}) do
      local merged = {};
      for _, hole in pairs(holes) do
         local copy = {};
         for key, value in pairs(hole) do copy[key] = value; end
         if ( hole.fish ) then
            copy.fish = {};
            local total = 0;
            for id, count in pairs(hole.fish) do
               copy.fish[id] = count;
               total = total + count;
            end
            copy.count = hole.count or total;
         end
         MergeSchool(merged, copy, FishingBuddy_Info.ZoneIndex[zidx]);
      end
      FishingBuddy_Info.FishSchools[zidx] = merged;
   end
end
FishingBuddy.Schools.CollapseHoles = CollapseHoles;

local SchoolEvents = {};
SchoolEvents[FBConstants.ADD_FISHIE_EVT] = function(id, name, zone, subzone, texture, quantity)
   local text = FishingBuddy.LastTooltipText();
   if ( text ) then CheckFishingPool(text, id, zone, quantity); end
end

FishingBuddy.API.RegisterHandlers(SchoolEvents);
