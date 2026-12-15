import { app } from "../../scripts/app.js";
import { api } from "../../scripts/api.js";

const SETTING = "InstaBox.ModelDownloadLocation";
const STARTER = "workflows/Starter.json";
const OPENED = "instabox.starterOpened";
const LOCAL = { text: "This box", value: "local" };
const DRIVE = { text: "Drive (shared)", value: "drive" };

// Whether the workspace Drive is mounted in this box; asked once, at load,
// before the settings dialog can be opened.
let driveAvailable = false;
const info = api
  .fetchApi("/instabox/models")
  .then((res) => res.json())
  .then((body) => {
    driveAvailable = !!body.driveAvailable;
    return body;
  })
  .catch((e) => {
    console.warn("instabox: model location", e);
    return { location: "local", driveAvailable: false };
  });

function setting() {
  return app.extensionManager?.setting;
}

async function revertToLocal(detail) {
  app.extensionManager?.toast?.add({
    severity: "warn",
    summary: "Download models to",
    detail,
    life: 6000,
  });
  await setting()?.set(SETTING, "local");
}

async function setLocation(value) {
  const res = await api.fetchApi("/instabox/models", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ location: value }),
  });
  if (!res.ok && value !== "local") {
    const err = await res.json().catch(() => ({}));
    driveAvailable = false;
    await revertToLocal(`${err.error || `HTTP ${res.status}`}: models download to this box.`);
  }
}

app.registerExtension({
  name: "InstaBox.Models",
  settings: [
    {
      id: SETTING,
      category: ["InstaBox", "Models", "Download location"],
      name: "Download models to",
      tooltip:
        "Where ComfyUI-Manager saves a model you download. This box: the box's own disk. " +
        "Drive: your workspace Drive (/insta_drive/models), shared with your other boxes, " +
        "offered when the Drive is mounted in this box. Models in either place are always found.",
      type: "combo",
      options: () => (driveAvailable ? [LOCAL, DRIVE] : [LOCAL]),
      defaultValue: "local",
      onChange: (value, old) => {
        if (old !== undefined && value !== old) setLocation(value);
      },
    },
  ],
  async setup() {
    const current = await info;
    const want = setting()?.get(SETTING) ?? "local";
    if (want === "drive" && !current.driveAvailable) {
      await revertToLocal("The Drive is not mounted in this box: models download to this box.");
    } else if (want !== current.location) {
      await setLocation(want);
    }
    if (localStorage.getItem(OPENED)) return;
    try {
      const res = await api.fetchApi(`/userdata/${encodeURIComponent(STARTER)}`);
      if (res.ok) {
        await app.loadGraphData(await res.json());
        localStorage.setItem(OPENED, "1");
      }
    } catch (e) {
      console.warn("instabox: starter workflow", e);
    }
  },
});
