-- Adaptive inline media gallery: switch between 1, 2, 3, 4, or 6 attachments;
-- click a spoiler to reveal/re-hide it, and click an un-veiled tile to inspect
-- it in a lightbox.
local lightbox = use "lightbox"
local media_grid = use "media-grid"
local segmented = use "segmented"

local ALL_ITEMS: { any } = {
	{ src = "scan.jpg", alt = "Architecture sketch" },
	{ src = "scan.jpg", alt = "Release walkthrough", kind = "video", duration = "1:24" },
	{ src = "scan.jpg", alt = "Spoiler: new palette", spoiler = true },
	{ src = "scan.jpg", alt = "Dark mode preview" },
	{ src = "scan.jpg", alt = "Mobile layout", kind = "video", duration = "0:42" },
	{ src = "scan.jpg", alt = "Final export" },
}

type State = {
	count: string,
	revealed: { [number]: boolean },
	viewing: number?,
}

local function is_visible(item: any, index: number, revealed: { [number]: boolean }): boolean
	return item.spoiler ~= true or revealed[index] == true
end

local function visible_gallery_indices(n: number, revealed: { [number]: boolean }): { number }
	local visible: { number } = {}
	for index = 1, n do
		if is_visible(ALL_ITEMS[index], index, revealed) then
			table.insert(visible, index)
		end
	end
	return visible
end

return mod<<State>> {
	init = function(previous)
		return previous or { count = "3", revealed = {}, viewing = nil }
	end,

	update = function(state, msg)
		local n = tonumber(state.count) or 3
		if msg == "close-lightbox" then
			state.viewing = nil
		elseif type(msg) == "table" and msg.select then
			state.count = msg.select
			state.viewing = nil
		elseif type(msg) == "table" and msg.msg == "toggle-spoiler" and type(msg.index) == "number" then
			state.revealed[msg.index] = not state.revealed[msg.index]
			if state.viewing == msg.index and not state.revealed[msg.index] then
				state.viewing = nil
			end
		elseif type(msg) == "table" and msg.msg == "open-media" and type(msg.index) == "number" then
			local item = ALL_ITEMS[msg.index]
			if item and is_visible(item, msg.index, state.revealed) then
				state.viewing = msg.index
			end
		elseif type(msg) == "table" and type(msg.picture) == "number" then
			local visible = visible_gallery_indices(n, state.revealed)
			state.viewing = visible[msg.picture]
		end
	end,

	view = function(state)
		local n = tonumber(state.count) or 3
		local slice: { any } = {}
		local pictures: { any } = {}
		local viewer_index = 1
		local viewing_visible = false
		for index = 1, n do
			local item = ALL_ITEMS[index]
			slice[index] = item
			if is_visible(item, index, state.revealed) then
				table.insert(pictures, { src = item.src, title = item.alt })
				if state.viewing == index then
					viewer_index = #pictures
					viewing_visible = true
				end
			end
		end
		return ui.column {
			gap = "normal",
			segmented {
				selected = state.count,
				small = true,
				options = {
					{ id = "1", label = "1" },
					{ id = "2", label = "2" },
					{ id = "3", label = "3" },
					{ id = "4", label = "4" },
					{ id = "6", label = "6 (+2)" },
				},
			},
			media_grid {
				width = 360,
				items = slice,
				revealed = state.revealed,
				msg = "open-media",
				reveal = "toggle-spoiler",
			},
			lightbox {
				open = viewing_visible,
				dismiss = "close-lightbox",
				pictures = pictures,
				index = viewer_index,
			},
		}
	end,
}
