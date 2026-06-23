"""Clipboard history manager with Windows format listener."""

from __future__ import annotations

import threading
import time
from dataclasses import dataclass, field
from datetime import datetime
from typing import Callable

import win32clipboard
import win32con
import win32gui


MAX_HISTORY = 50
DEDUP_WINDOW_SEC = 1.0


@dataclass
class ClipItem:
    text: str
    time: datetime = field(default_factory=datetime.now)

    @property
    def preview(self) -> str:
        one_line = self.text.replace("\r\n", " ").replace("\n", " ").strip()
        if len(one_line) > 80:
            return one_line[:77] + "..."
        return one_line or "(空)"


class ClipboardManager:
    def __init__(self, on_change: Callable[[list[ClipItem]], None] | None = None):
        self._history: list[ClipItem] = []
        self._lock = threading.Lock()
        self._on_change = on_change
        self._last_text = ""
        self._last_added_at = 0.0
        self._listener_hwnd: int | None = None
        self._listener_thread: threading.Thread | None = None
        self._stop_event = threading.Event()

    @property
    def history(self) -> list[ClipItem]:
        with self._lock:
            return list(self._history)

    def start(self) -> None:
        if self._listener_thread and self._listener_thread.is_alive():
            return
        self._stop_event.clear()
        self._listener_thread = threading.Thread(target=self._run_listener, daemon=True)
        self._listener_thread.start()
        self._capture_current()

    def stop(self) -> None:
        self._stop_event.set()
        if self._listener_hwnd:
            try:
                win32gui.DestroyWindow(self._listener_hwnd)
            except Exception:
                pass
            self._listener_hwnd = None

    def clear(self) -> None:
        with self._lock:
            self._history.clear()
        self._notify()

    def copy_to_clipboard(self, text: str) -> None:
        win32clipboard.OpenClipboard()
        try:
            win32clipboard.EmptyClipboard()
            win32clipboard.SetClipboardText(text, win32con.CF_UNICODETEXT)
        finally:
            win32clipboard.CloseClipboard()
        self._last_text = text

    def _capture_current(self) -> None:
        try:
            win32clipboard.OpenClipboard()
            try:
                if win32clipboard.IsClipboardFormatAvailable(win32con.CF_UNICODETEXT):
                    data = win32clipboard.GetClipboardData(win32con.CF_UNICODETEXT)
                    if isinstance(data, str) and data.strip():
                        self._add_item(data)
            finally:
                win32clipboard.CloseClipboard()
        except Exception:
            pass

    def _add_item(self, text: str) -> None:
        text = text.strip()
        if not text:
            return
        now = time.time()
        if text == self._last_text and (now - self._last_added_at) < DEDUP_WINDOW_SEC:
            return
        self._last_text = text
        self._last_added_at = now
        with self._lock:
            self._history = [item for item in self._history if item.text != text]
            self._history.insert(0, ClipItem(text=text))
            self._history = self._history[:MAX_HISTORY]
        self._notify()

    def _notify(self) -> None:
        if self._on_change:
            self._on_change(self.history)

    def _run_listener(self) -> None:
        class_name = "PinClipboardListener"

        def wnd_proc(hwnd, msg, wparam, lparam):
            if msg == win32con.WM_CLIPBOARDUPDATE:
                threading.Thread(target=self._on_clipboard_update, daemon=True).start()
            elif msg == win32con.WM_DESTROY:
                win32gui.PostQuitMessage(0)
            return win32gui.DefWindowProc(hwnd, msg, wparam, lparam)

        wc = win32gui.WNDCLASS()
        wc.lpfnWndProc = wnd_proc
        wc.lpszClassName = class_name
        wc.hInstance = win32gui.GetModuleHandle(None)
        atom = win32gui.RegisterClass(wc)

        hwnd = win32gui.CreateWindow(
            atom,
            "PinClipboardListener",
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            wc.hInstance,
            None,
        )
        self._listener_hwnd = hwnd
        win32gui.AddClipboardFormatListener(hwnd)

        while not self._stop_event.is_set():
            try:
                result, msg = win32gui.GetMessage(hwnd, 0, 0)
                if result == 0 or self._stop_event.is_set():
                    break
                win32gui.TranslateMessage(msg)
                win32gui.DispatchMessage(msg)
            except Exception:
                break

        try:
            win32gui.RemoveClipboardFormatListener(hwnd)
            win32gui.DestroyWindow(hwnd)
        except Exception:
            pass

    def _on_clipboard_update(self) -> None:
        try:
            win32clipboard.OpenClipboard()
            try:
                if not win32clipboard.IsClipboardFormatAvailable(win32con.CF_UNICODETEXT):
                    return
                data = win32clipboard.GetClipboardData(win32con.CF_UNICODETEXT)
                if isinstance(data, str):
                    self._add_item(data)
            finally:
                win32clipboard.CloseClipboard()
        except Exception:
            pass
