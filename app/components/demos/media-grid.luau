-- Adaptive inline media gallery: switch between 1, 2, 3, 4, or 6 attachments;
-- click a spoiler to reveal/re-hide it, and click an un-veiled tile to inspect
-- it in a lightbox.
local lightbox = use "lightbox"
local media_grid = use "media-grid"
local segmented = use "segmented"

local ALL_ITEMS: { any } = {
	{ src = "demos/scan.jpg", alt = "Architecture sketch" },
	{ src = "demos/scan.jpg", alt = "Release walkthrough", kind = "video", duration = "1:24" },
	{ src = "demos/scan.jpg", alt = "Spoiler: new palette", spoiler = true },
	{ src = "demos/scan.jpg", alt = "Dark mode preview" },
	{ src = "demos/scan.jpg", alt = "Mobile layout", kind = "video", duration = "0:42" },
	{ src = "demos/scan.jpg", alt = "Final export" },
}

type State = {
	count: string,
	revealed: { [number]: boolean },
	viewing: number?,
}

return mod<<State>> {
	init = function(previous)
		return previous or { count = "3", revealed = {}, viewing = nil }
	end,

	update = function(state, msg)
		if msg == "close-lightbox" then
			state.viewing = nil
		elseif type(msg) == "table" and msg.select then
			state.count = msg.select
			state.viewing = nil
		elseif type(msg) == "table" and msg.msg == "toggle-spoiler" and type(msg.index) == "number" then
			state.revealed[msg.index] = not state.revealed[msg.index]
		elseif type(msg) == "table" and msg.msg == "open-media" and type(msg.index) == "number" then
			state.viewing = msg.index
		elseif type(msg) == "table" and type(msg.picture) == "number" then
			state.viewing = msg.picture
		end
	end,

	view = function(state)
		local n = tonumber(state.count) or 3
		local slice: { any } = {}
		local pictures: { any } = {}
		for index = 1, n do
			local item = ALL_ITEMS[index]
			slice[index] = item
			pictures[index] = { src = item.src, title = item.alt }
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
				open = state.viewing ~= nil,
				dismiss = "close-lightbox",
				pictures = pictures,
				index = state.viewing or 1,
			},
		}
	end,
}
