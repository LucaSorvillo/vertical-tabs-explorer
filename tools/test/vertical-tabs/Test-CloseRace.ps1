# Una finestra con più schede che diventa attiva mentre si sta chiudendo (nell'uso normale: se ne è appena chiusa un'altra che le stava
# davanti). Da solo Esplora file a quel punto cade, con la barra delle applicazioni e tutte le finestre; con la mod no (WindowLayout.cpp,
# t_closing). In un explorer.exe di prova (/separate): a ogni giro una finestra nuova con cinque schede, chiusa mentre la si porta avanti e
# indietro. Sposta il primo piano: meglio non usare il PC intanto.
# -NoMod: senza la mod, per vedere il difetto di Windows (cade quasi a ogni giro).
param([int]$Rounds = 5, [switch]$NoMod)
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'TestKit.ps1')
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
if (-not ('CloseRace' -as [type])) {
    Add-Type -TypeDefinition @'
using System; using System.Diagnostics; using System.Runtime.InteropServices; using System.Threading;
public static class CloseRace {
  [StructLayout(LayoutKind.Explicit, Size = 40)] struct INPUT { [FieldOffset(0)] public int type; } // tutto a zero: un evento del mouse che non fa niente (a 64 bit)
  [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] i, int size);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string c, IntPtr title);
  public static uint PidOf(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
  public static uint ShellPid() { return PidOf(FindWindow("Shell_TrayWnd", IntPtr.Zero)); }
  // Windows dà il primo piano solo a chi ha appena mandato un input
  static void Front(IntPtr h) { SendInput(1, new INPUT[1], 40); SetForegroundWindow(h); }
  // Chiude la finestra e intanto la attiva a ripetizione; torna quante volte è stata davvero in primo piano
  public static int Close(IntPtr window, IntPtr other, int ms) {
    int times = 0; var clock = Stopwatch.StartNew();
    Front(other); Thread.Sleep(80);
    PostMessage(window, 0x0112, new IntPtr(0xF060), IntPtr.Zero); // SC_CLOSE, come la X
    while (clock.ElapsedMilliseconds < ms && IsWindow(window)) {
      Front(window); Thread.Sleep(2); if (GetForegroundWindow() == window) times++;
      Front(other); Thread.Sleep(2);
    }
    return times;
  }
}
'@
}
$shellPid = [CloseRace]::ShellPid()
$userWindows = Get-UserWindowCount
$T = $XpxTestRoot
$fell = 0; $done = 0; $process = $null; $other = $null
try {
    Stop-Tray
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    'A', 'B', 'C', 'D', 'E' | ForEach-Object { New-Item -ItemType Directory -Force (Join-Path $T $_) | Out-Null }
    $other = New-Object Windows.Forms.Form -Property @{ Text = 'prova'; StartPosition = 'Manual'; Bounds = New-Object Drawing.Rectangle 60, 60, 260, 120 }
    $other.Show(); [Windows.Forms.Application]::DoEvents()
    for ($round = 1; $round -le $Rounds; $round++) {
        Start-Process explorer.exe -ArgumentList "/separate,`"$(Join-Path $T 'A')`""
        if (-not (Wait-Until { @(Get-TestWindows).Count -ge 1 } 10000)) { throw 'la finestra di prova non è comparsa' }
        $window = @(Get-TestWindows)[0]
        $id = [CloseRace]::PidOf([IntPtr]$window)
        if ($id -eq $shellPid) { throw 'la finestra di prova non è in un processo separato: mi fermo' }
        $process = Get-Process -Id $id
        [void]$process.Handle # (tenuto aperto: dopo la chiusura se ne legge il codice d'uscita)
        if (-not $NoMod) { & $XpxExe --inject-pid $id; Start-Sleep -Milliseconds 2500 }
        foreach ($name in 'B', 'C', 'D', 'E') { Add-TestTab $window (Join-Path $T $name); Start-Sleep -Milliseconds 300 }
        [Windows.Forms.Application]::DoEvents()
        $times = [CloseRace]::Close([IntPtr]$window, $other.Handle, 6000)
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 3000 # (il crash si vede quando Windows ha finito di annotarlo)
        $done++
        $crashed = $process.HasExited -and $process.ExitCode -ne 0
        if ($crashed) { $fell++ }
        "giro ${round}: attivata $times volte mentre si chiudeva, $(if ($crashed) { 'CADUTO (0x{0:X8})' -f $process.ExitCode } elseif (@(Get-TestWindows).Count) { $fell++; 'NON CHIUSA' } else { 'chiusa' })"
        if (-not $process.HasExited) { try { $process.Kill() } catch {} }
    }
}
finally {
    if ($other) { $other.Close() }
    if ($process -and -not $process.HasExited -and $process.Id -ne $shellPid) { try { $process.Kill() } catch {} }
    Start-Sleep -Milliseconds 500
    Close-TestWindows
    Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
    Start-UserTray
}
"risultato$(if ($NoMod) { ' senza la mod' }): $($done - $fell) su $Rounds; finestre dell'utente invariate: $((Get-UserWindowCount) -eq $userWindows)"
exit $(if ($fell -or $done -lt $Rounds) { 1 } else { 0 })
