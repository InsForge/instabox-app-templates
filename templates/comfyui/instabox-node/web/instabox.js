import { app } from "../../scripts/app.js";
import { api } from "../../scripts/api.js";

const STARTER = "workflows/Starter.json";
const OPENED = "instabox.starterOpened";

async function setLocation(value) {
  const res = await api.fetchApi("/instabox/models", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ location: value }),
  });
  if (!res.ok) {
    const err = await res.json().catch(() => ({}));
    app.extensionManager?.toast?.add({
      severity: "warn",
      summary: "Model download location",
      detail: err.error || `HTTP ${res.status}`,
      life: 5000,
    });
  }
}

app.registerExtension({
  name: "InstaBox.Models",
  settings: [
    {
      id: "InstaBox.ModelDownloadLocation",
      category: ["InstaBox", "Models", "Download location"],
      name: "Download models to",
      tooltip:
        "Where ComfyUI-Manager saves a model you download. This box: the box's own disk. " +
        "Drive: your workspace Drive (/insta_drive/models), shared with your other boxes. " +
        "Models in either place are always found.",
      type: "combo",
      options: [
        { text: "This box", value: "local" },
        { text: "Drive (shared)", value: "drive" },
      ],
      defaultValue: "local",
      onChange: (value, old) => {
        if (old !== undefined && value !== old) setLocation(value);
      },
    },
  ],
  async setup() {
    try {
      const info = await (await api.fetchApi("/instabox/models")).json();
      const want = app.extensionManager?.setting?.get("InstaBox.ModelDownloadLocation") ?? "local";
      if (want !== info.location && (want === "local" || info.driveAvailable)) await setLocation(want);
    } catch (e) {
      console.warn("instabox: model location", e);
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
