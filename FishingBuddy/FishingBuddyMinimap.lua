-- Minimap Button Handling

local LDBIcon = LibStub("LibDBIcon-1.0");
local ICON = "FishingBuddy";

FishingBuddy.Minimap = {};

CreateFrame("Frame", "FishingBuddyMinimapMenu", UIParent, "UIDropDownMenuTemplate");

FishingBuddy.Minimap.Button_OnClick = function(self, button, down)
   if ( button == "RightButton" ) then
      if ( IsAltKeyDown() ) then
         ToggleFishingBuddyFrame("FishingOptionsFrame");
      else
         -- Toggle menu
         local menu = getglobal("FishingBuddyMinimapMenu");
         UIDropDownMenu_Initialize(menu, FishingBuddy.Minimap.Menu_Initialize, "MENU");
         menu.point = "TOPRIGHT";
         menu.relativePoint = "CENTER";
         ToggleDropDownMenu(1, nil, menu, self, 0, 0);
      end
   elseif ( button ~= "LeftButton" ) then
      return;
   elseif ( FishingBuddy.IsSwitchClick("MinimapClickToSwitch") ) then
      FishingBuddy.Command(FBConstants.SWITCH);
   else
      FishingBuddy.Command("");
   end
end

local function UpdateMinimap()
   local button = LDBIcon:GetMinimapButton(ICON);
   if ( not button ) then
      return;
   end
   if ( FishingBuddy.GetSettingBool("MinimapButtonVisible") ) then
      FishingBuddy_Player["MinimapIcon"].hide = nil;
      LDBIcon:Show(ICON);
   else
      FishingBuddy_Player["MinimapIcon"].hide = true;
      LDBIcon:Hide(ICON);
   end
   local always = FishingBuddy.GetSettingBool("MinimapButtonAlways") or nil;
   if ( button.sexyMapIgnore ~= always ) then
      button.sexyMapIgnore = always;
      if ( SexyMap and SexyMap.RegisterHoverButton ) then
         if ( always ) then
            SexyMap:UnregisterHoverButton(button);
         else
            SexyMap:RegisterHoverButton(button);
         end
      end
   end
end

FishingBuddy.Minimap.Menu_Initialize = function()
   FishingBuddy.MakeDropDown(FBConstants.CLICKTOSWITCH_ONOFF, "MinimapClickToSwitch");
end

local broker = LibStub("LibDataBroker-1.1"):NewDataObject(ICON, {
   ["type"] = "launcher",
   ["icon"] = "Interface\\LootFrame\\FishingLoot-Icon",
   ["OnClick"] = FishingBuddy.Minimap.Button_OnClick,
   ["OnTooltipShow"] = function(tooltip)
      tooltip:AddLine(FBConstants.NAME);
      tooltip:AddLine(FishingBuddy.TooltipBody("MinimapClickToSwitch"),.8,.8,.8,1);
   end,
});

local MinimapEvents = {};
MinimapEvents["VARIABLES_LOADED"] = function()
   if ( LDBIcon:IsRegistered(ICON) ) then
      return;
   end
   local settings = FishingBuddy_Player["Settings"];
   if ( not FishingBuddy_Player["MinimapIcon"] ) then
      FishingBuddy_Player["MinimapIcon"] = {
         ["minimapPos"] = (180 - (settings["MinimapButtonPosition"] or FBConstants.DEFAULT_MINIMAP_POSITION)) % 360,
      };
      settings["MinimapButtonPosition"] = nil;
      settings["MinimapButtonRadius"] = nil;
   end
   LDBIcon:Register(ICON, broker, FishingBuddy_Player["MinimapIcon"]);
   if ( SexyMap and SexyMap.RegisterHoverButton ) then
      local button = LDBIcon:GetMinimapButton(ICON);
      hooksecurefunc(SexyMap, "RegisterHoverButton", function(self, frame)
         if ( frame == button and button.sexyMapIgnore ) then
            self:UnregisterHoverButton(frame);
         end
      end);
   end
   UpdateMinimap();
end;

MinimapEvents[FBConstants.OPT_UPDATE_EVT] = UpdateMinimap;

FishingBuddy.API.RegisterHandlers(MinimapEvents);

local function Slider_OnLoad(self, info)
   self.info = info;
   self.textfield = getglobal(info.name.."Text");
   getglobal(info.name.."High"):SetText();
   getglobal(info.name.."Low"):SetText();
   self:SetWidth(130);
   self:SetHeight(17);
   self:SetMinMaxValues(info.min, info.max);
   self:SetValueStep(1);
end

local function Slider_OnShow(self)
   local where = FishingBuddy_Player["MinimapIcon"].minimapPos;
   if (where) then
      self:SetValue(where);
      self.textfield:SetText(string.format(self.info.format, where));
   end
end

local function Slider_OnValueChanged(self)
   local where = self:GetValue();
   self.textfield:SetText(string.format(self.info.format, where));
   FishingBuddy_Player["MinimapIcon"].minimapPos = where;
   LDBIcon:Refresh(ICON);
end

local sliders = {
   { ["name"] = "MinimapPosSlider",
     ["format"] = FBConstants.MINIMAPBUTTONPLACEMENT.." - %d\194\176",
     ["min"] = 0,
     ["max"] = 360,
     ["rightextra"] = 32,
   },
};

for _,info in ipairs(sliders) do
   info.name = "FishingBuddyOption_"..info.name;
   local s = CreateFrame("Slider", info.name, nil, "OptionsSliderTemplate");
   Slider_OnLoad(s, info);
   s:SetScript("OnShow", Slider_OnShow);
   s:SetScript("OnValueChanged", Slider_OnValueChanged);
end
