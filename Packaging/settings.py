"""Finder layout for dmgbuild. The staging directory contains only release files."""

from pathlib import Path

stage = Path(defines["stage"]).resolve()
app = Path(defines["app"]).resolve()

format = "UDZO"
compression_level = 9
size = "32m"
files = [str(app)]
symlinks = {"Applications": "/Applications"}
icon = str(app / "Contents/Resources/Glidepad.icns")
background = str(stage / "Backdrop.png")
window_rect = ((180, 140), (660, 388))
icon_size = 108
text_size = 14
icon_locations = {"Glidepad.app": (166, 195), "Applications": (494, 195)}
show_toolbar = False
show_status_bar = False
show_sidebar = False
default_view = "icon-view"
