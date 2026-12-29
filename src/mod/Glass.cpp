#include "pch.h"
#include "Glass.h"

#include "ModLog.h"

#include <dwmapi.h>

namespace xpx::mod::glass
{
    namespace
    {
        using ExtendFrameFn = HRESULT(WINAPI*)(HWND, const MARGINS*);

        struct WindowGlass
        {
            std::optional<MARGINS> requested; // ultima zona chiesta da Esplora file
            std::optional<int> limit;         // nostro limite al margine superiore
            int fallbackTop = 0;
        };

        std::mutex g_lock;
        std::unordered_map<HWND, WindowGlass> g_windows;
        std::atomic<bool> g_hooked{ false };
        std::atomic<int> g_inFlight{ 0 }; // chiamate in corso nell'aggancio

        // ExplorerFrame.dll agganciata: la voce delle sue importazioni, col valore di prima (anche il thunk del caricamento
        // ritardato) per rimetterlo allo scaricamento, e un riferimento nostro al modulo. Senza, se Esplora file lo scaricasse, la
        // voce sparirebbe con lui e la mod non potrebbe più togliersi (fino alla 1.7.0 succedeva con ieframe.dll, che va e viene).
        HMODULE g_frame = nullptr;
        void** g_slot = nullptr;
        void* g_original = nullptr;
        bool g_notImported = false; // niente da agganciare: non si riprova

        // La funzione vera (attraverso le importazioni di questa DLL): mai il thunk del caricamento ritardato del modulo
        // agganciato, che risolverebbe la funzione riscrivendo la voce e togliendo l'aggancio.
        HRESULT CallOriginal(HWND hwnd, const MARGINS* margins)
        {
            return DwmExtendFrameIntoClientArea(hwnd, margins);
        }

        bool IsSheet(MARGINS const& m)
        {
            return m.cxLeftWidth < 0 || m.cxRightWidth < 0 || m.cyTopHeight < 0 || m.cyBottomHeight < 0;
        }

        MARGINS Limited(MARGINS m, int limit)
        {
            if (IsSheet(m))
            {
                return MARGINS{ 0, 0, limit, 0 }; // tutta la finestra di vetro: resta solo la fascia in cima
            }
            m.cyTopHeight = std::min(m.cyTopHeight, limit);
            return m;
        }

        MARGINS Effective(WindowGlass const& glass)
        {
            const MARGINS base = glass.requested.value_or(MARGINS{ 0, 0, glass.fallbackTop, 0 });
            return glass.limit ? Limited(base, *glass.limit) : base;
        }

        HRESULT WINAPI ExtendFrameHook(HWND hwnd, const MARGINS* margins)
        {
            ++g_inFlight;
            struct Leave
            {
                ~Leave()
                {
                    --g_inFlight;
                }
            } const leave;
            if (!margins)
            {
                return CallOriginal(hwnd, margins);
            }
            MARGINS applied = *margins;
            {
                std::scoped_lock lock(g_lock);
                std::erase_if(g_windows, [](auto const& entry) { return !IsWindow(entry.first); });
                WindowGlass& glass = g_windows[hwnd];
                glass.requested = *margins;
                if (glass.limit)
                {
                    applied = Limited(*margins, *glass.limit);
                }
            }
            if (applied.cyTopHeight != margins->cyTopHeight)
            {
                XPX_MVLOG(L"Zona vetro: Esplora file chiede %d px in cima, ridotti a %d (contenuto salito).", margins->cyTopHeight,
                          applied.cyTopHeight);
            }
            return CallOriginal(hwnd, &applied);
        }

        const IMAGE_NT_HEADERS* Headers(BYTE* base)
        {
            const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
            if (dos->e_magic != IMAGE_DOS_SIGNATURE)
            {
                return nullptr;
            }
            const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
            return nt->Signature == IMAGE_NT_SIGNATURE ? nt : nullptr;
        }

        // Voce di 'function' in una tabella degli indirizzi (IAT) data la tabella dei nomi corrispondente.
        void** FindInThunks(BYTE* base, DWORD addressTableRva, DWORD nameTableRva, const char* function)
        {
            if (!addressTableRva || !nameTableRva)
            {
                return nullptr;
            }
            auto* slot = reinterpret_cast<IMAGE_THUNK_DATA*>(base + addressTableRva);
            for (const auto* name = reinterpret_cast<const IMAGE_THUNK_DATA*>(base + nameTableRva); name->u1.AddressOfData; ++name, ++slot)
            {
                if (IMAGE_SNAP_BY_ORDINAL(name->u1.Ordinal))
                {
                    continue;
                }
                const auto* byName = reinterpret_cast<const IMAGE_IMPORT_BY_NAME*>(base + name->u1.AddressOfData);
                if (strcmp(reinterpret_cast<const char*>(byName->Name), function) == 0)
                {
                    return reinterpret_cast<void**>(&slot->u1.Function);
                }
            }
            return nullptr;
        }

        // Voce della funzione nelle importazioni di 'module': prima quelle ritardate (ExplorerFrame.dll), poi quelle normali.
        void** FindImport(HMODULE module, const char* dll, const char* function)
        {
            auto* base = reinterpret_cast<BYTE*>(module);
            const IMAGE_NT_HEADERS* nt = Headers(base);
            if (!nt)
            {
                return nullptr;
            }
            const IMAGE_DATA_DIRECTORY& delay = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_DELAY_IMPORT];
            if (delay.VirtualAddress && delay.Size)
            {
                for (auto* descriptor = reinterpret_cast<const IMAGE_DELAYLOAD_DESCRIPTOR*>(base + delay.VirtualAddress); descriptor->DllNameRVA;
                     ++descriptor)
                {
                    if (!descriptor->Attributes.RvaBased ||
                        _stricmp(reinterpret_cast<const char*>(base + descriptor->DllNameRVA), dll) != 0)
                    {
                        continue;
                    }
                    if (void** slot = FindInThunks(base, descriptor->ImportAddressTableRVA, descriptor->ImportNameTableRVA, function))
                    {
                        return slot;
                    }
                }
            }
            const IMAGE_DATA_DIRECTORY& normal = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
            if (normal.VirtualAddress && normal.Size)
            {
                for (auto* descriptor = reinterpret_cast<const IMAGE_IMPORT_DESCRIPTOR*>(base + normal.VirtualAddress); descriptor->Name; ++descriptor)
                {
                    if (_stricmp(reinterpret_cast<const char*>(base + descriptor->Name), dll) != 0)
                    {
                        continue;
                    }
                    const DWORD names = descriptor->OriginalFirstThunk ? descriptor->OriginalFirstThunk : descriptor->FirstThunk;
                    if (void** slot = FindInThunks(base, descriptor->FirstThunk, names, function))
                    {
                        return slot;
                    }
                }
            }
            return nullptr;
        }

        // Nella voce c'è di nuovo una funzione di Windows (il caricamento ritardato l'ha risolta un'altra volta)? Allora da lì nessuno
        // chiama più l'aggancio. Un indirizzo di un altro modulo è invece un aggancio messo sopra il nostro, che ci chiama ancora.
        bool IsWindowsOwn(void* function)
        {
            HMODULE owner = nullptr;
            return GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                                      static_cast<LPCWSTR>(function), &owner) &&
                   (owner == g_frame || owner == GetModuleHandleW(L"dwmapi.dll"));
        }
    }

    std::mutex& InstallLock()
    {
        static std::mutex installLock;
        return installLock;
    }

    bool Uninstall()
    {
        std::scoped_lock lock(InstallLock());
        if (g_slot)
        {
            void* const hook = reinterpret_cast<void*>(&ExtendFrameHook);
            DWORD protect = 0;
            if (!VirtualProtect(g_slot, sizeof(void*), PAGE_READWRITE, &protect))
            {
                XPX_MLOG(L"Zona vetro: voce delle importazioni non ripristinabile (%lu): la mod non si scarica.", GetLastError());
                return false;
            }
            void* const found = InterlockedCompareExchangePointer(g_slot, g_original, hook);
            VirtualProtect(g_slot, sizeof(void*), protect, &protect);
            if (found != hook && !IsWindowsOwn(found))
            {
                XPX_MLOG(L"Zona vetro: la voce delle importazioni non è più la nostra (un altro aggancio sopra): la mod non si scarica.");
                return false;
            }
            g_slot = nullptr;
            g_original = nullptr;
            FreeLibrary(std::exchange(g_frame, nullptr));
        }
        g_hooked = false;
        {
            std::scoped_lock windows(g_lock);
            g_windows.clear();
        }
        XPX_MLOG(L"Zona vetro: importazione originale rimessa.");
        return true;
    }

    int InFlight()
    {
        return g_inFlight.load();
    }

    bool Install()
    {
        std::scoped_lock lock(InstallLock());
        if (g_slot || g_notImported)
        {
            return g_hooked; // (agganciata: anche se intanto un altro si è messo sopra, riscrivere la voce farebbe un giro senza fine)
        }
        HMODULE module = nullptr;
        if (!GetModuleHandleExW(0, L"ExplorerFrame.dll", &module)) // (con il riferimento)
        {
            return false; // non ancora caricata: si riprova con la prima finestra
        }
        void** const slot = FindImport(module, "dwmapi.dll", "DwmExtendFrameIntoClientArea");
        DWORD protect = 0;
        if (!slot || !VirtualProtect(slot, sizeof(void*), PAGE_READWRITE, &protect))
        {
            XPX_MLOG(slot ? L"Zona vetro: importazioni di ExplorerFrame.dll non modificabili (%lu)."
                          : L"Zona vetro: ExplorerFrame.dll non importa DwmExtendFrameIntoClientArea.",
                     GetLastError());
            g_notImported = !slot;
            FreeLibrary(module);
            return false;
        }
        g_original = InterlockedExchangePointer(slot, reinterpret_cast<void*>(&ExtendFrameHook));
        VirtualProtect(slot, sizeof(void*), protect, &protect);
        g_frame = module;
        g_slot = slot;
        g_hooked = true;
        XPX_MLOG(L"Zona vetro: aggancio di DwmExtendFrameIntoClientArea installato in ExplorerFrame.dll.");
        return true;
    }

    bool Hooked()
    {
        return g_hooked;
    }

    void SetTopLimit(HWND hwnd, std::optional<int> limitPx, int fallbackTopPx)
    {
        if (!hwnd)
        {
            return;
        }
        MARGINS target{};
        {
            std::scoped_lock lock(g_lock);
            WindowGlass& glass = g_windows[hwnd];
            glass.fallbackTop = fallbackTopPx;
            if (glass.limit == limitPx)
            {
                return;
            }
            glass.limit = limitPx;
            target = Effective(glass);
        }
        const HRESULT hr = CallOriginal(hwnd, &target);
        XPX_MLOG(L"Zona vetro: margine superiore %d px (%s, 0x%08X).", target.cyTopHeight,
                 limitPx ? L"fino al contenuto salito" : L"quello di Esplora file", static_cast<unsigned>(hr));
    }

    void Forget(HWND hwnd)
    {
        std::scoped_lock lock(g_lock);
        g_windows.erase(hwnd);
    }
}
