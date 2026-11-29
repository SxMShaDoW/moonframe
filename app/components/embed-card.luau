-- A left-accent-bordered rich embed card for Slack link unfurls, Discord
-- rich embeds, and bot/app attachment cards. Supports site/author headers,
-- linked title, description, right-aligned thumbnail, full-width hero image,
-- inline or stacked structured fields, footer + timestamp, optional dismiss
-- button, and positional action children.

local avatar = use "avatar"

type Site = {
	name: string,
	icon: string?,
	src: string?,
}

type Author = {
	name: string,
	icon: string?,
	src: string?,
}

type Field = {
	name: string,
	value: string,
	inline: boolean?,
}

type Props = {
	color: string?,
	site: (string | Site)?,
	author: Author?,
	title: string?,
	url: string?,
	msg: any,
	description: string?,
	thumbnail: string?,
	image: string?,
	image_height: number?,
	fields: { Field }?,
	footer: string?,
	timestamp: string?,
	dismiss: any,
	width: number?,
	to: string?,
	[number]: any,
}

-- The children in order. `ipairs` and `#` stop at the first `nil`, which a
-- child such as `cond and ui.text "x"` leaves, and drop what follows it.
local function positional(props: any): { any }
	local keys = {}
	for key, child in props do
		if type(key) == "number" and child then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	local list = table.create(#keys)
	for _, key in keys do
		table.insert(list, props[key])
	end
	return list
end

local function dismiss_button(props: Props): Element
	return ui.row {
		class = "embed-card-dismiss",
		width = 20,
		height = 20,
		shrink = false,
		align = "center",
		justify = "center",
		msg = props.dismiss,
		to = props.to,
		tooltip = "Dismiss",
		cursor = "pointer",
		ui.icon { name = "close", size = "small" },
	}
end

local function site_badge(site: string | Site): Element
	if type(site) == "string" then
		return ui.text { site, class = "embed-card-site", truncate = true }
	end
	return ui.row {
		align = "center",
		gap = "small",
		hug = true,
		site.src and ui.image {
			src = site.src,
			width = 16,
			height = 16,
			fit = "cover",
			class = "embed-card-site-avatar",
		},
		(not site.src and site.icon) and ui.icon { name = site.icon :: any, size = "small", tone = "muted" },
		ui.text { site.name, class = "embed-card-site", truncate = true },
	}
end

local function author_row(author: Author, dismiss: Element?): Element
	local face: any = nil
	if author.src then
		face = avatar { name = author.name, src = author.src, size = "small", shape = "circle" }
	elseif author.icon then
		face = ui.icon { name = author.icon :: any, size = "small", tone = "muted" }
	else
		face = avatar { name = author.name, size = "small", shape = "circle" }
	end
	return ui.row {
		class = "embed-card-author-row",
		align = "center",
		gap = "small",
		face,
		ui.text { author.name, class = "embed-card-author", truncate = true },
		dismiss and ui.spacer(),
		dismiss,
	}
end

-- Renders structured fields: consecutive `inline = true` fields group into
-- rows of up to 3 equal columns; non-inline fields span full width.
local function render_fields(fields: { Field }): Element?
	if #fields == 0 then
		return nil
	end
	local rows: { Element } = {}
	local inline_row: { Element } = {}

	local function flush_inline()
		if #inline_row > 0 then
			table.insert(rows, ui.row { class = "embed-card-field-row", align = "start", table.unpack(inline_row) })
			inline_row = {}
		end
	end

	local function field_cell(field: Field, grow: boolean): Element
		return ui.column {
			class = "embed-card-field",
			grow = grow,
			gap = "none",
			ui.text { field.name, class = "embed-card-field-name" },
			ui.text { field.value, class = "embed-card-field-value", wrap = true },
		}
	end

	for _, field in fields do
		if field.inline then
			table.insert(inline_row, field_cell(field, true))
			if #inline_row == 3 then
				flush_inline()
			end
		else
			flush_inline()
			table.insert(rows, field_cell(field, false))
		end
	end
	flush_inline()
	return ui.column { class = "embed-card-fields", table.unpack(rows) }
end

return component {
	title = "Embed Card",
	category = "Data",
	icon = "external-link",
	description = "A left-accent-bordered rich embed card for link unfurls, Discord embeds, and bot attachment cards.",
	when = "Unfurled links, bot notifications, or structured attachment summaries inside a chat message. For a compact single-line linked record use `record-card`; for an attached file use `file-card`; for a gallery of photos or videos use `media-grid`.",
	props = {
		["color"] = "left accent bar colour (theme token or #rrggbb, default \"accent\")",
		["site"] = "site or app name, or { name, icon?, src? }",
		["author"] = "{ name, icon?, src? } shown above the title",
		["title"] = "heading text; clickable when `msg` or `url` is given",
		["url"] = "link address shown as tooltip with an external-link icon; sends { url = url } on click when `msg` is unset",
		["msg"] = "message sent when the title is clicked (overrides default `url` message)",
		["description"] = "body text; blank lines split paragraphs",
		["thumbnail"] = "image file for the right-aligned 68x68 preview",
		["image"] = "image file for the full-width hero preview below the body",
		["image_height"] = "hero image height in pixels (default 180)",
		["fields"] = "list of { name, value, inline? }; consecutive inline fields lay out up to 3 across",
		["footer"] = "muted footer text",
		["timestamp"] = "muted timestamp beside the footer",
		["dismiss"] = "message the × button sends to hide the unfurl; no × without it",
		["width"] = "card width in pixels (default 440)",
		["to"] = "mod to send messages to, if not the drawing one",
		["[children]"] = "action buttons rendered in a bottom row",
	},
	styles = {
		[".embed-card"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 8,
			clip = true,
			gap = 0,
		},
		[".embed-card-content"] = { padding = { 10, 12 }, gap = 6 },
		[".embed-card-site"] = { size = "small", color = "muted-foreground", weight = "medium" },
		[".embed-card-site-avatar"] = { radius = 4 },
		[".embed-card-author-row"] = { gap = 6 },
		[".embed-card-author"] = { size = "small", weight = "medium", color = "foreground" },
		[".embed-card-title"] = { weight = "semibold", color = "foreground" },
		[".embed-card-title-link"] = { color = "accent", weight = "semibold", gap = 4, radius = 4 },
		[".embed-card-title-link:hover"] = { background = "accent/8" },
		[".embed-card-description"] = { size = "small", color = "foreground" },
		[".embed-card-thumb"] = { radius = 6, background = "secondary" },
		[".embed-card-image"] = { radius = 6, background = "secondary" },
		[".embed-card-fields"] = { gap = 8, padding = { top = 2 } },
		[".embed-card-field-row"] = { gap = 12 },
		[".embed-card-field"] = { gap = 2 },
		[".embed-card-field-name"] = { size = "small", weight = "semibold", color = "muted-foreground" },
		[".embed-card-field-value"] = { size = "small", color = "foreground" },
		[".embed-card-footer"] = { size = "small", color = "muted-foreground", padding = { top = 2 } },
		[".embed-card-actions"] = { gap = 6, padding = { top = 4 } },
		[".embed-card-dismiss"] = { radius = 999, color = "muted-foreground" },
		[".embed-card-dismiss:hover"] = { background = "list-hover", color = "foreground" },
	},
	example = {
		color = "#6366f1",
		site = { name = "GitHub", icon = "github" },
		author = { name = "Elena Vance" },
		title = "feat(embeds): rich link unfurls and inline media grids (#284)",
		url = "https://github.com/moonframehq/moonframe/pull/284",
		description = "Adds left-accent embed cards, adaptive 1-4+ media grids, scrubbable audio clips, interactive polls, and mention chips.",
		fields = {
			{ name = "Status", value = "Checks passing", inline = true },
			{ name = "Reviewers", value = "2 approved", inline = true },
			{ name = "Diff", value = "+640 / -18", inline = true },
		},
		footer = "moonframehq/moonframe",
		timestamp = "Today at 14:22",
		dismiss = "dismiss",
	},
	usage = [[local embed_card = use "embed-card"

embed_card {
	color = "#22c55e",
	site = { name = "GitHub", icon = "github" },
	title = "Release v1.8.0",
	url = "https://github.com/moonframehq/moonframe/releases/tag/v1.8.0",
	description = "Faster incremental redraws and five new chat media components.",
	fields = {
		{ name = "Target", value = "main", inline = true },
		{ name = "Artifacts", value = "macOS · Linux", inline = true },
	},
	footer = "CI · Release pipeline",
	timestamp = "2m ago",
	dismiss = "hide-embed",
	ui.button { "Open release", small = true, variant = "outline", msg = "open-release" },
}]],

	build = function(props: Props)
		local width = props.width or 440
		local inner_width = math.max(120, width - 30)
		local body_width = if props.thumbnail then math.max(120, inner_width - 80) else inner_width
		local accent = props.color or "accent"
		local dismiss_el = if props.dismiss ~= nil then dismiss_button(props) else nil
		local dismiss_placed = false

		-- Top site header (carries dismiss button when site is shown).
		local site_row: Element? = nil
		if props.site ~= nil then
			dismiss_placed = dismiss_el ~= nil
			site_row = ui.row {
				align = "center",
				gap = "small",
				site_badge(props.site),
				ui.spacer(),
				dismiss_el,
			}
		end

		-- Author header (carries dismiss if no site row was shown).
		local author_el: Element? = nil
		if props.author then
			local take_dismiss = if dismiss_el and not dismiss_placed then dismiss_el else nil
			if take_dismiss then
				dismiss_placed = true
			end
			author_el = author_row(props.author, take_dismiss)
		end

		-- Title element (clickable when `msg` or `url` is provided).
		local title_msg = if props.msg ~= nil
			then props.msg
			elseif props.url then { url = props.url }
			else nil
		local title_el: Element? = nil
		if props.title then
			if title_msg ~= nil then
				local title_text_width = if props.url then math.max(80, body_width - 22) else body_width
				title_el = ui.row {
					class = "embed-card-title-link",
					align = "start",
					msg = title_msg,
					to = props.to,
					tooltip = props.url,
					cursor = "pointer",
					ui.column {
						width = title_text_width,
						ui.text { props.title, weight = "semibold", wrap = true },
					},
					props.url and ui.row {
						style = { padding = { top = 2 } },
						shrink = false,
						ui.icon { name = "external-link", size = "small" },
					},
				}
			else
				title_el = ui.text { props.title, class = "embed-card-title", wrap = true }
			end
		end

		-- If dismiss was not yet placed (no site and no author), put it alongside the title or at the top right.
		local title_row: Element? = nil
		if title_el and dismiss_el and not dismiss_placed then
			dismiss_placed = true
			title_row = ui.row {
				align = "start",
				gap = "small",
				ui.row { grow = true, title_el },
				dismiss_el,
			}
		elseif title_el then
			title_row = title_el
		elseif dismiss_el and not dismiss_placed then
			dismiss_placed = true
			title_row = ui.row { justify = "end", dismiss_el }
		end

		-- Description paragraphs.
		local paragraphs: { Element } = {}
		if props.description then
			for _, paragraph in string.split(props.description, "\n\n") do
				if paragraph ~= "" then
					table.insert(paragraphs, ui.text { paragraph, class = "embed-card-description", wrap = true })
				end
			end
		end

		local fields_el = if props.fields then render_fields(props.fields) else nil

		local body_col = ui.column {
			grow = true,
			max_width = body_width,
			gap = "small",
			title_row,
			#paragraphs > 0 and ui.column { gap = "small", table.unpack(paragraphs) },
			fields_el,
		}

		local main_section: Element = if props.thumbnail
			then ui.row {
				align = "start",
				gap = "normal",
				body_col,
				ui.image {
					src = props.thumbnail,
					width = 68,
					height = 68,
					fit = "cover",
					class = "embed-card-thumb",
				},
			}
			else body_col

		-- Full-width hero image sized cleanly inside the card's inner width.
		local hero_el: Element? = nil
		if props.image then
			local hero_width = math.max(120, width - 30)
			local hero_height = props.image_height or 180
			hero_el = ui.image {
				src = props.image,
				width = hero_width,
				height = hero_height,
				fit = "cover",
				class = "embed-card-image",
			}
		end

		-- Footer + timestamp line.
		local footer_text: string? = nil
		if props.footer and props.timestamp then
			footer_text = `{props.footer} · {props.timestamp}`
		elseif props.footer then
			footer_text = props.footer
		elseif props.timestamp then
			footer_text = props.timestamp
		end

		local children = positional(props)

		return ui.row {
			class = "embed-card",
			width = width,
			hug = true,
			shrink = false,
			ui.row {
				width = 4,
				shrink = false,
				style = { background = accent },
			},
			ui.column {
				class = "embed-card-content",
				grow = true,
				site_row,
				author_el,
				main_section,
				hero_el,
				footer_text and ui.text { footer_text, class = "embed-card-footer", truncate = true },
				#children > 0 and ui.row {
					class = "embed-card-actions",
					align = "center",
					wrap = true,
					table.unpack(children),
				},
			},
		}
	end,
}
