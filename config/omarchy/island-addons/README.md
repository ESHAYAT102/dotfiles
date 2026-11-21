# Island addons

`storage/` is an Island addon: the notch grows into a dithered disk-usage card
(real `df`/`du`/`pacman` numbers; "Clear caches" and "Empty Trash" only animate,
nothing is deleted while `deleteEnabled` is false in `StorageModel.qml`).

Installed into the Island plugin by the caelestia repo (`setup.sh` copies it, then
`patch-island.py` registers it). Open it with SUPER + CTRL + SHIFT + S.
