"""Always-on-top floating clipboard panel."""

from __future__ import annotations

import tkinter as tk
from tkinter import ttk

from clipboard_mgr import ClipItem, ClipboardManager

# Colors — dark compact theme
BG = "#1e1e2e"
BG_HOVER = "#313244"
BG_ACTIVE = "#45475a"
FG = "#cdd6f4"
FG_DIM = "#a6adc8"
ACCENT = "#89b4fa"
PIN_ON = "#f9e2af"
BORDER = "#45475a"


class PinClipboardUI:
    HOTKEY = "ctrl+shift+v"

    def __init__(self, manager: ClipboardManager):
        self.manager = manager
        self.pinned = True
        self._drag_x = 0
        self._drag_y = 0
        self._visible = True
        self._items: list[ClipItem] = []

        self.root = tk.Tk()
        self.root.title("PinClipboard")
        self.root.geometry("320x420+80+80")
        self.root.configure(bg=BG)
        self.root.overrideredirect(True)
        self.root.attributes("-topmost", True)
        self.root.attributes("-alpha", 0.96)

        self._build_ui()
        self._refresh_list(self.manager.history)
        manager._on_change = self._on_history_change

    def _build_ui(self) -> None:
        # Title bar (draggable)
        title = tk.Frame(self.root, bg=BG_ACTIVE, height=36)
        title.pack(fill=tk.X)
        title.pack_propagate(False)

        tk.Label(
            title,
            text="📋 固定剪切板",
            bg=BG_ACTIVE,
            fg=FG,
            font=("Microsoft YaHei UI", 10, "bold"),
        ).pack(side=tk.LEFT, padx=10)

        btn_frame = tk.Frame(title, bg=BG_ACTIVE)
        btn_frame.pack(side=tk.RIGHT, padx=4)

        self.pin_btn = self._title_btn(btn_frame, "📌", self._toggle_pin, PIN_ON)
        self.pin_btn.pack(side=tk.LEFT, padx=2)

        self._title_btn(btn_frame, "🗑", self._clear).pack(side=tk.LEFT, padx=2)
        self._title_btn(btn_frame, "—", self._hide).pack(side=tk.LEFT, padx=2)
        self._title_btn(btn_frame, "✕", self._quit).pack(side=tk.LEFT, padx=2)

        # Drag bindings on title bar and children
        def bind_drag(widget: tk.Widget) -> None:
            widget.bind("<ButtonPress-1>", self._start_drag)
            widget.bind("<B1-Motion>", self._on_drag)
            for child in widget.winfo_children():
                bind_drag(child)

        bind_drag(title)

        # Hint
        hint = tk.Label(
            self.root,
            text=f"热键 {self.HOTKEY.upper()} 显示/隐藏  ·  单击复制  ·  双击粘贴",
            bg=BG,
            fg=FG_DIM,
            font=("Microsoft YaHei UI", 8),
        )
        hint.pack(fill=tk.X, padx=8, pady=(6, 4))

        # List area
        list_frame = tk.Frame(self.root, bg=BG)
        list_frame.pack(fill=tk.BOTH, expand=True, padx=6, pady=(0, 6))

        style = ttk.Style()
        style.theme_use("clam")
        style.configure(
            "Clip.Treeview",
            background=BG,
            foreground=FG,
            fieldbackground=BG,
            borderwidth=0,
            rowheight=28,
            font=("Microsoft YaHei UI", 9),
        )
        style.configure("Clip.Treeview.Heading", background=BG_ACTIVE, foreground=FG_DIM)
        style.map("Clip.Treeview", background=[("selected", BG_HOVER)], foreground=[("selected", ACCENT)])

        self.tree = ttk.Treeview(
            list_frame,
            columns=("preview", "time"),
            show="headings",
            style="Clip.Treeview",
            selectmode="browse",
        )
        self.tree.heading("preview", text="内容")
        self.tree.heading("time", text="时间")
        self.tree.column("preview", width=210, stretch=True)
        self.tree.column("time", width=70, stretch=False)

        scroll = ttk.Scrollbar(list_frame, orient=tk.VERTICAL, command=self.tree.yview)
        self.tree.configure(yscrollcommand=scroll.set)
        self.tree.pack(side=tk.LEFT, fill=tk.BOTH, expand=True)
        scroll.pack(side=tk.RIGHT, fill=tk.Y)

        self.tree.bind("<ButtonRelease-1>", self._on_click)
        self.tree.bind("<Double-Button-1>", self._on_double_click)

        # Status bar
        self.status = tk.Label(
            self.root,
            text="已固定置顶",
            bg=BG_ACTIVE,
            fg=FG_DIM,
            font=("Microsoft YaHei UI", 8),
            anchor=tk.W,
            padx=8,
        )
        self.status.pack(fill=tk.X, side=tk.BOTTOM)

    def _title_btn(self, parent, text: str, command, fg: str = FG) -> tk.Label:
        btn = tk.Label(
            parent,
            text=text,
            bg=BG_ACTIVE,
            fg=fg,
            font=("Segoe UI", 11),
            width=2,
            cursor="hand2",
        )
        btn.bind("<Button-1>", lambda e: command())
        btn.bind("<Enter>", lambda e: btn.configure(bg=BG_HOVER))
        btn.bind("<Leave>", lambda e: btn.configure(bg=BG_ACTIVE))
        return btn

    def _start_drag(self, event: tk.Event) -> None:
        self._drag_x = event.x
        self._drag_y = event.y

    def _on_drag(self, event: tk.Event) -> None:
        x = self.root.winfo_x() + event.x - self._drag_x
        y = self.root.winfo_y() + event.y - self._drag_y
        self.root.geometry(f"+{x}+{y}")

    def _toggle_pin(self) -> None:
        self.pinned = not self.pinned
        self.root.attributes("-topmost", self.pinned)
        if self.pinned:
            self.pin_btn.configure(fg=PIN_ON)
            self.status.configure(text="已固定置顶 — 点击其他窗口不会消失")
        else:
            self.pin_btn.configure(fg=FG_DIM)
            self.status.configure(text="未固定 — 可能被其他窗口遮挡")

    def _clear(self) -> None:
        self.manager.clear()
        self.status.configure(text="历史已清空")

    def _hide(self) -> None:
        self._visible = False
        self.root.withdraw()

    def show(self) -> None:
        self._visible = True
        self.root.deiconify()
        self.root.lift()
        if self.pinned:
            self.root.attributes("-topmost", True)

    def toggle(self) -> None:
        if self._visible and self.root.state() != "withdrawn":
            self._hide()
        else:
            self.show()

    def _quit(self) -> None:
        self.root.quit()

    def _on_history_change(self, items: list[ClipItem]) -> None:
        self.root.after(0, lambda: self._refresh_list(items))

    def _refresh_list(self, items: list[ClipItem]) -> None:
        self._items = items
        self.tree.delete(*self.tree.get_children())
        for i, item in enumerate(items):
            t = item.time.strftime("%H:%M")
            self.tree.insert("", tk.END, iid=str(i), values=(item.preview, t))

    def _selected_index(self) -> int | None:
        sel = self.tree.selection()
        if not sel:
            return None
        return int(sel[0])

    def _on_click(self, event: tk.Event) -> None:
        idx = self._selected_index()
        if idx is None or idx >= len(self._items):
            return
        text = self._items[idx].text
        self.manager.copy_to_clipboard(text)
        self.status.configure(text=f"已复制: {self._items[idx].preview}")

    def _on_double_click(self, event: tk.Event) -> None:
        idx = self._selected_index()
        if idx is None or idx >= len(self._items):
            return
        text = self._items[idx].text
        self.manager.copy_to_clipboard(text)
        self._paste_active_window()
        self.status.configure(text=f"已粘贴: {self._items[idx].preview}")

    def _paste_active_window(self) -> None:
        import time

        import keyboard

        self.root.after(50, lambda: keyboard.send("ctrl+v"))

    def run(self) -> None:
        self.root.mainloop()

    def destroy(self) -> None:
        try:
            self.root.destroy()
        except Exception:
            pass
