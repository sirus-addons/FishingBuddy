-- Interface with the Outfitter addon by mundocani

if ( Outfitter and Outfitter.WearOutfit and Outfitter.RemoveOutfit and
     (Outfitter.FindOutfitByStatID or Outfitter.FindOutfitByName) ) then

local FL = LibStub("LibFishing-1.0");

local function FindFishingOutfit(name)
   local outfit, category;
   if ( Outfitter.FindOutfitByStatID ) then
      outfit, category = Outfitter:FindOutfitByStatID("Fishing");
      if ( not outfit ) then outfit, category = Outfitter:FindOutfitByStatID("FISHING"); end
   end
   if ( not outfit and Outfitter.FindOutfitByName ) then
      local _, skill = FL:GetFishingSkillInfo();
      outfit, category = Outfitter:FindOutfitByName(name);
      if ( not outfit ) then outfit, category = Outfitter:FindOutfitByName(skill); end
   end
   return outfit, category;
end

local function CreateFishingOutfit(name)
   if ( not Outfitter.AddOutfit ) then return end
   local outfit;
   if ( Outfitter.GenerateSmartOutfit and OutfitterItemList_GetEquippableItems ) then
      outfit = Outfitter:GenerateSmartOutfit(name, "Fishing", OutfitterItemList_GetEquippableItems(true));
   elseif ( Outfitter.NewEmptyOutfit and Outfitter.GetItemInfoFromLink ) then
      local gear = FishingBuddy.OutfitManager.FindFishingGear();
      if ( not gear ) then return end
      local slots = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet",
         "Wrist", "Hands", "Finger0", "Finger1", "Trinket0", "Trinket1", "Back", "MainHand",
         "SecondaryHand", "Ranged", "Tabard" };
      outfit = Outfitter:NewEmptyOutfit();
      if ( not outfit or not outfit.AddItem ) then return end
      for slot, link in pairs(gear) do
         local item = Outfitter:GetItemInfoFromLink(link);
         if ( not item ) then return end
         outfit:AddItem(slots[slot].."Slot", item);
      end
      outfit.Name = name;
      outfit.StatConfig = { { StatID = "FISHING" } };
   end
   if ( outfit ) then return outfit, Outfitter:AddOutfit(outfit); end
end

local function OutfitterSwitch()
   if ( Outfitter.IsInitialized and not Outfitter:IsInitialized() ) then return end
   local name = Outfitter.cFishingOutfit or FBConstants.NAME;
   local outfit, category = FindFishingOutfit(name);
   local wasPole = FL:IsFishingPole();
   if ( not wasPole and not outfit ) then outfit, category = CreateFishingOutfit(name); end
   if ( not outfit ) then return end
   if ( wasPole ) then
      Outfitter:RemoveOutfit(outfit);
   else
      outfit.Disabled = nil;
      Outfitter:WearOutfit(outfit, category);
   end
   if ( Outfitter.Update ) then Outfitter:Update(true); end
   return not wasPole;
end

local function StylePoints(outfit)
   local isp = FishingBuddy.OutfitManager.ItemStylePoints;
   local points = 0;
   if ( outfit )then
      for slot in pairs(outfit.Items) do
         points = points + isp(outfit.Items[slot].Code,
                               outfit.Items[slot].EnchantCode);
      end
   end
   return points;
end

local function BonusPoints(outfit, vStatID)
   local points = 0;
   if ( outfit )then
      for slot in pairs(outfit.Items) do
         if ( outfit.Items[slot][vStatID] ) then
            points = points + outfit.Items[slot][vStatID];
         end
         -- Fishing Enchantment
         if ( outfit.Items[slot].EnchantCode == 846 ) then
            points = points + 2;
         end
         -- Enternium Fishing Line
         if ( outfit.Items[slot].EnchantCode == 2603 ) then
            points = points + 5;
         end
      end
   end
   return points;
end

-- Outfitter patches ( not needed in 1.2)
local function ShowFishingPoints(outfit)
   if ( not outfit or not outfit.Items ) then return end
   local stat = outfit.StatID or (outfit.StatConfig and outfit.StatConfig[1] and outfit.StatConfig[1].StatID);
   if ( stat == "Fishing" or stat == "FISHING" ) then
      local _, name = FL:GetFishingSkillInfo();
      local bonus = string.format("%s %+d", name, BonusPoints(outfit, stat));
      local points = StylePoints(outfit);
      local unit = points == 1 and FBConstants.POINT or FBConstants.POINTS;
      GameTooltip:AddLine(string.format(FBConstants.CONFIG_OUTFITTER_TEXT, bonus, points)..unit, 1, 1, 1, true);
      GameTooltip:Show();
   end
end

if ( Outfitter.ShowOutfitTooltip ) then
   hooksecurefunc(Outfitter, "ShowOutfitTooltip", function(self, outfit)
      ShowFishingPoints(outfit);
   end);
elseif ( Outfitter.Item_OnEnter and Outfitter_GetOutfitFromListItem ) then
   hooksecurefunc(Outfitter, "Item_OnEnter", function(self, item)
      item = item or self;
      if ( not item.isCategoryItem ) then ShowFishingPoints(Outfitter_GetOutfitFromListItem(item)); end
   end);
end

FishingBuddy.OutfitManager.RegisterManager("Outfitter", nil, function() end, OutfitterSwitch);
end
