-- Shared data and settings for Stealth Heist Filter.

StealthHeistFilter = StealthHeistFilter or {}

local SHF = StealthHeistFilter

if SHF.loaded then
	return
end

SHF.loaded = true

-- Job IDs from tweak_data.narrative.jobs. Several IDs per heist cover the
-- variants (pro, day/night, wrappers): the broker lists the wrapper, while a
-- CrimeNet lobby carries the variant the host actually started.
SHF.STEALTH_JOBS = {
	-- Bain
	"branchbank_cash", "branchbank_deposit", "branchbank_gold", "branchbank_gold_prof",
	"branchbank", "branchbank_prof",              -- Bank Heist (Cash/Deposit/Gold/Random)
	"roberts",                                    -- GO Bank
	"jewelry_store",                              -- Jewelry Store
	"family",                                     -- Diamond Store
	"gallery",                                    -- Art Gallery
	"cage",                                       -- Car Shop
	"kosugi",                                     -- Shadow Raid
	"arm_for",                                    -- Transport: Train Heist
	"arena",                                      -- Alesso Heist
	"auc",                                        -- (new Bain heist, ID auc)
	-- Vlad
	"four_stores",                                -- Four Stores
	"nightclub",                                  -- Nightclub
	"ukrainian_job", "ukrainian_job_prof",        -- Ukrainian Job
	"bex",                                        -- San Martin Bank
	"fex",                                        -- Buluc's Mansion
	"chca",                                       -- Black Cat
	-- Hector
	"firestarter",                                -- Firestarter
	-- The Elephant
	"framing_frame",                              -- Framing Frame
	"election_day",                               -- Election Day
	"welcome_to_the_jungle", "welcome_to_the_jungle_prof",
	"welcome_to_the_jungle_night", "welcome_to_the_jungle_night_prof",
	"welcome_to_the_jungle_wrapper", "welcome_to_the_jungle_wrapper_prof", -- Big Oil
	-- The Dentist
	"big",                                        -- Big Bank
	"mus",                                        -- The Diamond
	"kenaz",                                      -- Golden Grin Casino
	"hox_3",                                      -- Hoxton Revenge
	-- The Butcher
	"friend",                                     -- Scarface Mansion
	-- Classics
	"red2",                                       -- First World Bank
	"dah",                                        -- Diamond Heist
	-- Jimmy
	"dark",                                       -- Murky Station
	-- The Continental
	"fish",                                       -- Yacht Heist
	-- Locke
	"vit",                                        -- White House
	"sah",                                        -- Shacklethorne Auction
	"tag",                                        -- Breakin' Feds
	"mex",                                        -- Border Crossing
	"pex",                                        -- Breakfast in Tijuana
	-- Jiu Feng
	"chas",                                       -- Dragon Heist
	"sand",                                       -- Ukrainian Prisoner
	-- Shayu
	"pent",                                       -- Mountain Master
	-- McShay
	"ranc",                                       -- Midland Ranch
	"trai",                                       -- Lost in Transit
	-- Blaine
	"corp",                                       -- Hostile Takeover
	"deep",                                       -- Crude Awakening
}

SHF.HIGH_VALUE_JOBS = {
	"ukrainian_job", "ukrainian_job_prof",        -- Ukrainian Job
	"kosugi",                                     -- Shadow Raid
	"big",                                        -- Big Bank
	"mus",                                        -- The Diamond
	"kenaz",                                      -- Golden Grin Casino
	"dark",                                       -- Murky Station
	"sah",                                        -- Shacklethorne Auction
	"tag",                                        -- Breakin' Feds
	"pex",                                        -- Breakfast in Tijuana
	"chca",                                       -- Black Cat
	"pent",                                       -- Mountain Master
	"framing_frame",                              -- Framing Frame
	"election_day",                               -- Election Day
	"red2",                                       -- First World Bank
	"arena",                                      -- Alesso Heist
	"friend",                                     -- Scarface Mansion
	"auc",                                        -- (new Bain heist, ID auc)
}

local function to_set(list)
	local set = {}
	for _, id in ipairs(list) do
		set[id] = true
	end
	return set
end

SHF.sets = {
	all = to_set(SHF.STEALTH_JOBS),
	high_value = to_set(SHF.HIGH_VALUE_JOBS),
}

-- CrimeNet filter modes, in menu order.
SHF.MODE_OFF = 1
SHF.MODE_SETS = {
	[2] = "all",
	[3] = "high_value",
}

SHF.STRINGS = {
	stealth_heist_filter_all = "Real Stealth",
	stealth_heist_filter_high_value = "High Value",
	shf_crimenet_filter = "Heist list",
	shf_crimenet_filter_help = "Only search for lobbies on these heists. The server list is filled up to Maximum servers with matching lobbies.",
	shf_mode_off = "Off",
	shf_mode_all = "Real stealth",
	shf_mode_high_value = "High value stealth",
	shf_show_friends = "Always show friends",
	shf_show_friends_help = "Also search for friends' lobbies and add them to the list, whatever the other filters say.",
	shf_sort_by_heist = "Sort by heist",
	shf_sort_by_heist_help = "Sort the server list and the Heist filter alphabetically by heist name.",
	shf_off = "Off",
	shf_on = "On",
}

local strings_added = false

function SHF:add_strings(loc)
	loc = loc or managers.localization
	if strings_added or not loc then
		return
	end
	loc:add_localized_strings(self.STRINGS)
	strings_added = true
end

SHF.save_path = SavePath .. "stealth_heist_filter.json"
SHF.settings = {
	crimenet_mode = SHF.MODE_OFF,
	show_friends = false,
	sort_by_heist = true,
}

function SHF:load()
	local file = io.open(self.save_path, "r")
	if not file then
		return
	end
	local ok, data = pcall(json.decode, file:read("*all"))
	file:close()
	if not ok or type(data) ~= "table" then
		return
	end
	if self.MODE_SETS[data.crimenet_mode] then
		self.settings.crimenet_mode = data.crimenet_mode
	end
	if type(data.show_friends) == "boolean" then
		self.settings.show_friends = data.show_friends
	end
	if type(data.sort_by_heist) == "boolean" then
		self.settings.sort_by_heist = data.sort_by_heist
	end
end

function SHF:save()
	local file = io.open(self.save_path, "w+")
	if file then
		file:write(json.encode(self.settings))
		file:close()
	end
end

function SHF:crimenet_mode()
	return self.settings.crimenet_mode
end

function SHF:set_crimenet_mode(mode)
	if mode ~= self.MODE_OFF and not self.MODE_SETS[mode] then
		mode = self.MODE_OFF
	end
	if self.settings.crimenet_mode ~= mode then
		self.settings.crimenet_mode = mode
		self:save()
	end
end

function SHF:show_friends()
	return self.settings.show_friends
end

function SHF:set_show_friends(value)
	value = value and true or false
	if self.settings.show_friends ~= value then
		self.settings.show_friends = value
		self:save()
	end
end

function SHF:sort_by_heist()
	return self.settings.sort_by_heist
end

function SHF:set_sort_by_heist(value)
	value = value and true or false
	if self.settings.sort_by_heist ~= value then
		self.settings.sort_by_heist = value
		self:save()
	end
end

-- The job ID set for the current CrimeNet mode, or nil when off.
function SHF:crimenet_set()
	local key = self.MODE_SETS[self.settings.crimenet_mode]
	return key and self.sets[key] or nil
end

SHF:load()
