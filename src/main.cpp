// VTabsExplorer.exe - icona nella tray che ricorda le finestre e le schede di Esplora file e le riapre
// quando Esplora file viene riaperto (anche dopo un riavvio del PC).
//
// Nessuna modifica a Esplora file: tutto passa dalle API della shell (IShellWindows), da UI Automation,
// da un controllo locale delle sue finestre (classe e titolo) e dai suoi eventi di creazione e comparsa
// delle finestre (per velarle mentre si ripristinano), tutto dall'esterno.
//
// Riga di comando:
//   VTabsExplorer.exe                avvia la tray (istanza singola)
//   VTabsExplorer.exe --restore-now  chiede alla tray di riaprire subito l'ultima sessione
//   VTabsExplorer.exe --reopen-tab   riapre l'ultima scheda chiusa (come Ctrl+Maiusc+T)
//   VTabsExplorer.exe --exit         chiude la tray in esecuzione (come "Esci": la mod si spegne nelle finestre aperte)
//   VTabsExplorer.exe --exit --keep-mods  (compilazione, prove) chiude la tray lasciando la mod accesa
//   VTabsExplorer.exe --updated, --update-failed  (installer) avvia la tray e dice com'è andato l'aggiornamento
//   VTabsExplorer.exe --inject-pid N (sviluppo) inietta la mod delle schede verticali nell'explorer.exe N,
//                                 mai in quello della barra delle applicazioni
//
// Schede verticali: l'unica parte che lavora DENTRO Esplora file (VTabsExplorerMod.dll, vedi ModManager.h),
// solo se attivata dal menu.

#include "Common.h"
#include "ControlPanel.h"
#include "Injector.h"
#include "ModManager.h"
#include "ModShared.h"
#include "Settings.h"
#include "TrayIcon.h"
#include "Updater.h"
#include "Worker.h"

#include <shellapi.h>
#include <windowsx.h>

#include <cstdlib>
#include <exception>
#include <mutex>
#include <string>
#include <vector>

namespace
{
    constexpr wchar_t kWindowClass[] = L"VTabsExplorer.Tray";
    constexpr wchar_t kMutexName[] = L"Local\\VTabsExplorer.Tray";
    constexpr wchar_t kRunKey[] = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
    constexpr UINT WM_TRAY = WM_APP + 1;
    constexpr UINT WM_NOTIFY_USER = WM_APP + 2; // fumetto della tray (testo in g_pendingNotice)
    constexpr wchar_t kTrayGlyph = L'\xE81C'; // "History": solo se l'icona a contorno non si disegna

    enum MenuId : UINT
    {
        IdRestoreOnOpen = 100,
        IdRestoreNow,
        IdBackToTop,
        IdReopenTab,
        IdVerticalTabs,
        IdReopenNow,
        IdAutostart,
        IdOpenData,
        IdLeaveDevMode,
        IdExit,
        IdNavBar, // in fondo: i numeri di quelle prima li usano i test (101 "Riapri ora", 104 schede verticali)
        IdOpenInTabs,
        IdExitKeepMods, // --exit --keep-mods (non nel menu)
        IdNavBarHoverOpen,
        IdUpdateNow,
        IdCheckUpdates,
    };
    constexpr UINT kClosedWindowFirst = 1000; // righe di "Finestre chiuse di recente": questo più la posizione nell'elenco
    // Le finestre dell'ultimo menu mostrato (thread della tray): il clic su una riga vale per quella che si è letta.
    std::vector<xpx::Worker::ClosedWindow> g_closedMenu;

    xpx::Worker g_worker;
    xpx::ModManager g_mods;
    vtupdate::Updater g_updater;
    UINT g_taskbarCreatedMsg = 0;
    HICON g_icon = nullptr;
    HWND g_trayWindow = nullptr;
    std::mutex g_noticeLock;
    std::wstring g_pendingNotice;
    bool g_modsOffOnExit = false; // "Esci" (non --keep-mods, non la fine della sessione)

    bool IsDevModeActive()
    {
        return GetFileAttributesW(xpx::DevFilterPath().c_str()) != INVALID_FILE_ATTRIBUTES;
    }

    // Finestra di Esplora file in primo piano, per --reopen-tab (con la scorciatoia la sa già il gancio).
    HWND ForegroundExplorerWindow()
    {
        const HWND foreground = GetForegroundWindow();
        return xpx::IsFileExplorerWindow(foreground) ? foreground : nullptr;
    }

    bool IsAutostartEnabled()
    {
        wchar_t value[MAX_PATH * 2]{};
        DWORD size = sizeof(value);
        return RegGetValueW(HKEY_CURRENT_USER, kRunKey, xpx::kAppName, RRF_RT_REG_SZ, nullptr, value, &size) == ERROR_SUCCESS;
    }

    void SetAutostart(bool enable)
    {
        HKEY key = nullptr;
        if (RegOpenKeyExW(HKEY_CURRENT_USER, kRunKey, 0, KEY_SET_VALUE, &key) != ERROR_SUCCESS)
        {
            return;
        }
        if (enable)
        {
            wchar_t exe[MAX_PATH * 2]{};
            GetModuleFileNameW(nullptr, exe, ARRAYSIZE(exe));
            const std::wstring command = L"\"" + std::wstring{ exe } + L"\"";
            RegSetValueExW(key, xpx::kAppName, 0, REG_SZ, reinterpret_cast<const BYTE*>(command.c_str()),
                           static_cast<DWORD>((command.size() + 1) * sizeof(wchar_t)));
        }
        else
        {
            RegDeleteValueW(key, xpx::kAppName);
        }
        RegCloseKey(key);
    }

    void UpdateTrayIcon(HWND hwnd, DWORD message)
    {
        const UINT dpi = GetDpiForWindow(hwnd);
        const int size = GetSystemMetricsForDpi(SM_CXSMICON, dpi ? dpi : USER_DEFAULT_SCREEN_DPI);
        // Cartella a contorno che richiama Esplora file (scelta dell'utente: monocroma, non l'icona di Windows);
        // il glifo solo se GDI+ non parte.
        HICON icon = xpx::CreateFolderOutlineIcon(size, xpx::IsTaskbarLight());
        if (!icon)
        {
            icon = xpx::CreateGlyphIcon(kTrayGlyph, size, xpx::IsTaskbarLight());
        }

        NOTIFYICONDATAW data{ sizeof(data) };
        data.hWnd = hwnd;
        data.uID = 1;
        data.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP | NIF_SHOWTIP;
        data.uCallbackMessage = WM_TRAY;
        data.hIcon = icon;
        wcscpy_s(data.szTip, xpx::kAppName); // solo il nome dell'app
        Shell_NotifyIconW(message, &data);
        if (message == NIM_ADD)
        {
            data.uVersion = NOTIFYICON_VERSION_4;
            Shell_NotifyIconW(NIM_SETVERSION, &data);
        }
        if (g_icon)
        {
            DestroyIcon(g_icon);
        }
        g_icon = icon;
    }

    // Fumetto della tray (avvisi importanti, es. schede verticali sospese).
    void ShowNotice(HWND hwnd, std::wstring const& text, DWORD icon = NIIF_WARNING)
    {
        NOTIFYICONDATAW data{ sizeof(data) };
        data.hWnd = hwnd;
        data.uID = 1;
        data.uFlags = NIF_INFO;
        data.dwInfoFlags = icon;
        wcscpy_s(data.szInfoTitle, xpx::kAppName);
        wcsncpy_s(data.szInfo, text.c_str(), _TRUNCATE);
        Shell_NotifyIconW(NIM_MODIFY, &data);
    }

    void RemoveTrayIcon(HWND hwnd)
    {
        NOTIFYICONDATAW data{ sizeof(data) };
        data.hWnd = hwnd;
        data.uID = 1;
        Shell_NotifyIconW(NIM_DELETE, &data);
    }

    std::wstring CountTabs(size_t tabs)
    {
        return std::to_wstring(tabs) + (tabs == 1 ? xpx::Tr(L" tab", L" scheda") : xpx::Tr(L" tabs", L" schede"));
    }

    std::wstring Count(size_t windows, size_t tabs)
    {
        return std::to_wstring(windows) + (windows == 1 ? xpx::Tr(L" window, ", L" finestra, ") : xpx::Tr(L" windows, ", L" finestre, ")) + CountTabs(tabs);
    }

    // "oggi 14:42", "ieri 18:03", "23 dic 10:15" (con l'anno, se non è questo). Vuoto se non si sa.
    std::wstring When(long long closedAt)
    {
        if (closedAt <= 0)
        {
            return {};
        }
        const ULONGLONG ticks = (static_cast<ULONGLONG>(closedAt) + 11'644'473'600ULL) * 10'000'000ULL;
        const FILETIME utc{ static_cast<DWORD>(ticks), static_cast<DWORD>(ticks >> 32) };
        SYSTEMTIME utcTime{};
        SYSTEMTIME time{};
        SYSTEMTIME now{};
        if (!FileTimeToSystemTime(&utc, &utcTime) || !SystemTimeToTzSpecificLocalTime(nullptr, &utcTime, &time))
        {
            return {};
        }
        GetLocalTime(&now);
        const auto dayOf = [](SYSTEMTIME const& value) {
            const SYSTEMTIME midnight{ value.wYear, value.wMonth, 0, value.wDay };
            FILETIME day{};
            SystemTimeToFileTime(&midnight, &day);
            return static_cast<long long>(((static_cast<ULONGLONG>(day.dwHighDateTime) << 32) | day.dwLowDateTime) / 864'000'000'000ULL);
        };
        const long long daysAgo = dayOf(now) - dayOf(time);
        std::wstring text;
        if (daysAgo == 0 || daysAgo == 1)
        {
            text = daysAgo == 0 ? xpx::Tr(L"today", L"oggi") : xpx::Tr(L"yesterday", L"ieri");
        }
        else
        {
            // Il mese nella lingua dell'app; l'ora (sotto) nel formato scelto in Windows.
            wchar_t date[64]{};
            GetDateFormatEx(xpx::Tr(L"en-US", L"it-IT"), 0, &time, time.wYear == now.wYear ? L"d MMM" : L"d MMM yyyy", date, ARRAYSIZE(date), nullptr);
            text = date;
        }
        wchar_t clock[64]{};
        GetTimeFormatEx(LOCALE_NAME_USER_DEFAULT, TIME_NOSECONDS, &time, nullptr, clock, ARRAYSIZE(clock));
        return text + L" " + clock;
    }

    // Riga dell'elenco: "16 schede: Progetti, Download, Foto…" e, nella colonna di destra, quando è stata chiusa.
    std::wstring ClosedWindowText(xpx::Worker::ClosedWindow const& window)
    {
        constexpr size_t kMaxName = 32;
        constexpr size_t kMaxNames = 60;
        std::wstring names;
        size_t shown = 0;
        for (std::wstring name : window.names)
        {
            if (name.size() > kMaxName)
            {
                name.resize(IS_HIGH_SURROGATE(name[kMaxName - 2]) ? kMaxName - 2 : kMaxName - 1);
                name += L'\x2026';
            }
            if (shown && names.size() + 2 + name.size() > kMaxNames)
            {
                break;
            }
            names += (shown ? L", " : L"") + name;
            ++shown;
        }
        if (shown < window.tabs && !names.ends_with(L'\x2026')) // (un nome accorciato finisce già così)
        {
            names += L'\x2026';
        }
        std::wstring text = CountTabs(window.tabs) + L": ";
        for (const wchar_t c : names)
        {
            text.append(c == L'&' ? 2 : 1, c); // (in un menu una & sola sottolinea la lettera dopo)
        }
        const std::wstring when = When(window.closedAt);
        return when.empty() ? text : text + L"\t" + when;
    }

    void ShowTrayMenu(HWND hwnd, POINT anchor)
    {
        const xpx::Settings settings = xpx::Settings::Load();
        const auto status = g_worker.GetStatus();

        HMENU menu = CreatePopupMenu();
        if (const std::wstring version = g_updater.Available(); !version.empty())
        {
            AppendMenuW(menu, MF_STRING, IdUpdateNow, (xpx::Tr(L"Update to version ", L"Aggiorna alla versione ") + version + L"\x2026").c_str());
            AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
        }
        const std::wstring saved = status.savedWindows ? (status.liveWindows ? xpx::Tr(L"Current session: ", L"Sessione attuale: ")
                                                                             : xpx::Tr(L"Last session: ", L"Ultima sessione: ")) +
                                                             Count(status.savedWindows, status.savedTabs)
                                                       : std::wstring(xpx::Tr(L"No saved session", L"Nessuna sessione salvata"));
        AppendMenuW(menu, MF_STRING | MF_GRAYED, 0, saved.c_str());
        AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
        AppendMenuW(menu, MF_STRING | (settings.restoreOnOpen ? MF_CHECKED : 0), IdRestoreOnOpen,
                    xpx::Tr(L"Reopen your folders when File Explorer opens", L"Riapri le cartelle all'apertura di Esplora file"));
        AppendMenuW(menu, MF_STRING | (status.liveWindows == 0 && status.savedWindows > 0 ? 0 : MF_GRAYED), IdRestoreNow,
                    xpx::Tr(L"Reopen the last session now", L"Riapri ora l'ultima sessione"));
        // Come "Chiuse di recente" nella cronologia di Chrome: un clic riapre quella finestra. (DestroyMenu elimina anche lui.)
        g_closedMenu = g_worker.ClosedWindows();
        HMENU closed = CreatePopupMenu();
        for (size_t i = 0; i < g_closedMenu.size(); ++i)
        {
            AppendMenuW(closed, MF_STRING, kClosedWindowFirst + i, ClosedWindowText(g_closedMenu[i]).c_str());
        }
        AppendMenuW(menu, MF_POPUP | (g_closedMenu.empty() ? MF_GRAYED : 0), reinterpret_cast<UINT_PTR>(closed),
                    xpx::Tr(L"Recently closed windows", L"Finestre chiuse di recente"));
        AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
        AppendMenuW(menu, MF_STRING | (settings.backToTop ? MF_CHECKED : 0), IdBackToTop, xpx::Tr(L"Back-to-top button in the file view", L"Pulsante «Torna su» nella vista dei file"));
        AppendMenuW(menu, MF_STRING | (settings.reopenTab ? MF_CHECKED : 0), IdReopenTab, xpx::Tr(L"Reopen closed tabs with Ctrl+Shift+T", L"Riapri la scheda chiusa con Ctrl+Maiusc+T"));
        AppendMenuW(menu, MF_STRING | (settings.openInTabs ? MF_CHECKED : 0), IdOpenInTabs,
                    xpx::Tr(L"Folders opened by other apps go into a tab (like Chrome)", L"Cartelle aperte da altri programmi in una scheda (come Chrome)"));
        AppendMenuW(menu, MF_STRING | (settings.verticalTabs && !settings.verticalTabsSuspended ? MF_CHECKED : 0), IdVerticalTabs,
                    xpx::Tr(L"Vertical tabs (column on the left)", L"Schede verticali (colonna a sinistra)"));
        if (settings.verticalTabsSuspended)
        {
            AppendMenuW(menu, MF_STRING | MF_GRAYED, 0, xpx::Tr(L"      suspended: File Explorer closed unexpectedly", L"      sospese: Esplora file si è chiuso in modo anomalo"));
        }
        AppendMenuW(menu, MF_STRING | (settings.navBar && !settings.verticalTabsSuspended ? MF_CHECKED : 0), IdNavBar,
                    xpx::Tr(L"Navigation pane at the top (folders bar)", L"Riquadro di spostamento in alto (barra delle cartelle)"));
        // Opzione della barra (rientrata sotto di lei, grigia se la barra è spenta): i gruppi si aprono passandoci sopra.
        AppendMenuW(menu, MF_STRING | (settings.navBarHoverOpen ? MF_CHECKED : 0) | (settings.navBar && !settings.verticalTabsSuspended ? 0 : MF_GRAYED),
                    IdNavBarHoverOpen, xpx::Tr(L"      Open groups on mouse hover, without clicking", L"      Apri i gruppi al passaggio del mouse, senza clic"));
        AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
        AppendMenuW(menu, MF_STRING | (IsAutostartEnabled() ? MF_CHECKED : 0), IdAutostart, xpx::Tr(L"Start with Windows", L"Avvia con Windows"));
        if (g_updater.Active())
        {
            AppendMenuW(menu, MF_STRING | (settings.checkUpdates ? MF_CHECKED : 0), IdCheckUpdates,
                        xpx::Tr(L"Check for updates at startup", L"Controlla gli aggiornamenti all'avvio"));
        }
        AppendMenuW(menu, MF_STRING, IdOpenData, xpx::Tr(L"Open settings and log folder", L"Apri cartella impostazioni e log"));
        if (IsDevModeActive())
        {
            AppendMenuW(menu, MF_STRING, IdLeaveDevMode, xpx::Tr(L"Leave test mode (test windows only)", L"Esci dalla modalità prova (solo finestre di prova)"));
        }
        AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
        AppendMenuW(menu, MF_STRING, IdExit, xpx::Tr(L"Exit", L"Esci"));

        // Necessario perché il menu si chiuda cliccando altrove.
        SetForegroundWindow(hwnd);
        const UINT align = GetSystemMetrics(SM_MENUDROPALIGNMENT) ? TPM_RIGHTALIGN : TPM_LEFTALIGN;
        TrackPopupMenuEx(menu, TPM_RIGHTBUTTON | TPM_BOTTOMALIGN | align, anchor.x, anchor.y, hwnd, nullptr);
        PostMessageW(hwnd, WM_NULL, 0, 0);
        DestroyMenu(menu);
    }

    void OnMenuCommand(HWND hwnd, UINT id)
    {
        xpx::Settings settings = xpx::Settings::Load();
        switch (id)
        {
        case IdRestoreOnOpen:
            settings.restoreOnOpen = !settings.restoreOnOpen;
            settings.Save();
            xpx::Log(L"Ripristino all'apertura di Esplora file: %s.", settings.restoreOnOpen ? L"attivo" : L"spento");
            g_worker.Wake();
            break;
        case IdRestoreNow:
            g_worker.RequestRestore();
            break;
        case IdBackToTop:
            settings.backToTop = !settings.backToTop;
            settings.Save();
            xpx::Log(L"Pulsante \"Torna su\": %s.", settings.backToTop ? L"attivo" : L"spento");
            g_worker.Wake();
            break;
        case IdReopenTab:
            settings.reopenTab = !settings.reopenTab;
            settings.Save();
            xpx::Log(L"Ctrl+Maiusc+T (riapri la scheda chiusa): %s.", settings.reopenTab ? L"attiva" : L"spenta");
            g_worker.Wake();
            break;
        case IdVerticalTabs:
            // Da sospese, il clic le riattiva (l'utente ha visto l'avviso e sceglie di riprovare).
            settings.verticalTabs = settings.verticalTabsSuspended ? true : !settings.verticalTabs;
            settings.verticalTabsSuspended = false;
            settings.Save();
            xpx::Log(L"Schede verticali: %s.", settings.verticalTabs ? L"attive" : L"spente");
            g_mods.Wake();
            break;
        case IdNavBar:
            // Anche questa sta nella mod (che rilegge settings.ini da sé); da sospese, il clic la riattiva.
            settings.navBar = settings.verticalTabsSuspended ? true : !settings.navBar;
            settings.verticalTabsSuspended = false;
            settings.Save();
            xpx::Log(L"Riquadro di spostamento in alto: %s.", settings.navBar ? L"sì" : L"no");
            g_mods.Wake();
            break;
        case IdNavBarHoverOpen:
            // Anche questa la legge la mod da settings.ini.
            settings.navBarHoverOpen = !settings.navBarHoverOpen;
            settings.Save();
            xpx::Log(L"Gruppi della barra delle cartelle aperti al passaggio del mouse: %s.", settings.navBarHoverOpen ? L"sì" : L"no");
            g_mods.Wake();
            break;
        case IdOpenInTabs:
            settings.openInTabs = !settings.openInTabs;
            settings.Save();
            xpx::Log(L"Cartelle aperte da altri programmi in una scheda: %s.", settings.openInTabs ? L"sì" : L"no");
            g_worker.Wake();
            break;
        case IdReopenNow:
            g_worker.RequestReopen(ForegroundExplorerWindow());
            break;
        case IdAutostart:
            SetAutostart(!IsAutostartEnabled());
            break;
        case IdUpdateNow:
            g_updater.ShowPrompt();
            break;
        case IdCheckUpdates:
            settings.checkUpdates = !settings.checkUpdates;
            settings.Save();
            xpx::Log(L"Controllo degli aggiornamenti all'avvio: %s.", settings.checkUpdates ? L"sì" : L"no");
            g_updater.SetEnabled(settings.checkUpdates);
            break;
        case IdOpenData:
            ShellExecuteW(hwnd, L"open", xpx::DataDirectory().c_str(), nullptr, nullptr, SW_SHOWNORMAL);
            break;
        case IdLeaveDevMode:
            DeleteFileW(xpx::DevFilterPath().c_str());
            UpdateTrayIcon(hwnd, NIM_MODIFY);
            g_worker.Wake();
            xpx::Log(L"Modalità prova disattivata (dev-filter.txt rimosso).");
            break;
        case IdExit:
            g_modsOffOnExit = true; // dopo l'ultimo salvataggio della sessione (fine di wWinMain)
            DestroyWindow(hwnd);
            break;
        case IdExitKeepMods:
            xpx::Log(L"Uscita con --keep-mods: la mod resta accesa.");
            DestroyWindow(hwnd);
            break;
        default:
            if (id >= kClosedWindowFirst && id - kClosedWindowFirst < g_closedMenu.size())
            {
                g_worker.RequestReopenWindow(g_closedMenu[id - kClosedWindowFirst].id);
            }
            break;
        }
    }

    LRESULT CALLBACK WindowProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam)
    {
        switch (message)
        {
        case WM_CREATE:
            UpdateTrayIcon(hwnd, NIM_ADD);
            return 0;

        case WM_TRAY:
            switch (LOWORD(lParam))
            {
            case WM_CONTEXTMENU:
            case NIN_SELECT:
            case NIN_KEYSELECT:
                // Con NOTIFYICON_VERSION_4 le coordinate del punto di ancoraggio arrivano in wParam.
                ShowTrayMenu(hwnd, POINT{ GET_X_LPARAM(wParam), GET_Y_LPARAM(wParam) });
                break;
            default:
                break;
            }
            return 0;

        case WM_COMMAND:
            OnMenuCommand(hwnd, LOWORD(wParam));
            return 0;

        case WM_NOTIFY_USER:
        {
            std::wstring text;
            {
                std::scoped_lock lock(g_noticeLock);
                text.swap(g_pendingNotice);
            }
            if (!text.empty())
            {
                ShowNotice(hwnd, text);
            }
            return 0;
        }

        case WM_QUERYENDSESSION:
            // Spegnimento o disconnessione: le finestre si chiudono in ordine sparso, la sessione resta com'è.
            g_worker.SetEnding(true);
            return TRUE;

        case WM_ENDSESSION:
            if (!wParam)
            {
                g_worker.SetEnding(false);
            }
            return 0;

        case WM_SETTINGCHANGE:
            if (lParam && wcscmp(reinterpret_cast<const wchar_t*>(lParam), L"ImmersiveColorSet") == 0)
            {
                UpdateTrayIcon(hwnd, NIM_MODIFY);
            }
            return 0;

        case WM_DPICHANGED:
            UpdateTrayIcon(hwnd, NIM_MODIFY);
            return 0;

        case WM_DESTROY:
            RemoveTrayIcon(hwnd);
            PostQuitMessage(0);
            return 0;

        default:
            break;
        }

        if (message == g_taskbarCreatedMsg && g_taskbarCreatedMsg != 0)
        {
            // Esplora file riavviato: l'icona va rifatta, e le finestre ricontrollate.
            UpdateTrayIcon(hwnd, NIM_ADD);
            g_worker.Wake();
            g_mods.Wake();
            return 0;
        }
        return DefWindowProcW(hwnd, message, wParam, lParam);
    }

    // Un errore fatale non deve lasciare invisibile una finestra di Esplora file velata.
    LONG WINAPI OnCrash(EXCEPTION_POINTERS*)
    {
        g_worker.EmergencyLift();
        return EXCEPTION_CONTINUE_SEARCH;
    }

    // Valore che segue un'opzione, es. "--inject-pid 1234" -> 1234. 0 se assente.
    DWORD ArgumentValue(const wchar_t* name)
    {
        int count = 0;
        LPWSTR* args = CommandLineToArgvW(GetCommandLineW(), &count);
        DWORD value = 0;
        for (int i = 1; i + 1 < count; ++i)
        {
            if (xpx::EqualsIgnoreCase(args[i], name))
            {
                value = static_cast<DWORD>(wcstoul(args[i + 1], nullptr, 10));
                break;
            }
        }
        LocalFree(args);
        return value;
    }

    // Sviluppo delle schede verticali: inietta la mod in un explorer.exe di prova (aperto con /separate).
    int InjectInto(DWORD pid)
    {
        if (xpx::IsModLoaded(pid))
        {
            xpx::Log(L"--inject-pid %lu: mod già presente.", pid);
            return 0;
        }
        wchar_t exe[MAX_PATH * 2]{};
        GetModuleFileNameW(nullptr, exe, ARRAYSIZE(exe));
        std::wstring directory{ exe };
        directory.resize(directory.find_last_of(L'\\'));
        const std::wstring dll = xpx::PrepareModDll(directory + L"\\" + xpx::kModDllName);
        if (dll.empty())
        {
            xpx::Log(L"--inject-pid %lu: %s non trovata accanto a VTabsExplorer.exe.", pid, xpx::kModDllName);
            return 1;
        }
        std::wstring error;
        if (!xpx::InjectMod(pid, dll, error))
        {
            xpx::Log(L"--inject-pid %lu: mod non iniettata (%s).", pid, error.c_str());
            return 1;
        }
        xpx::Log(L"--inject-pid %lu: mod iniettata.", pid);
        return 0;
    }

    bool HasArgument(const wchar_t* argument)
    {
        int count = 0;
        LPWSTR* args = CommandLineToArgvW(GetCommandLineW(), &count);
        bool found = false;
        for (int i = 1; i < count && !found; ++i)
        {
            found = xpx::EqualsIgnoreCase(args[i], argument);
        }
        LocalFree(args);
        return found;
    }

    // Avviata dall'installer (--updated, --update-failed) mentre la tray di prima si sta ancora chiudendo, per esempio perché
    // Esplora file non risponde: la si aspetta, altrimenti non ne resterebbe nessuna. Torna false se ce n'è una in funzione.
    bool WaitForPreviousTray(HANDLE mutex)
    {
        for (const ULONGLONG start = GetTickCount64();;)
        {
            const DWORD result = WaitForSingleObject(mutex, 500);
            if (result != WAIT_TIMEOUT)
            {
                return result == WAIT_OBJECT_0 || result == WAIT_ABANDONED; // ora il mutex è di questa
            }
            // Chi si sta chiudendo non ha più la finestra, o sta per toglierla.
            if (FindWindowW(kWindowClass, nullptr) && GetTickCount64() - start > 60'000)
            {
                return false;
            }
        }
    }
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR, int)
{
    if (const DWORD pid = ArgumentValue(L"--inject-pid"))
    {
        return InjectInto(pid);
    }
    UINT forward = 0;
    if (HasArgument(L"--exit"))
    {
        forward = HasArgument(L"--keep-mods") ? IdExitKeepMods : IdExit;
    }
    else if (HasArgument(L"--restore-now"))
    {
        forward = IdRestoreNow;
    }
    else if (HasArgument(L"--reopen-tab"))
    {
        forward = IdReopenNow;
    }
    if (forward != 0)
    {
        if (HWND existing = FindWindowW(kWindowClass, nullptr))
        {
            PostMessageW(existing, WM_COMMAND, forward, 0);
        }
        return 0;
    }

    const bool updateFailed = HasArgument(L"--update-failed");
    const bool updated = HasArgument(L"--updated");
    HANDLE mutex = CreateMutexW(nullptr, TRUE, kMutexName);
    if (GetLastError() == ERROR_ALREADY_EXISTS && !((updated || updateFailed) && WaitForPreviousTray(mutex)))
    {
        return 0; // già in esecuzione
    }

    // Primo avvio: impostazioni predefinite (facili da modificare a mano) e avvio con Windows, perché
    // la sessione possa tornare anche dopo un riavvio del PC (si toglie dal menu della tray).
    if (GetFileAttributesW(xpx::SettingsPath().c_str()) == INVALID_FILE_ATTRIBUTES)
    {
        xpx::Settings{}.Save();
        SetAutostart(true);
        xpx::Log(L"Primo avvio: impostazioni create e avvio con Windows attivato.");
    }
    xpx::SetVerbose(xpx::Settings::Load().verboseLog);
    SetUnhandledExceptionFilter(OnCrash);
    std::set_terminate([] {
        g_worker.EmergencyLift();
        std::abort();
    });

    g_taskbarCreatedMsg = RegisterWindowMessageW(L"TaskbarCreated");

    WNDCLASSEXW windowClass{ sizeof(windowClass) };
    windowClass.lpfnWndProc = WindowProc;
    windowClass.hInstance = instance;
    windowClass.lpszClassName = kWindowClass;
    RegisterClassExW(&windowClass);

    // Finestra top-level mai mostrata: serve per tray, eventi e timer.
    HWND hwnd = CreateWindowExW(WS_EX_TOOLWINDOW, kWindowClass, xpx::kAppName, WS_OVERLAPPED, 0, 0, 0, 0, nullptr, nullptr, instance, nullptr);
    if (!hwnd)
    {
        return 1;
    }
    wchar_t exe[MAX_PATH * 2]{};
    GetModuleFileNameW(nullptr, exe, ARRAYSIZE(exe));
    xpx::Log(L"VTabsExplorer avviato (%s).", exe);
    g_trayWindow = hwnd;
    // Avvisi per l'utente da altri thread: il fumetto lo mostra la finestra della tray.
    const auto notify = [](std::wstring const& text) {
        {
            std::scoped_lock lock(g_noticeLock);
            g_pendingNotice = text;
        }
        PostMessageW(g_trayWindow, WM_NOTIFY_USER, 0, 0);
    };
    g_worker.Start(notify);
    g_mods.Start(notify);

    const bool checkUpdates = xpx::Settings::Load().checkUpdates;
    vtupdate::App app;
    app.name = xpx::kAppName;
    app.title = L"Vertical Tabs for File Explorer";
    app.repository = L"LucaSorvillo/vertical-tabs-explorer";
    app.dataFolder = xpx::DataDirectory();
    app.italian = xpx::UiItalian();
    app.log = [](std::wstring const& text) { xpx::Log(L"%s", text.c_str()); };
    g_updater.Start(std::move(app), checkUpdates, updateFailed);
    if (updateFailed)
    {
        // (con il controllo spento nel menu la voce non c'è)
        ShowNotice(hwnd, xpx::Tr(L"The update didn't work: you still have version ", L"Aggiornamento non riuscito: resta la versione ") + vtupdate::OwnVersion() +
                             (checkUpdates ? xpx::Tr(L". You can try again from this icon's menu.", L". Puoi riprovare dal menu di questa icona.") : L"."));
    }
    else if (updated)
    {
        ShowNotice(hwnd, xpx::Tr(L"Updated to version ", L"Aggiornato alla versione ") + vtupdate::OwnVersion() + L".", NIIF_INFO);
    }

    MSG message;
    while (GetMessageW(&message, nullptr, 0, 0) > 0)
    {
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }

    g_updater.Stop();
    g_mods.Stop();
    g_worker.Stop();
    // Dopo il lavoro della tray (la sessione è salvata coi colori che la mod pubblica finché è accesa).
    if (g_modsOffOnExit)
    {
        if (xpx::SignalModsOff())
        {
            xpx::Log(L"Esci: la mod si spegne nelle finestre di Esplora file aperte.");
        }
        else
        {
            xpx::Log(L"Esci: segnale per la mod non scritto (%lu): la mod resta accesa fino al riavvio di Esplora file.", GetLastError());
        }
    }
    xpx::Log(L"VTabsExplorer chiuso.");
    if (g_icon)
    {
        DestroyIcon(g_icon);
    }
    ReleaseMutex(mutex);
    CloseHandle(mutex);
    return 0;
}
