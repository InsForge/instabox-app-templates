"""InstaBox integration for ComfyUI.

- Models are looked up in the box's own model directory ($INSTABOX_DATA_DIR/models)
  and, when the workspace Drive is mounted, in /insta_drive/models, beside the
  models the app ships.
- The setting "Download models to" (this box by default, or Drive) decides which
  directory comes first for each model type, which is where ComfyUI-Manager saves
  a download. A download is written under a temporary name and renamed when
  complete, so another box sharing the Drive never sees half a file.
- On a browser's first visit the Starter workflow opens.
"""

import json
import logging
import os
import shutil
import tempfile
import threading

import folder_paths
from aiohttp import web
from server import PromptServer

WEB_DIRECTORY = "./web"
NODE_CLASS_MAPPINGS = {}

log = logging.getLogger("instabox")

DRIVE_ROOT = os.environ.get("INSTABOX_DRIVE_DIR", "/insta_drive")
LOCAL_MODELS = os.path.join(os.environ.get("INSTABOX_DATA_DIR") or folder_paths.base_path, "models")
DRIVE_MODELS = os.path.join(DRIVE_ROOT, "models")
STATE = os.path.join(folder_paths.get_user_directory(), "instabox.json")
SKIP = {"custom_nodes", "configs", "download_model_base"}
_lock = threading.Lock()


def drive_available() -> bool:
    return os.path.ismount(DRIVE_ROOT) and os.access(DRIVE_ROOT, os.W_OK)


def _read_state() -> dict:
    try:
        with open(STATE) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def location() -> str:
    loc = _read_state().get("downloadLocation", "local")
    if loc == "drive" and not drive_available():
        return "local"
    return loc if loc in ("local", "drive") else "local"


def _apply(loc: str) -> None:
    """Put the chosen directory first for every model type, the other second."""
    drive = drive_available()
    with _lock:
        for name, (paths, _exts) in list(folder_paths.folder_names_and_paths.items()):
            if name in SKIP:
                continue
            mine = [os.path.join(LOCAL_MODELS, name)]
            if drive:
                mine.append(os.path.join(DRIVE_MODELS, name))
            if loc == "drive":
                mine.reverse()
            rest = [p for p in paths if p not in mine]
            paths[:] = mine + rest
        # ComfyUI-Manager saves a model with a save_path under this base.
        base = DRIVE_MODELS if (loc == "drive" and drive) else LOCAL_MODELS
        folder_paths.folder_names_and_paths["download_model_base"] = ([base], set())
        folder_paths.filename_list_cache.clear()
    for d in [LOCAL_MODELS] + ([DRIVE_MODELS] if drive else []):
        os.makedirs(d, exist_ok=True)
    log.info("[instabox] models: download to %s; drive %s", loc, "mounted" if drive else "not mounted")


def _set_location(loc: str) -> None:
    state = _read_state()
    state["downloadLocation"] = loc
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(state, f)
    os.replace(tmp, STATE)
    _apply(loc)


def _staging(final: str) -> str:
    """A fresh directory beside final, on the same filesystem, for rename."""
    parent = os.path.dirname(final)
    os.makedirs(parent, exist_ok=True)
    return tempfile.mkdtemp(prefix=".instabox-download-", dir=parent)


def _atomic_url(download):
    """download_url(url, dest_dir, filename): every file appears once complete."""
    def run(url, dest_dir, filename=None, *a, **kw):
        tmp = _staging(os.path.join(dest_dir, "x"))
        try:
            out = download(url, tmp, filename, *a, **kw)
            for f in os.listdir(tmp):
                os.replace(os.path.join(tmp, f), os.path.join(dest_dir, f))
            return out
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    return run


def _atomic_agent(download):
    """download_url_with_agent(url, save_path) -> bool: the file appears once complete."""
    def run(url, save_path, *a, **kw):
        tmp = _staging(save_path)
        try:
            part = os.path.join(tmp, os.path.basename(save_path))
            ok = download(url, part, *a, **kw)
            if ok:
                os.replace(part, save_path)
            return ok
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    return run


def _atomic_repo(download):
    """download_repo_in_bytes(repo_id, local_dir): the directory appears once complete."""
    def run(repo_id, local_dir, *a, **kw):
        tmp = _staging(local_dir)
        try:
            part = os.path.join(tmp, "repo")
            out = download(repo_id=repo_id, local_dir=part, *a, **kw)
            os.rename(part, local_dir)  # Manager refuses a path that exists
            return out
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    return run


def _wrap_manager():
    """Make every ComfyUI-Manager model download path write atomically."""
    try:
        import manager_downloader
        import manager_server
    except ImportError:
        return False
    if getattr(manager_server, "_instabox_wrapped", False):
        return True
    manager_server.download_url = _atomic_url(manager_server.download_url)
    manager_server.download_url_with_agent = _atomic_agent(manager_server.download_url_with_agent)
    manager_downloader.download_repo_in_bytes = _atomic_repo(manager_downloader.download_repo_in_bytes)
    manager_server._instabox_wrapped = True
    log.info("[instabox] ComfyUI-Manager model downloads are written atomically")
    return True


routes = PromptServer.instance.routes


@routes.get("/instabox/models")
async def get_models(request):
    _wrap_manager()
    return web.json_response({
        "location": location(),
        "driveAvailable": drive_available(),
        "local": LOCAL_MODELS,
        "drive": DRIVE_MODELS,
    })


@routes.post("/instabox/models")
async def post_models(request):
    body = await request.json()
    loc = body.get("location")
    if loc not in ("local", "drive"):
        return web.json_response({"error": "location must be local or drive"}, status=400)
    if loc == "drive" and not drive_available():
        return web.json_response({"error": "the Drive is not mounted in this box"}, status=409)
    _set_location(loc)
    _wrap_manager()
    return web.json_response({"location": loc, "driveAvailable": True if loc == "drive" else drive_available()})


_apply(location())
_wrap_manager()
