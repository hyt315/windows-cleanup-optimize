# Pester 5+ 单元测试：v2.1.2 残留判定、路径包含的根目录保护、模板不再用 -Recurse 统计体积、full_scan 分段状态。
# 纯函数与静态检查，可在 Linux 的 PowerShell 7 上跑。

BeforeAll {
    $modPath = Join-Path $PSScriptRoot '..\scripts\lib\Wco.Common.psm1'
    if (-not (Get-Command Get-CimInstance -ErrorAction SilentlyContinue)) {
        function global:Get-CimInstance { param($ClassName, $Filter, $ErrorAction) }
    }
    Import-Module $modPath -Force
    $script:repo = Join-Path $PSScriptRoot '..'
    $script:programs = @(
        [pscustomobject]@{ DisplayName = 'Tencent QQ'; Publisher = 'Tencent'; InstallLocation = 'C:\Program Files\Tencent\QQNT' }
        [pscustomobject]@{ DisplayName = 'Google Chrome'; Publisher = 'Google LLC'; InstallLocation = 'C:\Program Files\Google\Chrome\Application' }
        [pscustomobject]@{ DisplayName = 'Visual Studio Code'; Publisher = 'Microsoft Corporation'; InstallLocation = 'C:\Users\a\AppData\Local\Programs\Microsoft VS Code\' }
        [pscustomobject]@{ DisplayName = 'Broken Installer'; Publisher = 'Nobody'; InstallLocation = 'C:\' }
        [pscustomobject]@{ DisplayName = 'Notepad++ (64-bit x64)'; Publisher = 'Notepad++ Team'; InstallLocation = '' }
    )
    $script:index = Get-WcoInstalledIndex -Program $script:programs -ExtraName @('JetBrains Toolbox')
}

Describe 'Test-WcoPathUnder 根目录保护' {
    It '<Child> 在 <Parent> 之下 = <Expected>' -ForEach @(
        @{ Child = 'C:\Program Files\Foo\bin\a.exe'; Parent = 'C:\Program Files\Foo'; Expected = $true }
        @{ Child = 'C:\Program Files\Foo'; Parent = 'C:\Program Files\Foo\'; Expected = $true }
        @{ Child = 'c:/program files/foo/a.exe'; Parent = '"C:\Program Files\Foo"'; Expected = $true }
        @{ Child = 'C:\Program Files\FooBar\a.exe'; Parent = 'C:\Program Files\Foo'; Expected = $false }
        @{ Child = 'C:\Windows\System32\svchost.exe'; Parent = 'C:\'; Expected = $false }
        @{ Child = 'C:\Windows\System32\svchost.exe'; Parent = 'C:'; Expected = $false }
        @{ Child = 'D:\Games\x.exe'; Parent = 'd:\'; Expected = $false }
        @{ Child = '\\srv\share\app\x.exe'; Parent = '\\srv\share'; Expected = $false }
        @{ Child = '\\srv\share\app\x.exe'; Parent = '\\srv\share\app'; Expected = $true }
        @{ Child = 'C:\a'; Parent = ''; Expected = $false }
    ) {
        Test-WcoPathUnder $Child $Parent | Should -Be $Expected
    }
}

Describe 'Get-WcoResidualStatus（T3/T4/full_scan 共用）' {
    It '名称比对从不给 🟢：<Name>' -ForEach @(
        @{ Name = 'Go' }, @{ Name = 'QQ' }, @{ Name = 'SomeRemovedApp' }, @{ Name = 'Google' }, @{ Name = '' + [char]0x2603 }
        @{ Name = 'Code' }, @{ Name = 'Tencent' }, @{ Name = 'npm' }, @{ Name = '12345' }
    ) {
        $st = Get-WcoResidualStatus -Name $Name -Path "D:\Apps\$Name" -Index $script:index
        $st.Level | Should -BeIn @('✅', '🟡')
        $st.Status | Should -BeIn @('Installed', 'Suspect')
    }
    It '短名不做子串匹配：Go 不因 Google Chrome 算在用' {
        (Get-WcoResidualStatus -Name 'Go' -Path 'C:\Go' -Index $script:index).Status | Should -Be 'Suspect'
    }
    It '短名完全相等仍算在用：Tencent 发布者目录' {
        (Get-WcoResidualStatus -Name 'Tencent' -Path 'D:\Tencent' -Index $script:index).Status | Should -Be 'Installed'
    }
    It '已安装程序的 InstallLocation 在目录内 → 在用（名称对不上也算）' {
        (Get-WcoResidualStatus -Name 'Application' -Path 'C:\Program Files\Google\Chrome\Application' -Index $script:index).Status | Should -Be 'Installed'
        (Get-WcoResidualStatus -Name 'Weird' -Path 'C:\Program Files\Google' -Index $script:index).Status | Should -Be 'Installed'
    }
    It 'InstallLocation 写成 C:\ 不会让任意目录都算在用' {
        (Get-WcoResidualStatus -Name 'OldTool2019' -Path 'C:\OldTool2019' -Index $script:index).Status | Should -Be 'Suspect'
    }
    It '运行中进程来自该目录 → 在用' {
        (Get-WcoResidualStatus -Name 'PortableThing' -Path 'D:\PortableThing' -Index $script:index -RunningPath @('D:\PortableThing\bin\pt.exe')).Status | Should -Be 'Installed'
    }
    It '规范化后相等：去掉版本、位数、括号' {
        (Get-WcoResidualStatus -Name 'Notepad++' -Path 'D:\Notepad++' -Index $script:index).Status | Should -Be 'Installed'
    }
    It '长名互相包含算在用；开始菜单名也参与比对' {
        (Get-WcoResidualStatus -Name 'JetBrains' -Path 'D:\JetBrains' -Index $script:index).Status | Should -Be 'Installed'
        (Get-WcoResidualStatus -Name 'Microsoft VS Code' -Path 'D:\x\Microsoft VS Code' -Index $script:index).Status | Should -Be 'Installed'
    }
    It '索引不把盘符根当目录名' {
        $script:index.Keys.ContainsKey('c') | Should -BeFalse
        $script:index.Locations | Should -Contain 'C:\Program Files\Tencent\QQNT'
    }
}

Describe '模板与 full_scan 静态检查' {
    It '<File> 不再用 Get-ChildItem -Recurse 统计体积，改用 Measure-WcoDirectory' -ForEach @(
        @{ File = 't01-scan-user-profile.ps1' }, @{ File = 't02-scan-nonsystem-drive.ps1' }, @{ File = 't03-detect-roaming-leftovers.ps1' }
        @{ File = 't05-detect-updater-leftovers.ps1' }, @{ File = 't17-detect-ai-model-caches.ps1' }
    ) {
        $text = Get-Content -LiteralPath (Join-Path $script:repo "scripts/templates/$File") -Raw -Encoding UTF8
        $text | Should -Match 'Measure-WcoDirectory'
        $text | Should -Not -Match 'Measure-Object\s+Length'
    }
    It 'T3/T4 走公共判定，名称比对的结果不进 🟢' {
        foreach ($f in 't03-detect-roaming-leftovers.ps1', 't04-detect-install-dir-leftovers.ps1') {
            $text = Get-Content -LiteralPath (Join-Path $script:repo "scripts/templates/$f") -Raw -Encoding UTF8
            $text | Should -Match 'Get-WcoResidualStatus'
            $text | Should -Not -Match '🟢'
        }
        $fs = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/full_scan.ps1') -Raw -Encoding UTF8
        $fs | Should -Not -Match "Add-Finding 'T[34]'[^\r\n]*'🟢'"
        $fs | Should -Match 'Get-WcoResidualStatus'
    }
    It 'full_scan 每个 [Txx] 段都登记分段状态，并输出 [CHK]' {
        $fs = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/full_scan.ps1') -Raw -Encoding UTF8
        $heads = [regex]::Matches($fs, "# ===== \[([A-Z0-9/]+)\][^\r\n]*\r?\nEnter-ScanSection '([A-Z0-9/]+)'")
        $all = [regex]::Matches($fs, '# ===== \[([A-Z0-9/]+)\]')
        $heads.Count | Should -Be $all.Count
        foreach ($h in $heads) { $h.Groups[1].Value | Should -Be $h.Groups[2].Value }
        $fs | Should -Match '\[CHK\]'
    }
}

Describe 'Get-WcoStartupApprovedGhost 与 v2.2 特征库' {
    It '仅返回对应 Run/启动文件已不存在的 StartupApproved 幽灵记录' {
        Mock -ModuleName Wco.Common Get-WcoStartupApproved {
            @(
                [pscustomobject]@{ Scope = 'HKCU-Run'; Name = 'LiveApp'; State = 'Enabled'; DisabledAt = $null; Hex = '02' }
                [pscustomobject]@{ Scope = 'HKCU-Run'; Name = 'DeadGhostApp'; State = 'Disabled'; DisabledAt = $null; Hex = '03' }
                [pscustomobject]@{ Scope = 'HKLM-Run32'; Name = 'RemovedSuite'; State = 'Disabled'; DisabledAt = $null; Hex = '03' }
            )
        }
        Mock -ModuleName Wco.Common Test-WcoStartupSource {
            param($Scope, $Name)
            $null = $Scope
            return ($Name -eq 'LiveApp')
        }
        $ghosts = @(Get-WcoStartupApprovedGhost)
        $ghosts.Count | Should -Be 2
        ($ghosts | ForEach-Object { $_.Name }) | Should -Contain 'DeadGhostApp'
        ($ghosts | ForEach-Object { $_.Name }) | Should -Contain 'RemovedSuite'
        ($ghosts | ForEach-Object { $_.Name }) | Should -Not -Contain 'LiveApp'
    }

    It 'bloatware-catalog.json 收录 v2.2 真实安全/反作弊独立残留家族' -Skip:(-not (Test-Path (Join-Path $PSScriptRoot '..\data\bloatware-catalog.json'))) {
        $cat = Get-WcoBloatwareCatalog
        $ids = @($cat.families | ForEach-Object { $_.id })
        $ids | Should -Contain 'bytedance-edr-agent'
        $ids | Should -Contain 'wegame-leftover'
        $ids | Should -Contain 'inca-gameguard'
    }
}

Describe 'v2.2.2 隐藏 MSIX 唤醒组件与 ReparsePoint 分类' {
    It 'Get-WcoHiddenMsixWakeup 准确检出 AppListEntry=none + systemEvent/timer + runFullTrust 隐藏组件' {
        $hiddenManifest = @'
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10" xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10" xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities">
  <Identity Name="Vendor.NotifyHelper" Publisher="CN=Test" Version="1.0.0.0" />
  <Properties><DisplayName>隐藏播放唤醒组件</DisplayName></Properties>
  <Capabilities><rescap:Capability Name="runFullTrust" /></Capabilities>
  <Applications>
    <Application Id="App" Executable="Notify.exe">
      <uap:VisualElements DisplayName="隐藏播放唤醒组件" Description="test" Square150x150Logo="a.png" Square44x44Logo="a.png" BackgroundColor="transparent" AppListEntry="none" />
      <Extensions>
        <Extension Category="windows.backgroundTasks" EntryPoint="Vendor.WakeUpTask">
          <BackgroundTasks><Task Type="systemEvent" /></BackgroundTasks>
        </Extension>
        <Extension Category="windows.backgroundTasks" EntryPoint="Vendor.WakeUpRetryTask">
          <BackgroundTasks><Task Type="timer" /></BackgroundTasks>
        </Extension>
      </Extensions>
    </Application>
  </Applications>
</Package>
'@
        $hit = Get-WcoHiddenMsixWakeup -ManifestXml $hiddenManifest -PackageName 'Vendor.NotifyHelper'
        $hit | Should -Not -BeNullOrEmpty
        $hit.DisplayName | Should -Be '隐藏播放唤醒组件'
        $hit.EntryPoints | Should -Contain 'Vendor.WakeUpTask'
        $hit.EntryPoints | Should -Contain 'Vendor.WakeUpRetryTask'
        $hit.Executables | Should -Contain 'Notify.exe'
    }

    It 'Get-WcoHiddenMsixWakeup 忽略常规可见应用或仅推送通知的无系统唤醒包' {
        $visibleManifest = '<Package><Properties><DisplayName>NormalApp</DisplayName></Properties><Capabilities><Capability Name="runFullTrust"/></Capabilities><Applications><Application Id="A" Executable="A.exe"><VisualElements AppListEntry="default"/><Extensions><Extension Category="windows.backgroundTasks" EntryPoint="X"><BackgroundTasks><Task Type="timer"/></BackgroundTasks></Extension></Extensions></Application></Applications></Package>'
        Get-WcoHiddenMsixWakeup -ManifestXml $visibleManifest -PackageName 'NormalApp' | Should -BeNullOrEmpty

        $pushOnlyManifest = '<Package><Properties><DisplayName>PushOnly</DisplayName></Properties><Capabilities><Capability Name="runFullTrust"/></Capabilities><Applications><Application Id="A" Executable="A.exe"><VisualElements AppListEntry="none"/><Extensions><Extension Category="windows.backgroundTasks" EntryPoint="X"><BackgroundTasks><Task Type="pushNotification"/></BackgroundTasks></Extension></Extensions></Application></Applications></Package>'
        Get-WcoHiddenMsixWakeup -ManifestXml $pushOnlyManifest -PackageName 'PushOnly' | Should -BeNullOrEmpty
    }

    It 't06 Test-ReparsePoint 区分空 LinkType 云占位符与真实 Junction，且不报错' {
        . (Join-Path $script:repo 'scripts/templates/t06-test-reparsepoint.ps1')
        $tmpDir = Join-Path ([IO.Path]::GetTempPath()) ("wco_rp_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpDir | Out-Null
        try {
            Test-ReparsePoint $tmpDir | Should -BeFalse
            Mock Get-Item {
                [pscustomobject]@{
                    FullName   = $tmpDir
                    Attributes = ([IO.FileAttributes]::Directory -bor [IO.FileAttributes]::ReparsePoint)
                    LinkType   = ''
                    Target     = $null
                }
            }
            Test-ReparsePoint $tmpDir | Should -BeTrue
        } finally {
            Remove-Item -LiteralPath $tmpDir -Force -ErrorAction SilentlyContinue
        }
    }

    It 't24 模板包含第 17 节隐藏 MSIX 唤醒组件审计' {
        $t24 = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/templates/t24-audit-autostart-extended.ps1') -Raw -Encoding UTF8
        $t24 | Should -Match 'Get-WcoHiddenMsixWakeup'
        $t24 | Should -Match 'BackgroundAccessApplications'
    }
}

Describe 'v2.2.3 架构收敛：单源清单、误报隔离与直接可执行模板' {
    It 'Get-WcoAiDevTarget 返回去重后的唯一路径，且覆盖 AIModel 与 AIDev 两类' {
        $targets = @(Get-WcoAiDevTarget -UserProfile 'C:\Users\tester' -LocalAppData 'C:\Users\tester\AppData\Local' -AppData 'C:\Users\tester\AppData\Roaming')
        $targets.Count | Should -BeGreaterThan 25
        $norms = @($targets | ForEach-Object { $_.Path.Trim().TrimEnd([char[]]'\/').ToLowerInvariant() })
        ($norms | Select-Object -Unique).Count | Should -Be $targets.Count
        @($targets | Where-Object { $_.Category -eq 'AIModel' }).Count | Should -BeGreaterThan 5
        @($targets | Where-Object { $_.Category -eq 'AIDev' }).Count | Should -BeGreaterThan 20
        ($targets | ForEach-Object { $_.Label }) | Should -Contain 'Ollama Models'
        ($targets | ForEach-Object { $_.Label }) | Should -Contain 'Gradle 依赖缓存'
    }

    It 'Get-WcoShellBloatPattern 剔除高误报常用软件与宽泛词，保留核心捆绑家族特征' {
        $cat = Get-WcoBloatwareCatalog
        $pats = @(Get-WcoShellBloatPattern -Catalog $cat)
        $low = @($pats | ForEach-Object { $_.ToLowerInvariant() })
        foreach ($safe in 'baidunetdisk', 'meitu', 'wps', 'quark', 'realtek', 'yundetectservice') {
            $low | Should -Not -Contain $safe
        }
        foreach ($bloat in '360safe', 'haozip', 'alibabaprotect', 'kuaizip', 'mojingwallpaper') {
            $low | Should -Contain $bloat
        }
    }

    It 'full_scan 与 t16/t17/t23 统一走公共模块，无重复 AI 清单与硬编码误报名单' {
        $fs = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/full_scan.ps1') -Raw -Encoding UTF8
        $fs | Should -Match 'Get-WcoAiDevTarget'
        $fs | Should -Match 'Get-WcoShellBloatPattern'
        $fs | Should -Match 'Get-WcoShortcutArgument'
        $fs | Should -Match '\$script:findingByPath'
        $fs | Should -Match 'DriveType\s*-eq\s*''Fixed'''
        $fs | Should -Match 'SkipWmi\s*=\s*\$true'
        $fs | Should -Not -Match 'BaiduNetdisk|Meitu'

        $t16 = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/templates/t16-audit-shell-extensions.ps1') -Raw -Encoding UTF8
        $t16 | Should -Match 'Get-WcoShellBloatPattern'
        $t16 | Should -Not -Match 'BaiduNetdisk|Meitu'

        $t17 = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/templates/t17-detect-ai-model-caches.ps1') -Raw -Encoding UTF8
        $t17 | Should -Match 'Get-WcoAiDevTarget'

        $t23 = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/templates/t23-audit-browser-hijack.ps1') -Raw -Encoding UTF8
        $t23 | Should -Match 'Get-WcoShortcutArgument'
    }

    It '模板保留已加载模块热缓存，t24 支持 -SkipWmi 且合并读取 AppxManifest' {
        foreach ($f in 't23-audit-browser-hijack.ps1', 't24-audit-autostart-extended.ps1', 't25-inventory-programs.ps1') {
            $txt = Get-Content -LiteralPath (Join-Path $script:repo "scripts/templates/$f") -Raw -Encoding UTF8
            $txt | Should -Match "Get-Module -Name 'Wco\.Common'"
            $txt | Should -Not -Match 'Import-Module .*Wco\.Common\.psm1.*-Force'
        }
        $t24 = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/templates/t24-audit-autostart-extended.ps1') -Raw -Encoding UTF8
        $t24 | Should -Match '\[switch\]\$SkipWmi'
        $t24 | Should -Match '\$manifestCache'
    }

    It 't01/t02/t06 同时支持直接运行与点源加载' {
        foreach ($f in 't01-scan-user-profile.ps1', 't02-scan-nonsystem-drive.ps1', 't06-test-reparsepoint.ps1') {
            $txt = Get-Content -LiteralPath (Join-Path $script:repo "scripts/templates/$f") -Raw -Encoding UTF8
            $txt | Should -Match '\$MyInvocation\.InvocationName\s*-ne\s*''\.'''
        }
        $tmpDir = Join-Path ([IO.Path]::GetTempPath()) ("wco_direct_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpDir | Out-Null
        try {
            $out = & (Join-Path $script:repo 'scripts/templates/t06-test-reparsepoint.ps1') -Path $tmpDir 6>&1 | Out-String
            $out | Should -Match '\[NORMAL\]'
        } finally {
            Remove-Item -LiteralPath $tmpDir -Force -ErrorAction SilentlyContinue
        }
    }
}

Describe 'v2.3.0 精简摘要报告与文档瘦身回归' {
    It 'full_scan.ps1 输出独立 summary_<ts>.txt（不被 full_scan_*.txt 命中）并含核心决策段' {
        $fs = Get-Content -LiteralPath (Join-Path $script:repo 'scripts/full_scan.ps1') -Raw -Encoding UTF8
        $fs | Should -Match 'summary_\$ts\.txt'
        $fs | Should -Match 'summaryLines'
        foreach ($sec in 'PRE', 'T0', 'T9', 'T11', 'T13', 'ENV', 'CHK', 'SUM') {
            $fs | Should -Match "\b$sec\b"
        }
    }

    It 'SKILL.md 指导优先读取 summary_*.txt 并保持 14 份手册全覆盖' {
        $skill = Get-Content -LiteralPath (Join-Path $script:repo 'SKILL.md') -Raw -Encoding UTF8
        $skill | Should -Match 'summary_\*\.txt'
        $refs = Get-ChildItem -LiteralPath (Join-Path $script:repo 'references') -Filter '*.md'
        $refs.Count | Should -Be 14
        foreach ($r in $refs) {
            $skill | Should -Match ([regex]::Escape($r.Name))
        }
    }
}
