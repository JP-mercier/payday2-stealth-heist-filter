-- CrimeNet filters menu: "Heist list" (Off / Real stealth / High value
-- stealth), "Always show friends" (Off / On) and "Sort by heist" (Off / On),
-- placed right under the vanilla Tactic filter.
--
-- Sort by heist: the server list (VanillaHUD Plus FastNet or vanilla) is
-- re-sorted A-Z by heist name after each refresh, with FastNet's order
-- (difficulty, then player count) kept inside each heist. The Heist filter
-- dropdown is sorted A-Z too, "Any" first.

dofile(ModPath .. "lua/core.lua")

local SHF = StealthHeistFilter
local HEIST_ITEM = "stealth_heist_filter"
local FRIENDS_ITEM = "stealth_heist_filter_friends"
local SORT_ITEM = "stealth_heist_filter_sort"

Hooks:Add("LocalizationManagerPostInit", "StealthHeistFilterLocalization", function(loc)
	SHF:add_strings(loc)
end)

function MenuCallbackHandler:stealth_heist_filter_choice(item)
	SHF:set_crimenet_mode(item:value())
end

function MenuCallbackHandler:stealth_heist_filter_friends_choice(item)
	SHF:set_show_friends(item:value() == 2)
end

function MenuCallbackHandler:stealth_heist_filter_sort_choice(item)
	SHF:set_sort_by_heist(item:value() == 2)
end

local function is_standard_mode()
	local mode = Global.game_settings and Global.game_settings.gamemode_filter
	return not mode or mode == GamemodeStandard.id
end

local ITEMS = {
	{
		name = HEIST_ITEM,
		text_id = "shf_crimenet_filter",
		help_id = "shf_crimenet_filter_help",
		callback = "stealth_heist_filter_choice",
		options = {
			{ "shf_mode_off", 1 },
			{ "shf_mode_all", 2 },
			{ "shf_mode_high_value", 3 },
		},
		value = function()
			return SHF:crimenet_mode()
		end,
	},
	{
		name = FRIENDS_ITEM,
		text_id = "shf_show_friends",
		help_id = "shf_show_friends_help",
		callback = "stealth_heist_filter_friends_choice",
		options = {
			{ "shf_off", 1 },
			{ "shf_on", 2 },
		},
		value = function()
			return SHF:show_friends() and 2 or 1
		end,
	},
	{
		name = SORT_ITEM,
		text_id = "shf_sort_by_heist",
		help_id = "shf_sort_by_heist_help",
		callback = "stealth_heist_filter_sort_choice",
		options = {
			{ "shf_off", 1 },
			{ "shf_on", 2 },
		},
		value = function()
			return SHF:sort_by_heist() and 2 or 1
		end,
	},
}

local function position_after(node, name)
	for index, other in ipairs(node:items()) do
		if other:name() == name then
			return index + 1
		end
	end
end

local function ensure_items(node)
	if not node or not node.item then
		return
	end

	-- Only the PC filters node has the Tactic item.
	if not node:item("job_plan_filter") then
		return
	end

	local previous = "job_plan_filter"

	for _, def in ipairs(ITEMS) do
		local item = node:item(def.name)

		if not item then
			local data_node = { type = "MenuItemMultiChoice" }
			for _, option in ipairs(def.options) do
				table.insert(data_node, { _meta = "option", text_id = option[1], value = option[2] })
			end

			item = node:create_item(data_node, {
				name = def.name,
				text_id = def.text_id,
				help_id = def.help_id,
				callback = def.callback,
				filter = true,
				visible_callback = "is_multiplayer is_win32",
			})

			local position = position_after(node, previous)
			if position then
				node:insert_item(item, position)
			else
				node:add_item(item)
			end
		end

		item:set_value(def.value())
		previous = def.name
	end
end

local function update_items(node)
	if not node or not node.item then
		return
	end

	local not_friends_only = not Global.game_settings.search_friends_only

	local heist_item = node:item(HEIST_ITEM)
	if heist_item then
		heist_item:set_visible(is_standard_mode())
		heist_item:set_enabled(not_friends_only)
	end

	local friends_item = node:item(FRIENDS_ITEM)
	if friends_item then
		friends_item:set_enabled(not_friends_only)
	end
end

local function upper(text)
	return utf8 and utf8.to_upper and utf8.to_upper(text) or string.upper(text)
end

local function server_sort_key(params)
	local name = params.columns and params.columns[2] or params.real_level_name
	local difficulty = tonumber(params.is_crime_spree and params.crime_spree or params.difficulty_num) or 2

	return {
		name = upper(type(name) == "string" and name or ""),
		difficulty = difficulty + (params.is_one_down and 0.5 or 0),
		players = tonumber(params.num_plrs) or 0,
		id = tostring(params.room_id),
	}
end

-- Sorts the lobby rows in place. Rows without a room_id (back button,
-- filters, corner buttons) stay where they are.
local function sort_server_list(node)
	if not SHF:sort_by_heist() or not node or not node.items then
		return
	end

	local items = node:items()
	if type(items) ~= "table" then
		return
	end

	local slots, rooms, keys = {}, {}, {}
	for index, item in ipairs(items) do
		local params = item.parameters and item:parameters()
		if params and params.room_id and not params.back and not params.filter and not params.pd2_corner then
			table.insert(slots, index)
			table.insert(rooms, item)
			keys[item] = server_sort_key(params)
		end
	end

	if #rooms < 2 then
		return
	end

	table.sort(rooms, function(a, b)
		local ka, kb = keys[a], keys[b]
		if ka.name ~= kb.name then
			return ka.name < kb.name
		end
		if ka.difficulty ~= kb.difficulty then
			return ka.difficulty < kb.difficulty
		end
		if ka.players ~= kb.players then
			return ka.players < kb.players
		end
		return ka.id < kb.id
	end)

	for i, index in ipairs(slots) do
		items[index] = rooms[i]
	end
end

local function option_label(params)
	local text = params.text_id or ""
	if params.localize ~= false and managers.localization then
		text = managers.localization:text(text)
	end
	return upper(tostring(text))
end

-- Heist filter dropdown A-Z, "Any" (value -1) first.
local function sort_heist_dropdown(node)
	if not SHF:sort_by_heist() then
		return
	end

	local item = node:item("job_id_filter")
	local options = item and item._all_options
	if type(options) ~= "table" or #options < 2 or not item._show_options then
		return
	end

	local labels = {}
	for _, option in ipairs(options) do
		labels[option] = option_label(option:parameters())
	end

	local value = item:value()
	table.sort(options, function(a, b)
		local pa, pb = a:parameters(), b:parameters()
		local any_a, any_b = pa.value == -1, pb.value == -1
		if any_a ~= any_b then
			return any_a
		end
		if labels[a] ~= labels[b] then
			return labels[a] < labels[b]
		end
		return (tonumber(pa.value) or 0) < (tonumber(pb.value) or 0)
	end)

	item:_show_options(nil)
	if value ~= nil then
		item:set_value(value)
	end
end

-- Wrapped at MenuManagerInitialize, after every mod's menumanager hooks
-- (VanillaHUD Plus FastNet replaces modify_node), so this wrapper is the
-- outermost one.
Hooks:Add("MenuManagerInitialize", "StealthHeistFilterMenu", function()
	local Initiator = MenuCrimeNetFiltersInitiator
	if not Initiator or Initiator._stealth_heist_filter_wrapped then
		return
	end
	Initiator._stealth_heist_filter_wrapped = true

	local modify_node_original = Initiator.modify_node
	function Initiator:modify_node(original_node, ...)
		local node = modify_node_original(self, original_node, ...)
		ensure_items(node or original_node)
		update_items(node or original_node)
		local ok, err = pcall(sort_heist_dropdown, node or original_node)
		if not ok then
			log("[Stealth Heist Filter] heist filter sort failed: " .. tostring(err))
		end
		return node
	end

	local update_node_original = Initiator.update_node
	function Initiator:update_node(node, ...)
		local result = update_node_original(self, node, ...)
		update_items(node)
		return result
	end

	-- Server list (FastNet replaces refresh_node in its menumanager hook,
	-- which runs before this).
	local Browser = MenuSTEAMHostBrowser
	if Browser and Browser.refresh_node then
		local refresh_node_original = Browser.refresh_node
		function Browser:refresh_node(node, ...)
			local result = refresh_node_original(self, node, ...)
			local ok, err = pcall(sort_server_list, result or node)
			if not ok then
				log("[Stealth Heist Filter] server list sort failed: " .. tostring(err))
			end
			return result
		end
	end
end)
