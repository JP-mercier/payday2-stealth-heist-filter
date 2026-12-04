-- CrimeNet lobby search.
--
-- Heist list: the lobby backend takes one filter per key and the heist is a
-- single numeric job_id, so "any of these heists" can't be asked of the
-- server. Instead the search asks for FETCH_COUNT lobbies (with every other
-- vanilla filter still applied server side), keeps the ones on the heist
-- list, and stops at the player's Maximum servers setting.
--
-- Always show friends: a second, friends-only browser runs next to every
-- normal search. Its lobbies are cached and appended to the next normal
-- result, so friends show up whatever the other filters say (they appear one
-- refresh late, CrimeNet refreshes every 5 s).

dofile(ModPath .. "lua/core.lua")

local SHF = StealthHeistFilter
local MM = NetworkMatchMakingSTEAM

-- 200 is the EOS lobby search maximum.
local FETCH_COUNT = 200
local FRIENDS_FETCH_COUNT = 50

-- Same as vanilla search_lobby.
local INTEREST_KEYS = {
	"owner_id",
	"owner_name",
	"level",
	"difficulty",
	"permission",
	"state",
	"num_players",
	"drop_in",
	"min_level",
	"kick_option",
	"job_class_min",
	"job_class_max",
	"allow_mods",
}

local function is_standard_mode()
	local mode = Global.game_settings and Global.game_settings.gamemode_filter
	return not mode or mode == GamemodeStandard.id
end

local function validated_value(lobby, key)
	local value = lobby:key_value(key)
	if value ~= "value_missing" and value ~= "value_pending" then
		return value
	end
	return nil
end

-- Mirrors the per-lobby conversion in vanilla search_lobby's refresh_lobby.
local function convert_lobby(self, lobby)
	local owner_name = lobby:key_value("owner_name")
	if type(owner_name) ~= "string" or utf8.len(owner_name) > NetworkManager.MAX_PEER_NAME_LENGTH then
		return nil
	end

	local attributes = {
		numbers = self:_lobby_to_numbers(lobby),
	}
	attributes.mutators = self:_get_mutators_from_lobby(lobby)
	attributes.crime_spree = tonumber(validated_value(lobby, "crime_spree"))
	attributes.crime_spree_mission = validated_value(lobby, "crime_spree_mission")
	attributes.mods = validated_value(lobby, "mods")
	attributes.one_down = tonumber(validated_value(lobby, "one_down"))
	attributes.skirmish = tonumber(validated_value(lobby, "skirmish"))
	attributes.skirmish_wave = tonumber(validated_value(lobby, "skirmish_wave"))
	attributes.skirmish_weekly_modifiers = validated_value(lobby, "skirmish_weekly_modifiers")

	return self:_make_room_info(lobby), attributes
end

local last_friends_logged

local function friends_search_done(self)
	local browser = self._stealth_heist_filter_friends_browser
	if not browser then
		return
	end

	local cache = {}
	local lobbies = browser:lobbies()

	if lobbies then
		for _, lobby in ipairs(lobbies) do
			local room, attributes = convert_lobby(self, lobby)
			if room then
				table.insert(cache, { room = room, attributes = attributes })
			end
		end
	end

	self._stealth_heist_filter_friends = cache

	if #cache ~= last_friends_logged then
		last_friends_logged = #cache
		log("[Stealth Heist Filter] friends search: " .. #cache .. " lobbies")
	end
end

local function start_friends_search(self)
	if not self._stealth_heist_filter_friends_browser then
		self._stealth_heist_filter_friends_browser = LobbyBrowser(function()
			friends_search_done(self)
		end, function()
			return
		end)
	end

	local browser = self._stealth_heist_filter_friends_browser
	local keys = {}
	for i, key in ipairs(INTEREST_KEYS) do
		keys[i] = key
	end

	if self._BUILD_SEARCH_INTEREST_KEY then
		table.insert(keys, self._BUILD_SEARCH_INTEREST_KEY)
	end

	browser:clear_lobby_filters()
	browser:set_interest_keys(keys)
	browser:set_distance_filter(self._distance_filter)
	browser:set_friends_only(true)
	-- Same game build only: other builds can't be joined anyway.
	browser:set_lobby_filter(self._BUILD_SEARCH_INTEREST_KEY, "true", "equal")
	browser:set_max_lobby_return_count(FRIENDS_FETCH_COUNT)
	browser:refresh()
end

local search_lobby_original = MM.search_lobby

function MM:search_lobby(friends_only, no_filters, ...)
	-- Lobby & Join Fixes (formerly Matchmaking Fixes) runs quickplay as a filtered search;
	-- quickplay keeps its own rules.
	local ljf = rawget(_G, "LobbyJoinFixes")
	local mmf = rawget(_G, "MatchmakingFixes")
	if (ljf and ljf._quickplay_search) or (mmf and mmf._quickplay_search) then
		self._stealth_heist_filter_add_friends = false
		self._stealth_heist_filter_search = nil
		return search_lobby_original(self, friends_only, no_filters, ...)
	end

	-- A friends-only search already returns friends; nothing to add.
	self._stealth_heist_filter_add_friends = SHF:show_friends() and not friends_only and not Global.game_settings.playing_lan

	if self._stealth_heist_filter_add_friends and self:_has_callback("search_lobby") then
		start_friends_search(self)
	end

	local set = SHF:crimenet_set()
	local contract = self:get_lobby_filter("job_id")

	-- Heist list is off for friends-only searches, other game modes, and when
	-- the vanilla Contract filter already picks one heist.
	if not set or friends_only or no_filters or not is_standard_mode() or (contract and contract ~= -1) then
		self._stealth_heist_filter_search = nil
		return search_lobby_original(self, friends_only, no_filters, ...)
	end

	local max_count = self._lobby_return_count or 30

	self._stealth_heist_filter_search = {
		set = set,
		max_count = max_count,
	}

	self._lobby_return_count = math.max(max_count, FETCH_COUNT)
	search_lobby_original(self, friends_only, no_filters, ...)
	self._lobby_return_count = max_count
end

local last_logged

local function filter_results(self, info, search)
	local room_list = info.room_list
	local attribute_list = info.attribute_list
	local kept_rooms, kept_attributes = {}, {}
	local shown = 0

	for i, room in ipairs(room_list) do
		local attributes = attribute_list[i]
		local numbers = attributes and attributes.numbers
		local job_index = numbers and numbers[1] and math.floor(numbers[1] / 1000)
		local job_id = job_index and tweak_data.narrative:get_job_name_from_index(job_index)

		if job_id and search.set[job_id] then
			table.insert(kept_rooms, room)
			table.insert(kept_attributes, attributes)

			-- Count only lobbies CrimeNet will actually show.
			if self:is_server_ok(false, room, attributes, nil) then
				shown = shown + 1
				if shown >= search.max_count then
					break
				end
			end
		end
	end

	info.room_list = kept_rooms
	info.attribute_list = kept_attributes

	local summary = #room_list .. " returned, " .. #kept_rooms .. " kept, " .. shown .. " joinable"
	if summary ~= last_logged then
		last_logged = summary
		log("[Stealth Heist Filter] lobby search: " .. summary .. " (max " .. search.max_count .. ")")
	end
end

local function add_friends(self, info)
	local friends = self._stealth_heist_filter_friends
	if not friends or #friends == 0 then
		return
	end

	local present = {}
	for _, room in ipairs(info.room_list) do
		present[room.room_id] = true
	end

	for _, entry in ipairs(friends) do
		if not present[entry.room.room_id] then
			present[entry.room.room_id] = true
			table.insert(info.room_list, entry.room)
			table.insert(info.attribute_list, entry.attributes)
		end
	end
end

local call_callback_original = MM._call_callback

function MM:_call_callback(name, info, ...)
	if name == "search_lobby" and type(info) == "table" and info.room_list and info.attribute_list then
		local search = self._stealth_heist_filter_search
		if search then
			filter_results(self, info, search)
		end
		if self._stealth_heist_filter_add_friends then
			add_friends(self, info)
		end
	end
	return call_callback_original(self, name, info, ...)
end
