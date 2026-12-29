#include "pch.h"
#include "Discovery.h"

#include "Interop.h"
#include "ModLog.h"

#include <UIAutomationClient.h>

extern HMODULE g_module;

namespace xpx::mod::discovery
{
    namespace
    {
        namespace mux = winrt::Microsoft::UI::Xaml;
        namespace muxc = winrt::Microsoft::UI::Xaml::Controls;
        namespace muxap = winrt::Microsoft::UI::Xaml::Automation::Peers;
        using winrt::Windows::Foundation::Size;

        // Slot nelle vtable (0-5: IUnknown e IInspectable). Vedi abi<...> in winrt/impl/Microsoft.UI.Xaml*.0.h.
        constexpr size_t kMeasureOverrideSlot = 6;              // IFrameworkElementOverrides
        constexpr size_t kOnApplyTemplateSlot = 8;              // IFrameworkElementOverrides
        constexpr size_t kGetAutomationControlTypeCoreSlot = 9; // IAutomationPeerOverrides

        using MeasureOverrideFn = int32_t(__stdcall*)(void* self, Size available, Size* desired);
        using OnApplyTemplateFn = int32_t(__stdcall*)(void* self);
        using GetControlTypeFn = int32_t(__stdcall*)(void* self, int32_t* result);

        std::atomic<OnApplyTemplateFn> g_onApplyTemplate{ nullptr };
        std::atomic<GetControlTypeFn> g_getControlType{ nullptr };
        std::atomic<MeasureOverrideFn> g_measureOverride{ nullptr };
        std::atomic<Callback> g_callback{ nullptr };
        std::atomic<bool> g_installed{ false };
        std::atomic<bool> g_blocked{ false }; // XFG attivo: agganci impossibili per sempre in questo processo
        std::atomic<int> g_probes{ 0 };       // ricerche UI Automation nostre in corso
        // Ricerca con il layout (ProbeLayout): thread della finestra che si sta cercando (0: nessuna, o trovata) e la barra.
        std::atomic<DWORD> g_layoutThread{ 0 };
        std::atomic<bool> g_layoutWaiting{ false }; // chi cerca sta aspettando: la barra gliela si lascia, la presenta lui
        std::mutex g_layoutLock;
        winrt::weak_ref<muxc::TabView> g_layoutTabView;
        std::mutex g_installLock;
        // Voce di una vtable sostituita, per rimetterla allo scaricamento. Con un riferimento nostro al modulo che la contiene: se
        // Esplora file, rimasto senza finestre, lo scaricasse, la voce sparirebbe con lui (e la mod non potrebbe più togliersi).
        struct PatchedEntry
        {
            void** entry = nullptr;
            HMODULE module = nullptr;
        };
        PatchedEntry g_templateEntry;
        PatchedEntry g_controlTypeEntry;
        PatchedEntry g_measureEntry;
        std::atomic<int> g_inFlight{ 0 }; // chiamate in corso nei nostri agganci

        struct InFlightScope
        {
            InFlightScope() noexcept
            {
                ++g_inFlight;
            }
            ~InFlightScope()
            {
                --g_inFlight;
            }
        };

        void Notify(muxc::TabView const& tabView) noexcept
        {
            if (const Callback callback = g_callback.load())
            {
                callback(tabView);
            }
        }

        // Scheda o barra: la barra è il primo TabView fra gli antenati visuali.
        muxc::TabView TabViewAncestor(mux::DependencyObject node)
        {
            for (int depth = 0; node && depth < 24; ++depth)
            {
                if (auto tabView = node.try_as<muxc::TabView>())
                {
                    return tabView;
                }
                node = mux::Media::VisualTreeHelper::GetParent(node);
            }
            return nullptr;
        }

        // La barra delle schede da un'interfaccia IFrameworkElementOverrides (null se è un altro controllo).
        muxc::TabView TabViewOf(void* self)
        {
            mux::IFrameworkElementOverrides overrides{ nullptr };
            winrt::copy_from_abi(overrides, self);
            return overrides.try_as<muxc::TabView>();
        }

        int32_t __stdcall OnApplyTemplateHook(void* self) noexcept
        {
            const InFlightScope inFlight;
            // Prima l'originale: il modello della barra deve essere applicato come sempre.
            const int32_t result = g_onApplyTemplate.load()(self);
            try
            {
                if (const auto tabView = TabViewOf(self))
                {
                    Notify(tabView);
                }
            }
            catch (...)
            {
            }
            return result;
        }

        int32_t __stdcall MeasureOverrideHook(void* self, Size available, Size* desired) noexcept
        {
            const InFlightScope inFlight;
            const int32_t result = g_measureOverride.load()(self, available, desired);
            if (g_layoutThread.load() == GetCurrentThreadId())
            {
                try
                {
                    if (const auto tabView = TabViewOf(self))
                    {
                        if (g_layoutWaiting.load())
                        {
                            std::scoped_lock lock(g_layoutLock);
                            g_layoutTabView = winrt::make_weak(tabView);
                        }
                        else
                        {
                            Notify(tabView);
                        }
                        g_layoutThread = 0;
                    }
                }
                catch (...)
                {
                }
            }
            return result;
        }

        int32_t __stdcall GetControlTypeHook(void* self, int32_t* type) noexcept
        {
            const InFlightScope inFlight;
            const int32_t result = g_getControlType.load()(self, type);
            if (g_probes.load() > 0)
            {
                try
                {
                    muxap::IAutomationPeerOverrides overrides{ nullptr };
                    winrt::copy_from_abi(overrides, self);
                    if (const auto peer = overrides.try_as<muxap::FrameworkElementAutomationPeer>())
                    {
                        if (const auto tabView = TabViewAncestor(peer.Owner()))
                        {
                            Notify(tabView);
                        }
                    }
                }
                catch (...)
                {
                }
            }
            return result;
        }

        // XFG (eXtended Flow Guard) attivo nel modulo: chi chiama attraverso la vtable controllerebbe un'impronta del tipo
        // della funzione che la nostra non ha (chiusura immediata del processo). Oggi Microsoft.UI.Xaml.dll usa solo CFG;
        // se un aggiornamento accendesse XFG, niente agganci (niente schede verticali) invece di un crash.
        bool ModuleHasXfg(const void* address)
        {
            HMODULE module = nullptr;
            if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                                    static_cast<LPCWSTR>(address), &module) ||
                !module)
            {
                return true; // indirizzo fuori da un modulo: meglio non toccare
            }
            const auto* base = reinterpret_cast<const BYTE*>(module);
            const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
            const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
            const IMAGE_DATA_DIRECTORY& directory = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_LOAD_CONFIG];
            if (!directory.VirtualAddress)
            {
                return false;
            }
            const auto* config = reinterpret_cast<const IMAGE_LOAD_CONFIG_DIRECTORY*>(base + directory.VirtualAddress);
            if (config->Size < offsetof(IMAGE_LOAD_CONFIG_DIRECTORY, GuardFlags) + sizeof(DWORD))
            {
                return false; // struttura vecchia, senza GuardFlags: niente XFG
            }
            constexpr DWORD kXfgEnabled = 0x00800000; // IMAGE_GUARD_XFG_ENABLED
            return (config->GuardFlags & kXfgEnabled) != 0;
        }

        // Sostituisce una voce di una vtable con hook; original riceve la funzione di prima PRIMA dello scambio (una chiamata che
        // arriva subito dopo trova già l'originale). Idempotente.
        template <typename Fn>
        bool PatchEntry(void** vtable, size_t slot, void* hook, std::atomic<Fn>& original, PatchedEntry& patched)
        {
            if (patched.entry)
            {
                return true; // già nostro (anche se intanto un altro si è messo sopra: riscrivere la voce farebbe un giro senza fine)
            }
            void** entry = vtable + slot;
            void* const current = *entry;
            if (ModuleHasXfg(current) || ModuleHasXfg(vtable))
            {
                g_blocked = true;
                XPX_MLOG(L"Agganci: XFG attivo nel modulo della classe, vtable non toccata (schede verticali non disponibili).");
                return false;
            }
            original.store(reinterpret_cast<Fn>(current));
            DWORD protection = 0;
            if (!VirtualProtect(entry, sizeof(void*), PAGE_READWRITE, &protection))
            {
                XPX_MLOG(L"Agganci: VirtualProtect non riuscita (%lu).", GetLastError());
                return false;
            }
            const bool swapped = InterlockedCompareExchangePointer(entry, hook, current) == current;
            DWORD ignored = 0;
            VirtualProtect(entry, sizeof(void*), protection, &ignored);
            if (swapped)
            {
                patched.entry = entry;
                GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, reinterpret_cast<LPCWSTR>(entry), &patched.module);
            }
            return swapped;
        }

        // La stessa cosa a partire da un oggetto (la sua interfaccia abi).
        template <typename Fn>
        bool PatchSlot(void* abi, size_t slot, void* hook, std::atomic<Fn>& original, PatchedEntry& patched)
        {
            return PatchEntry(*static_cast<void***>(abi), slot, hook, original, patched);
        }

        // Rimette la funzione originale nella voce, se è ancora la nostra. La funzione originale resta in original: una chiamata
        // già entrata nel nostro aggancio la usa ancora.
        template <typename Fn>
        bool RestoreSlot(PatchedEntry& patched, void* hook, std::atomic<Fn> const& original)
        {
            void** const entry = patched.entry;
            if (!entry)
            {
                return true;
            }
            void* const restored = reinterpret_cast<void*>(original.load());
            DWORD protection = 0;
            if (!restored || !VirtualProtect(entry, sizeof(void*), PAGE_READWRITE, &protection))
            {
                XPX_MLOG(L"Agganci: voce della vtable non ripristinabile (%lu).", GetLastError());
                return false;
            }
            const bool ours = InterlockedCompareExchangePointer(entry, restored, hook) == hook;
            DWORD ignored = 0;
            VirtualProtect(entry, sizeof(void*), protection, &ignored);
            if (!ours)
            {
                XPX_MLOG(L"Agganci: la voce della vtable non è più la nostra (un altro aggancio sopra): la mod non si scarica.");
                return false;
            }
            const HMODULE module = patched.module;
            patched = {};
            if (module)
            {
                FreeLibrary(module);
            }
            return true;
        }

        bool InstallOnThisThread()
        {
            try
            {
                // Istanze nostre, mai in un albero: servono solo per arrivare alle vtable delle classi.
                muxc::TabView tabView;
                const auto overrides = tabView.as<mux::IFrameworkElementOverrides>();
                const bool template_ =
                    PatchSlot(winrt::get_abi(overrides), kOnApplyTemplateSlot, reinterpret_cast<void*>(&OnApplyTemplateHook), g_onApplyTemplate, g_templateEntry);

                muxc::TabViewItem item;
                const auto peer = muxap::FrameworkElementAutomationPeer::CreatePeerForElement(item);
                const std::wstring peerType = peer ? std::wstring(winrt::get_class_name(peer)) : L"-";
                const auto peerOverrides = peer ? peer.try_as<muxap::IAutomationPeerOverrides>() : nullptr;
                const bool automation = peerOverrides &&
                                        PatchSlot(winrt::get_abi(peerOverrides), kGetAutomationControlTypeCoreSlot, reinterpret_cast<void*>(&GetControlTypeHook),
                                                  g_getControlType, g_controlTypeEntry);
                XPX_MLOG(L"Agganci: OnApplyTemplate di TabView %s, GetAutomationControlTypeCore di %s %s.", template_ ? L"installato" : L"NON installato",
                         peerType.c_str(), automation ? L"installato" : L"NON installato");
                return template_ && automation;
            }
            catch (...)
            {
                XPX_MLOG(L"Agganci: errore 0x%08X.", static_cast<unsigned>(winrt::to_hresult()));
                return false;
            }
        }

        UINT InstallMessage()
        {
            static const UINT message = RegisterWindowMessageW(L"VTabsExplorer.Mod.InstallDiscovery");
            return message;
        }

        std::atomic<int> g_installResult{ -1 }; // -1 nessuna risposta, 0 fallito, 1 riuscito

        LRESULT CALLBACK InstallProc(int code, WPARAM wParam, LPARAM lParam)
        {
            const auto* message = reinterpret_cast<CWPSTRUCT const*>(lParam);
            if (code == HC_ACTION && message && message->message == InstallMessage() && g_installResult.load() == -1)
            {
                g_installResult = InstallOnThisThread() ? 1 : 0;
            }
            return CallNextHookEx(nullptr, code, wParam, lParam);
        }

        // Isola XAML dell'intestazione: figlia DesktopChildSiteBridge visibile più in alto, escluse le nostre.
        HWND HeaderIsland(HWND main)
        {
            HWND best = nullptr;
            LONG bestTop = LONG_MAX;
            for (HWND child : interop::DirectChildren(main))
            {
                if (!IsWindowVisible(child) || interop::ClassOf(child) != L"Microsoft.UI.Content.DesktopChildSiteBridge" ||
                    GetPropW(child, interop::kPanelProp) || GetPropW(child, interop::kNavBarProp))
                {
                    continue;
                }
                const RECT rect = interop::RectInClientOf(child, main);
                if (rect.top < bestTop)
                {
                    bestTop = rect.top;
                    best = child;
                }
            }
            return best;
        }
    }

    bool Installed()
    {
        return g_installed.load();
    }

    bool Blocked()
    {
        return g_blocked.load();
    }

    bool Install(HWND window, Callback callback)
    {
        g_callback = callback;
        std::scoped_lock lock(g_installLock);
        if (g_installed.load())
        {
            return true;
        }
        if (g_blocked.load())
        {
            return false;
        }
        const DWORD thread = GetWindowThreadProcessId(window, nullptr);
        if (!thread || thread == GetCurrentThreadId())
        {
            return false;
        }
        // Il lavoro va fatto sul thread della finestra (XAML è legato al suo thread): un gancio WH_CALLWNDPROC solo su quel
        // thread, poi un messaggio nostro mandato alla finestra; il gancio lo vede prima della finestra.
        g_installResult = -1;
        // hMod NULL: un thread di questo processo e la funzione nel nostro codice (con il modulo, user32 lo caricherebbe di
        // nuovo per il thread, e quel riferimento in più terrebbe la DLL nel processo dopo "Esci").
        const HHOOK hook = SetWindowsHookExW(WH_CALLWNDPROC, InstallProc, nullptr, thread);
        if (!hook)
        {
            XPX_MLOG(L"Agganci: SetWindowsHookEx non riuscita (%lu).", GetLastError());
            return false;
        }
        DWORD_PTR ignored = 0;
        SendMessageTimeoutW(window, InstallMessage(), 0, 0, SMTO_BLOCK | SMTO_ABORTIFHUNG, 5000, &ignored);
        UnhookWindowsHookEx(hook);
        const bool ok = g_installResult.load() == 1;
        g_installed = ok;
        return ok;
    }

    bool Uninstall()
    {
        std::scoped_lock lock(g_installLock);
        g_callback = nullptr; // un aggancio già in corso non presenta più nulla
        const bool template_ = RestoreSlot(g_templateEntry, reinterpret_cast<void*>(&OnApplyTemplateHook), g_onApplyTemplate);
        const bool automation = RestoreSlot(g_controlTypeEntry, reinterpret_cast<void*>(&GetControlTypeHook), g_getControlType);
        const bool measure = RestoreSlot(g_measureEntry, reinterpret_cast<void*>(&MeasureOverrideHook), g_measureOverride);
        g_installed = false; // (se la tray riparte prima dello scaricamento, le voci rimesse si riagganciano)
        const bool all = template_ && automation && measure;
        XPX_MLOG(L"Agganci: funzioni originali rimesse nelle vtable (%s).", all ? L"tutte" : L"NON tutte");
        return all;
    }

    int InFlight()
    {
        return g_inFlight.load();
    }

    bool Probe(HWND window)
    {
        if (!g_installed.load() || !IsWindow(window))
        {
            return false;
        }
        const HWND island = HeaderIsland(window);
        if (!island)
        {
            return false;
        }
        try
        {
            winrt::com_ptr<IUIAutomation> automation;
            winrt::check_hresult(CoCreateInstance(__uuidof(CUIAutomation), nullptr, CLSCTX_INPROC_SERVER, __uuidof(IUIAutomation), automation.put_void()));
            winrt::com_ptr<IUIAutomationElement> root;
            winrt::check_hresult(automation->ElementFromHandle(island, root.put()));
            VARIANT type{};
            type.vt = VT_I4;
            type.lVal = UIA_TabItemControlTypeId;
            winrt::com_ptr<IUIAutomationCondition> condition;
            winrt::check_hresult(automation->CreatePropertyCondition(UIA_ControlTypePropertyId, type, condition.put()));
            winrt::com_ptr<IUIAutomationElement> found;
            ++g_probes;
            const HRESULT hr = root->FindFirst(TreeScope_Descendants, condition.get(), found.put());
            --g_probes;
            return SUCCEEDED(hr) && found;
        }
        catch (...)
        {
            XPX_MLOG(L"Ricerca della barra delle schede: errore 0x%08X.", static_cast<unsigned>(winrt::to_hresult()));
            return false;
        }
    }

    bool ProbeLayout(HWND window)
    {
        const HWND island = HeaderIsland(window);
        const DWORD thread = GetWindowThreadProcessId(window, nullptr);
        RECT before{};
        if (!g_installed.load() || !island || !thread || thread == GetCurrentThreadId() || IsIconic(window) || !GetWindowRect(island, &before) ||
            before.right - before.left < 100 || IsRectEmpty(&before))
        {
            return false;
        }
        {
            std::scoped_lock lock(g_installLock);
            // Stessa vtable dell'aggancio a OnApplyTemplate, un'altra voce. Resta fino allo scaricamento della mod.
            if (!g_templateEntry.entry || !PatchEntry(g_templateEntry.entry - kOnApplyTemplateSlot, kMeasureOverrideSlot,
                                                      reinterpret_cast<void*>(&MeasureOverrideHook), g_measureOverride, g_measureEntry))
            {
                return false;
            }
        }
        const int width = before.right - before.left;
        const int height = before.bottom - before.top;
        const int nudged = width - MulDiv(2, static_cast<int>(GetDpiForWindow(window)), USER_DEFAULT_SCREEN_DPI); // (sotto 1 DIP XAML non rimisura)
        const auto resize = [island, height](int newWidth) {
            SetWindowPos(island, nullptr, 0, 0, newWidth, height,
                         SWP_NOMOVE | SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_NOACTIVATE | SWP_ASYNCWINDOWPOS);
        };
        g_layoutWaiting = true;
        g_layoutThread = thread;
        resize(nudged);
        const ULONGLONG deadline = GetTickCount64() + 1000;
        while (g_layoutThread.load() && GetTickCount64() < deadline)
        {
            Sleep(5);
        }
        g_layoutWaiting = false; // (non trovata: la presenta comunque l'aggancio al prossimo layout, quando capita)
        // La larghezza torna, a meno che intanto Esplora file non l'abbia cambiata da sé. (Se il thread è occupato e il
        // primo cambiamento è ancora in coda, questo gli va dietro.)
        RECT now{};
        if (GetWindowRect(island, &now) && now.bottom - now.top == height &&
            (now.right - now.left == nudged || now.right - now.left == width))
        {
            resize(width);
        }
        // Solo adesso la barra si presenta: la mod deve partire dalle misure vere di Esplora file.
        muxc::TabView tabView{ nullptr };
        {
            std::scoped_lock lock(g_layoutLock);
            tabView = g_layoutTabView.get();
            g_layoutTabView = nullptr;
        }
        if (tabView)
        {
            Notify(tabView);
        }
        return tabView != nullptr;
    }
}
