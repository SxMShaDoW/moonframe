-- Interactive voice message player: play/pause, click or drag across the
-- waveform to scrub, cycle playback speed (1x / 1.5x / 2x), and expand the
-- transcript preview.
local audio_clip = use "audio-clip"

local PEAKS: { number } = {
	0.18, 0.35, 0.62, 0.80, 0.48, 0.92, 0.74, 0.40,
	0.56, 0.88, 0.96, 0.68, 0.44, 0.30, 0.52, 0.78,
	0.86, 0.60, 0.38, 0.72, 0.94, 0.82, 0.54, 0.46,
	0.66, 0.76, 0.50, 0.34, 0.58, 0.42, 0.28, 0.20,
}

type State = {
	playing: boolean,
	progress: number,
	speed: number,
	transcript_open: boolean,
}

return mod<<State>> {
	init = function(previous)
		return previous or {
			playing = false,
			progress = 0.38,
			speed = 1,
			transcript_open = true,
		}
	end,

	update = function(state, msg)
		if msg == "toggle" then
			state.playing = not state.playing
		elseif msg == "step" then
			state.progress = math.min(1, state.progress + 0.12)
		elseif msg == "transcript" then
			state.transcript_open = not state.transcript_open
		elseif type(msg) == "table" and msg.action == "speed" and type(msg.speed) == "number" then
			state.speed = msg.speed
		elseif type(msg) == "table" and msg.msg == "seek" and type(msg.value) == "number" then
			state.progress = math.clamp(msg.value, 0, 1)
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			audio_clip {
				label = "Voice note · Standup update",
				peaks = PEAKS,
				progress = state.progress,
				duration = 74,
				playing = state.playing,
				speed = state.speed,
				transcript = "Hey team, I just pushed the embed card updates. Take a look at the adaptive 3-image grid and let me know if the spacing feels right.",
				transcript_open = state.transcript_open,
				toggle = "toggle",
				seek = "seek",
				speed_msg = { action = "speed" },
				transcript_msg = "transcript",
			},
			ui.row {
				gap = "small",
				ui.button { "Step +9s", small = true, variant = "outline", msg = "step" },
			},
		}
	end,
}
