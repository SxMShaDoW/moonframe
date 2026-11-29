-- Smart inline attachment gallery for chat messages: adapts cleanly to 1
-- (single aspect-bounded preview), 2 (side-by-side), 3 (1 large + 2 stacked),
-- or 4+ (2x2 grid with +N overflow overlay on the last tile). Supports image
-- and video-poster items (play badge + duration chip), optional spoiler veil
-- toggles, and click messages (e.g. to open a `lightbox`).

type MediaItem = {
	src: string?,
	alt: string?,
	kind: string?,
	duration: string?,
	spoiler: boolean?,
	revealed: boolean?,
	aspect: number?,
	msg: any,
}

type Props = {
	items: { MediaItem },
	width: number?,
	height: number?,
	gap: number?,
	msg: any,
	reveal: any,
	revealed: { [number]: boolean }?,
	to: string?,
}

-- Attaches `index` (1-based) to a click message template (table or scalar).
local function with_index(base: any, index: number): any
	if base == nil then
		return nil
	end
	if type(base) == "table" then
		local out: { [any]: any } = {}
		for key, value in base do
			out[key] = value
		end
		out.index = index
		return out
	end
	return { msg = base, index = index }
end

local function is_revealed(props: Props, item: MediaItem, index: number): boolean
	if item.revealed == true then
		return true
	end
	if props.revealed and props.revealed[index] then
		return true
	end
	return false
end

local function tile(props: Props, item: MediaItem, index: number, width: number, height: number, overflow: number?): Element
	local is_video = item.kind == "video"
	local veiled = item.spoiler == true and not is_revealed(props, item, index)
	local has_overflow = overflow ~= nil and overflow > 0

	local click_msg: any
	if veiled then
		click_msg = if props.reveal ~= nil then with_index(props.reveal, index) else { reveal = index }
	elseif item.msg ~= nil then
		click_msg = item.msg
	else
		click_msg = with_index(props.msg, index)
	end

	local media: Element
	if item.src then
		media = ui.image {
			src = item.src,
			width = width,
			height = height,
			fit = "cover",
			class = if veiled then "media-grid-img-veiled" else "media-grid-img",
		}
	else
		media = ui.column {
			class = "media-grid-placeholder",
			width = width,
			height = height,
			align = "center",
			justify = "center",
			gap = "small",
			ui.icon { name = if is_video then "play" else "image", size = "large", tone = "muted" },
			item.alt and ui.text { item.alt, class = "media-grid-alt", truncate = true },
		}
	end

	-- Video play badge and duration chip (hidden while spoiler-veiled or covered by +N overflow).
	local play_badge = if is_video and not veiled and not has_overflow
		then ui.row {
			float = "fill",
			align = "center",
			justify = "center",
			ui.row {
				class = "media-grid-play",
				width = 40,
				height = 40,
				align = "center",
				justify = "center",
				ui.icon { name = "play", size = "normal" },
			},
		}
		else nil

	local duration_chip = if is_video and item.duration and not veiled and not has_overflow
		then ui.row {
			class = "media-grid-duration",
			float = { at = "bottom-right", inset = 8 },
			ui.text { item.duration, class = "media-grid-duration-text" },
		}
		else nil

	-- Spoiler veil (opaque frosted scrim + hatch texture + SPOILER pill) or re-hide toggle when revealed.
	local veil_overlay = if veiled
		then ui.row {
			class = "media-grid-veil",
			float = "fill",
			align = "center",
			justify = "center",
			ui.hatch { class = "media-grid-veil-hatch", width = width, height = height, gap = 10 },
			ui.row {
				float = "fill",
				align = "center",
				justify = "center",
				ui.row {
					class = "media-grid-spoiler-pill",
					align = "center",
					hug = true,
					ui.icon { name = "eye-off", size = "small" },
					ui.text { "SPOILER", class = "media-grid-spoiler-text" },
				},
			},
		}
		else nil

	local rehide_chip = if item.spoiler == true and not veiled and not has_overflow and props.reveal ~= nil
		then ui.row {
			class = "media-grid-rehide",
			float = { at = "top-left", inset = 6 },
			align = "center",
			hug = true,
			msg = with_index(props.reveal, index),
			to = props.to,
			tooltip = "Hide spoiler",
			cursor = "pointer",
			ui.icon { name = "eye-off", size = "small" },
		}
		else nil

	-- +N overflow scrim on tile #4 when more than 4 items are attached.
	local overflow_overlay = if has_overflow
		then ui.row {
			class = "media-grid-overflow",
			float = "fill",
			align = "center",
			justify = "center",
			ui.text { `+{overflow}`, class = "media-grid-overflow-text" },
		}
		else nil

	return ui.row {
		class = "media-grid-tile",
		width = width,
		height = height,
		shrink = false,
		msg = click_msg,
		to = props.to,
		tooltip = if veiled then "Click to reveal spoiler" else item.alt,
		cursor = if click_msg ~= nil then "pointer" else nil,
		media,
		play_badge,
		duration_chip,
		veil_overlay,
		rehide_chip,
		overflow_overlay,
	}
end

return component {
	title = "Media Grid",
	category = "Data",
	icon = "layout-grid",
	description = "Adaptive inline attachment gallery for 1, 2, 3, or 4+ images and video posters, with +N overflow and spoiler veil toggles.",
	when = "Inline photo or video attachments inside a chat message, opening a `lightbox` on click. For a single zoomed image with pan controls use `image-viewer`; for generic file downloads use `file-card`.",
	props = {
		["items"] = "list of { src?, alt?, kind? (\"image\" | \"video\"), duration?, spoiler?, revealed?, aspect?, msg? }",
		["width"] = "gallery width in pixels (default 360)",
		["height"] = "target height in pixels (default 240 for multi-tile, max height 260 for single)",
		["gap"] = "pixel gap between tiles (default 4)",
		["msg"] = "message sent when an un-veiled tile is clicked; receives 1-based `index`",
		["reveal"] = "message sent when a spoiler veil (or re-hide badge) is clicked; receives 1-based `index` (default { reveal = index })",
		["revealed"] = "map of { [index] = true } for currently revealed spoilers (in addition to item.revealed)",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".media-grid"] = { radius = 10, clip = true, border = "all", border_color = "border", background = "secondary" },
		[".media-grid-tile"] = { background = "secondary", clip = true },
		[".media-grid-img"] = { background = "secondary" },
		[".media-grid-img-veiled"] = { opacity = 0.08 },
		[".media-grid-placeholder"] = { background = "secondary", padding = 10 },
		[".media-grid-alt"] = { size = "small", color = "muted-foreground" },
		[".media-grid-play"] = {
			radius = 999,
			background = "#000000/62",
			color = "#ffffff",
			border = "all",
			border_color = "#ffffff/70",
		},
		[".media-grid-play:hover"] = { background = "#000000/80" },
		[".media-grid-duration"] = {
			radius = 4,
			padding = { 1, 6 },
			background = "#000000/74",
			color = "#ffffff",
		},
		[".media-grid-duration-text"] = { size = "small", font = "mono", color = "#ffffff" },
		[".media-grid-veil"] = { background = "secondary/94" },
		[".media-grid-veil-hatch"] = { color = "muted-foreground/18", background = "secondary/85" },
		[".media-grid-spoiler-pill"] = {
			radius = 999,
			padding = { 4, 10 },
			gap = 5,
			background = "#000000/72",
			color = "#ffffff",
		},
		[".media-grid-spoiler-text"] = { size = "small", weight = "semibold", color = "#ffffff" },
		[".media-grid-rehide"] = {
			radius = 999,
			padding = { 3, 6 },
			background = "#000000/62",
			color = "#ffffff",
		},
		[".media-grid-rehide:hover"] = { background = "#000000/82" },
		[".media-grid-overflow"] = { background = "#000000/58" },
		[".media-grid-overflow-text"] = { size = "headline", weight = "bold", color = "#ffffff" },
	},
	example = {
		width = 340,
		items = {
			{ src = "demos/scan.jpg", alt = "Architecture sketch" },
			{ src = "demos/scan.jpg", alt = "Walkthrough clip", kind = "video", duration = "1:24" },
			{ src = "demos/scan.jpg", alt = "Release notes spoiler", spoiler = true },
		},
		msg = "open-media",
		reveal = "toggle-spoiler",
	},
	usage = [[local media_grid = use "media-grid"

media_grid {
	width = 360,
	items = state.attachments,
	revealed = state.revealed,
	msg = "open-lightbox",
	reveal = "toggle-spoiler",
}]],

	build = function(props: Props)
		local items = props.items or {}
		local count = #items
		if count == 0 then
			return ui.row { hug = true }
		end

		local width = math.max(82, props.width or 360)
		local gap = math.max(0, props.gap or 4)
		local inner_w = math.max(80, width - 2)

		if count == 1 then
			local item = items[1]
			local aspect = math.clamp(item.aspect or 1.6, 0.65, 2.2)
			local max_h = math.max(1, props.height or 260)
			local min_h = if props.height ~= nil then 1 else math.min(140, max_h)
			local tile_h = math.clamp(math.floor(inner_w / aspect + 0.5), min_h, max_h)
			return ui.row {
				class = "media-grid",
				width = width,
				hug = true,
				shrink = false,
				tile(props, item, 1, inner_w, tile_h, nil),
			}
		end

		if count == 2 then
			local tile_h = math.max(1, props.height or 190)
			local w1 = math.max(1, math.floor((inner_w - gap) / 2))
			local w2 = math.max(1, inner_w - gap - w1)
			return ui.row {
				class = "media-grid",
				width = width,
				hug = true,
				shrink = false,
				style = { gap = gap },
				tile(props, items[1], 1, w1, tile_h, nil),
				tile(props, items[2], 2, w2, tile_h, nil),
			}
		end

		if count == 3 then
			local total_h = math.max(2, props.height or 240)
			local left_w = math.max(1, math.floor((inner_w - gap) * 0.58))
			local right_w = math.max(1, inner_w - gap - left_w)
			local top_h = math.max(1, math.floor((total_h - gap) / 2))
			local bottom_h = math.max(1, total_h - gap - top_h)
			return ui.row {
				class = "media-grid",
				width = width,
				hug = true,
				shrink = false,
				style = { gap = gap },
				tile(props, items[1], 1, left_w, total_h, nil),
				ui.column {
					style = { gap = gap },
					tile(props, items[2], 2, right_w, top_h, nil),
					tile(props, items[3], 3, right_w, bottom_h, nil),
				},
			}
		end

		-- 4 or more: 2x2 grid with +N overflow overlay on the 4th tile.
		local total_h = math.max(2, props.height or 240)
		local w1 = math.max(1, math.floor((inner_w - gap) / 2))
		local w2 = math.max(1, inner_w - gap - w1)
		local h1 = math.max(1, math.floor((total_h - gap) / 2))
		local h2 = math.max(1, total_h - gap - h1)
		local overflow = if count > 4 then count - 4 else nil

		return ui.column {
			class = "media-grid",
			width = width,
			hug = true,
			shrink = false,
			style = { gap = gap },
			ui.row {
				style = { gap = gap },
				tile(props, items[1], 1, w1, h1, nil),
				tile(props, items[2], 2, w2, h1, nil),
			},
			ui.row {
				style = { gap = gap },
				tile(props, items[3], 3, w1, h2, nil),
				tile(props, items[4], 4, w2, h2, overflow),
			},
		}
	end,
}
