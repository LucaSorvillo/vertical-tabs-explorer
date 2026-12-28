#include "ControlPanel.h"

#include "Common.h"

#include <winternl.h>

#include <algorithm>
#include <mutex>
#include <optional>
#include <string>
#include <unordered_map>

namespace xpx
{
    namespace
    {
        constexpr wchar_t kFrameClass[] = L"CabinetWClass";
        // CLSID_ControlPanelProcessExplorerHost, nella riga di comando del processo che ospita il Pannello di controllo.
        constexpr std::wstring_view kHostFactory = L"/factory,{5BD95610-9434-43C2-886C-57852CC8A120}";
        // Pannello di controllo per categorie, tutti gli elementi, e la voce del menu Start.
        constexpr std::wstring_view kRoots[] = {
            L"::{26EE0668-A00A-44D7-9371-BEB064C98683}",
            L"::{21EC2020-3AEA-1069-A2DD-08002B30309D}",
            L"::{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}",
        };
        constexpr size_t kMaxKnownProcesses = 64;

        struct KnownProcess
        {
            FILETIME created{}; // un pid può essere riusato da un altro processo
            bool controlPanel = false;
        };
        std::mutex g_lock;
        std::unordered_map<DWORD, KnownProcess> g_known;

        // Riga di comando di un processo con il solo PROCESS_QUERY_LIMITED_INFORMATION (ProcessCommandLineInformation, da
        // Windows 8.1): niente lettura della memoria altrui.
        std::optional<std::wstring> CommandLineOf(HANDLE process)
        {
            using Query = NTSTATUS(NTAPI*)(HANDLE, ULONG, PVOID, ULONG, PULONG);
            static const auto query =
                reinterpret_cast<Query>(reinterpret_cast<void*>(GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "NtQueryInformationProcess")));
            constexpr ULONG kProcessCommandLineInformation = 60;
            if (!query)
            {
                return std::nullopt;
            }
            std::vector<BYTE> buffer(1024);
            for (int attempt = 0; attempt < 3; ++attempt)
            {
                ULONG needed = 0;
                const NTSTATUS status = query(process, kProcessCommandLineInformation, buffer.data(), static_cast<ULONG>(buffer.size()), &needed);
                if (NT_SUCCESS(status))
                {
                    const auto* text = reinterpret_cast<const UNICODE_STRING*>(buffer.data());
                    return std::wstring(text->Buffer ? text->Buffer : L"", text->Buffer ? text->Length / sizeof(wchar_t) : 0);
                }
                if (needed <= buffer.size())
                {
                    return std::nullopt;
                }
                buffer.resize(needed);
            }
            return std::nullopt;
        }

        bool ContainsIgnoreCase(std::wstring_view text, std::wstring_view part)
        {
            for (size_t at = 0; at + part.size() <= text.size(); ++at)
            {
                if (EqualsIgnoreCase(text.substr(at, part.size()), part))
                {
                    return true;
                }
            }
            return false;
        }
    }

    bool IsControlPanelWindow(HWND window)
    {
        DWORD pid = 0;
        if (!window || !GetWindowThreadProcessId(window, &pid) || !pid)
        {
            return false;
        }
        const HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
        if (!process)
        {
            return false;
        }
        FILETIME created{};
        FILETIME ignored{};
        const bool dated = GetProcessTimes(process, &created, &ignored, &ignored, &ignored) != FALSE;
        if (dated)
        {
            std::scoped_lock lock(g_lock);
            if (const auto known = g_known.find(pid); known != g_known.end() && CompareFileTime(&known->second.created, &created) == 0)
            {
                CloseHandle(process);
                return known->second.controlPanel;
            }
        }
        const auto commandLine = CommandLineOf(process);
        CloseHandle(process);
        if (!commandLine)
        {
            return false; // non letta: si riprova alla prossima domanda
        }
        const bool controlPanel = ContainsIgnoreCase(*commandLine, kHostFactory);
        if (dated)
        {
            std::scoped_lock lock(g_lock);
            if (g_known.size() >= kMaxKnownProcesses)
            {
                g_known.clear();
            }
            g_known[pid] = KnownProcess{ created, controlPanel };
        }
        return controlPanel;
    }

    bool IsFileExplorerWindow(HWND window)
    {
        wchar_t name[32]{};
        return window && GetClassNameW(window, name, ARRAYSIZE(name)) && EqualsIgnoreCase(name, kFrameClass) && !IsControlPanelWindow(window);
    }

    bool IsControlPanelPath(std::wstring_view path)
    {
        for (const std::wstring_view root : kRoots)
        {
            if (IsInsideFolder(path, root))
            {
                return true;
            }
        }
        return false;
    }

    size_t DropControlPanel(std::vector<Window>& windows)
    {
        size_t dropped = 0;
        for (auto& window : windows)
        {
            for (size_t i = window.tabs.size(); i-- > 0;)
            {
                if (!IsControlPanelPath(window.tabs[i].path))
                {
                    continue;
                }
                window.tabs.erase(window.tabs.begin() + static_cast<std::ptrdiff_t>(i));
                ++dropped;
                // La scheda attiva resta la stessa; se era quella tolta, quella accanto.
                if (static_cast<int>(i) < window.active || window.active >= static_cast<int>(window.tabs.size()))
                {
                    window.active = std::max(0, window.active - 1);
                }
            }
        }
        if (dropped)
        {
            std::erase_if(windows, [](Window const& window) { return window.tabs.empty(); });
        }
        return dropped;
    }
}
