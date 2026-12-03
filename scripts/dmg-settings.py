# dmgbuild settings for Reword.dmg (used by scripts/package.sh).
# Pass the app and the background with: -D app=<path to Reword.app> -D background=<path to background.png>
# Icon positions must match the arrow in scripts/make-dmg-background.swift.
import os.path

app = defines["app"]  # noqa: F821 (dmgbuild provides `defines`)
appname = os.path.basename(app)

format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
hide_extensions = [appname]
icon = os.path.join(app, "Contents/Resources/AppIcon.icns")  # the mounted disk shows the Reword icon

background = defines["background"]  # noqa: F821 (background@2x.png next to it is picked up too)
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
window_rect = ((200, 120), (640, 420))
default_view = "icon-view"
show_icon_preview = False
arrange_by = None
icon_size = 112
text_size = 13
label_pos = "bottom"
icon_locations = {appname: (160, 166), "Applications": (480, 166)}
