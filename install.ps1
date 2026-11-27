<#
  安装 context-recap 技能。
  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 -GlobalInstruction

  注意：本文件含中文，必须保存为 UTF-8 with BOM。Windows PowerShell 5.1 会把无 BOM 的 UTF-8
  当 ANSI 读：不仅乱码，成对的 GBK 字节还会吃掉行尾引号与换行，把下一行整行吞进字符串字面量。
  改动后请确认 BOM 仍在。
#>
[CmdletBinding()]
param(
  # 覆盖 DSH 主目录（默认取 $env:DSH_HOME，其次 $env:USERPROFILE\.dsh）
  [string]$DshHome,
  # 把「回答收尾」规则合并进 $DshHome\AGENTS.md —— DSH 的全局指令，注入每一个会话
  [switch]$GlobalInstruction
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillName = 'context-recap'
$snippet = Join-Path $root 'AGENTS.md.template'
$beginMarker = '<!-- context-recap:begin -->'
$endMarker = '<!-- context-recap:end -->'

if (-not (Test-Path (Join-Path $root 'SKILL.md'))) { throw "找不到 SKILL.md：$root" }
if (-not (Test-Path $snippet)) { throw "找不到 AGENTS.md.template：$snippet" }

if (-not $DshHome) {
  if ($env:DSH_HOME) { $DshHome = $env:DSH_HOME } else { $DshHome = Join-Path $env:USERPROFILE '.dsh' }
}

$dest = Join-Path (Join-Path $DshHome 'skills') $skillName
$globalFile = Join-Path $DshHome 'AGENTS.md'

Write-Host "DSH 主目录 : $DshHome"
Write-Host "技能目标   : $dest"

# 备份必须放在 skills 目录之外：skills 下的每个子目录都会被当成一个技能扫描，
# 留一个 context-recap.bak-* 会往技能目录里塞进一个同名垃圾技能。
if (Test-Path $dest) {
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $backupRoot = Join-Path $DshHome 'skills-backup'
  New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
  $backup = Join-Path $backupRoot "$skillName.bak-$stamp"
  Write-Host "已存在同名技能，备份为：$backup"
  Move-Item -LiteralPath $dest -Destination $backup
}

# 只装技能本体：SKILL.md + references/ + scripts/
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'SKILL.md') -Destination $dest -Force
if (Test-Path (Join-Path $root 'references')) {
  Copy-Item -LiteralPath (Join-Path $root 'references') -Destination $dest -Recurse -Force
}
if (Test-Path (Join-Path $root 'scripts')) {
  Copy-Item -LiteralPath (Join-Path $root 'scripts') -Destination $dest -Recurse -Force
}

Write-Host ''
Write-Host '已安装技能。清单：' -ForegroundColor Green
Get-ChildItem $dest -Recurse -File | ForEach-Object {
  Write-Host ("  " + $_.FullName.Substring($dest.Length + 1))
}

if ($GlobalInstruction) {
  $body = (Get-Content -LiteralPath $snippet -Raw -Encoding UTF8).Trim()
  $block = "$beginMarker`r`n$body`r`n$endMarker"
  $escBegin = [regex]::Escape($beginMarker)
  $escEnd = [regex]::Escape($endMarker)
  $pattern = "(?s)$escBegin.*?$escEnd"

  if (Test-Path $globalFile) {
    $raw = Get-Content -LiteralPath $globalFile -Raw -Encoding UTF8
    if ([regex]::IsMatch($raw, $pattern)) {
      $new = [regex]::Replace($raw, $pattern, { param($m) $block })
      $action = '已更新 AGENTS.md 里已有的 context-recap 区块'
    }
    else {
      $new = $raw.TrimEnd() + "`r`n`r`n" + $block + "`r`n"
      $action = '已在 AGENTS.md 末尾追加上区块'
    }
  }
  else {
    $new = $block + "`r`n"
    $action = '已新建 AGENTS.md'
  }

  # 全局指令由 DSH 按 UTF-8 读取：不写 BOM（与 SKILL.md 同理）
  [System.IO.File]::WriteAllText($globalFile, $new, (New-Object System.Text.UTF8Encoding($false)))

  Write-Host ''
  Write-Host "$action：" -ForegroundColor Green
  Write-Host "  $globalFile"
  Write-Host '  区块由 <!-- context-recap:begin --> / <!-- context-recap:end --> 标记，可重复执行（幂等）。'
  Write-Host '  这会影响**所有**会话的收尾行为；不想要时删掉这两个标记之间的内容即可。'
}
else {
  Write-Host ''
  Write-Host '只装了技能。若要让摘要**每轮必然触发**（不再依赖模型自己决定加载技能），'
  Write-Host '请加 -GlobalInstruction 重跑，或手工把 AGENTS.md.template 的内容合并进：'
  Write-Host "  $globalFile"
}

Write-Host ''
Write-Host '摘要卡片写进 <工作区>\.context-recap\<会话标识>.md（看板数据源），正文不再复述、也不弹侧边栏。'
Write-Host '看板（可选）：node "$env:USERPROFILE\.dsh\skills\context-recap\scripts\board.mjs"'
Write-Host '           读 ~/.dsh/storages/workspace.json 里未归档的会话，生成 <当前目录>\.context-recap\BOARD.md。'
Write-Host '常驻看板：本仓库根目录就是插件 bundle，用 Plugins → Add plugin 指向仓库地址或本地根目录即可。'
Write-Host '新开一个对话、提一个**实质任务**验证；寒暄和单步确认会被有意跳过。'
