import QtQuick
import Quickshell
import ".."

// The storage card: what takes up this machine's disk, as a dithered bar, a legend and a
// cleanup suggestion; the notch morphs into it. Measured in the background with du/df/pacman
// (see StorageModel); nothing is deleted. Opened with `omarchy-shell guilhermerisu.island show
// storage` (SUPER + CTRL + SHIFT + S). Installed into Island's addons/storage by caelestia-mode island.
Addon {
  id: storageAddon
  views: [{ name: "storage", width: 900, padding: 12, component: storageView }]

  StorageModel {
    id: storageModel
    demo: !!storageAddon.addon.option("demo") || Quickshell.env("STORAGE_DEMO") === "1"
  }

  Component {
    id: storageView
    StorageView { host: storageAddon.host; model: storageModel; active: storageAddon.host.view === "storage" }
  }
}
