# Faster Whisper

Upload audio up to 100 MiB and select **Transcribe**. Leave the language blank to detect it automatically, or enter a Whisper language code such as `en` or `zh`. The app runs Whisper large-v3 with CTranslate2 on the L4 and displays copyable text.

The model is bundled at a pinned revision. The smoke test transcribes the upstream JFK test fixture and checks the returned text.

[Upstream Faster Whisper](https://github.com/SYSTRAN/faster-whisper)
