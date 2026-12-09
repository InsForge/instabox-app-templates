from pathlib import Path
from tempfile import SpooledTemporaryFile
from threading import Lock

import av
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse
from faster_whisper import WhisperModel
from starlette.concurrency import run_in_threadpool


ROOT = Path(__file__).resolve().parent
MAX_AUDIO_BYTES = 100 * 1024 * 1024
app = FastAPI()
model = WhisperModel(str(ROOT / "model"), device="cuda", compute_type="int8_float16")
inference = Lock()


@app.get("/")
def index():
    return FileResponse(ROOT / "index.html")


@app.get("/healthz")
def health():
    return {"ready": True, "device": "cuda"}


@app.post("/transcribe")
async def transcribe(request: Request, language: str = ""):
    language = language.strip().lower()
    if language and language not in model.supported_languages:
        raise HTTPException(422, "Choose a supported language code or leave it blank.")
    with SpooledTemporaryFile(max_size=1 << 20) as audio:
        size = 0
        async for chunk in request.stream():
            size += len(chunk)
            if size > MAX_AUDIO_BYTES:
                raise HTTPException(413, "Choose an audio file up to 100 MiB.")
            await run_in_threadpool(audio.write, chunk)
        if not size:
            raise HTTPException(422, "Choose a nonempty audio file.")
        return await run_in_threadpool(transcribe_audio, audio, language)


def transcribe_audio(audio, language):
    audio.seek(0)
    try:
        with inference:
            segments, info = model.transcribe(audio, language=language or None, vad_filter=True)
            transcript = "".join(segment.text for segment in segments).strip()
    except (av.error.FFmpegError, ValueError) as exc:
        raise HTTPException(422, "The uploaded file could not be decoded as audio.") from exc
    return {"text": transcript, "language": info.language}
