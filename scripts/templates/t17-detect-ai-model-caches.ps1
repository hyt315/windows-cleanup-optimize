# 模板 17：detect-ai-model-caches（v2.2.3：清单收口至公共模块 Get-WcoAiDevTarget，消除与 full_scan 的漂移）
# 用法见 references/scan-scripts.md 第 17 节。
if (-not (Get-Module -Name 'Wco.Common')) {
    Import-Module (Join-Path $PSScriptRoot '..\lib\Wco.Common.psm1')
}

function Find-AiDevCache {
    foreach ($t in @(Get-WcoAiDevTarget)) {
        if ($t.Path -and (Test-Path -LiteralPath $t.Path)) {
            $size = (Measure-WcoDirectory -Path $t.Path).Bytes
            if ($size -ge 50MB) {
                $sizeGB = [math]::Round($size / 1GB, 2)
                Write-Host ("[AI/Dev] {0,-24} 占用: {1,6} GB -> {2}" -f $t.Label, $sizeGB, $t.Path)
            }
        }
    }
}

Find-AiDevCache
