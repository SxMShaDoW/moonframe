# Record an agent chat

This app opens Moonframe’s native `agent-chat` component on a fresh conversation.
The composer, Markdown renderer, queue and Stop button use the regular chat
provider. In a new chat, use the agent picker beside the composer to choose
**Mockup** for scripted replies or an installed agent for a real session.
This recording example defaults to Mockup. Other apps keep their configured
default when they add a fixture.

On macOS or Linux, build a Sheprd checkout that includes the `mockup` command
with its test feature enabled. The recording was tested with Sheprd commit
`e5e320d68` on `feat/scripted-mockup-chat`. From that checkout, run

```sh
cargo build --locked -p sheprd-acp --features integration-test
export PATH="$(pwd)/target/debug:$PATH"
sheprd-acp --help | grep 'mockup --headless'
```

If you set `CARGO_TARGET_DIR`, put its `debug` directory on PATH instead.
Then, from the Moonframe repository, open the recording window.

```sh
cargo run --locked -p moonframe-app --no-default-features \
  --features chat-recording,markdown -- --no-user scripts/screencast/chat
```

Type **What changed in the sidebar?** and press Enter. After the reply, send
**Show me an example.** to record a follow-up with inline code. For a shot of
cancellation, press Esc or click Stop mid-reply, then repeat the prompt.
Use `just screenshot target/chat.png PID` to capture the window, where PID is
the running Moonframe process. Quitting the app ends its recording sessions.

Edit [the fixture](providers/chat/chat.json) before opening the app. The
`fixture` path in [provider.toml](providers/chat/provider.toml) is relative
to the provider directory and may also be absolute. Each key in `replies`
matches the exact submitted prompt and each value is Markdown. Adjust the
required integer `tokens_per_second` from 1 through 240. Each token contains
up to four Unicode scalar values. Optional `name` sets the agent’s transcript
name and defaults to `Mockup`. An unmatched prompt produces a local error.

With the test peer on PATH, exercise the same app in a headless GPUI window.

```sh
cargo test --locked -p moonframe --no-default-features --features chat-recording,markdown \
  --lib scripted_chat_records -- --ignored
```
