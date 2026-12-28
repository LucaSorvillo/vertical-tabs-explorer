<#
.SYNOPSIS
    Il Pannello di controllo non tocca la sessione di Esplora file, e le schede salvate non si perdono all'avvio della
    tray: prova dal vivo.

.DESCRIPTION
    Le finestre del Pannello di controllo hanno la stessa classe di quelle di Esplora file (CabinetWClass) ma stanno in un
    explorer.exe a parte e non hanno schede (vedi src\ControlPanel.h). La prova apre e chiude finestre vere del Pannello, in
    modalità prova (dev-filter.txt su %TEMP%\xpx-test, session-dev.txt). In modalità prova la tray ignorerebbe comunque una
    finestra fuori dalla cartella della prova: con dev-controlpanel.txt il Pannello conta invece come finestra di prova, così
    se la tray smettesse di riconoscerlo entrerebbe nella sessione e la prova fallirebbe (con il codice della 1.6.0 è così).
    Controlla che:
    1. riavviando la tray con il Pannello aperto la sessione resti quella salvata;
    2. aprendo il Pannello senza Esplora file (pagina principale, Programmi e funzionalità) la sua finestra si veda subito e
       non scatti nessun ripristino;
    3. con il Pannello aperto, riaprendo Esplora file la sessione torni tutta;
    4. chiudendo Esplora file, e poi il Pannello, la sessione resti quella di Esplora file;
    5. con "cartelle in una scheda" il Pannello resti una finestra sua, visibile subito, e le cartelle aperte da altri
       programmi continuino ad andare in una scheda;
    6. una scheda mandata sul Pannello (Esplora file la chiude e apre il Pannello a parte) non lo porti nella sessione né
       nella pila di Ctrl+Maiusc+T;
    7. la mod non entri nel processo del Pannello;
    8. file di sessione e pila con dentro il Pannello (scritti dalle versioni fino alla 1.6.0) si ripuliscano da soli;
    9. avviando la tray con Esplora file già aperto: la sessione salvata prima dell'avvio di Esplora file (cioè prima del
       riavvio del PC) torni nella finestra aperta; una più recente vada nella pila di Ctrl+Maiusc+T; con le stesse finestre
       ancora aperte non succeda niente.
    Alla fine chiude le finestre aperte da lei e rimette impostazioni e tray com'erano. Le finestre dell'utente non vengono
    toccate; se c'è già una finestra del Pannello di controllo aperta la prova non parte. Nessun input reale.
#>
param([string[]]$Only) # solo alcune sezioni, per numero (es. -Only 1,2)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\TestKit.ps1"

if (-not ('XpxControlPanel' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
public static class XpxControlPanel {
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string n);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] static extern bool GetLayeredWindowAttributes(IntPtr h, out uint key, out byte alpha, out uint flags);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a, bool i, uint pid);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr h, int cls, IntPtr buf, int len, out int ret);
  static readonly Dictionary<uint, bool> hosts = new Dictionary<uint, bool>();
  public static uint PidOf(long h) { uint p; GetWindowThreadProcessId(new IntPtr(h), out p); return p; }
  static bool IsHost(uint pid) {
    bool known; if (hosts.TryGetValue(pid, out known)) return known;
    IntPtr p = OpenProcess(0x1000, false, pid); if (p == IntPtr.Zero) return false;
    IntPtr b = Marshal.AllocHGlobal(65536);
    try { int ret; if (NtQueryInformationProcess(p, 60, b, 65536, out ret) != 0) return false;
      string c = Marshal.PtrToStringUni(Marshal.ReadIntPtr(b, 8), (ushort)Marshal.ReadInt16(b) / 2);
      return hosts[pid] = c.IndexOf("5BD95610-9434-43C2-886C-57852CC8A120", StringComparison.OrdinalIgnoreCase) >= 0; }
    finally { Marshal.FreeHGlobal(b); CloseHandle(p); }
  }
  public static bool Veiled(IntPtr h) { uint k, f; byte a; return (GetWindowLong(h, -20) & 0x80000) != 0 && GetLayeredWindowAttributes(h, out k, out a, out f) && (f & 2) != 0 && a == 0; }
  // Finestre visibili (per Windows) del Pannello di controllo, velate o no
  public static long[] Frames() {
    var r = new List<long>();
    for (IntPtr h = FindWindowEx(IntPtr.Zero, IntPtr.Zero, "CabinetWClass", null); h != IntPtr.Zero; h = FindWindowEx(IntPtr.Zero, h, "CabinetWClass", null))
      if (IsWindowVisible(h) && IsHost(PidOf(h.ToInt64()))) r.Add(h.ToInt64());
    return r.ToArray();
  }
  public class Seen { public long Hwnd; public long AppearedMs = -1; public long HiddenMs; }
  // Aspetta una finestra nuova del Pannello e la segue per followMs: da quando esiste, quanto tempo è rimasta invisibile
  public static Seen Watch(long[] before, int timeoutMs, int followMs) {
    var old = new HashSet<long>(before); var sw = Stopwatch.StartNew(); var s = new Seen(); long last = 0;
    while (sw.ElapsedMilliseconds < timeoutMs || (s.Hwnd != 0 && sw.ElapsedMilliseconds < s.AppearedMs + followMs)) {
      long now = sw.ElapsedMilliseconds;
      if (s.Hwnd == 0) foreach (long h in Frames()) if (!old.Contains(h)) { s.Hwnd = h; s.AppearedMs = now; last = now; }
      if (s.Hwnd != 0) { if (Veiled(new IntPtr(s.Hwnd))) s.HiddenMs += now - last; last = now; if (now >= s.AppearedMs + followMs) break; }
      Thread.Sleep(3);
    }
    return s;
  }
}
'@
}

$results = [System.Collections.Generic.List[object]]::new()
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    $results.Add([pscustomobject]@{ Test = $Name; Ok = $Ok; Dettagli = $Detail })
    Write-Host ('{0} {1}{2}' -f $(if ($Ok) { '[OK]  ' } else { '[FAIL]' }), $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
}
function Run-Section([string]$Number) { -not $Only -or $Only -contains $Number }
$logPath = Join-Path $XpxData 'logs\vtabsexplorer.log'
function LogCount { if (Test-Path $logPath) { @(Get-Content $logPath -Encoding UTF8).Count } else { 0 } }
function LogSince([int]$From) { if (Test-Path $logPath) { @(Get-Content $logPath -Encoding UTF8 | Select-Object -Skip $From) } }
$devControlPanel = Join-Path $XpxData 'dev-controlpanel.txt'
$devMerge = Join-Path $XpxData 'dev-merge.txt'
$devClosed = Join-Path $XpxData 'closed-dev.txt'
$cpHome = '::{26EE0668-A00A-44D7-9371-BEB064C98683}'
$cpPrograms = "$cpHome\8\::{7B81BE6A-CE2B-4676-A29E-EB907A5126C5}"
$ours = New-Object System.Collections.Generic.List[int64] # finestre del Pannello aperte dalla prova

function Open-ControlPanel([string]$Applet, [int]$FollowMs = 2500) {
    $before = [XpxControlPanel]::Frames()
    if ($Applet) { Start-Process control.exe -ArgumentList $Applet } else { Start-Process control.exe }
    $seen = [XpxControlPanel]::Watch($before, 15000, $FollowMs)
    if (-not $seen.Hwnd) { throw 'il Pannello di controllo non si è aperto' }
    $ours.Add($seen.Hwnd)
    $seen
}
function Close-ControlPanel {
    foreach ($h in [XpxControlPanel]::Frames()) { $ours.Add($h); Close-Window $h }
    Wait-Until { [XpxControlPanel]::Frames().Count -eq 0 } 6000 | Out-Null
}
# Tray riavviata in modalità prova; $Prepare gira a tray ferma
function Restart-DevTray([scriptblock]$Prepare = {}) {
    Stop-Tray
    # (una tray impegnata in un ripristino esce solo quando ha finito)
    if (-not (Wait-Until { -not (Get-Process VTabsExplorer -ErrorAction SilentlyContinue) } 60000)) { throw 'la tray non si è chiusa' }
    & $Prepare
    $from = LogCount
    Start-Tray
    if (-not (Wait-Until { (LogSince $from) -match 'Modalità prova' } 8000)) { throw 'la tray non è partita in modalità prova' }
    $from
}
# File della sessione o della pila: finestre come "A,*B,C" (asterisco = attiva); "CP" = Programmi e funzionalità
function Write-Saved([string]$File, [string]$Header, [string[]]$Windows, [string[]]$Kinds) {
    $lines = @("$Header 1")
    for ($i = 0; $i -lt $Windows.Count; $i++) {
        $tabs = $Windows[$i] -split ','
        $lines += ('window ' + $(if ($Kinds) { $Kinds[$i] } else { '' })).TrimEnd()
        $lines += 'active ' + [Math]::Max(0, [array]::IndexOf(@($tabs | ForEach-Object { $_.StartsWith('*') }), $true))
        # (mai $t: per PowerShell è la stessa variabile di $T, la cartella della prova)
        foreach ($name in $tabs) { $n = $name.TrimStart('*'); $lines += 'tab ' + $(if ($n -eq 'CP') { $cpPrograms } else { Join-Path $T $n }) }
    }
    [IO.File]::WriteAllText($File, (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))
}
# Pila di Ctrl+Maiusc+T di prova: "finestra[A,B] schede[C]"
function Format-Stack {
    if (-not (Test-Path $devClosed)) { return '' }
    $out = @(); $kind = ''; $tabs = @()
    foreach ($l in @(Get-Content $devClosed -Encoding UTF8) + 'window') {
        if ($l -like 'window*') { if ($tabs.Count) { $out += "$kind[$($tabs -join ',')]" }; $kind = if ($l -like '*whole*') { 'finestra' } else { 'schede' }; $tabs = @() }
        elseif ($l -like 'tab *') { $p = $l.Substring(4); $tabs += $(if ($p -like "$cpHome*") { 'CP' } else { Short $p }) }
    }
    $out -join ' '
}
function Session { (Format-DevSession) -replace '<virtuale>', 'virtuale' }
function Names([int64]$Hwnd) { (Get-TabPaths $Hwnd | ForEach-Object { Short $_ }) -join ',' }
# Il segnale che in modalità prova permette di velare le finestre
function Set-Arm([bool]$On) { if ($On) { [IO.File]::WriteAllText($XpxDevArm, 'prova') } else { Remove-Item -LiteralPath $XpxDevArm -ErrorAction SilentlyContinue } }

$T = $XpxTestRoot
$folders = 'A', 'B', 'C', 'D', 'E'
$settingsFile = Join-Path $XpxData 'settings.ini'
if (Test-Path $XpxDevFilter) { throw 'C''è già un dev-filter.txt: un''altra prova è in corso.' }
if ([XpxControlPanel]::Frames().Count) { throw 'C''è già una finestra del Pannello di controllo aperta: chiudila e riprova.' }
$settingsBefore = if (Test-Path $settingsFile) { [IO.File]::ReadAllBytes($settingsFile) } else { $null }
$userWindows = Get-UserWindowCount
$userTabs = Get-UserTabCount
$userPlacement = Get-UserPlacement
if (-not $userPlacement) { $userPlacement = New-Placement 1 200 150 1200 800 }

try {
    Close-TestWindows
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    $folders | ForEach-Object { New-Item -ItemType Directory -Force (Join-Path $T $_) | Out-Null }
    [IO.File]::WriteAllText($XpxDevFilter, $T, (New-Object Text.UTF8Encoding $false))
    [IO.File]::WriteAllText($devControlPanel, 'prova')
    $base = '[A,*B,C]'
    # Sessione di partenza della prova, senza finestre aperte
    $fresh = {
        Remove-Item -LiteralPath $devClosed, $XpxDevArm, $devMerge -ErrorAction SilentlyContinue
        Write-Saved $XpxDevSession 'VTabsExplorer-session' @('A,*B,C')
        Set-XpxOption 'Session' 'RestoreOnOpen' '1'
        Set-XpxOption 'ReopenTab' 'Enabled' '1'
        Set-XpxOption 'Tabs' 'OpenInTabs' '0'
        Set-XpxOption 'Debug' 'VerboseLog' '1'
    }

    if (Run-Section '1') {
        '--- 1. tray riavviata con il Pannello di controllo aperto (come dopo un riavvio del PC)'
        Restart-DevTray { & $fresh; Open-ControlPanel 'appwiz.cpl' 1200 | Out-Null } | Out-Null
        Start-Sleep -Milliseconds 2500
        Check 'con il Pannello aperto la sessione salvata resta com''era' ((Session) -eq $base) (Session)
        Close-ControlPanel
        Start-Sleep -Milliseconds 2500
        Check '  e anche dopo averlo chiuso' ((Session) -eq $base) (Session)
    }

    if ((Run-Section '2') -or (Run-Section '3') -or (Run-Section '4')) {
        '--- 2. Pannello di controllo aperto senza Esplora file'
        $from = Restart-DevTray $fresh
        Set-Arm $true
        foreach ($applet in '', 'appwiz.cpl') {
            $seen = Open-ControlPanel $applet 3500
            Check "$(if ($applet) { 'Programmi e funzionalità' } else { 'pagina principale' }): visibile subito, mai nascosta" ($seen.HiddenMs -le 100) "nascosta per $($seen.HiddenMs) ms"
            if ($applet) { Start-Sleep -Milliseconds 800 } else { Close-ControlPanel; Start-Sleep -Milliseconds 1200 }
        }
        $log = LogSince $from
        Check '  nessun ripristino e nessuna scheda chiesta al Pannello' (@($log | Where-Object { $_ -match 'Esplora file riaperto|nuova scheda' }).Count -eq 0) "righe: $(@($log | Where-Object { $_ -match 'Esplora file riaperto|nuova scheda' }).Count)"
        Check '  sessione com''era' ((Session) -eq $base) (Session)

        '--- 3. con il Pannello ancora aperto si riapre Esplora file'
        $w = 0
        $before = @(Get-TestWindows)
        [XpxKit]::OpenNewWindow($T) | Out-Null
        $ok = Wait-Until { $script:tw = @(Get-TestWindows | Where-Object { $before -notcontains $_ }); $script:tw.Count -eq 1 -and (Names $script:tw[0]) -eq 'A,B,C' } 15000
        if ($script:tw.Count) { $w = $script:tw[0] }
        Start-Sleep -Milliseconds 1200
        Check 'la sessione torna tutta, nella finestra aperta' ($ok -and (Format-Window $w) -eq $base) $(if ($w) { Format-Window $w } else { 'nessuna finestra' })
        Check '  il Pannello è ancora lì, una finestra sola' ([XpxControlPanel]::Frames().Count -eq 1) "finestre del Pannello: $([XpxControlPanel]::Frames().Count)"
        Set-Arm $false

        '--- 4. si chiude Esplora file, e solo dopo il Pannello'
        if ($w) { Add-TestTab $w (Join-Path $T 'D'); Wait-Until { (Session) -match 'D\]$' } 6000 | Out-Null }
        $full = Session
        $from = LogCount
        Close-TestWindows
        $seenClosed = Wait-Until { (LogSince $from) -match 'Esplora file chiuso: ricordate 1 finestra, 4 schede' } 6000
        Check 'chiuso Esplora file con il Pannello aperto: ricordate le sue schede' ($seenClosed -and (Session) -eq $full -and $full -match 'A,B,C,\*?D') "$full -> $(Session)"
        Start-Sleep -Milliseconds 6000 # (oltre i 5 s entro cui due finestre contano come chiuse insieme)
        Close-ControlPanel
        Start-Sleep -Milliseconds 2500
        Check '  chiuso anche il Pannello, dopo: ancora quelle' ((Session) -eq $full) (Session)
        Check '  nella pila di Ctrl+Maiusc+T il Pannello non c''è' ((Format-Stack) -notmatch 'CP') (Format-Stack)
    }

    if (Run-Section '5') {
        '--- 5. "cartelle in una scheda" attiva, con Esplora file aperto'
        Restart-DevTray { & $fresh; Remove-Item -LiteralPath $XpxDevSession -ErrorAction SilentlyContinue; Set-XpxOption 'Session' 'RestoreOnOpen' '0'; Set-XpxOption 'Tabs' 'OpenInTabs' '1'; [IO.File]::WriteAllText($devMerge, 'external') } | Out-Null
        $w = Open-TestWindow (Join-Path $T 'A')
        Wait-Until { (Session) -eq '[*A]' } 6000 | Out-Null
        $seen = Open-ControlPanel 'appwiz.cpl' 4000
        Check 'il Pannello resta una finestra sua, visibile subito' ($seen.HiddenMs -le 100 -and [XpxControlPanel]::Frames().Count -eq 1) "nascosta per $($seen.HiddenMs) ms; finestre del Pannello: $([XpxControlPanel]::Frames().Count)"
        Check '  la finestra di Esplora file ha le stesse schede' ((Names $w) -eq 'A' -and (Session) -eq '[*A]') "[$(Names $w)]; sessione $(Session)"
        Start-Process explorer.exe -ArgumentList "`"$(Join-Path $T 'B')`""
        $ok = Wait-Until { (Names $w) -eq 'A,B' -and @(Get-TestWindows).Count -eq 1 } 9000
        Check '  con il Pannello aperto, una cartella aperta da un altro programma va in una scheda come sempre' $ok "[$(Names $w)], finestre di prova $(@(Get-TestWindows).Count)"
        # Solo il Pannello aperto: non è una finestra in cui (o accanto a cui) aprire una cartella
        Close-TestWindows
        Start-Sleep -Milliseconds 1200
        $before = @(Get-TestWindows)
        Start-Process explorer.exe -ArgumentList "`"$(Join-Path $T 'C')`""
        $ok = Wait-Until { @(Get-TestWindows).Count -eq 1 -and (Names @(Get-TestWindows)[0]) -match 'C$' } 9000
        Start-Sleep -Milliseconds 800
        $c = @(Get-TestWindows) | Select-Object -First 1
        Check '  con solo il Pannello aperto la cartella si apre in una finestra di Esplora file' ($ok -and $c -and -not [XpxAppearance]::IsVeiled([IntPtr]$c)) $(if ($c) { "[$(Names $c)]" } else { 'nessuna finestra' })
        Close-TestWindows
        Close-ControlPanel
        Remove-Item -LiteralPath $devMerge -ErrorAction SilentlyContinue
    }

    if (Run-Section '6') {
        '--- 6. una scheda di Esplora file mandata sul Pannello'
        Restart-DevTray { & $fresh; Remove-Item -LiteralPath $XpxDevSession -ErrorAction SilentlyContinue } | Out-Null
        $w = Open-TestWindow (Join-Path $T 'A')
        Add-TestTab $w (Join-Path $T 'B')
        Wait-Until { (Session) -match 'A,\*?B\]' } 6000 | Out-Null
        $before = [XpxControlPanel]::Frames()
        (Get-ShellTabs | Where-Object { $_.Hwnd -eq $w -and $_.Path -eq (Join-Path $T 'B') } | Select-Object -First 1).Item.Navigate2("shell:$cpPrograms")
        $seen = [XpxControlPanel]::Watch($before, 8000, 2500)
        if ($seen.Hwnd) { $ours.Add($seen.Hwnd) }
        Start-Sleep -Milliseconds 1200
        Check 'Esplora file chiude la scheda e apre il Pannello a parte' ($seen.Hwnd -and (Names $w) -eq 'A') "[$(Names $w)]"
        Check '  nella sessione resta solo la finestra di Esplora file' ((Session) -eq '[*A]') (Session)
        Check '  nella pila c''è la scheda con la cartella di prima, non il Pannello' ((Format-Stack) -eq 'schede[B]') (Format-Stack)
        # La stessa cosa con una scheda sola: la finestra di Esplora file si chiude
        $before = [XpxControlPanel]::Frames()
        (Get-ShellTabs | Where-Object { $_.Hwnd -eq $w } | Select-Object -First 1).Item.Navigate2("shell:$cpHome")
        $seen = [XpxControlPanel]::Watch($before, 8000, 2500)
        if ($seen.Hwnd) { $ours.Add($seen.Hwnd) }
        Wait-Until { -not [XpxKit]::IsWindow([IntPtr]$w) } 4000 | Out-Null
        Start-Sleep -Milliseconds 1500
        Close-ControlPanel
        Start-Sleep -Milliseconds 2000
        Check '  con una scheda sola: la sessione ricorda la cartella, non il Pannello' ((Session) -eq '[*A]' -and (Format-Stack) -notmatch 'CP') "$(Session); pila $(Format-Stack)"
        Close-TestWindows
    }

    if (Run-Section '7') {
        '--- 7. la mod non entra nel processo del Pannello'
        # Il processo del Pannello vive ancora circa un minuto dopo che si è chiusa la sua ultima finestra, e può avere già la mod
        # di una tray fino alla 1.6.0: si aspetta che finisca, così la prova ne ha uno nuovo.
        $withMod = { @(Get-Process explorer | Where-Object { $_.Modules | Where-Object ModuleName -eq 'VTabsExplorerMod.dll' } | ForEach-Object { $_.Id }) }
        $hosts = { @(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | Where-Object { $_.CommandLine -match '5BD95610-9434-43C2-886C-57852CC8A120' } | ForEach-Object { [int]$_.ProcessId }) }
        $old = @(& $hosts | Where-Object { (& $withMod) -contains $_ })
        if ($old.Count) { '  (aspetto che finisca il processo del Pannello che ha già la mod di prima)'; Wait-Until { @(& $hosts | Where-Object { $old -contains $_ }).Count -eq 0 } 120000 | Out-Null }
        $from = Restart-DevTray { & $fresh; Set-XpxOption 'VerticalTabs' 'Enabled' '1'; Set-XpxOption 'VerticalTabs' 'Suspended' '0' }
        $seen = Open-ControlPanel 'appwiz.cpl' 1000
        $cpPid = [XpxControlPanel]::PidOf($seen.Hwnd)
        Start-Sleep -Milliseconds 7000 # (la mod entra 1,5 s dopo la comparsa di una finestra; il controllo passa ogni 1,5 s)
        $loaded = (& $withMod) -contains $cpPid
        $injected = @(LogSince $from | Where-Object { $_ -match "mod (non )?caricata nel processo $cpPid\b" }).Count
        Check 'la tray non porta la mod nel processo del Pannello' ($injected -eq 0 -and -not $loaded -and $old -notcontains $cpPid) "tentativi $injected; mod presente $loaded"
        Close-ControlPanel
    }

    if (Run-Section '8') {
        '--- 8. file scritti dalle versioni fino alla 1.6.0, con dentro il Pannello'
        Restart-DevTray {
            & $fresh
            Write-Saved $XpxDevSession 'VTabsExplorer-session' @('*CP', 'A,CP,*B')
            Write-Saved $devClosed 'VTabsExplorer-closed' @('*C', '*CP', 'D,*CP', '*CP') @('tabs at 1', 'tabs at 2', 'whole', 'whole')
        } | Out-Null
        Check 'sessione: via le schede del Pannello, la scheda attiva resta la stessa' (Wait-Until { (Session) -eq '[A,*B]' } 5000) (Session)
        Check '  pila: restano solo le cartelle, nello stesso ordine' (Wait-Until { (Format-Stack) -eq 'schede[C] finestra[D]' } 5000) (Format-Stack)
        # Sessione con solo il Pannello: niente da riaprire
        $from = Restart-DevTray { & $fresh; Write-Saved $XpxDevSession 'VTabsExplorer-session' @('*CP') }
        $w = Open-TestWindow $T
        Start-Sleep -Milliseconds 2500
        Check '  sessione con solo il Pannello: Esplora file si apre normalmente' (@(LogSince $from | Where-Object { $_ -match 'Esplora file riaperto' }).Count -eq 0 -and [XpxControlPanel]::Frames().Count -eq 0 -and [XpxKit]::IsWindow([IntPtr]$w)) (Session)
        Close-TestWindows
    }

    if (Run-Section '9') {
        '--- 9. tray avviata con Esplora file già aperto'
        $yesterday = (Get-Date).AddDays(-1)
        # Come dopo un riavvio del PC: sessione di ieri, l'utente ha già aperto Esplora file (cartella iniziale)
        Restart-DevTray { & $fresh; $script:w9 = Open-TestWindow $T; (Get-Item $XpxDevSession).LastWriteTime = $yesterday } | Out-Null
        $ok = Wait-Until { (Names $script:w9) -eq 'A,B,C' } 12000
        Start-Sleep -Milliseconds 1200
        Check 'sessione di prima del riavvio, finestra nella cartella iniziale: tornano le schede lì' ($ok -and (Format-Window $script:w9) -eq $base -and @(Get-TestWindows).Count -eq 1) "$(Format-Window $script:w9); finestre di prova $(@(Get-TestWindows).Count)"
        # Tray riavviata con le stesse schede aperte: niente doppioni, anche se il file è ancora quello di ieri
        Restart-DevTray { (Get-Item $XpxDevSession).LastWriteTime = $yesterday } | Out-Null
        Start-Sleep -Milliseconds 3500
        Check '  tray riavviata di nuovo con le stesse schede aperte: nessun doppione' ((Names $script:w9) -eq 'A,B,C' -and @(Get-TestWindows).Count -eq 1 -and (Format-Stack) -eq '') "[$(Names $script:w9)]; finestre di prova $(@(Get-TestWindows).Count); pila '$(Format-Stack)'"
        Close-TestWindows
        # Finestra su una cartella precisa: resta la scheda attiva, la sessione accanto
        Restart-DevTray { & $fresh; $script:w9 = Open-TestWindow (Join-Path $T 'D'); (Get-Item $XpxDevSession).LastWriteTime = $yesterday } | Out-Null
        $ok = Wait-Until { (Names $script:w9) -eq 'D,A,B,C' } 12000
        Start-Sleep -Milliseconds 1200
        Check '  finestra su una cartella precisa: resta attiva, le schede si aggiungono accanto' ($ok -and (Format-Window $script:w9) -eq '[*D,A,B,C]') (Format-Window $script:w9)
        Close-TestWindows
        # Sessione recente (tray chiusa a mano e riavviata con un'altra finestra aperta): non si riapre da sola, resta recuperabile
        Restart-DevTray { & $fresh; $script:w9 = Open-TestWindow (Join-Path $T 'D'); (Get-Item $XpxDevSession).LastWriteTime = Get-Date } | Out-Null
        Start-Sleep -Milliseconds 3500
        Check 'sessione recente: la finestra aperta resta com''è, le schede salvate vanno nella pila' ((Names $script:w9) -eq 'D' -and (Session) -eq '[*D]' -and (Format-Stack) -eq 'finestra[A,B,C]') "[$(Names $script:w9)]; sessione $(Session); pila $(Format-Stack)"
        # Opzione spenta: non si riapre niente, ma le schede restano recuperabili
        Close-TestWindows
        Restart-DevTray { & $fresh; Set-XpxOption 'Session' 'RestoreOnOpen' '0'; $script:w9 = Open-TestWindow (Join-Path $T 'D'); (Get-Item $XpxDevSession).LastWriteTime = $yesterday } | Out-Null
        Start-Sleep -Milliseconds 3500
        Check '  opzione "Riapri le cartelle" spenta: non si riapre niente, le schede salvate vanno nella pila' ((Names $script:w9) -eq 'D' -and (Format-Stack) -eq 'finestra[A,B,C]') "[$(Names $script:w9)]; pila $(Format-Stack)"
        Close-TestWindows
    }
}
catch {
    Check 'Esecuzione completa' $false ("{0} (riga {1})" -f $_.Exception.Message, $_.InvocationInfo.ScriptLineNumber)
}
finally {
    # Prima via il Pannello, poi la modalità prova: nessuna finestra della prova deve restare quando la tray torna normale
    Close-ControlPanel
    Set-Arm $false
    Close-TestWindowsAs $userPlacement
    Stop-Tray
    Remove-Item -LiteralPath $devControlPanel, $devMerge, $XpxDevFilter, $XpxDevSession, $devClosed -ErrorAction SilentlyContinue
    if ($settingsBefore) { [IO.File]::WriteAllBytes($settingsFile, $settingsBefore) }
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    Start-Tray
    Check 'Finestre dell''utente non toccate, nessuna del Pannello rimasta' ((Get-UserWindowCount) -eq $userWindows -and (Get-UserTabCount) -eq $userTabs -and [XpxControlPanel]::Frames().Count -eq 0) ("finestre {0}, schede {1}" -f (Get-UserWindowCount), (Get-UserTabCount))
}

$failed = @($results | Where-Object { -not $_.Ok }).Count
Write-Host ''
Write-Host ("Risultato: {0} controlli superati, {1} falliti." -f ($results.Count - $failed), $failed)
exit $failed
