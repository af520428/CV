"""PinClipboard — lightweight always-on-top clipboard history for Windows."""

from __future__ import annotations

import sys
import threading

import keyboard
import pystray
from PIL import Image, ImageDraw

from clipboard_mgr import ClipboardManager
from ui import PinClipboardUI

TRAY_ICON_SIZE = 64


def make_tray_image() -> Image.Image:
    img = Image.new("RGBA", (TRAY_ICON_SIZE, TRAY_ICON_SIZE), (30, 30, 46, 255))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([8, 12, 56, 52], radius=6, fill=(137, 180, 250, 255))
    draw.rectangle([18, 20, 46, 24], fill=(30, 30, 46, 255))
    draw.rectangle([18, 30, 40, 34], fill=(30, 30, 46, 200))
    draw.rectangle([18, 40, 34, 44], fill=(30, 30, 46, 200))
    return img


def main() -> None:
    manager = ClipboardManager()
    manager.start()

    ui = PinClipboardUI(manager)
    tray_icon: pystray.Icon | None = None

    def on_hotkey():
        ui.root.after(0, ui.toggle)

    keyboard.add_hotkey(PinClipboardUI.HOTKEY, on_hotkey, suppress=False)

    def show_panel(_icon=None, _item=None):
        ui.root.after(0, ui.show)

    def toggle_pin(_icon=None, _item=None):
        ui.root.after(0, ui._toggle_pin)

    def quit_app(_icon=None, _item=None):
        manager.stop()
        keyboard.unhook_all()
        if tray_icon:
            tray_icon.stop()
        ui.root.after(0, ui.destroy)

    menu = pystray.Menu(
        pystray.MenuItem("显示面板", show_panel, default=True),
        pystray.MenuItem("切换置顶", toggle_pin),
        pystray.Menu.SEPARATOR,
        pystray.MenuItem("退出", quit_app),
    )

    def run_tray():
        nonlocal tray_icon
        tray_icon = pystray.Icon("PinClipboard", make_tray_image(), "固定剪切板", menu)
        tray_icon.run()

    tray_thread = threading.Thread(target=run_tray, daemon=True)
    tray_thread.start()

    ui.root.protocol("WM_DELETE_WINDOW", quit_app)

    try:
        ui.run()
    finally:
        manager.stop()
        keyboard.unhook_all()
        if tray_icon:
            tray_icon.stop()


if __name__ == "__main__":
    main()
