-- Interface with the Blizz Equipment Manager

local FL = LibStub("LibFishing-1.0");

local slotmap = {
   ["INVTYPE_AMMO"] = { 0 },
   ["INVTYPE_HEAD"] = { 1 },
   ["INVTYPE_NECK"] = { 2 },
   ["INVTYPE_SHOULDER"] = { 3 },
   ["INVTYPE_BODY"] = { 4 },
   ["INVTYPE_CHEST"] = { 5 },
   ["INVTYPE_ROBE"] = { 5 },
   ["INVTYPE_WAIST"] = { 6 },
   ["INVTYPE_LEGS"] = { 7 },
   ["INVTYPE_FEET"] = { 8 },
   ["INVTYPE_WRIST"] = { 9 },
   ["INVTYPE_HAND"] = { 10 },
   ["INVTYPE_FINGER"] = { 11,12 },
   ["INVTYPE_TRINKET"] = { 13,14 },
   ["INVTYPE_CLOAK"] = { 15 },
   ["INVTYPE_WEAPON"] = { 16,17 },
   ["INVTYPE_SHIELD"] = { 17 },
   ["INVTYPE_2HWEAPON"] = { 16 },
   ["INVTYPE_WEAPONMAINHAND"] = { 16 },
   ["INVTYPE_WEAPONOFFHAND"] = { 17 },
   ["INVTYPE_HOLDABLE"] = { 17 },
   ["INVTYPE_RANGED"] = { 18 },
   ["INVTYPE_THROWN"] = { 18 },
   ["INVTYPE_RANGEDRIGHT"] = { 18 },
   ["INVTYPE_RELIC"] = { 18 },
   ["INVTYPE_TABARD"] = { 19 },
   ["INVTYPE_BAG"] = { 20,21,22,23 },
   ["INVTYPE_QUIVER"] = { 20,21,22,23 }, 
   [""] = { },
};

local TEMP = "FB_TEMP_OUTFIT";
local lastOutfit;
local gearframe = CreateFrame("Frame");
gearframe:Hide();

local function IsActive(value)
   return value == true or value == 1;
end

local function IsFishingSet(name)
   local ids = GetEquipmentSetItemIDs(name);
   return ids and ids[16] and ids[16] > 0 and FL:IsFishingPole(ids[16]);
end

local function LocationKey(location)
   if ( not location or location <= EQUIPMENT_SET_IGNORED_SLOT ) then return end
   local player, bank, bags, void, slot, bag = EquipmentManager_UnpackLocation(location);
   if ( not slot or bank or void ) then return end
   if ( bags and bag ) then return GetContainerItemGUID(bag, slot); end
   if ( player ) then return GetInventoryItemGUID("player", slot); end
end

local function HasSet(name)
   local icon, id = GetEquipmentSetInfoByName(name);
   if ( icon or id ) then return true end
   for i=1,GetNumEquipmentSets() do
      if ( GetEquipmentSetInfo(i) == name ) then return true end
   end
end

local function SameSet(saved)
   if ( saved.replaced ) then return false end
   local icon, id, active = GetEquipmentSetInfoByName(saved.name);
   if ( icon ~= saved.icon or id ~= saved.id ) then return false end
   local items = GetEquipmentSetItemIDs(saved.name);
   local locations = GetEquipmentSetLocations(saved.name);
   if ( not items or not locations ) then return end
   for slot=1,19 do
      if ( (items[slot] or EQUIPMENT_SET_EMPTY_SLOT) ~= saved.items[slot] ) then return false end
      if ( saved.keys[slot] ) then
         local key = LocationKey(locations[slot]);
         if ( not key ) then return end
         if ( key ~= saved.keys[slot] ) then return false end
      end
   end
   return true, IsActive(active);
end

gearframe:RegisterEvent("EQUIPMENT_SETS_CHANGED");
gearframe:SetScript("OnEvent", function()
   if ( lastOutfit and SameSet(lastOutfit) == false ) then lastOutfit.replaced = true; end
end);

local function OriginalEquipped(saved)
   for slot=1,19 do
      local item = saved.items[slot];
      if ( item ~= EQUIPMENT_SET_IGNORED_SLOT ) then
         local equipped = GetInventoryItemID("player", slot) or EQUIPMENT_SET_EMPTY_SLOT;
         if ( item ~= equipped or (saved.keys[slot] and saved.keys[slot] ~= GetInventoryItemGUID("player", slot)) ) then
            return false;
         end
      end
   end
   return true;
end

local function PrepareReturnSet(name, target, temporary)
   local items;
   if ( not temporary ) then
      items = GetEquipmentSetItemIDs(name);
      if ( not items ) then return end
   end
   local saved = { name = name, items = {}, keys = {}, temporary = temporary };
   for slot=1,19 do
      local item;
      if ( temporary ) then item = GetInventoryItemID("player", slot); else item = items[slot]; end
      saved.items[slot] = item or EQUIPMENT_SET_EMPTY_SLOT;
      if ( item == EQUIPMENT_SET_IGNORED_SLOT ) then
         if ( slot == 16 or slot == 17 or (target[slot] and target[slot] ~= EQUIPMENT_SET_IGNORED_SLOT) ) then return end
      elseif ( item and item > 0 ) then
         saved.keys[slot] = GetInventoryItemGUID("player", slot);
         if ( not saved.keys[slot] ) then return end
      end
   end
   if ( not OriginalEquipped(saved) ) then return end
   if ( temporary ) then
      EquipmentManagerClearIgnoredSlotsForSave();
      SaveEquipmentSet(TEMP, FBConstants.FISHINGTEXTURE);
   end
   saved.icon, saved.id = GetEquipmentSetInfoByName(name);
   if ( not saved.icon or not saved.id ) then return end
   local same = SameSet(saved);
   if ( same or (temporary and same == nil) ) then lastOutfit = saved; end
   return same;
end

local function SaveCurrentSet(required, target)
   if ( not target or (PaperDollEquipmentManagerPane and PaperDollEquipmentManagerPane:IsVisible()) ) then return end
   local count = GetNumEquipmentSets();
   if ( count + required > MAX_EQUIPMENT_SETS_PER_PLAYER ) then return end
   if ( lastOutfit and lastOutfit.temporary ) then return true end
   for i=1,count do
      local name, _, _, active = GetEquipmentSetInfo(i);
      if ( name and name ~= TEMP and IsActive(active) and PrepareReturnSet(name, target, false) ) then
         return true;
      end
   end
   if ( HasSet(TEMP) or count + required >= MAX_EQUIPMENT_SETS_PER_PLAYER ) then return end
   return PrepareReturnSet(TEMP, target, true);
end

local function FindFishingGear()
   local outfit, points = {}, {};
   local bonus = FishingBuddy.OutfitManager.ItemBonusPoints;
   for bag=BACKPACK_CONTAINER,NUM_BAG_SLOTS do
      for pos=1,GetContainerNumSlots(bag) do
         local link = GetContainerItemLink(bag, pos);
         if ( link ) then
            local _, item = FL:SplitLink(link);
            local loc = select(9, GetItemInfo(link));
            local pole = FL:IsFishingPole(link);
            local score = item and bonus(item) or 0;
            if ( item and (pole or score > 0) ) then
               for _, slot in ipairs(slotmap[loc] or {}) do
                  if ( slot >= 1 and slot <= 19 and slot ~= 17 and (slot == 16) == pole ) then
                     if ( not points[slot] ) then
                        local _, equipped = FL:SplitLink(GetInventoryItemLink("player", slot));
                        points[slot] = pole and -1 or bonus(equipped);
                     end
                     if ( score > points[slot] ) then
                        outfit[slot], points[slot] = link, score;
                        break;
                     end
                  end
               end
            end
         end
      end
   end
   if ( outfit[16] ) then return outfit end
end

FishingBuddy.OutfitManager.FindFishingGear = FindFishingGear;

local function StopWaiting()
   gearframe:Hide();
   gearframe.outfit, gearframe.name, gearframe.returning, gearframe.deadline = nil, nil, nil, nil;
end

local function WaitForSwitch(name, outfit, returning)
   gearframe.name, gearframe.outfit, gearframe.returning = name, outfit, returning;
   gearframe.deadline = GetTime() + 5;
   gearframe:Show();
end

gearframe:SetScript("OnUpdate", function(self)
   if ( InCombatLockdown() or UnitAffectingCombat("player") or GetTime() > self.deadline ) then
      StopWaiting();
      return;
   end
   if ( self.returning ) then
      if ( FL:IsFishingPole() or not OriginalEquipped(lastOutfit) ) then return end
      local same, active = SameSet(lastOutfit);
      if ( not same or not active ) then return end
      if ( lastOutfit.temporary ) then DeleteEquipmentSet(TEMP); end
      lastOutfit = nil;
   elseif ( self.outfit ) then
      for slot, link in pairs(self.outfit) do
         local _, wanted = FL:SplitLink(link);
         local _, actual = FL:SplitLink(GetInventoryItemLink("player", slot));
         if ( wanted ~= actual ) then return end
      end
      if ( not HasSet(self.name) and FL:IsFishingPole() and
           GetNumEquipmentSets() < MAX_EQUIPMENT_SETS_PER_PLAYER and
           not (PaperDollEquipmentManagerPane and PaperDollEquipmentManagerPane:IsVisible()) ) then
         EquipmentManagerClearIgnoredSlotsForSave();
         for slot=1,19 do
            if ( not self.outfit[slot] ) then EquipmentManagerIgnoreSlotForSave(slot); end
         end
         SaveEquipmentSet(self.name, FBConstants.FISHINGTEXTURE);
         EquipmentManagerClearIgnoredSlotsForSave();
      end
   elseif ( not FL:IsFishingPole() ) then
      return;
   end
   StopWaiting();
end);

local function GearManagerSwitch()
   if ( InCombatLockdown() or UnitAffectingCombat("player") or gearframe:IsShown() or UnitCastingInfo("player") ) then return end
   local _, name = FL:GetFishingSkillInfo();
   local pole = FL:IsFishingPole();
   if ( lastOutfit ) then
      local same = SameSet(lastOutfit);
      if ( not same ) then
         if ( same == false and not pole ) then lastOutfit = nil; end
         FishingBuddy.Error(FBConstants.COMPATIBLE_SWITCHER);
         return;
      end
   end
   if ( pole or (lastOutfit and not OriginalEquipped(lastOutfit)) ) then
      local normal = lastOutfit and lastOutfit.name or (PaperDollEquipmentManagerPane and PaperDollEquipmentManagerPane.selectedSetName);
      if ( not normal or normal == name or not GetEquipmentSetInfoByName(normal) or IsFishingSet(normal) or
           (normal == TEMP and not (lastOutfit and lastOutfit.temporary)) ) then
         FishingBuddy.Error(FBConstants.COMPATIBLE_SWITCHER);
         return;
      end
      if ( lastOutfit ) then WaitForSwitch(normal, nil, true); end
      EquipmentManager_EquipSet(normal);
      return false;
   end

   local exists = HasSet(name);
   if ( not exists and HasSet(FBConstants.NAME) and IsFishingSet(FBConstants.NAME) ) then
      exists, name = true, FBConstants.NAME;
   end
   local outfit;
   if ( not exists ) then outfit = FindFishingGear(); end
   if ( (exists and not IsFishingSet(name)) or (not exists and not outfit) or
        not SaveCurrentSet(exists and 0 or 1, outfit or GetEquipmentSetItemIDs(name)) ) then
      FishingBuddy.Error(FBConstants.COMPATIBLE_SWITCHER);
      return;
   end
   WaitForSwitch(name, outfit, false);
   if ( exists ) then
      EquipmentManager_EquipSet(name);
   else
      for slot, link in pairs(outfit) do
         if ( InCombatLockdown() or UnitAffectingCombat("player") ) then break end
         EquipItemByName(link, slot);
      end
   end
   return true;
end

local function OutfitPoints(outfit)
   local sp = 0;
   local bp = 0;
   if ( outfit )then
      local isp = FishingBuddy.OutfitManager.ItemStylePoints;
      local ibp = FishingBuddy.OutfitManager.ItemBonusPoints;
      local items = GetEquipmentSetLocations(outfit) or {};
      for _, loc in pairs(items) do
         if ( loc > 0 ) then
            local player, bank, bags, void, slot, bag = EquipmentManager_UnpackLocation(loc);
            local link;
            if ( bags and not void and slot and bag ) then
               link = GetContainerItemLink(bag, slot);
            elseif ( (player or bank) and not void and slot ) then
               link = GetInventoryItemLink("player", slot);
            end
            local _, item = FL:SplitLink(link);
            if ( item ) then
               sp = sp + isp(item);
               bp = bp + ibp(item);
            end
         end
      end
   end
   return bp, sp;
end

local function Patch_GearSetButton_OnEnter(self)
   local _, name = FL:GetFishingSkillInfo();
   if ( self.name and (self.name == name or self.name == FBConstants.NAME) ) then
      local bp, sp = OutfitPoints(self.name)
      if ( bp >= 0 ) then
         bp = "+"..bp;
      else
         bp = 0 - bp;
         bp = "-"..bp;
      end
      bp = name.." "..bp;
      local pstring;
      if ( sp == 1 ) then
         pstring = FBConstants.POINT;
      else
         pstring = FBConstants.POINTS;
      end
      GameTooltip:AddDoubleLine(SKILL..": "..bp, "Draznar: "..sp, 1, 1, 1, 1, 1, 1);
      GameTooltip:Show();
   end
end
if ( GearSetButton_OnEnter ) then
   hooksecurefunc("GearSetButton_OnEnter", Patch_GearSetButton_OnEnter);
end

FishingBuddy.OutfitManager.RegisterManager(EQUIPMENT_MANAGER,
                                              nil,
                                              function(useme) end,
                                              GearManagerSwitch);
