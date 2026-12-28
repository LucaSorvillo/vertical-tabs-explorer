#pragma once
// Il Pannello di controllo non è Esplora file, anche se le sue finestre si presentano allo stesso modo: classe
// CabinetWClass, una scheda (ShellTabWindowClass) e una voce in IShellWindows con la sua cartella (::{26EE0668-...}).
// Windows le apre tutte in un explorer.exe a parte, avviato con "/factory,{5BD95610-9434-43C2-886C-57852CC8A120}" (nel
// registro quel CLSID si chiama CLSID_ControlPanelProcessExplorerHost), con la vecchia intestazione e senza la barra delle
// schede: il comando "nuova scheda" lì non fa niente. Una scheda di Esplora file mandata sul Pannello si chiude, e il
// Pannello si apre in quel processo; dal Pannello a una cartella normale resta la stessa finestra, ancora senza schede.
//
// Fino alla 1.6.0 contavano come finestre di Esplora file: aperto dopo un riavvio, il Pannello prendeva il posto della
// sessione salvata, e chiuso per ultimo restava l'unica cosa da riaprire. Ora la tray e la mod non le considerano affatto.

#include "Session.h"

#include <windows.h>

#include <string_view>
#include <vector>

namespace xpx
{
    // La finestra è del processo del Pannello di controllo. Vale dalla nascita della finestra, prima che la sua cartella si
    // possa leggere, e costa pochi microsecondi (l'esito resta in memoria per ogni processo). Da qualunque thread.
    bool IsControlPanelWindow(HWND window);

    // Finestra principale di Esplora file: classe CabinetWClass e non del Pannello di controllo.
    bool IsFileExplorerWindow(HWND window);

    // Cartella (nome di analisi) del Pannello di controllo: la pagina principale, tutti gli elementi, o uno di loro.
    bool IsControlPanelPath(std::wstring_view path);

    // Toglie da finestre salvate le schede del Pannello di controllo (le ricordavano le versioni fino alla 1.6.0); le
    // finestre rimaste senza schede spariscono. Restituisce quante schede ha tolto.
    size_t DropControlPanel(std::vector<Window>& windows);
}
