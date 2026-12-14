---@class MacroStep
---@field Type integer
---@field Var any

---@class Loop
---@field Repeats integer
---@field Jump integer

---@alias ActionFunction fun(var: any, step: integer): step: integer

if not game.SinglePlayer() then return end

PEAK_CONCOMMAND_MACRO_LONG_NAME = PEAK_CONCOMMAND_MACRO_LONG_NAME or {}
local LocReference = PEAK_CONCOMMAND_MACRO_LONG_NAME

LocReference.Working = false
local Stop = false
---@type MacroStep[]
LocReference.MacroTable = {}
---@type Loop[]
local Loops = {}
local Step, CurLoop = 0, 0
local Owner = Owner or LocalPlayer()

LocReference.ConFile  = CreateClientConVar("peak_concommac_file", "default", true, false, "Name of the currently selected file with Macro instructions")
local SuppressMessages  = CreateClientConVar("peak_concommac_messageoff", 0, true, false, "Turn off chat messages from Console Command Macro")
local SuppressSounds  = CreateClientConVar("peak_concommac_soundoff", 0, true, false, "Turn off sounds from Console Command Macro")

local WAIT = 1
local CONCOMMAND = 2
local LOOPSTART = 3
local LOOPEND = 4

---@type ActionFunction[]
local Action = {
	function(var, step) -- Wait
		var = tonumber(var)
		if not var then var = 0 end

		local time = CurTime()

		while ( CurTime() - time < var ) and not Stop do
			step = coroutine.yield(step)
		end

		return step
	end,


	function(var, step) -- Concommand
		Owner:ConCommand( var )

		return step
	end,


	function(var, step) -- Loop start
		var = tonumber(var)
		if not var then var = 1 end

		CurLoop = CurLoop + 1
		Loops[CurLoop] = {
			Repeats = var - 1,
			Jump = step
		}
--		print("Setting loop " .. CurLoop .. ", set to repeat for " .. var)
		return step
	end,


	function(var, step) -- Loop end
		local Repeats = Loops[CurLoop].Repeats
--		print("Loop end, repeats left: " .. Repeats)
		if Repeats > 0 then
			step = Loops[CurLoop].Jump
			Loops[CurLoop].Repeats = Repeats - 1
		else
			Loops[CurLoop] = nil
--			print("Loop " .. CurLoop .. " done")
			if CurLoop > 0 then
				CurLoop = CurLoop - 1
			end
		end

		return step
	end
}

-- Default Macro Setup
---@type MacroStep[]
LocReference.DefaultMacro = {
	{
		Type = WAIT,
		Var = 1
	},

	{
		Type = LOOPSTART,
		Var = 100
	},

	{
		Type = CONCOMMAND,
		Var = ""
	},

	{
		Type = WAIT,
		Var = 0.01
	},

	{
		Type = CONCOMMAND,
		Var = ""
	},

	{
		Type = WAIT,
		Var = 0.01
	},

	{
		Type = LOOPEND
	}
}

---@param step integer
local function macro(step)
	while true do
		step = coroutine.yield(step)
--		print("Cor enter, step: " .. step)
		if step and not Stop then
			local a = LocReference.MacroTable[step]
			if a then
				step = Action[a.Type](a.Var, step) + 1
--				print("Step valid, step now: " .. step)
			else
				if not SuppressMessages:GetBool() then Owner:ChatPrint("Console Macro finished!") end
				if not SuppressSounds:GetBool() then surface.PlaySound("buttons/button1.wav") end
				LocReference.Working = false
				Stop = false
				CurLoop = 0
				Loops = {}
			end
		else
			if not SuppressMessages:GetBool() then Owner:ChatPrint("Console Macro stopped!") end
			if not SuppressSounds:GetBool() then surface.PlaySound("buttons/button6.wav") end
			LocReference.Working = false
			Stop = false
			CurLoop = 0
			Loops = {}
		end
	end
end

local cor = coroutine.create(macro)

local function MacroTick()
	if LocReference.Working then
		---@type boolean, integer
		local b, step = coroutine.resume(cor, Step)
		assert(b, step)
		if step then
			Step = step
		end
	end
end

local Exceptions = {
	OpenLoop = "Open loop detected in macro. Make sure to close any loops",
	ActionGeneric = "Invalid action",
}

---@param macros MacroStep[]
---@return boolean
local function evaluateAction(macros)
	return true
end

---@param macros MacroStep[]
---@return boolean pass
local function evaluateLoop(macros)
	-- Put loops in a stack
	local top = 0

	for _, mac in ipairs(macros) do
		if mac.Type == LOOPSTART then
			top = top + 1
		elseif mac.Type == LOOPEND then
			if top == 0 then return false end
			top = top - 1
		end
	end

	return top == 0
end

---@param macros MacroStep[]
---@return boolean pass
---@return string? errorMsg
local function evaluate(macros)
	if not evaluateLoop(macros) then
		return false, Exceptions.OpenLoop
	end

	if not evaluateAction(macros) then
		return false, Exceptions.ActionGeneric
	end

	return true
end

hook.Add("Think", "PEAKConCommandMacro", MacroTick)

concommand.Add( "peak_mac_start", function()
	if not Owner or not IsValid(Owner) then Owner = LocalPlayer() end

	if not LocReference.Working then
		if not SuppressMessages:GetBool() then Owner:ChatPrint("Console Macro starting!") end
		if not SuppressSounds:GetBool() then surface.PlaySound("buttons/blip1.wav") end

		local pass, errMsg = evaluate(LocReference.MacroTable)
		if pass then
			LocReference.Working = true
			Stop = false
			Step = 1
			print("start")
		else
			if not SuppressMessages:GetBool() then Owner:ChatPrint(Format("Error: %s", errMsg)) end
			if not SuppressSounds:GetBool() then surface.PlaySound("buttons/button10.wav") end
			MsgN(Format("[Concommand Macro] Error: %s", errMsg))

			-- REQUEST: Highlight blocks that are causing error?
		end
	else
		Stop = true
		print("manual stop")
	end
end )

include("derma/ccm_derma.lua")
