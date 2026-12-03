-- Contract Broker: two extra buttons on the Tactic tab. Vanilla "Stealthable"
-- shows a job if any day has a ghost_bonus, which lets loud-only heists such
-- as No Mercy through. These buttons use the fixed lists in core.lua instead.

dofile(ModPath .. "lua/core.lua")

local SHF = StealthHeistFilter

-- The broker's filters get a job's tweak table, not its ID. The broker only
-- lists jobs that are not wrapped_to_job, and for those job_data(id) returns
-- tweak_data.narrative.jobs[id] itself, so a reverse lookup by table works.
local id_cache = setmetatable({}, { __mode = "k" })

local function job_id_of(job_tweak)
	local id = id_cache[job_tweak]
	if id == nil then
		id = false
		for job_id, tweak in pairs(tweak_data.narrative.jobs) do
			if tweak == job_tweak then
				id = job_id
				break
			end
		end
		id_cache[job_tweak] = id
	end
	return id
end

Hooks:PostHook(ContractBrokerGui, "_setup_filter_tactic", "StealthHeistFilter_setup", function(self)
	SHF:add_strings()

	local count = #self._filter_buttons
	local last_y = count > 0 and self._filter_buttons[count]:bottom() + 1 or 0
	local check_new_job_data = {
		filter_key = "job",
		filter_func = ContractBrokerGui.perform_filter_tactic,
	}

	self._stealth_heist_filter = {}

	for _, entry in ipairs({
		{ "stealth_heist_filter_all", "all" },
		{ "stealth_heist_filter_high_value", "high_value" },
	}) do
		local index = #self._filter_buttons + 1
		check_new_job_data.filter_param = index
		self._stealth_heist_filter[index] = entry[2]

		local button = self:_add_filter_button(entry[1], last_y, {
			check_new_job_data = check_new_job_data,
		})
		last_y = button:bottom() + 1
	end
end)

local perform_filter_tactic_original = ContractBrokerGui.perform_filter_tactic

function ContractBrokerGui:perform_filter_tactic(job_tweak, wrapped_tweak, optional_current_filter, ...)
	local current_filter = optional_current_filter or self._current_filter or 1
	local which = self._stealth_heist_filter and self._stealth_heist_filter[current_filter]

	if which then
		local id = job_id_of(job_tweak)
		return id and SHF.sets[which][id] or false
	end

	return perform_filter_tactic_original(self, job_tweak, wrapped_tweak, optional_current_filter, ...)
end
