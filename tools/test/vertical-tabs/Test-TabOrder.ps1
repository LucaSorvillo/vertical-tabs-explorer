# Quando la tray rilegge l'ordine delle schede dalla barra (UI Automation), in un explorer.exe di prova (/separate): con le schede
# verticali solo quando la mod segnala un cambiamento (kTabsVersionProp), e uno spostamento entra subito nella sessione; senza, al
# più ogni 20 s e mai se nessuno tocca mouse o tastiera. Ogni lettura costa a Esplora file (vedi DESIGN-NOTES). Dura circa 3 minuti;
# muove il mouse di zero pixel, per contare come attività dell'utente.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'TestKit.ps1')
if (-not ('XpxOrder' -as [type])) {
    Add-Type -Namespace '' -Name XpxOrder -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct LASTINPUTINFO { public uint cbSize, dwTime; }
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out int pid);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern System.IntPtr GetProp(System.IntPtr h, string name);
[DllImport("user32.dll")] public static extern void mouse_event(uint flags, int x, int y, uint data, System.IntPtr extra);
[DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LASTINPUTINFO i);
public static uint LastInput() { var i = new LASTINPUTINFO(); i.cbSize = 8; GetLastInputInfo(ref i); return i.dwTime; }
'@
}
$script:fails = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') { if ($Ok) { "  OK   $Name $Detail" } else { $script:fails++; "  FAIL $Name $Detail" } }
function Send-ModCommand([int64]$Main, [string]$Command) { [IO.File]::WriteAllText((Join-Path $XpxData 'mod-command.txt'), ('{0:x} {1}' -f $Main, $Command), [Text.Encoding]::ASCII) }
function Get-Version { [int64][XpxOrder]::GetProp([IntPtr]$script:w, 'VTabsExplorer.TabsVersion') }
# Solo quelle della finestra di prova: la tray legge anche le finestre dell'utente, che durante la prova sono senza la mod
function Get-Reads([int]$From) { @(@(Get-XpxLogSince $From) -match ("Barra delle schede della finestra {0:X16} \(ordine dell'albero" -f $script:w)).Count }
function Get-Order { ((Format-DevSession) -replace '\*', '') }
# Aspetta lasciando passare il tempo dei controlli periodici; con $Active il mouse si muove di zero pixel ogni 3 s
function Wait-Quiet([int]$Seconds, [switch]$Active) {
    for ($i = 0; $i -lt $Seconds; $i += 3) {
        if ($Active) { [XpxOrder]::mouse_event(1, 0, 0, 0, [IntPtr]::Zero) }
        Start-Sleep -Seconds 3
    }
}

$settingsFile = Join-Path $XpxData 'settings.ini'
if (Test-Path $XpxDevFilter) { throw 'dev-filter.txt già presente' }
$settingsBefore = [IO.File]::ReadAllBytes($settingsFile)
$userWindows = Get-UserWindowCount
$T = $XpxTestRoot
$testPid = 0
try {
    Use-BuildTray
    Enter-VtIsolation
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    'A', 'B', 'C', 'D' | ForEach-Object { New-Item -ItemType Directory -Force (Join-Path $T $_) | Out-Null }
    Stop-Tray
    Remove-Item -LiteralPath $XpxDevSession, $XpxDevArm -ErrorAction SilentlyContinue
    [IO.File]::WriteAllText($XpxDevFilter, $T, (New-Object Text.UTF8Encoding $false))
    Set-XpxOption 'Session' 'RestoreOnOpen' '0'
    Set-XpxOption 'Debug' 'VerboseLog' '1'
    Set-XpxOption 'VerticalTabs' 'SkipShellProcess' '1'
    Set-XpxOption 'VerticalTabs' 'Suspended' '0'
    Set-XpxOption 'VerticalTabs' 'Enabled' '1'
    Set-XpxOption 'NavBar' 'Enabled' '1'
    Start-Tray
    Start-Process explorer.exe -ArgumentList "/separate,`"$(Join-Path $T 'A')`""
    Wait-Until { @(Get-TestWindows).Count -ge 1 } 8000 | Out-Null
    $script:w = @(Get-TestWindows)[0]
    Add-VtTestWindow $script:w
    [void][XpxOrder]::GetWindowThreadProcessId([IntPtr]$script:w, [ref]$testPid)
    $shellPid = 0; [void][XpxOrder]::GetWindowThreadProcessId([XpxKit]::FindWindowEx([IntPtr]::Zero, [IntPtr]::Zero, 'Shell_TrayWnd', [IntPtr]::Zero), [ref]$shellPid)
    if ($testPid -eq 0 -or $testPid -eq $shellPid) { $testPid = 0; throw 'non è un processo separato' }
    Wait-Until { (Get-PanelIsland $script:w) -ne 0 } 15000 | Out-Null
    'B', 'C' | ForEach-Object { Add-TestTab $script:w (Join-Path $T $_) }

    'Con le schede verticali'
    Check 'la mod mette il suo contrassegno' ((Get-Version) -ne 0)
    Check 'ordine nella sessione' (Wait-Until { (Get-Order) -eq '[A,B,C]' } 6000) (Get-Order)
    Start-Sleep -Seconds 2
    $from = Get-XpxLogCount
    Wait-Quiet 66 -Active
    Check 'un minuto senza cambiamenti (ma con il mouse in uso): nessuna lettura' ((Get-Reads $from) -eq 0) "($(Get-Reads $from))"
    $before = Get-Version; $from = Get-XpxLogCount
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Send-ModCommand $script:w 'move 0 2'
    Check 'scheda spostata nel pannello: subito nella sessione' (Wait-Until { (Get-Order) -eq '[B,C,A]' } 4000) ('{0} in {1:N1} s' -f (Get-Order), $clock.Elapsed.TotalSeconds)
    Check '  contrassegno cambiato' ((Get-Version) -ne $before -and (Get-Version) -ne 0)
    Start-Sleep -Seconds 1
    Check '  con una o due letture' ((Get-Reads $from) -in 1, 2) "($(Get-Reads $from))"
    Add-TestTab $script:w (Join-Path $T 'D')
    Check 'scheda nuova: nella sessione' (Wait-Until { @((Get-Order).Trim('[]') -split ',').Count -eq 4 -and (Get-Order) -match 'D' } 5000) (Get-Order)

    'Senza schede verticali'
    Set-XpxOption 'VerticalTabs' 'Enabled' '0'
    Check 'il contrassegno sparisce' (Wait-Until { (Get-Version) -eq 0 } 8000)
    Start-Sleep -Seconds 3
    $from = Get-XpxLogCount; $input = [XpxOrder]::LastInput()
    Wait-Quiet 66
    if ([XpxOrder]::LastInput() -ne $input) { '  --   nessuno tocca mouse e tastiera: saltata, qualcuno li ha usati' }
    else { Check 'un minuto senza toccare mouse e tastiera: nessuna lettura' ((Get-Reads $from) -eq 0) "($(Get-Reads $from))" }
    $from = Get-XpxLogCount
    Wait-Quiet 66 -Active
    Check 'un minuto con il mouse in uso: qualche lettura, non di più' ((Get-Reads $from) -in 1, 2, 3) "($(Get-Reads $from))"
}
finally {
    Close-TestWindows
    Start-Sleep -Milliseconds 500
    if ($testPid) { Stop-Process -Id $testPid -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    Stop-Tray
    Remove-Item -LiteralPath $XpxDevFilter, (Join-Path $XpxData 'mod-command.txt') -ErrorAction SilentlyContinue
    [IO.File]::WriteAllBytes($settingsFile, $settingsBefore)
    Exit-VtIsolation
    Start-UserTray
    Check 'finestre dell''utente invariate' ((Get-UserWindowCount) -eq $userWindows)
    "errori: $script:fails"
}
