from pathlib import Path
from threading import Lock

import av
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.responses import FileResponse
from faster_whisper import WhisperModel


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
def transcribe(audio: UploadFile = File(), language: str = Form("")):
    if not audio.size or audio.size > MAX_AUDIO_BYTES:
        raise HTTPException(413, "Choose a nonempty audio file up to 100 MiB.")
    language = language.strip().lower()
    if language and language not in model.supported_languages:
        raise HTTPException(422, "Choose a supported language code or leave it blank.")
    try:
        with inference:
            segments, info = model.transcribe(audio.file, language=language or None, vad_filter=True)
            transcript = "".join(segment.text for segment in segments).strip()
    except (av.error.FFmpegError, ValueError) as exc:
        raise HTTPException(422, "The uploaded file could not be decoded as audio.") from exc
    return {"text": transcript, "language": info.language}
