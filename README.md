# PinClipboard

Windows 轻量固定置顶剪切板 — 类似 Snipaste 的贴图体验，但用于剪切板历史。

Win+V 一点别的窗口就消失？PinClipboard 始终浮在最上层，跨应用一键填入。

## 功能

- 固定置顶，点击其他应用不会消失
- 自动记录最近 50 条文本剪切板历史
- 单击历史项 → 填入上次使用的窗口（终端、浏览器搜索框等）
- 全局热键 `Ctrl+Shift+V` 显示/隐藏
- 系统托盘常驻

## 使用

### 直接运行（推荐）

1. 运行 `build.bat` 生成 `PinClipboard.exe`
2. 双击 `PinClipboard.exe` 即可

或下载 [Releases](https://github.com/USER/PinClipboard/releases) 中的 exe（如有）。

### 开发模式

```powershell
powershell -ExecutionPolicy Bypass -File PinClipboard.ps1
```

## 跨应用填充

1. 先在目标窗口点一下（让光标在输入框里）
2. 打开 PinClipboard 面板
3. 单击一条历史 → 自动切回目标窗口并粘贴

## 打包

```bat
build.bat
```

会自动生成图标并编译为 `PinClipboard.exe`（使用 [PS2EXE](https://github.com/MScholtes/PS2EXE)）。

## 系统要求

- Windows 10 / 11
- 无需安装 Python 或其他依赖（exe 版）

## 隐私

历史记录仅保存在内存中，关闭程序即清空，不会写入磁盘。

## License

MIT
