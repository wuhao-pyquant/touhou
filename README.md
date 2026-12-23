# 百鬼夜祭异变 · 巡行 8e

当前开发基线为 [8e/project](8e/project)。仓库根目录的旧工程仅供追溯。请使用 Godot 4.7 打开还原后的 8e 工程。

**本次提供源码与校验清单。仅检出仓库无法完整运行 8e。** 本次没有附带图像、音乐、音效、引擎、导入缓存、玩家档或回放。历史提交中的素材也不足以还原完整版本，尤其缺少第五关起预载的结局图。清单不授予任何素材使用或再分发权。

## 本地还原

1. 准备一份合法持有的完整 8e 素材目录，目录下应有 assets 和 audio。使用全新的空目录作为输出，避免覆盖旧存档或污染源码。
2. 在仓库根目录用 PowerShell 7 执行以下命令。替换前两行的示例路径。脚本逐项核对 [37 个源码与配置文件](8e/source.csv) 及 [169 个媒体文件和对应的 169 个导入设置](8e/local-media.csv)。缺件或校验失败时停止，请丢弃不完整的输出后重新还原。

```powershell
$mediaRoot = 'D:\LocalMedia'
$dest = 'D:\Restored8e'
$ErrorActionPreference = 'Stop'
if (Test-Path -LiteralPath $dest) { throw 'Choose a new output directory' }
foreach ($list in 'source','local-media') {
    $root = if ($list -eq 'source') { '8e/project' } else { $mediaRoot }
    foreach ($row in Import-Csv "8e/$list.csv") {
        if ($row.path -notmatch '^[a-zA-Z0-9_./-]+$' -or $row.path -match '(^/|(^|/)\.\.(/|$))') { throw $row.path }
        $from = Join-Path $root $row.path
        $to = Join-Path $dest $row.path
        if ((Get-FileHash -LiteralPath $from).Hash -ne $row.sha256) { throw $row.path }
        [void][IO.Directory]::CreateDirectory((Split-Path $to))
        Copy-Item -LiteralPath $from -Destination $to
        if ((Get-FileHash -LiteralPath $to).Hash -ne $row.sha256) { throw $row.path }
    }
}
```

3. 使用 Godot 4.7 先执行 `godot --headless --audio-driver Dummy --path "$dest" --import`，再执行 `godot --audio-driver Dummy --path "$dest"`。请使用独立的用户配置目录，避免影响已有 v15 存档。移动用方向键，Z 确认与射击，Shift 低速，X 灵击，Esc 暂停。

六关故事采用巫女 A、Hard。回放签名为 `e8f703ed0c2c2efe8d9b1638997d4183e33e1b7783c62b70928333813097e776`。保留目录和文件字节，尤其是四份编排 JSON 的换行。代表性回放在第二关失利，连续 Hard 通关、平衡和实时性能尚未验收。
