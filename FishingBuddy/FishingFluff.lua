-- Random fun things to do while fishing
--
-- Turn on the fish finder
-- Change your title to "Salty"
-- Bring out a "fishing buddy"

local FL = LibStub("LibFishing-1.0");

local SALTY_TITLE = 51;
local PETSETTING = "FishingBuddy";
local ALLZOMGPETS = "GreatAndSmall";

-- Pet menu constants
local PET_NONE = 0;
local PET_RANDOM = 1;
local PET_MENUOFF = 4;

-- the spell ids for the fishing pets
-- are these as unique as the critter ids? Should be...
local FishingPets = {};
FishingPets[33050] = -1; -- Magical Crawdad
FishingPets[46425] = -1; -- Snarly
FishingPets[46426] = -1; -- Chuck
FishingPets[43697] = -1; -- Toothy
FishingPets[43698] = -1; -- Muckbreath
FishingPets[59250] = -1; -- Giant Sewer Rat
FishingPets[62561] = -1; -- Strand Crawler

-- Debugging
FishingBuddy.FishingPets = FishingPets;

-- wrap settings
local FBGetSetting = FishingBuddy.GetSetting;
local FBGetSettingBool = FishingBuddy.GetSettingBool;

local function GetSettingBool(setting)
   if (FBGetSettingBool("FishingFluff")) then
      return FBGetSettingBool(setting);
   end
   -- return nil;
end

local function GetSetting(setting)
   if (FBGetSettingBool("FishingFluff")) then
      return FBGetSetting(setting);
   end
   -- return nil;
end

local havepet = 0;
local ourpets = {};
local petmap = {};

local petnames = {};
local function FindCurrentPet()
   for sid in pairs(FishingPets) do FishingPets[sid] = -1; end
   havepet = 0;
   local getall = FBGetSettingBool(ALLZOMGPETS);
   ourpets, petmap, petnames = {}, {}, {};
   for index=1,C_PetJournal.GetNumPets() do
      local name, spellID, _, _, _, _, _, owned, petID = C_PetJournal.GetPetInfoByIndex(index);
      if ( owned and petID and spellID and name and not petmap[spellID] ) then
         havepet = 1;
         if ( FishingPets[spellID] ) then FishingPets[spellID] = petID; end
         if ( getall or FishingPets[spellID] ) then
            tinsert(ourpets, spellID);
            petmap[spellID] = petID;
            petnames[spellID] = name;
         end
      end
   end
   return C_PetJournal.GetSummonedPetID();
end

local function PetMenuSelected()
   FindCurrentPet();
   if ( havepet == 1 ) then
      local show = PET_MENUOFF;
      local first = nil;
      local pet = GetSetting(PETSETTING);
      local cName;
      if ( pet ~= PET_RANDOM and not petmap[pet] ) then
         pet = PET_NONE;
      end
      if ( pet == PET_NONE ) then
         cName = NONE;
         show = 3;
      elseif ( pet == PET_RANDOM ) then
         cName = FBConstants.RANDOM;
         show = 4;
      else
         for _,sid in pairs(ourpets) do
            if ( sid == pet ) then
               cName = petnames[sid];
               break;
            end
            show = show + 1;
         end
      end
      UIDropDownMenu_SetText(FishingFluffPetMenu, cName);
      UIDropDownMenu_SetSelectedValue(FishingFluffPetMenu, show);
   end
end

local function PetMenuConstant(text, value, picked)
   local info = {};
   local v = value;
   info.text = text;
   info.func = function() FishingBuddy.SetSetting(PETSETTING, v); PetMenuSelected(); end;
   info.checked = ( picked == value );
   UIDropDownMenu_AddButton(info);
end

local function PetMenuSetup()
   FindCurrentPet();
   local picked = GetSetting(PETSETTING);
   FishingBuddy.MakeDropDownEntry(FBConstants.ALLZOMGPETS, ALLZOMGPETS, nil, PetMenuSelected);
   FishingBuddy.MakeDropDownSep();
   PetMenuConstant(NONE, PET_NONE, picked);
   PetMenuConstant(FBConstants.RANDOM, PET_RANDOM, picked);
   for _,sid in pairs(ourpets) do
      local cName, cSpellID = petnames[sid], sid;
      local info = {};
      info.text = cName;
      info.func = function() FishingBuddy.SetSetting(PETSETTING, cSpellID); PetMenuSelected(); end;
      info.checked = ( picked == cSpellID );
      UIDropDownMenu_AddButton(info);
   end
end

local FluffEvents = {};

local resetID, resetPVP, resetPet, summonedPet;

local function RestoreFishingExtras()
   if ( InCombatLockdown() ) then return end
   if ( resetID ) then
      local findid = FL:GetFindFishID();
      if ( findid and select(3, GetTrackingInfo(findid)) ) then
         SetTracking(findid, false);
      end
      resetID = nil;
   end
   if ( resetPVP ) then
      if ( GetPVPDesired() == 0 ) then SetPVP(1); end
      resetPVP = nil;
   end
   if ( summonedPet ) then
      if ( C_PetJournal.GetSummonedPetID() == summonedPet and not (IsFlying() or IsMounted()) ) then
         if ( resetPet and C_PetJournal.PetIsSummonable(resetPet) ) then
            C_PetJournal.SummonPetByPetID(resetPet);
         else
            C_PetJournal.SummonPetByPetID(summonedPet);
         end
      end
      resetPet, summonedPet = nil, nil;
   end
end

FluffEvents[FBConstants.FISHING_ENABLED_EVT] = function()
   if ( InCombatLockdown() or not FBGetSettingBool("FishingFluff") ) then return end
   if ( GetSettingBool("FindFish") ) then
      local findid = FL:GetFindFishID();
      if ( findid and not select(3, GetTrackingInfo(findid)) ) then
         resetID = findid;
         SetTracking(findid, true);
      end
   end
   if ( GetSettingBool("TurnOffPVP") and GetPVPDesired() == 1 ) then
      resetPVP = true;
      SetPVP(nil);
   end
   local pet = FishingBuddy.GetSetting(PETSETTING);
   if ( pet and pet ~= PET_NONE and not (IsFlying() or IsMounted()) ) then
      local current = FindCurrentPet();
      if ( pet == PET_RANDOM and #ourpets > 0 ) then
         pet = ourpets[math.random(#ourpets)];
      end
      local id = petmap[pet];
      if ( id and id ~= current and C_PetJournal.PetIsSummonable(id) ) then
         resetPet, summonedPet = current, id;
         C_PetJournal.SummonPetByPetID(id);
      end
   end
end

FluffEvents[FBConstants.FISHING_DISABLED_EVT] = RestoreFishingExtras;
FluffEvents["PLAYER_REGEN_ENABLED"] = function()
   if ( not FishingBuddy.StartedFishing ) then RestoreFishingExtras(); end
end

local FluffOptions = {
   ["FishingFluff"] = {
      ["text"] = FBConstants.CONFIG_FISHINGFLUFF_ONOFF,
      ["tooltip"] = FBConstants.CONFIG_FISHINGFLUFF_INFO,
      ["v"] = 1,
      ["default"] = 1 },
   ["FindFish"] = {
      ["text"] = FBConstants.CONFIG_FINDFISH_ONOFF,
      ["tooltip"] = FBConstants.CONFIG_FINDFISH_INFO,
      ["v"] = 1,
      ["deps"] = { ["FishingFluff"] = "d" },
      ["default"] = 1 },
   ["FishingBuddy"] = {
      ["tooltip"] = FBConstants.CONFIG_FISHINGBUDDY_INFO,
      ["setup"] = PetMenuSelected,
      ["visible"] =
         function()
            FindCurrentPet();
            return havepet;
         end,
      ["button"] = "FishingFluffPetMenuHolder",
      ["deps"] = { ["FishingFluff"] = "h" },
      ["default"] = 0 },
   ["DrinkHeavily"] = {
      ["text"] = FBConstants.CONFIG_DRINKHEAVILY_ONOFF,
      ["tooltip"] = FBConstants.CONFIG_DRINKHEAVILY_INFO,
      ["v"] = 1,
      ["m"] = 1,
      ["deps"] = { ["FishingFluff"] = "d" },
      ["default"] = 1 },
};

local InvisibleOptions = {
   -- options not directly manipulatable from the UI
   [PETSETTING] = {
      ["default"] = 0 },
   [ALLZOMGPETS] = {
      ["default"] = 0 },
};

FluffEvents["VARIABLES_LOADED"] = function(started)
   FishingBuddy.OptionsFrame.HandleOptions(GENERAL, nil, FluffOptions);
   FishingBuddy.OptionsFrame.HandleOptions(nil, nil, InvisibleOptions);
   local f = CreateFrame("FRAME", "FishingFluffPetMenuHolder");
   local menu = CreateFrame("FRAME", "FishingFluffPetMenu", f, "FishingBuddyDropDownMenuTemplate");
   menu:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2);
   UIDropDownMenu_Initialize(menu, PetMenuSetup);
   local label = getglobal("FishingFluffPetMenuLabel");
   label:SetText(PET_TYPE_PET..": ");
   UIDropDownMenu_SetWidth(menu, 120);
   f:SetWidth(menu:GetWidth() + label:GetWidth() - 8);
   f:SetHeight(menu:GetHeight() + label:GetHeight());
   PetMenuSelected();
end


FishingBuddy.API.RegisterHandlers(FluffEvents);
