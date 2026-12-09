from io import BytesIO
from pathlib import Path
from threading import Lock

import soundfile as sf
import torch
from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse, Response
from pydantic import BaseModel, Field
from qwen_tts import Qwen3TTSModel


ROOT = Path(__file__).resolve().parent
app = FastAPI()
model = Qwen3TTSModel.from_pretrained(
    str(ROOT / "model"), device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa"
)
speakers = model.get_supported_speakers()
languages = model.get_supported_languages()
inference = Lock()


class SpeechRequest(BaseModel):
    text: str = Field(min_length=1, max_length=500)
    speaker: str = "Ryan"
    language: str = "Auto"


@app.get("/")
def index():
    return FileResponse(ROOT / "index.html")


@app.get("/healthz")
def health():
    return {"ready": True, "device": "cuda"}


@app.get("/voices")
def voices():
    return {"speakers": speakers, "languages": languages}


@app.post("/speech")
def speech(request: SpeechRequest):
    text = request.text.strip()
    if not text or request.speaker.lower() not in speakers or request.language.lower() not in languages:
        raise HTTPException(422, "Enter text and choose a supported voice and language.")
    with inference:
        samples, sample_rate = model.generate_custom_voice(
            text=text, speaker=request.speaker, language=request.language, max_new_tokens=2048
        )
    wav = BytesIO()
    sf.write(wav, samples[0], sample_rate, format="WAV", subtype="PCM_16")
    return Response(wav.getvalue(), media_type="audio/wav")
