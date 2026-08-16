# dsh-plugin-deepeye 一键安装脚本
# 用法:
#   .\install.ps1 -ApiKey "你的智谱APIKey"   # key 写进配置
#   .\install.ps1                            # key 走环境变量 DEEPEYE_API_KEY
param(
    [string]$ProfileName = 'web',
    [string]$ApiKey = ''
)

$ErrorActionPreference = 'Stop'
$dshHome = if ($env:DSH_HOME) { $env:DSH_HOME } else { Join-Path $env:USERPROFILE '.dsh' }

Write-Host '[1/4] 检查 pnpm...'
if (-not (Get-Command pnpm -ErrorAction SilentlyContinue)) {
    Write-Host '     未找到 pnpm,通过 corepack 安装到 ~/.dsh/bin ...'
    $bin = Join-Path $dshHome 'bin'
    New-Item -ItemType Directory -Force -Path $bin | Out-Null
    corepack enable --install-directory $bin
    $env:PATH = "$bin;$env:PATH"
    pnpm --version
} else {
    Write-Host "     已存在 pnpm $(pnpm --version)"
}

Write-Host '[2/4] 安装 dsh-plugin-deepeye 插件...'
dsh plugin --profile $ProfileName add dsh-plugin-deepeye
if ($LASTEXITCODE -ne 0) { throw 'dsh plugin add 失败,请检查网络与 dsh 命令' }

Write-Host '[3/4] 写入 GLM-4V-Flash 配置...'
$patch = Join-Path $dshHome "profiles\$ProfileName\cordis.patch.yml"
if ($ApiKey) {
    $keyLine = "    apiKey: $ApiKey"
} else {
    $keyLine = '    apiKey: !!js process.env.DEEPEYE_API_KEY'
}
$block = @"

# dsh-plugin-deepeye 配置(由 install.ps1 生成)
- id: deepeye-vision
  config:
    provider: custom
    baseUrl: https://open.bigmodel.cn/api/paas/v4
    model: glm-4v-flash
    maxTokens: 1024
$keyLine
"@

if (Test-Path $patch) {
    $existing = Get-Content $patch -Raw
    if ($existing -match 'deepeye-vision') {
        Write-Host '     cordis.patch.yml 已包含 deepeye-vision,跳过写入(如需更新请手动编辑)'
    } elseif ($existing.Trim() -eq '[]') {
        Set-Content -Path $patch -Value ($block.TrimStart("`r`n")) -Encoding UTF8
        Write-Host "     已写入 $patch"
    } else {
        Add-Content -Path $patch -Value $block -Encoding UTF8
        Write-Host "     已追加到 $patch"
    }
} else {
    New-Item -ItemType Directory -Force -Path (Split-Path $patch) | Out-Null
    Set-Content -Path $patch -Value ($block.TrimStart("`r`n")) -Encoding UTF8
    Write-Host "     已创建 $patch"
}

Write-Host '[4/4] 完成!'
if ($ApiKey) {
    Write-Host '     请重启 dsh web 生效(关掉当前进程后运行: dsh web)'
} else {
    Write-Host '     请先设置环境变量后重启:'
    Write-Host '       setx DEEPEYE_API_KEY "你的智谱APIKey"   # 新终端生效'
    Write-Host '     然后重启 dsh web: 关掉当前进程后运行 dsh web'
}
