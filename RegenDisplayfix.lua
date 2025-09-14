
local ADDON = ...

-- Aura scanner
local auraScanner = CreateFrame("GameTooltip", "RegenDisplayAuraScanner", UIParent, "GameTooltipTemplate")
auraScanner:SetOwner(UIParent, "ANCHOR_NONE")
-- Item scanner
local itemScanner = CreateFrame("GameTooltip", "RegenDisplayItemScanner", UIParent, "GameTooltipTemplate")
itemScanner:SetOwner(UIParent, "ANCHOR_NONE")

local function round(n) return floor(n + 0.5) end

local function ScanNon5sManaPer5(unit)
  local total = 0
  local seen = {}  -- de-dupe per aura (spellId or name)

  local i = 1
  while true do
    local name, _, _, _, _, _, _, _, _, spellId = UnitAura(unit, i, "HELPFUL")
    if not name then break end

    local key = spellId or name
    if not seen[key] then
      auraScanner:ClearLines()
      auraScanner:SetUnitAura(unit, i, "HELPFUL")

      for line = 2, auraScanner:NumLines() do
        local fs = _G["RegenDisplayAuraScannerTextLeft"..line]
        local text = fs and fs:GetText()
        if text and text ~= "" then
          local s = text:lower()

          local amt, per = s:match("(%d+)%s*mana%s+every%s+(%d+)%s*sec")
          if not amt then
            amt, per = s:match("(%d+)%s*mana%s+per%s+(%d+)%s*sec")
          end

          if amt and per then
            per = tonumber(per)
            if per and per >= 1 and per <= 4 then
              total = total + (tonumber(amt) * (5 / per)) -- normalize 5s
              break
            else
              break
            end
          end
        end
      end
      seen[key] = true
    end
    i = i + 1
  end

  return total
end

--   "Equip: Restores 6 mana per 5 sec."
--   "+6 mana per 5 sec"
--   "6 mp5"
local function ScanGearMP5(unit)
  unit = unit or "player"
  local total = 0

  for slot = 1, 19 do
    local link = GetInventoryItemLink(unit, slot)
    if link then
      itemScanner:ClearLines()
      itemScanner:SetInventoryItem(unit, slot)

      for line = 2, itemScanner:NumLines() do
        local fs = _G["RegenDisplayItemScannerTextLeft"..line]
        local text = fs and fs:GetText()
        if text and text ~= "" then
          local s = text:lower()

          local n = s:match("equip:%s*restores%s*(%d+)%s*mana%s*per%s*5%s*sec")
                    or s:match("equip:%s*%+?(%d+)%s*mana%s*per%s*5%s*sec")

          n = n or s:match("%+?(%d+)%s*mana%s*per%s*5%s*sec")
          n = n or s:match("(%d+)%s*mp5")

          if n then
            total = total + tonumber(n)
          end
        end
      end
    end
  end

  return total
end

-- fix to Mana Regen
local function ApplyFix(statFrame, unit)
  unit = unit or "player"
  if UnitPowerType(unit) ~= 0 then return end -- not a mana user

  local notCastingPerSec, castingPerSec = GetManaRegen()

  local extraAurasMP5 = ScanNon5sManaPer5(unit)   -- only 1–4s ticks
  local gearMP5       = ScanGearMP5(unit)         -- item MP5
  local extraMP5      = extraAurasMP5 + gearMP5

  -- Convert base to 5s
  local nc = (notCastingPerSec * 5) + extraMP5
  local c  = (castingPerSec   * 5) + extraMP5

  local manaLabel = _G.MANA_REGEN or "Mana Regen"
  if statFrame and statFrame.Label and statFrame.Value then
    statFrame.Label:SetText(manaLabel)
    statFrame.Value:SetText( ("%d / %d"):format(round(nc), round(c)) )
  end

  local header = (_G.HIGHLIGHT_FONT_COLOR_CODE or "") .. manaLabel .. (_G.FONT_COLOR_CODE_CLOSE or "")
  local tpl = _G.STAT_MANA_REGEN_TOOLTIP
           or _G.MANA_REGEN_TOOLTIP
           or "Mana regenerated every 5 seconds while not casting: %d\nMana regenerated every 5 seconds while casting: %d"
  if statFrame then
    statFrame.tooltip  = header
    statFrame.tooltip2 = tpl:format(round(nc), round(c))
  end
end

hooksecurefunc("PaperDollFrame_SetManaRegen", ApplyFix)

local function SheetOpen()
  return CharacterFrame and CharacterFrame:IsShown()
     and PaperDollFrame and PaperDollFrame:IsShown()
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("UNIT_AURA")
driver:RegisterEvent("PLAYER_TALENT_UPDATE")
driver:RegisterEvent("CHARACTER_POINTS_CHANGED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent", function(self, event, unit)
  if event == "UNIT_AURA" and unit ~= "player" then return end
  if SheetOpen() and PaperDollFrame_UpdateStats then
    PaperDollFrame_UpdateStats()
  end
end)
