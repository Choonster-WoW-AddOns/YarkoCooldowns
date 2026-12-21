YarkoCooldowns = {}

--@debug@
--- @class YarkoCooldownsCounter : Frame
--- @field duration LuaDurationObject?
--- @field cooldown ExtendedCooldown
--- @field bt4Frame Frame?
--- @field filtername string
--- @field textMain FontString
--- @field textAlternate FontString
--- @field durationTextBindingMain DurationTextBinding
--- @field durationTextBindingAlternate DurationTextBinding
--- @field displayedPassiveCooldownSpellIDWarning boolean?
--- @field displayedParentWidthWarning boolean?
--- @field displayedParentAlphaWarning boolean?

--- @class CooldownParentFrame : Frame
--- @field action number?
--- @field spellID number?
--- @field chargeCooldown? Cooldown
--- @field lossOfControlCooldown? Cooldown

---@class ExtendedCooldown : Cooldown
---@field noCooldownCount boolean?

-- TODO: Remove these definitions when the WoW Lua Language Server extension adds them

--- @class DurationTextBinding
--- @field Copy fun(self: DurationTextBinding): DurationTextBinding
--- @field Disable fun(self: DurationTextBinding)
--- @field Enable fun(self: DurationTextBinding)
--- @field SetDuration fun(self: DurationTextBinding, duration: DurationObject)
--- @field SetExpiredText fun(self: DurationTextBinding, text: string?)
--- @field SetFontString fun(self: DurationTextBinding, fontString: FontString)
--- @field SetFormatter fun(self: DurationTextBinding, formatter: NumericFormatter)
--- @field SetTextColorCurve fun(self: DurationTextBinding, curve: LuaColorCurveObject, property: DurationTextBindingProperty)
--- @field SetZeroDurationText fun(self: DurationTextBinding, text: string?)

if false then
	--- DebugLog API
	DLAPI = { ---@diagnostic disable-line: create-global
		---
		---@param addonName string
		---@param ... string
		DebugLog = function (addonName, ...) end
	}

	--- @type CheckButton
	ActionButton1 = nil ---@diagnostic disable-line: create-global
end
--@end-debug@

YarkoCooldowns.DefaultMainColor = NORMAL_FONT_COLOR
YarkoCooldowns.DefaultFlash = "Y"
YarkoCooldowns.DefaultFlashSeconds = 3
YarkoCooldowns.DefaultAlternate = 1
YarkoCooldowns.DefaultFlashColor = { r = 1.0, g = 0, b = 0 }
YarkoCooldowns.DefaultFontLocation = "Fonts"
YarkoCooldowns.DefaultFontFile = "FRIZQT__.TTF"
YarkoCooldowns.DefaultFontHeight = 26
YarkoCooldowns.DefaultShadow = "N"
YarkoCooldowns.DefaultOutline = 3
YarkoCooldowns.DefaultTenths = "N"
YarkoCooldowns.DefaultBelowTwo = "N"
YarkoCooldowns.DefaultSeconds = 60
YarkoCooldowns.DefaultMinimum = 1.5
YarkoCooldowns.DefaultSize = 27

--- @type table<Cooldown, YarkoCooldownsCounter>
YarkoCooldowns.CooldownFrames = {}

--- @type table<Cooldown, YarkoCooldownsCounter>
local ActiveCounters = {}

local TimeSinceLastUpdate = 1
local UpdateInterval = .1

local TimeSinceLastFlash = 0
local FlashInterval = .3
local FlashFlag = false

local UseAlternateColorBelowThreshold = false
local FlashBelowThreshold = false

--- @type ColorRGBData, ColorRGBData
local MainColor, AlternateColor

local Scales = {
	[1] = 1,
	[2] = .85,
	[3] = .65,
	[4] = .5
}

local SpecialAddon

local OutlineList = { nil, "OUTLINE", "THICKOUTLINE" }

---@type NumericRuleFormatter
local CooldownFormatter = C_StringUtil.CreateNumericRuleFormatter()

local MainTextAlphaCurve = C_CurveUtil.CreateCurve()
MainTextAlphaCurve:SetType(Enum.LuaCurveType.Step)

local AlternateTextAlphaCurve = C_CurveUtil.CreateCurve()
AlternateTextAlphaCurve:SetType(Enum.LuaCurveType.Step)

local function debugLog(...)
	if DLAPI then
		DLAPI.DebugLog("YarkoCooldowns", tostringall(...))
	end
end

---
---@param t table
---@return string
local function DumpTable(t)
	local values = {}

	for k, v in pairs(t) do
		local valueType = type(v)
		local valueString
		if not canaccessvalue(v) then
			valueString = ("<secret> <%s>"):format(valueType)
		elseif valueType == "string" then
			valueString = ("%q"):format(v)
		elseif valueType == "number" or valueType == "boolean" or valueType == "nil" then
			valueString = tostring(v)
		else
			valueString = ("<%s>"):format(valueType)
		end

		table.insert(values, ("%s=%s"):format(tostring(k), valueString))
	end

	local valuesString = "{" .. table.concat(values, ",") .. "}"

	return valuesString
end

--@end-alpha@

function YarkoCooldowns.Test()
	for k, v in pairs(ActiveCounters) do
		print(k, v, v:GetName())
	end
end

function YarkoCooldowns.OnLoad(self)
	self:RegisterEvent("ADDON_LOADED")
	self:RegisterEvent("PLAYER_LOGIN")
end

function YarkoCooldowns.OnEvent(_, event, ...)
	if event == "ADDON_LOADED" then
		YarkoCooldowns.DisableCooldownsForDefaultUIAndAddOns()

		return
	end

	if event == "PLAYER_LOGIN" then
		SpecialAddon = Bartender4

		YarkoCooldowns.OptionsSetup()

		local cooldownMethods = getmetatable(ActionButton1.cooldown).__index
		hooksecurefunc(cooldownMethods, "SetCooldown", YarkoCooldowns.SetCooldown)
		hooksecurefunc(cooldownMethods, "SetCooldownDuration", YarkoCooldowns.SetCooldown)
		hooksecurefunc(cooldownMethods, "SetCooldownFromDurationObject", YarkoCooldowns.SetCooldown)
		hooksecurefunc(cooldownMethods, "SetCooldownFromExpirationTime", YarkoCooldowns.SetCooldown)
		hooksecurefunc(cooldownMethods, "SetCooldownUNIX", YarkoCooldowns.SetCooldown)
		hooksecurefunc(cooldownMethods, "Clear", YarkoCooldowns.ClearCooldown)

		YarkoCooldowns.DisableCooldownsForDefaultUIAndAddOns()

		YarkoCooldowns.UpdateCooldownFormatterOptions()
		YarkoCooldowns.CacheOptions()

		return
	end
end

function YarkoCooldowns.UpdateCooldownFormatterOptions()
	local hourBreakpoint = YarkoCooldowns_SavedVars.Tenths == "Y" and {
		threshold = 3600,
		format = "%.1fh",
		components = {
			{
				div = 360,
				step = 0.1,
			},
		},
	} --[[@as NumericRuleFormatBreakpoint]] or {
		threshold = 3600,
		format = "%dh",
		components = {
			{
				div = 3600,
				step = 1,
				rounding = Enum.NumericRuleFormatRounding.Up,
			}
		},
	} --[[@as NumericRuleFormatBreakpoint]]

	local minuteBreakpoint = YarkoCooldowns_SavedVars.Tenths == "Y" and {
		threshold = 60,
		format = "%.1fm",
		components = {
			{
				div = 60,
				step = 0.1,
			},
		},
	} --[[@as NumericRuleFormatBreakpoint]] or {
		threshold = 60,
		format = "%dm",
		components = {
			{
				div = 60,
				step = 1,
				rounding = Enum.NumericRuleFormatRounding.Up,
			}
		},
	} --[[@as NumericRuleFormatBreakpoint]]

	local secondBreakpoint = {
		threshold = 2,
		format = "%d",
		components = {
			{
				step = 1,
				rounding = Enum.NumericRuleFormatRounding.Up,
			},
		},
	} --[[@as NumericRuleFormatBreakpoint]]

	local belowTwoBreakpoint = YarkoCooldowns_SavedVars.BelowTwo == "Y" and {
		threshold = 0,
		format = "%.1f",
		components = {
			step = 0.1,
		},
	} --[[@as NumericRuleFormatBreakpoint]] or {
		threshold = 0,
		format = "%d",
		components = {
			step = 1,
			rounding = Enum.NumericRuleFormatRounding.Up,
		},
	} --[[@as NumericRuleFormatBreakpoint]]

	CooldownFormatter:SetBreakpoints({ hourBreakpoint, minuteBreakpoint, secondBreakpoint, belowTwoBreakpoint })
end

function YarkoCooldowns.CacheOptions()
	UseAlternateColorBelowThreshold = YarkoCooldowns_SavedVars.Flash == "Y"
	FlashBelowThreshold = UseAlternateColorBelowThreshold and YarkoCooldowns_SavedVars.Alternate == 1

	MainColor = YarkoCooldowns_SavedVars.MainColor
	AlternateColor = YarkoCooldowns_SavedVars.FlashColor

	if UseAlternateColorBelowThreshold then
		-- When the remaining duration is <= FlashSeconds, hide the main text and show the alternate text
		MainTextAlphaCurve:SetPoints({
			CreateVector2D(0, 0),
			CreateVector2D(YarkoCooldowns_SavedVars.FlashSeconds + 0.0001, 1),
		})

		AlternateTextAlphaCurve:SetPoints({
			CreateVector2D(0, 1),
			CreateVector2D(YarkoCooldowns_SavedVars.FlashSeconds + 0.0001, 0),
		})
	else
		MainTextAlphaCurve:ClearPoints()
		AlternateTextAlphaCurve:ClearPoints()
	end
end

--- Get the cooldown for an action button or similar frame as a Duration object, or nil if it's on GCD. Based on ActionButton_UpdateCooldown.
--- @param self CooldownParentFrame
--- @param frame YarkoCooldownsCounter
--- @return DurationObject? duration
function YarkoCooldowns.GetCooldownDuration(self, frame)
	if self.spellID then
		local cooldownInfo = C_Spell.GetSpellCooldown(self.spellID)
		if not cooldownInfo or cooldownInfo.isOnGCD or not cooldownInfo.isActive then
			return nil
		end

		local duration = C_Spell.GetSpellCooldownDuration(self.spellID)
		return duration
	else
		local cooldownInfo = C_ActionBar.GetActionCooldown(self.action)
		if not cooldownInfo or cooldownInfo.isOnGCD or not cooldownInfo.isActive then
			return nil
		end

		local duration = C_ActionBar.GetActionCooldownDuration(self.action)
		return duration
	end
end

---
---@param self ExtendedCooldown
function YarkoCooldowns.SetCooldown(self)
	--@alpha@
	-- debugprint("YarkoCooldowns.SetCooldown", self:GetName(), start, duration, modRate)
	--@end-alpha@

	if not self.noCooldownCount then
		YarkoCooldowns.StartCooldown(self)
	end
end

---
---@param self ExtendedCooldown
function YarkoCooldowns.StartCooldown(self)
	--@alpha@
	-- debugprint("YarkoCooldowns.StartCooldown", self:GetName(), start, duration, modRate)
	--@end-alpha@

	local parent = self:GetParent() --[[@as Frame | CooldownParentFrame]]

	-- Ignore charge and loss of control cooldowns
	if self == parent.chargeCooldown or self == parent.lossOfControlCooldown then
		return
	end

	if parent.action or parent.spellID
	-- (
	-- 		start > 0 and enable > 0 and duration > 1.5 -- TODO: Can't compare secrets
	-- 		and
	-- 		(start + duration - GetTime() - .01 > YarkoCooldowns_SavedVars.Minimum or
	-- 			ActiveCounters[self]
	-- 		)
	-- 	)
	then
		---@cast parent CooldownParentFrame

		local frame = YarkoCooldowns.CooldownFrames[self]

		if not frame then
			local parentName = parent:GetName()
			local name, bt4Frame

			if parentName then
				name = "YarkoCooldowns" .. parentName
				bt4Frame = SpecialAddon and parentName:sub(1, 3) == "BT4"
			end

			-- For Bartender, don't parent counter to cooldown so that button can be made transparent and cooldown still visible
			frame = CreateFrame("Frame", name, not bt4Frame and self or nil, "YarkoCooldowns_CounterTemplate") --[[@as YarkoCooldownsCounter]]
			frame:SetPoint("CENTER", parent, "CENTER")

			local durationTextBindingMain = C_DurationUtil.CreateDurationTextBinding() --[[@as DurationTextBinding]]
			durationTextBindingMain:SetFontString(frame.textMain)
			durationTextBindingMain:SetFormatter(CooldownFormatter)
			durationTextBindingMain:SetExpiredText("")
			durationTextBindingMain:SetZeroDurationText("")

			local durationTextBindingAlternate = durationTextBindingMain:Copy()
			durationTextBindingAlternate:SetFontString(frame.textAlternate)

			frame.durationTextBindingMain = durationTextBindingMain
			frame.durationTextBindingAlternate = durationTextBindingAlternate

			--@alpha@
			debugLog("Created frame %s for %s", name or "<no name>", parentName or tostring(parent))

			if not parentName then
				local ancestorName = YarkoCooldowns.GetParentFrame(parent)
				local valuesString = DumpTable(parent)

				debugLog(
					"Anonymous parent details - Closest named ancestor frame: %s, action: %s (secret = %s), spellID: %s (secret = %s), Values: %s",
					ancestorName or "<none>",
					parent.action, issecretvalue(parent.action),
					parent.spellID, issecretvalue(parent.spellID),
					valuesString
				)
			end
			--@end-alpha@

			if bt4Frame then
				frame:SetFrameStrata(parent:GetFrameStrata())
			end

			frame:SetFrameLevel(self:GetFrameLevel() + 5)

			YarkoCooldowns.UpdateFont(frame)
			frame:Show()

			frame.cooldown = self
			frame.bt4Frame = bt4Frame
			frame.filtername = YarkoCooldowns.GetParentFrame(parent --[[ :GetParent() ]])

			YarkoCooldowns.CooldownFrames[self] = frame
		end

		frame.duration = YarkoCooldowns.GetCooldownDuration(parent, frame)

		ActiveCounters[self] = frame

		local parentFrame = frame.filtername

		if parentFrame and not YarkoCooldowns_SavedVars.ParentFrames[parentFrame] then
			YarkoCooldowns_SavedVars.ParentFrames[parentFrame] = "Y"
		end

		local parentWidth = parent:GetWidth()
		local parentAlpha = parent:GetEffectiveAlpha()
		local isVisible = self:IsVisible()

		if (not canaccessvalue(parentWidth) -- If the parent button's width is secret, ignore the size check
				or YarkoCooldowns.Round(parentWidth) * parent:GetEffectiveScale() / UIParent:GetScale() >= YarkoCooldowns_SavedVars.Size)
			and not self.noCooldownCount
			and (not canaccessvalue(isVisible) or isVisible)
			and (not canaccessvalue(parentAlpha) or parentAlpha > 0) -- If the parent button's alpha is secret, ignore the alpha check
			and (not parentFrame or YarkoCooldowns_SavedVars.ParentFrames[parentFrame] ~= "N")
		then
			--@alpha@
			if not frame.displayedParentWidthWarning and not canaccessvalue(parentWidth) then
				frame.displayedParentWidthWarning = true

				debugLog(
					"OnUpdate - Parent width is secret - name: %s, parentWidth: %s",
					frame:GetName() or "<no name>", parentWidth
				)
			end

			if not frame.displayedParentAlphaWarning and not canaccessvalue(parentAlpha) then
				frame.displayedParentAlphaWarning = true

				debugLog(
					"OnUpdate - Parent alpha is secret - name: %s, parentAlpha: %s",
					frame:GetName() or "<no name>", parentAlpha
				)
			end
			--@end-alpha@

			frame:SetScale(
				Scales[ 2 --[[ length ]] ] * parent:GetWidth() / ActionButton1:GetWidth()
				* (frame.bt4Frame and parent:GetEffectiveScale() or 1)
				* (0.8 --[[ #line2 > 0 and length == 2 and 0.8 or 1 ]])
			-- [[ * (timeLeft <= 2 and YarkoCooldowns_SavedVars.BelowTwo == "Y" and 0.95 or 1) ]]
			)

			frame.textMain:SetPoint("CENTER", frame, "CENTER", --[[ x ]] 2, -3)
			frame.textAlternate:SetPoint("CENTER", frame, "CENTER", --[[ x ]] 2, -3)

			if frame.duration then
				frame.durationTextBindingMain:SetDuration(frame.duration)
				frame.durationTextBindingAlternate:SetDuration(frame.duration)

				frame.durationTextBindingMain:Enable()
				frame.durationTextBindingAlternate:Enable()
			else
				YarkoCooldowns.ClearCooldown(self)
			end
		else
			YarkoCooldowns.ClearCooldown(self)
		end
	end
end

---
---@param self ExtendedCooldown
function YarkoCooldowns.ClearCooldown(self)
	-- print("YarkoCooldowns.ClearCooldown", self:GetName(), ActiveCounters[self])
	if ActiveCounters[self] then
		ActiveCounters[self].duration = nil
		ActiveCounters[self].durationTextBindingMain:Disable()
		ActiveCounters[self].durationTextBindingAlternate:Disable()
		ActiveCounters[self].textMain:SetText("")
		ActiveCounters[self].textAlternate:SetText("")
		ActiveCounters[self] = nil
	end
end

function YarkoCooldowns.OnUpdate(_, elapsed)
	TimeSinceLastFlash = TimeSinceLastFlash + elapsed

	if TimeSinceLastFlash > FlashInterval then
		FlashFlag = not FlashFlag
		TimeSinceLastFlash = 0
	end

	TimeSinceLastUpdate = TimeSinceLastUpdate + elapsed

	if TimeSinceLastUpdate > UpdateInterval then
		for cooldown, frame in pairs(ActiveCounters) do
			if frame.duration then
				local counterTextMain = frame.textMain
				local counterTextAlternate = frame.textAlternate

				if UseAlternateColorBelowThreshold then
					local mainAlpha = frame.duration:EvaluateRemainingDuration(MainTextAlphaCurve) --[[@as number]]
					local alternateAlpha = frame.duration:EvaluateRemainingDuration(AlternateTextAlphaCurve) --[[@as number]]

					counterTextMain:SetAlpha(mainAlpha)
					counterTextAlternate:SetAlpha(alternateAlpha)

					if FlashBelowThreshold then
						YarkoCooldowns.SetCounterColor(counterTextAlternate, FlashFlag)
					else
						YarkoCooldowns.SetCounterColor(counterTextAlternate, true)
					end
				else
					counterTextMain:SetAlpha(1)
					counterTextAlternate:SetAlpha(0)
				end
			end
		end

		TimeSinceLastUpdate = 0
	end
end

---
--- @param cooldownFrame YarkoCooldownsCounter
function YarkoCooldowns.UpdateFont(cooldownFrame)
	local counterTextMain = cooldownFrame.textMain
	local counterTextAlternate = cooldownFrame.textAlternate

	if YarkoCooldowns_SavedVars.Shadow == "Y" then
		counterTextMain:SetShadowOffset(1, -1)
		counterTextAlternate:SetShadowOffset(1, -1)
	else
		counterTextMain:SetShadowOffset(0, 0)
		counterTextAlternate:SetShadowOffset(0, 0)
	end

	counterTextMain:SetFont(
		YarkoCooldowns_SavedVars.FontLocation .. "\\" .. YarkoCooldowns_SavedVars.FontFile,
		YarkoCooldowns_SavedVars.FontHeightX,
		OutlineList[YarkoCooldowns_SavedVars.Outline]
	)

	counterTextAlternate:SetFont(
		YarkoCooldowns_SavedVars.FontLocation .. "\\" .. YarkoCooldowns_SavedVars.FontFile,
		YarkoCooldowns_SavedVars.FontHeightX,
		OutlineList[YarkoCooldowns_SavedVars.Outline]
	)

	YarkoCooldowns.SetCounterColor(counterTextMain, false)
	YarkoCooldowns.SetCounterColor(counterTextAlternate, false)
end

function YarkoCooldowns.SetCounterColor(counterText, useAlternate)
	if not useAlternate then
		counterText:SetTextColor(
			MainColor.r,
			MainColor.g,
			MainColor.b
		)
	else
		counterText:SetTextColor(
			AlternateColor.r,
			AlternateColor.g,
			AlternateColor.b
		)
	end
end

---
---@param frame Frame
function YarkoCooldowns.GetParentFrame(frame)
	local name

	repeat
		name = frame:GetName()
		frame = frame:GetParent()
	until name or not frame

	return name == "UIParent" and nil or name
end

function YarkoCooldowns.Round(num)
	return math.floor(num + 0.5)
end
