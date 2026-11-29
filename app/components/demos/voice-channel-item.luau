-- Three sidebar voice channels: click a channel to join it, click a
-- participant to toggle their speaking ring, or trigger invite/settings.
local voice_channel = use "voice-channel-item"

type Member = {
	id: string,
	name: string,
	speaking: boolean?,
	muted: boolean?,
	deafened: boolean?,
	streaming: boolean?,
	video: boolean?,
}

type Channel = {
	id: string,
	name: string,
	capacity: number?,
	locked: boolean?,
	participants: { Member },
}

type State = {
	connected: string,
	channels: { Channel },
	note: string,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				connected = "design",
				note = "Connected to Design Critique.",
				channels = {
					{
						id = "design",
						name = "Design Critique",
						capacity = 10,
						participants = {
							{ id = "maya", name = "Maya Lin", speaking = true, streaming = true },
							{ id = "noah", name = "Noah Brooks", video = true },
							{ id = "priya", name = "Priya Patel", muted = true, deafened = true },
						},
					},
					{
						id = "eng",
						name = "Engineering Standup",
						capacity = 6,
						participants = {
							{ id = "sam", name = "Sam Rivera", speaking = true },
							{ id = "elena", name = "Elena Vance", muted = true },
						},
					},
					{
						id = "focus",
						name = "Executive Briefing",
						capacity = 4,
						locked = true,
						participants = {},
					},
				},
			}
	end,

	update = function(state, msg)
		if typeof(msg) ~= "table" then
			return
		end
		if msg.join then
			state.connected = msg.join
			state.note = `Joined {msg.join}.`
		elseif msg.invite then
			state.note = `Copied invite link for {msg.invite}.`
		elseif msg.settings then
			state.note = `Opened settings for {msg.settings}.`
		elseif msg.speak and msg.participant then
			for _, channel in state.channels do
				if channel.id == msg.speak then
					for _, person in channel.participants do
						if person.id == msg.participant then
							person.speaking = not person.speaking
							state.note = if person.speaking
								then `{person.name} started speaking.`
								else `{person.name} stopped speaking.`
						end
					end
				end
			end
		end
	end,

	view = function(state)
		local items: { Element } = {}
		for index, channel in state.channels do
			items[index] = voice_channel {
				name = channel.name,
				connected = state.connected == channel.id,
				capacity = channel.capacity,
				locked = channel.locked,
				participants = channel.participants,
				msg = { join = channel.id },
				invite_msg = { invite = channel.name },
				settings_msg = { settings = channel.name },
				participant_msg = { speak = channel.id },
			}
		end
		return ui.column {
			gap = "normal",
			ui.column {
				width = 310,
				padding = "small",
				surface = "sidebar",
				border = "all",
				style = { radius = 10 },
				gap = "small",
				table.unpack(items),
			},
			ui.text { state.note, tone = "muted", size = "small" },
		}
	end,
}
