<#
.SYNOPSIS
    "Finestre chiuse di recente" nel menu della tray: prova dal vivo.

.DESCRIPTION
    Modalità prova (dev-filter.txt su %TEMP%\xpx-test, session-dev.txt, closed-dev.txt): nell'elenco ci sono solo finestre di
    prova. Apre il menu vero della tray, ne legge le righe e ne sceglie una come farebbe la tastiera, con messaggi mandati al
    menu (nessun input reale). Se la tray non è in modalità prova non legge niente: l'elenco normale contiene i nomi delle
    cartelle dell'utente.
    Controlla che:
    1. senza finestre chiuse la voce sia grigia; chiuse tre finestre ci siano tre righe, la più recente in alto, con numero di
       schede, nomi (prima quello che era attivo) e ora;
    2. scegliendo quella di mezzo torni intera (schede, scheda attiva, posizione), anche con Ctrl+Maiusc+T spento e con
       "cartelle in una scheda" acceso, senza toccare le altre finestre; Ctrl+Maiusc+T continui con quelle rimaste;
    3. con Esplora file chiuso si apra solo la finestra scelta, senza ripristino della sessione; le altre restino nell'elenco;
       i colori delle schede tornino;
    4. le schede chiuse (al massimo 25) non mandino via le finestre (al massimo 15), e viceversa;
    5. la stessa finestra chiusa due volte faccia una riga sola, quella con la sola cartella iniziale nessuna; i nomi siano
       quelli di Esplora file, con la & e i nomi lunghi scritti bene, senza aspettare rete e unità che non ci sono;
    6. riavviando la tray restino le stesse righe con le stesse ore; i file scritti fino alla 1.6.1 (senza ora) si leggano; le
       date siano scritte bene (oggi, ieri, giorno e mese, anno);
    7. le finestre dell'ultima sessione che la pila non ha (es. PC spento prima di scriverle) siano nell'elenco, e ne escano
       quando la sessione torna;
    8. una finestra con le cartelle sparite non apra niente e lasci l'elenco;
    9. se l'elenco cambia mentre il menu è aperto si riapra la finestra della riga che si legge; una riga scelta due volte di
       fila non apra due finestre.
    Alla fine chiude le finestre di prova e rimette impostazioni e tray com'erano. Le finestre dell'utente non vengono toccate.
#>
param([string[]]$Only) # solo alcune sezioni, per numero (es. -Only 1,2)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\TestKit.ps1"

if (-not ('XpxTrayMenu' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
// Il menu della tray, dal suo processo: si apre come con il clic destro sull'icona e si legge e si usa con i messaggi dei menu.
public static class XpxTrayMenu {
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint flags, uint ms, out IntPtr result);
  [DllImport("user32.dll")] static extern int GetMenuItemCount(IntPtr menu);
  [DllImport("user32.dll")] static extern uint GetMenuState(IntPtr menu, uint item, uint flags);
  [DllImport("user32.dll")] static extern IntPtr GetSubMenu(IntPtr menu, int pos);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetMenuString(IntPtr menu, uint item, StringBuilder text, int size, uint flags);
  const uint ByPosition = 0x400, LeaveTestMode = 108;

  public class Row { public string Text; public string When; }
  public class Closed { public string Name; public bool Gray; public Row[] Rows; }

  static IntPtr Tray() { return FindWindowEx(IntPtr.Zero, IntPtr.Zero, "VTabsExplorer.Tray", null); }
  static List<IntPtr> Popups() {
    var list = new List<IntPtr>(); uint tray, pid;
    if (GetWindowThreadProcessId(Tray(), out tray) == 0) return list;
    for (IntPtr h = FindWindowEx(IntPtr.Zero, IntPtr.Zero, "#32768", null); h != IntPtr.Zero; h = FindWindowEx(IntPtr.Zero, h, "#32768", null)) {
      GetWindowThreadProcessId(h, out pid); if (pid == tray && IsWindowVisible(h)) list.Add(h); }
    return list;
  }
  static IntPtr Send(IntPtr h, uint m, int w) { IntPtr r; return SendMessageTimeout(h, m, new IntPtr(w), IntPtr.Zero, 2, 2000, out r) == IntPtr.Zero ? IntPtr.Zero : r; }
  static IntPtr MenuOf(IntPtr popup) { return Send(popup, 0x1E1, 0); } // MN_GETHMENU
  static IntPtr PopupOf(IntPtr menu) { foreach (var h in Popups()) if (MenuOf(h) == menu) return h; return IntPtr.Zero; }
  static bool Wait(Func<bool> done) { for (int i = 0; i < 100; i++) { if (done()) return true; Thread.Sleep(30); } return done(); }
  static string TextOf(IntPtr menu, int pos) { var s = new StringBuilder(512); GetMenuString(menu, (uint)pos, s, s.Capacity, ByPosition); return s.ToString(); }
  static IntPtr main, sub; static int subPos;

  // Apre il menu e legge l'elenco; il menu resta aperto.
  public static Closed Open(int x, int y) {
    if (!Close()) throw new Exception("un menu della tray è già aperto e non si chiude");
    PostMessage(Tray(), 0x8001, new IntPtr((y << 16) | (x & 0xFFFF)), new IntPtr(0x7B)); // WM_TRAY con WM_CONTEXTMENU
    if (!Wait(() => Popups().Count == 1)) throw new Exception("il menu della tray non si è aperto");
    main = MenuOf(Popups()[0]);
    if (GetMenuState(main, LeaveTestMode, 0) == 0xFFFFFFFF) { Close(); throw new Exception("la tray non è in modalità prova: l'elenco non si legge"); }
    sub = IntPtr.Zero;
    for (int i = 0; i < GetMenuItemCount(main) && sub == IntPtr.Zero; i++) { sub = GetSubMenu(main, i); subPos = i; }
    if (sub == IntPtr.Zero) { Close(); throw new Exception("nel menu non c'è l'elenco delle finestre chiuse"); }
    var rows = new List<Row>();
    for (int i = 0; i < GetMenuItemCount(sub); i++) { var parts = TextOf(sub, i).Split('\t'); rows.Add(new Row { Text = parts[0], When = parts.Length > 1 ? parts[1] : "" }); }
    return new Closed { Name = TextOf(main, subPos), Gray = (GetMenuState(main, (uint)subPos, ByPosition) & 1) != 0, Rows = rows.ToArray() };
  }
  // Apre il sottomenu e sceglie una riga: evidenziata, poi Invio.
  public static void Choose(int row) {
    IntPtr popup = PopupOf(main); if (popup == IntPtr.Zero) throw new Exception("il menu della tray non è aperto");
    Send(popup, 0x1E5, subPos); // MN_SELECTITEM
    PostMessage(popup, 0x100, new IntPtr(0x27), IntPtr.Zero); // freccia destra
    if (!Wait(() => PopupOf(sub) != IntPtr.Zero)) { Close(); throw new Exception("il sottomenu non si è aperto"); }
    IntPtr list = PopupOf(sub);
    Send(list, 0x1E5, row);
    if ((GetMenuState(sub, (uint)row, ByPosition) & 0x80) == 0) { Close(); throw new Exception("riga " + row + " non evidenziata"); }
    PostMessage(list, 0x100, new IntPtr(0x0D), IntPtr.Zero); // Invio
    if (!Wait(() => Popups().Count == 0)) { Close(); throw new Exception("il menu è rimasto aperto dopo la scelta"); }
  }
  public static bool Close() {
    if (Popups().Count == 0) return true;
    PostMessage(Tray(), 0x1F, IntPtr.Zero, IntPtr.Zero); // WM_CANCELMODE
    return Wait(() => Popups().Count == 0);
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
$devMerge = Join-Path $XpxData 'dev-merge.txt'
$thisPc = '::{20D04FE0-3AEA-1069-A2D8-08002B30309D}'

# Il menu si apre dove sta l'icona, in basso a destra
function Open-List { [XpxTrayMenu]::Open((Get-ScreenWidth) - 400, [XpxKit]::GetSystemMetrics(1) - 60) }
function Get-List { $list = Open-List; if (-not [XpxTrayMenu]::Close()) { throw 'il menu della tray non si è chiuso' }; $list }
function Select-Row([int]$Row) { Open-List | Out-Null; [XpxTrayMenu]::Choose($Row) }
# Le righe attese: "B, A" con 2 schede
function Row([int]$Tabs, [string]$Names) { "$Tabs $(if ($Tabs -eq 1) { Ui 'tab' 'scheda' } else { Ui 'tabs' 'schede' }): $Names" }
function Rows($List) { (@($List.Rows) | ForEach-Object { $_.Text }) -join ' | ' }
function Expect([string[]]$Rows) { $Rows -join ' | ' }
# Ora scritta nella riga ("oggi 14:42") per un momento preciso
function When-Text([datetime]$Time) {
    $days = ([datetime]::Today - $Time.Date).Days
    $day = if ($days -eq 0) { Ui 'today' 'oggi' } elseif ($days -eq 1) { Ui 'yesterday' 'ieri' }
    else { $Time.ToString($(if ($Time.Year -eq [datetime]::Today.Year) { 'd MMM' } else { 'd MMM yyyy' }), [Globalization.CultureInfo]::GetCultureInfo((Ui 'en-US' 'it-IT'))) }
    "$day $($Time.ToString('t'))"
}
function To-Unix([datetime]$Time) { ([DateTimeOffset]$Time).ToUnixTimeSeconds() }
# Finestra di prova con queste cartelle; attiva quella con l'asterisco
function New-TestWindow([string]$Folders) {
    $names = $Folders -split ','
    $paths = @($names | ForEach-Object { Join-Path $T $_.TrimStart('*') })
    $hwnd = Open-TestWindow $paths[0]
    foreach ($path in $paths | Select-Object -Skip 1) { Add-TestTab $hwnd $path }
    $active = @($names | Where-Object { $_.StartsWith('*') })[0]
    if ($active -and $names.Count -gt 1) {
        Select-TabByName $hwnd $active.TrimStart('*')
        Wait-Until { (Get-ActiveTabName $hwnd) -eq $active.TrimStart('*') } 3000 | Out-Null
    }
    $expected = if ($active) { "[$Folders]" } else { "[*$Folders]" } # (una cartella sola: attiva)
    if (-not (Wait-Until { (Format-DevSession).Contains($expected) } 6000)) { throw "sessione: $(Format-DevSession), attesa $expected" }
    $hwnd
}
# Chiude la finestra e aspetta che la tray l'abbia ricordata
function Close-Remembered([int64]$Hwnd) {
    $from = Get-XpxLogCount
    Close-Window $Hwnd
    if (-not (Wait-Until { (Get-XpxLogSince $from) -match 'ricordata una finestra' } 6000)) { throw 'la tray non ha ricordato la finestra chiusa' }
    Start-Sleep -Milliseconds 300
}
function Kinds-Saved { "schede $(@(Get-Content $XpxDevClosed -Encoding UTF8 | Where-Object { $_ -like 'window tabs*' }).Count), finestre $(@(Get-Content $XpxDevClosed -Encoding UTF8 | Where-Object { $_ -eq 'window whole' }).Count)" }

$T = $XpxTestRoot
$folders = @('A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'R&D', 'Nome di cartella decisamente troppo lungo', 'Altro nome di cartella piuttosto lungo', 'Nome sul disco') +
    @(1..16 | ForEach-Object { 'W{0:00}' -f $_ })
$settingsFile = Join-Path $XpxData 'settings.ini'
$userClosed = Join-Path $XpxData 'closed.txt'
if (Test-Path $XpxDevFilter) { throw 'C''è già un dev-filter.txt: un''altra prova è in corso.' }
$settingsBefore = if (Test-Path $settingsFile) { [IO.File]::ReadAllBytes($settingsFile) } else { $null }
$userClosedBefore = if (Test-Path $userClosed) { (Get-FileHash $userClosed).Hash }
$userWindows = Get-UserWindowCount
$userTabs = Get-UserTabCount
$userPlacement = Get-UserPlacement
if (-not $userPlacement) { $userPlacement = New-Placement 1 200 150 1200 800 }

try {
    Use-BuildTray
    Close-TestWindows
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    $folders | ForEach-Object { New-Item -ItemType Directory -Force (Join-Path $T $_) | Out-Null }
    # Una cartella che Esplora file mostra con un nome diverso da quello sul disco (come "Documenti" per Documents)
    $named = Join-Path $T 'Nome sul disco'
    [IO.File]::WriteAllText((Join-Path $named 'desktop.ini'), "[.ShellClassInfo]`r`nLocalizedResourceName=Nome mostrato`r`n", [Text.Encoding]::Unicode)
    (Get-Item -LiteralPath (Join-Path $named 'desktop.ini')).Attributes = 'Hidden, System'
    (Get-Item -LiteralPath $named).Attributes = 'ReadOnly, Directory'
    [IO.File]::WriteAllText($XpxDevFilter, $T, (New-Object Text.UTF8Encoding $false))
    # Partenza di ogni sezione: niente di salvato (le finestre di prova della sezione prima sono già chiuse)
    $fresh = {
        Remove-Item -LiteralPath $XpxDevSession, $XpxDevClosed, $XpxDevArm, $devMerge -ErrorAction SilentlyContinue
        Set-XpxOption 'Session' 'RestoreOnOpen' '1'
        Set-XpxOption 'ReopenTab' 'Enabled' '1'
        Set-XpxOption 'Tabs' 'OpenInTabs' '0'
        Set-XpxOption 'Debug' 'VerboseLog' '1'
    }

    if (Run-Section '1') {
        '--- 1. le righe dell''elenco'
        Restart-DevTray $fresh | Out-Null
        $list = Get-List
        Check 'niente di chiuso: la voce c''è, grigia e vuota' ($list.Name -eq (Ui 'Recently closed windows' 'Finestre chiuse di recente') -and $list.Gray -and $list.Rows.Count -eq 0) "$($list.Name); grigia $($list.Gray); righe $($list.Rows.Count)"
        $keep = New-TestWindow 'F'
        $closedAt = @()
        foreach ($w in 'A,*B', 'C,*D,E', 'G') { Close-Remembered (New-TestWindow $w); $closedAt += Get-Date }
        $list = Get-List
        Check 'tre finestre chiuse: tre righe, la più recente in alto' ((Rows $list) -eq (Expect (Row 1 'G'), (Row 3 'D, C, E'), (Row 2 'B, A')) -and -not $list.Gray) (Rows $list)
        [array]::Reverse($closedAt)
        $right = 0
        for ($i = 0; $i -lt 3; $i++) { if ($list.Rows[$i].When -in (When-Text $closedAt[$i]), (When-Text $closedAt[$i].AddSeconds(-20))) { $right++ } }
        Check '  ognuna con l''ora in cui è stata chiusa' ($right -eq 3) (($list.Rows | ForEach-Object { $_.When }) -join ' | ')
        Check '  la finestra rimasta aperta non c''è' ([XpxKit]::IsWindow([IntPtr]$keep) -and (Rows $list) -notmatch ' F')
        Close-TestWindows
    }

    if (Run-Section '2') {
        '--- 2. scelta con altre finestre aperte'
        Restart-DevTray $fresh | Out-Null
        $keep = New-TestWindow 'F'
        $middle = 0
        foreach ($w in 'A,*B', 'C,*D,E', 'G') {
            $h = New-TestWindow $w
            if ($w -like 'C*') { Move-TestWindow $h 160 140 1100 640; $place = Rect $h; Start-Sleep -Milliseconds 900 }
            Close-Remembered $h
        }
        # Ctrl+Maiusc+T spento, "cartelle in una scheda" acceso: la finestra scelta torna lo stesso, e resta una finestra
        Set-XpxOption 'ReopenTab' 'Enabled' '0'
        Set-XpxOption 'Tabs' 'OpenInTabs' '1'
        [IO.File]::WriteAllText($devMerge, 'external')
        Start-Sleep -Milliseconds 900
        $r = Watch-Appearance { Select-Row 1 } { @(Get-TestWindows).Count -eq 2 } 20000
        $w = @(Get-TestWindows | Where-Object { $_ -ne $keep }) | Select-Object -First 1
        $back = $w -and (Wait-Until { (Format-Window $w) -eq '[C,*D,E]' } 8000)
        Check 'quella di mezzo torna con le sue schede, la scheda attiva e la posizione' ($r.Done -and $back -and (Rect $w) -eq $place) $(if ($w) { "$(Format-Window $w) $(Rect $w), attesa $place" } else { 'nessuna finestra' })
        Check '  compare già completa' (Test-AppearedComplete $r.Appearance) (Format-Appearance $r.Appearance)
        Check '  l''altra finestra aperta è rimasta com''era' ((Format-Window $keep) -eq '[*F]') (Format-Window $keep)
        Remove-Item -LiteralPath $devMerge -ErrorAction SilentlyContinue
        Set-XpxOption 'Tabs' 'OpenInTabs' '0'
        Set-XpxOption 'ReopenTab' 'Enabled' '1'
        Start-Sleep -Milliseconds 900
        $list = Get-List
        Check '  esce dall''elenco, le altre restano' ((Rows $list) -eq (Expect (Row 1 'G'), (Row 2 'B, A'))) (Rows $list)
        Invoke-ReopenTab
        $ok = Wait-Until { (Format-DevSession) -match '\[\*G\]' } 12000
        $list = Get-List
        Check 'Ctrl+Maiusc+T continua con l''ultima rimasta' ($ok -and (Rows $list) -eq (Row 2 'B, A')) "$(Format-DevSession); $(Rows $list)"
        Invoke-ReopenTab
        $ok = Wait-Until { (Format-DevSession) -match '\[A,\*B\]' } 12000
        $list = Get-List
        Check '  e poi con la prima: elenco vuoto, voce di nuovo grigia' ($ok -and $list.Gray -and $list.Rows.Count -eq 0) "$(Format-DevSession); righe $($list.Rows.Count)"
        Close-TestWindows
    }

    if (Run-Section '3') {
        '--- 3. scelta con Esplora file chiuso'
        Restart-DevTray $fresh | Out-Null
        foreach ($w in 'A,*B', 'C,*D,E', 'G,*H') { Close-Remembered (New-TestWindow $w); Set-XpxOption 'Session' 'RestoreOnOpen' '0'; Start-Sleep -Milliseconds 700 }
        Set-XpxOption 'Session' 'RestoreOnOpen' '1'
        Start-Sleep -Milliseconds 900
        Check 'sessione salvata: l''ultima finestra chiusa' ((Format-DevSession) -eq '[G,*H]' -and @(Get-TestWindows).Count -eq 0) (Format-DevSession)
        $from = Get-XpxLogCount
        $r = Watch-Appearance { Select-Row 2 } { @(Get-TestWindows).Count -ge 1 } 20000
        Start-Sleep -Milliseconds 2500
        $open = @(Get-TestWindows)
        Check 'scelta la più vecchia: si apre solo lei' ($open.Count -eq 1 -and (Format-Window $open[0]) -eq '[A,*B]') "finestre $($open.Count)$(if ($open.Count) { ': ' + (Format-Window $open[0]) })"
        Check '  già completa, senza ripristino della sessione' ((Test-AppearedComplete $r.Appearance) -and -not ((Get-XpxLogSince $from) -match 'Ripristino completato|Esplora file riaperto')) (Format-Appearance $r.Appearance)
        Check '  la sessione è quella finestra' ((Format-DevSession) -eq '[A,*B]') (Format-DevSession)
        $list = Get-List
        Check '  le altre due restano nell''elenco' ((Rows $list) -eq (Expect (Row 2 'H, G'), (Row 3 'D, C, E'))) (Rows $list)
        Close-TestWindows
        # Colori delle schede (scritti nella pila; Write-SavedWindows non li sa mettere)
        Restart-DevTray {
            & $fresh
            Write-SavedWindows $XpxDevClosed @('A,*B,C') @('whole')
            [IO.File]::WriteAllText($XpxDevClosed, [IO.File]::ReadAllText($XpxDevClosed).Replace("$T\A`n", "$T\A`ncolor green`n").Replace("$T\C`n", "$T\C`ncolor pink`n"))
        } | Out-Null
        Select-Row 0
        $colors = { $name = ''; (@(Read-DevSessionLines) | ForEach-Object { if ($_ -like 'tab *') { $name = Short $_.Substring(4) } elseif ($_ -like 'color *') { "$name $($_.Substring(6))" } }) -join ', ' }
        Check '  i colori delle schede tornano' ((Wait-Until { (& $colors) -eq 'A green, C pink' } 15000) -and (Format-DevSession) -eq '[A,*B,C]') "$(Format-DevSession) $(& $colors)"
        Close-TestWindows
    }

    if (Run-Section '4') {
        '--- 4. quante se ne ricordano'
        $names = @(1..15 | ForEach-Object { 'W{0:00}' -f $_ })
        Restart-DevTray {
            & $fresh
            Set-XpxOption 'Session' 'RestoreOnOpen' '0'
            # Prima (più vecchie) 15 finestre, poi 25 schede
            Write-SavedWindows $XpxDevClosed ($names + @(1..25 | ForEach-Object { 'C' })) (@($names | ForEach-Object { 'whole' }) + @(1..25 | ForEach-Object { 'tabs at 0' }))
        } | Out-Null
        [array]::Reverse($names)
        $all = Expect ($names | ForEach-Object { Row 1 $_ })
        $list = Get-List
        Check '15 finestre più vecchie di 25 schede: ci sono tutte' ((Rows $list) -eq $all) "righe $($list.Rows.Count)"
        $w = New-TestWindow 'A,B,*D'
        Close-TestTab $w 'B'
        Close-TestTab $w 'D'
        $list = Get-List
        Check '  altre due schede chiuse: escono le schede più vecchie, non le finestre' ((Rows $list) -eq $all -and (Wait-Until { (Kinds-Saved) -eq 'schede 25, finestre 15' } 4000)) "righe $($list.Rows.Count); $(Kinds-Saved)"
        Close-Remembered $w
        $list = Get-List
        Check '  sedicesima finestra: esce la più vecchia' ((Rows $list) -eq (Expect (@(Row 1 'A') + @($names | Select-Object -First 14 | ForEach-Object { Row 1 $_ }))) -and (Wait-Until { (Kinds-Saved) -eq 'schede 25, finestre 15' } 4000)) "righe $($list.Rows.Count), ultima $($list.Rows[-1].Text); $(Kinds-Saved)"
    }

    if (Run-Section '5') {
        '--- 5. righe uguali, cartella iniziale, nomi'
        Restart-DevTray { & $fresh; Set-XpxOption 'Session' 'RestoreOnOpen' '0' } | Out-Null
        foreach ($w in 'A,*B', 'C', 'A,*B') { Close-Remembered (New-TestWindow $w) }
        $list = Get-List
        Check 'stessa finestra chiusa due volte: una riga sola, in alto' ((Rows $list) -eq (Expect (Row 2 'B, A'), (Row 1 'C'))) (Rows $list)
        $w = Open-TestWindow $T
        Start-Sleep -Milliseconds 1200
        Close-Remembered $w
        Check 'finestra con la sola cartella iniziale: nessuna riga' ((Rows (Get-List)) -eq (Rows $list)) (Rows (Get-List))
        $started = [Diagnostics.Stopwatch]::new()
        $from = Restart-DevTray {
            & $fresh
            Write-SavedWindows $XpxDevClosed @('Nome sul disco', "\\xpx-nessun-server\dati\Foto,*Q:\,Q:\Viaggi\Mare", 'Sparita', "*A,$thisPc", '.,*A',
                'Nome di cartella decisamente troppo lungo,Altro nome di cartella piuttosto lungo', 'A,*B,C,D,E,F,G,H', 'A,*R&D', '*C,D', 'A,*R&D') @(1..10 | ForEach-Object { 'whole' })
        }
        $list = Get-List
        $texts = @($list.Rows | ForEach-Object { $_.Text })
        Check 'voci uguali in un file di prima: una riga sola' ($texts.Count -eq 9 -and $texts[1] -eq (Row 2 'C, D')) "righe $($texts.Count)"
        Check 'nome con la &: raddoppiata, così nel menu si legge' ($texts[0] -eq (Row 2 'R&&D, A')) $texts[0]
        Check 'otto schede: i primi sei nomi e i puntini' ($texts[2] -eq (Row 8 "B, A, C, D, E, F$([char]0x2026)")) $texts[2]
        Check 'nomi lunghi accorciati' ($texts[3] -eq (Row 2 "Nome di cartella decisamente tr$([char]0x2026)")) $texts[3]
        Check 'la cartella iniziale non si nomina' ($texts[4] -eq (Row 2 "A$([char]0x2026)")) $texts[4]
        Check 'cartella virtuale con il suo nome' ($texts[5] -eq (Row 2 "A, $(Ui 'This PC' 'Questo PC')")) $texts[5]
        Check 'cartella che non c''è più: il nome che aveva' ($texts[6] -eq (Row 1 'Sparita')) $texts[6]
        Check 'rete e unità che non ci sono: l''ultima parte del percorso' ($texts[7] -eq (Row 3 'Q:, Foto, Mare')) $texts[7]
        Check 'il nome che mostra Esplora file, non quello sul disco' ($texts[8] -eq (Row 1 'Nome mostrato')) $texts[8]
        $times = @(Get-XpxLogSince $from | Where-Object { $_ -match 'Modalità prova|avviat' } | ForEach-Object { if ($_ -match '\d\d:\d\d:\d\d\.\d+') { [timespan]$Matches[0] } })
        if ($times.Count -ge 2) { Check '  senza aspettare la rete' (($times[-1] - $times[0]).TotalMilliseconds -lt 1500) ('elenco pronto in {0:N0} ms' -f ($times[-1] - $times[0]).TotalMilliseconds) }
    }

    if (Run-Section '6') {
        '--- 6. tray riavviata, file di prima, date'
        Restart-DevTray { & $fresh; Set-XpxOption 'Session' 'RestoreOnOpen' '0' } | Out-Null
        foreach ($w in 'A,*B', 'C') { Close-Remembered (New-TestWindow $w) }
        $before = Get-List
        $format = { param($List) (@($List.Rows) | ForEach-Object { "$($_.Text) [$($_.When)]" }) -join ' | ' }
        Restart-DevTray | Out-Null
        $after = Get-List
        Check 'tray riavviata: stesse righe, stesse ore' ((& $format $after) -eq (& $format $before) -and @($after.Rows | Where-Object { -not $_.When }).Count -eq 0 -and $after.Rows.Count -eq 2) (& $format $after)
        Restart-DevTray { & $fresh; Write-SavedWindows $XpxDevClosed @('A', 'C', '*D,E') @('whole', 'tabs at 1', 'whole') } | Out-Null
        $list = Get-List
        Check 'file della 1.6.1: righe senza ora' ((& $format $list) -eq "$(Row 2 'D, E') [] | $(Row 1 'A') []") (& $format $list)
        $times = @([datetime]::Today.AddYears(-1).AddHours(9.5), [datetime]::Today.AddDays(-2).AddHours(10.25), [datetime]::Today.AddMinutes(-1), [datetime]::Today)
        Restart-DevTray { & $fresh; Write-SavedWindows $XpxDevClosed @('A', 'B', 'C', 'D') @('whole', 'whole', 'whole', 'whole') @($times | ForEach-Object { To-Unix $_ }) } | Out-Null
        $list = Get-List
        [array]::Reverse($times)
        Check 'oggi, ieri, giorno e mese, anno' ((($list.Rows | ForEach-Object { $_.When }) -join ' | ') -eq (($times | ForEach-Object { When-Text $_ }) -join ' | ')) (($list.Rows | ForEach-Object { $_.When }) -join ' | ')
    }

    if (Run-Section '7') {
        '--- 7. ultima sessione che la pila non ha (es. dopo un riavvio del PC)'
        $saved = { & $fresh; Write-SavedWindows $XpxDevSession @('A,*B', 'C'); Write-SavedWindows $XpxDevClosed @('D', 'C') @('whole', 'whole') @((To-Unix (Get-Date).AddHours(-1)), 0) }
        Restart-DevTray $saved | Out-Null
        $list = Get-List
        Check 'le sue finestre sono nell''elenco, senza doppioni' ((Rows $list) -eq (Expect (Row 2 'B, A'), (Row 1 'C'), (Row 1 'D'))) (Rows $list)
        Check '  la sessione salvata resta com''era' ((Format-DevSession) -eq '[A,*B] [*C]') (Format-DevSession)
        $w = Open-TestWindow $T
        $ok = Wait-Until { @(Get-TestWindows).Count -eq 2 } 15000
        Start-Sleep -Milliseconds 1500
        $list = Get-List
        Check 'Esplora file riaperto: la sessione torna e le sue finestre escono dall''elenco' ($ok -and (Rows $list) -eq (Row 1 'D')) "finestre $(@(Get-TestWindows).Count); $(Rows $list)"
        Close-TestWindows
        Restart-DevTray $saved | Out-Null
        Select-Row 1
        $ok = Wait-Until { @(Get-TestWindows).Count -eq 1 } 15000
        Start-Sleep -Milliseconds 2500
        $list = Get-List
        $open = @(Get-TestWindows)
        Check 'scelta una delle due: torna solo quella, l''altra resta nell''elenco' ($ok -and $open.Count -eq 1 -and (Format-Window $open[0]) -eq '[*C]' -and (Rows $list) -eq (Expect (Row 2 'B, A'), (Row 1 'D'))) "finestre $($open.Count); $(Rows $list)"
        Close-TestWindows
    }

    if (Run-Section '8') {
        '--- 8. cartelle che non ci sono più'
        Restart-DevTray { & $fresh; Write-SavedWindows $XpxDevClosed @('A', 'Sparita,*Sparita2', 'Sparita3,*B') @('whole', 'whole', 'whole') } | Out-Null
        $from = Get-XpxLogCount
        Select-Row 1
        $ok = Wait-Until { (Get-XpxLogSince $from) -match 'non esistono più' } 8000
        Start-Sleep -Milliseconds 1200
        $list = Get-List
        Check 'nessuna delle sue cartelle esiste: non si apre niente, la riga se ne va' ($ok -and @(Get-TestWindows).Count -eq 0 -and (Rows $list) -eq (Expect (Row 2 'B, Sparita3'), (Row 1 'A'))) "finestre $(@(Get-TestWindows).Count); $(Rows $list)"
        Select-Row 0
        $ok = Wait-Until { @(Get-TestWindows).Count -eq 1 } 15000
        Start-Sleep -Milliseconds 1200
        $open = @(Get-TestWindows)
        Check 'ne manca una: si riaprono le altre' ($ok -and $open.Count -eq 1 -and (Format-Window $open[0]) -eq '[*B]') $(if ($open.Count) { Format-Window $open[0] } else { 'nessuna finestra' })
        Close-TestWindows
    }

    if (Run-Section '9') {
        '--- 9. l''elenco cambia mentre il menu è aperto'
        Restart-DevTray { & $fresh; Set-XpxOption 'Session' 'RestoreOnOpen' '0'; Write-SavedWindows $XpxDevClosed @('A', 'B', 'C') @('whole', 'whole', 'whole') } | Out-Null
        $w = New-TestWindow 'D,E,*F'
        $list = Open-List
        Close-Remembered $w
        [XpxTrayMenu]::Choose(1) # nel menu aperto la seconda riga è B; adesso la seconda finestra chiusa sarebbe C
        $ok = Wait-Until { @(Get-TestWindows).Count -eq 1 } 15000
        Start-Sleep -Milliseconds 1200
        $open = @(Get-TestWindows)
        Check 'si riapre la finestra della riga letta, non quella che ne ha preso il posto' ($ok -and (Rows $list) -eq (Expect (Row 1 'C'), (Row 1 'B'), (Row 1 'A')) -and $open.Count -eq 1 -and (Format-Window $open[0]) -eq '[*B]') $(if ($open.Count) { Format-Window $open[0] } else { 'nessuna finestra' })
        # Scelta due volte di fila, prima che la finestra compaia (il menu mostra ancora la riga)
        $from = Get-XpxLogCount
        Select-Row 0
        [XpxKit]::PostMessage([XpxKit]::FindWindowEx([IntPtr]::Zero, [IntPtr]::Zero, 'VTabsExplorer.Tray', [IntPtr]::Zero), 0x0111, [IntPtr]1000, [IntPtr]::Zero) | Out-Null
        $ok = Wait-Until { (Get-XpxLogSince $from) -match 'non è più nell''elenco' } 15000
        Start-Sleep -Milliseconds 1500
        $list = Get-List
        Check 'scelta due volte di fila: si apre una volta sola' ($ok -and @(Get-TestWindows).Count -eq 2 -and (Format-DevSession) -match '\[D,E,\*F\]' -and (Rows $list) -eq (Expect (Row 1 'C'), (Row 1 'A'))) "$(Format-DevSession); $(Rows $list)"
        Close-TestWindows
    }
}
catch {
    Check 'Esecuzione completa' $false ("{0} (riga {1})" -f $_.Exception.Message, $_.InvocationInfo.ScriptLineNumber)
}
finally {
    [XpxTrayMenu]::Close() | Out-Null
    Remove-Item -LiteralPath $XpxDevArm, $devMerge -ErrorAction SilentlyContinue
    Close-TestWindowsAs $userPlacement
    Stop-Tray
    Remove-Item -LiteralPath $XpxDevFilter, $XpxDevSession, $XpxDevClosed -ErrorAction SilentlyContinue
    if ($settingsBefore) { [IO.File]::WriteAllBytes($settingsFile, $settingsBefore) }
    Get-ChildItem -LiteralPath $T -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Attributes = 'Directory' }
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    # (la pila dell'utente si confronta prima di riavviare la tray in modalità normale, che può aggiornarla)
    $untouched = $userClosedBefore -eq $(if (Test-Path $userClosed) { (Get-FileHash $userClosed).Hash })
    Start-UserTray
    Check 'Finestre e file dell''utente non toccati' ((Get-UserWindowCount) -eq $userWindows -and (Get-UserTabCount) -eq $userTabs -and $untouched) ("finestre {0}, schede {1}, closed.txt {2}" -f (Get-UserWindowCount), (Get-UserTabCount), $(if ($untouched) { 'uguale' } else { 'cambiato' }))
}

$failed = @($results | Where-Object { -not $_.Ok }).Count
Write-Host ''
Write-Host ("Risultato: {0} controlli superati, {1} falliti." -f ($results.Count - $failed), $failed)
exit $failed
