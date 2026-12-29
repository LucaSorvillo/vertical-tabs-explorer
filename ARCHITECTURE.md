# Architecture

A technical overview of VTabsExplorer. The complete development notes, with the reasons behind each choice,
are in [DESIGN-NOTES.it.md](DESIGN-NOTES.it.md) (Italian). Code comments are in Italian too.

## Overview

```
VTabsExplorer.exe (tray app)                          explorer.exe
├─ Worker thread: session, restore, Ctrl+Shift+T,     ├─ File Explorer windows (CabinetWClass)
│  folders from other apps → tabs                     │  ├─ WinUI 3 header: tabs, address bar,
├─ Veil: hides windows while they are rebuilt         │  │  command bar (XAML islands)
├─ Back to top: own layered window over the view      │  └─ tab content: DirectUI view, nav pane
├─ Hotkey: Ctrl+Shift+T while Explorer is active      │
└─ ModManager ── CreateRemoteThread + LoadLibraryW ─► └─ VTabsExplorerMod.dll (optional)
   (only with vertical tabs / folders bar on)            ├─ Discovery: vtable hooks → each TabView
                                                         ├─ VerticalTabs + WindowLayout + header
                                                         └─ NavBar: folders bar and groups
```

The tray app works from the outside with documented shell APIs. Only the vertical tabs and the folders bar
need code inside `explorer.exe`. With the default Windows settings, that is the same process that hosts the
taskbar and the desktop, so the module has extra safety measures.

## Tray app (`src`)

| File | Role |
| --- | --- |
| `main.cpp` | Tray icon and menu (with the list of recently closed windows), settings, "start with Windows", command line (`--restore-now`, `--reopen-tab`, `--exit`, `--exit --keep-mods`, `--inject-pid <pid>`; the setup adds `--updated` or `--update-failed` after an update). |
| `Worker.cpp` | The real work, on its own thread, because calls into File Explorer are cross-process and can be slow. Tracks live windows and saves the session on every change. Restores the session when File Explorer is reopened. If other windows are already open when the app starts, the saved session isn't overwritten: it comes back into the open window when it is older than the running `explorer.exe` (a restart), and goes to the stack of closed windows otherwise. Keeps the stack of closed tabs (25) and windows (15), shared by <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd> and the tray menu. The menu gets a ready-made list of the closed windows and sends back the number of the chosen one, not its position, so it still works if the stack changes while the menu is open. Moves folders opened by other apps into a tab. |
| `Explorer.cpp` | Shell COM wrapper: `IShellWindows` / `IWebBrowser2` to read windows and tabs, open a tab (the window's "new tab" command, then `Navigate2`), activate and place windows. The order of the tabs is only in the XAML tab bar, so it's read with UI Automation, and only when it may have changed: the module puts a number on the window (`kTabsVersionProp`) that changes when a tab appears, disappears or moves. Without the module, at most every 20 s, and only if the user has touched the mouse or the keyboard. A bar that doesn't answer is asked less and less often, down to once every 30 minutes (see [Finding the tab bars](#finding-the-tab-bars-without-xaml-diagnostics-discoverycpp)). |
| `ControlPanel.cpp` | Tells Control Panel windows apart. They have the same class as File Explorer's (`CabinetWClass`) and an entry in `IShellWindows`, but no tab bar, and Windows hosts them all in a separate `explorer.exe` started with `/factory,{5BD95610-9434-43C2-886C-57852CC8A120}` (`CLSID_ControlPanelProcessExplorerHost` in the registry). The check reads that command line, so it works from the moment a window is created. Every other file asks `IsFileExplorerWindow` instead of checking the class. |
| `Session.cpp` | `session.txt` and `closed.txt`: versioned text formats, written atomically. A closed tab keeps the position it had (`window tabs at N`), and every closed entry says when it was closed (`closed <seconds since 1970>`). Unknown lines are skipped, so an older version can read a newer file. |
| `Veil.cpp` | Makes a window invisible without removing it from the taskbar (`WS_EX_LAYERED`, opacity 0) while it is rebuilt. A WinEvent hook on File Explorer's process catches new windows before they are seen. |
| `BackToTop.cpp` | The back-to-top button: a small layered window that never takes the focus. It reacts to `EVENT_OBJECT_CONTENTSCROLLED` from the file view and reads the position with the UI Automation `ScrollPattern`. |
| `Hotkey.cpp` | <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd> is registered only while a File Explorer window is in the foreground. |
| `ModManager.cpp`, `Injector.cpp` | Load the module into the `explorer.exe` processes that have windows, only when the feature is on. Every process with the module is watched: if it ends with an NTSTATUS error code, the feature is suspended (`Enabled=0`, `Suspended=1`) and the user is told. |
| `Updater.cpp`, `UpdateDialog.cpp` | The check for a new version when the app starts, the window that offers it, download and installation (see [Updates](#updates-updatercpp-updatedialogcpp)). |
| `TabColorFiles.cpp` | Exchanges tab colors with the module through files in `colors\`: the module publishes the live colors, and the tray app sends the colors to apply to reopened tabs. For a tab reopened with <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd> the file also says where to move it (`move=from,to`): File Explorer can only add a tab at the end, so the module moves it back with the same reorder the column uses. |
| `Common.cpp`, `Settings.cpp`, `ModShared.h` | Paths, test mode, `settings.ini`, constants shared with the module (such as the color keys). |

The module DLL is copied to `%LOCALAPPDATA%\VTabsExplorer\runtime\<stamp>\` before being loaded, so the
installed file is never locked by File Explorer. The copy gets its final name only when it is complete and on disk.

## Updates (`Updater.cpp`, `UpdateDialog.cpp`)

These files are identical in VTabsExplorer and VTabsNotepad. What differs (name, repository, data folder, language)
comes from `main.cpp` in `vtupdate::App`.

- **Check.** 15 s after the tray app starts, a thread asks for
  `https://github.com/<repository>/releases/latest/download/update.txt`. It uses WinHTTP asynchronously, so closing the app
  or cancelling a download never waits for the network. The `User-Agent` is `VTabsExplorer/<version>`; nothing else is sent.
  With no network, or with an answer that isn't valid, it tries again after 1, 3, 10, 30 and 60 minutes, then at the
  next start. Only an installed copy checks (`unins000.exe` next to the executable). The running version is the one in the
  executable's own resources.
- **`update.txt`** is attached to every release: app, version, name, size and SHA-256 of the setup, one line of news in
  English and in Italian, and as its last line an ECDSA P-256 signature of everything above. The public key is in
  `Updater.cpp`. The private key is in the Windows key store of the PC that publishes, never in the repository or on
  GitHub, so somebody who got into the GitHub account couldn't make the app install anything. A file with a wrong
  signature, of the other app, or with something after the signature is discarded.
- **Window.** A dialog with standard Windows controls, so the keyboard, screen readers and scaling work, painted in light
  or dark. It comes to the front without being activated. It waits while a program is full screen
  (`SHQueryUserNotificationState`), and a mutex shared by the two apps (`Local\VTabs.UpdatePrompt`) shows one window at
  a time. It runs on its own thread.
- **Installation.** The setup is saved in `update\` in the data folder. Its hash is computed through a handle that stays
  open, without write sharing, until the setup has started: the file that runs is the file that was checked. The setup runs
  with `/VERYSILENT /UPDATE=1 /DIR=<the app's folder>`. With `/UPDATE=1` it leaves the options, the Start menu and "start with
  Windows" alone. It sends `--exit` to the app, then waits, for 2 minutes at most, for its mutex and until the executable
  and the module can both be replaced. Only then does it copy the files and start the new version with `--updated`, which
  shows a notification. If it can't, it changes nothing and starts the previous version again with `--update-failed`. With either
  option the app waits for a previous tray app that is still closing.
- **Module.** Every tray app ends up with its own module in the open windows. When it starts, it compares the paths of the
  modules already loaded with its own copy in `runtime\`. If one belongs to another version, it leaves (or creates)
  `tray-exited.txt` until that module has gone (three readings in a row, because a module list can be unreadable for a
  moment). Then it deletes the file and injects its own (`ModManager::TurnModsOn`). It usually takes less than a second. A
  module still there after 30 s can't leave (75 s if it isn't working in any window: up to 1.7.0 it then looks for the file
  once a minute). It goes back to work, and a notification asks to restart the PC or File Explorer.
- **Hardening.** The tray app reads data from the network, so its executable is built with Control Flow Guard and marked as
  compatible with the processor's shadow stack (CET). The module isn't: it runs inside File Explorer, under its rules.
- **Publishing.** The files of a release are the ones that GitHub Actions builds from the commit on `main`, tested and
  published as they are. `tools\New-UpdateFile.ps1 -NotesEn … -NotesIt …` writes `dist\update.txt` for that setup and signs
  it, on the PC that has the key. With the setup installed and running, `tools\Watch-Defender.ps1` then watches Microsoft
  Defender for 40 minutes: the verdict of its online service comes minutes after a new file is first seen, and a scan on the
  PC doesn't predict it. The release is prepared as a draft with both files attached, then published, so nobody finds it
  half ready.
- **Tests.** `tools\test\Test-Update.ps1` installs a test copy with another name and `AppId`, lowers its version number and
  serves `update.txt` and the setup from a local server. `dev-update.txt` in the data folder gives the app its port: the
  address is always `127.0.0.1`. The signature is still checked, and test files have a different first line, which the app
  refuses from GitHub.

## Module (`src/mod`)

### Finding the tab bars without XAML diagnostics (`Discovery.cpp`)

The XAML diagnostics API (`InitializeXamlDiagnosticsEx`, used by VTabsNotepad) keeps strong references to the
roots of every XAML island. In File Explorer, that kept every closed window alive forever. Instead, the module
replaces a few slots in vtables shared by all instances of a class (public WinRT interfaces, stable ABI):

- `IFrameworkElementOverrides::OnApplyTemplate` of `TabView`: every new tab bar announces itself on its own
  thread, before it appears;
- `IAutomationPeerOverrides::GetAutomationControlTypeCore` of `TabViewItemAutomationPeer`: for windows that
  were already open, a UI Automation search makes File Explorer call this method on the window's thread, and
  the module walks from the peer to the tab and its bar. Outside such a search, the hook does nothing;
- `IFrameworkElementOverrides::MeasureOverride` of `TabView`, only if that search finds nothing. Because of a bug in
  Windows' `UIAutomationCore.dll`, a window can stop answering UI Automation for good. `ProbeLayout` then makes the
  header island 2 DIP narrower for a moment: XAML measures its content again, and the tab bar announces itself. The
  module starts working on it when the island has its own width back.

The module holds a reference to every DLL where it has replaced something. If File Explorer unloaded one, the entry would
go with it and the module could never leave.

### Window (`VerticalTabs.cpp`, `WindowLayout.cpp`, `UnifiedHeader.cpp`)

- **The column**: a `ListView` in the module's own `DesktopWindowXamlSource`, bound to the native
  `TabViewItem`s. It handles switching, closing, new tab, drag reordering on the real tabs, File Explorer's own
  tab menu with the "Tab color" submenu, collapse and width. The native strip stays alive but hidden.
- **Layout**: the column runs from the top of the window. The header island is raised by the height of the
  title row, so the address bar sits next to the window buttons. The content and the navigation pane are moved
  to the right of the column.
- **Header in the title bar color**: File Explorer's background brushes of the address and command bars are
  overridden by zero-length "hold" animations. The original values stay underneath and keep following the
  theme; stopping the animations restores them exactly.
- `CaptionButtons.cpp`: own minimize/maximize/close buttons, as tall as the address bar. The DWM buttons are
  hidden with the undocumented `0x10000` flag of `SetWindowThemeAttribute(WTA_NONCLIENT)`. The new buttons are
  a layered child window drawn with Direct2D, with `HTMAXBUTTON` hit-testing so that Snap layouts still work.
- `Glass.cpp`: File Explorer extends the frame into the client area down to the bottom of its header. With
  the title row hidden, that would make the top of the content lighter. A hook in the delay-load import table
  of `ExplorerFrame.dll` caps the top margin at the content.
- XAML islands ignore `WM_NCHITTEST`, so the empty caption areas are window-region holes that let the frame
  answer as a title bar.

### Folders bar (`NavBar.cpp`, `NavItems.cpp`, `NavOrder.cpp`, `NavGroups.cpp`, `ModernMenu.cpp`, `MenuArray.cpp`)

- `NavItems`: reads the top-level items of the navigation pane the way File Explorer composes them. Those are
  the Desktop items pinned to the namespace tree, sorted by `SortOrderIndex`, plus the pinned Quick Access
  folders. The reading runs on a worker thread, again when the shell reports changes, and produces icons at the
  pixel sizes each window needs.
- `NavBar`: the bar (WinUI buttons in the module's island), the **»** overflow list, the group lists, and
  dragging. A drag can move across lists and groups: it is polled with `GetCursorPos`/`GetAsyncKeyState`,
  because WinUI pointer capture belongs to the input site that got the press, and a closed popup drops its
  input. With a list open from the bar, the bar's buttons don't get the pointer (light-dismiss layer), so a
  16 ms timer (`OnSwitchTimer`) reads the cursor and switches to the group under it. With the tray option
  **Open groups on mouse hover** (`[NavBar] HoverOpen`), `PointerEntered` on a group of the bar starts a 300 ms
  timer, and the list opens with `FlyoutShowMode::Transient`: it doesn't take the focus, and WinUI lets the input
  over the island through to the bar (`OverlayInputPassThroughElement` = the root). The same timer closes it when
  the cursor stays away from the bar and the lists for 400 ms, on a click elsewhere, or when the window loses the
  foreground. A press on the group's own button would light-dismiss the list and the click would reopen it: the
  `Closing` event cancels that close, and a `ShowAt` with `Standard` turns the list into a clicked one.
- `NavOrder`: moving a pinned folder calls `IAutomaticDestinationList::PinItem`, so Windows' own order (the
  navigation pane, Home, the jump list) is the bar's order read depth-first through the groups.
- `NavDrop`: folders dragged from outside (File Explorer, the desktop, other apps). The bar's island registers an
  OLE drop target (`RegisterDragDrop`). Only folders count: `SFGAO_FOLDER` without `SFGAO_STREAM`, so no files and
  no `.zip` archives. The target reuses the bar's own drag logic (`HitTestScreen`, `ShowTarget`). The effect is
  always `DROPEFFECT_LINK` (or `COPY`), never `MOVE`, so the source never moves the folder. `IDropTargetHelper`
  keeps Windows' drag image, with a `CFSTR_DROPDESCRIPTION` text. New folders are pinned with `PinItem` before
  the next pinned folder (`NavItems::PinFolders`), then placed like a bar drag once the next reading includes them.
  Apps that only offer paths (`CF_HDROP`) work too. Stopping on a group (or on "»") opens its list, as in a bar
  drag. While the list is open, its popup window (`Microsoft.UI.Content.PopupWindowSiteBridge`, owned by the main
  window) gets the same drop target. Going from the bar into a list, Windows sends `DragLeave` and then
  `DragEnter`, and the drag goes on. From another thread or process the data object arrives as a different COM
  object each time, so a `DragEnter` right after a `DragLeave` counts as the same drag. The drag ends 200 ms after
  it leaves the bar and the lists, unless the pointer stays right next to them with the button down. The lists
  close then, and after a drop.
- `NavGroups`: one store per process, immutable versioned snapshots, saved to `navbar-groups.json`.
- `ModernMenu`: the Windows 11 context menu, opened the way the navigation pane opens it, through the
  "File Explorer Context Menu" presenter of `Windows.UI.FileExplorer.dll`. These interfaces are undocumented
  and were rebuilt from Microsoft's public symbols. If any step fails, the classic menu is shown instead.
- `MenuArray`: merges the item's menu with its folder background menu without duplicate verbs, like the
  navigation pane does. Used for the classic menu and its "Move to group" items.

### Robustness

- Every event handler toward the XAML runtime is wrapped: no exception leaves the module's code.
- Turning a feature off restores File Explorer's interface; the module stays loaded.
- **A window that closes doesn't get `WM_ACTIVATE`** (`t_closing` in `WindowLayout.cpp`). While `WM_CLOSE` destroys the tabs
  one by one, the window can become active, because the one in front has just closed too. `explorerframe.dll` then sends a
  message to every tab in its list, including the ones already gone, and the whole `explorer.exe` crashes. It's a Windows
  bug: `Test-CloseRace.ps1 -NoMod` shows it without the module.
- **Exit** (tray menu or `--exit`, which the installer uses too) leaves `tray-exited.txt` in the data folder
  after the tray app's last session save. A crash or the end of the Windows session doesn't create it, and
  `--exit --keep-mods` (build and test scripts) exits without it. The module watches the folder. When the file
  appears, it turns everything off (`ModSettings::Load`, without touching `settings.ini`) and then removes
  itself (`ModCore::TryUnload`, `Lifetime.h`):
  1. If a modal loop of ours is open (the classic menu, a question), it waits: our code is on that thread's stack.
  2. Every window is detached on its own UI thread, as if closed but restoring everything. Tab colors, which
     only live in memory, are handed over as a "pending" colors file.
  3. The vtable hooks (`discovery::Uninstall`) and the import hook (`glass::Uninstall`) get their original
     entries back. If an entry isn't ours anymore (another hook on top), the module stays.
  4. It waits until no call is inside our hooks (counters), then for one turn of every window thread's message
     loop.
  5. The `NavItems` thread stops, dropping its shell notifications, window, class and shell objects.
  6. The C++/WinRT module lock must reach zero. It counts every live object of ours, XAML event delegates
     included, and `MenuArray`, the hand-written COM class, takes part too.
  7. The window classes are unregistered.
  8. Finally `FreeLibraryAndExitThread`.

  Any step that can't complete makes it try again on the next turn (at most 5 s). Meanwhile the module stays,
  switched off. The tray app deletes the file when it starts (after waiting for a module of another version to leave,
  see [Updates](#updates-updatercpp-updatedialogcpp)) and injects the module again: one injector at a
  time per process (`Local\VTabsExplorer.Inject.<pid>` around "loaded? then inject"), so the DLL never has two
  references. Thread hooks of our own process pass `hMod = NULL` (with the module, user32 would hold one more).
  Every 5 s it checks that tracked processes still have the module.
- **Work never nested in our own code** (`ThreadWork` in `ModCore.cpp`, since 1.5.1). The dispatcher can run a
  queued job while the window thread is inside our code: a modal loop under our subclass (the window being dragged,
  its system menu), or a `SendMessage` to another thread. Detaching a window there would destroy objects that code
  still uses when the loop ends. Before running, each job of the module walks its own stack
  (`RtlCaptureStackBackTrace`): if the module appears below the current call, the job runs again 100 ms later from
  the message loop. A detach job left over from an earlier attempt does nothing if the tray started again in the
  meantime.
- Test mode (`dev-filter.txt`, `dev-windows.txt` in the data folder) restricts the tray app and the module to
  the windows opened by the tests. `mod-command.txt` accepts test commands addressed to one window. `dev-mod.txt` turns
  parts of the module off when it's loaded (`nouia`: open windows are found through the layout only).

## Languages

The texts the user sees (tray menu and notifications, the "Tab color" menu and the color names, the group menus,
the rename box, tooltips, accessibility names) exist in English and Italian. `UiItalian()` in `ModShared.h` reads
`GetUserDefaultUILanguage()` once per process, in the tray app and in the module: Italian if the Windows display
language is Italian, English otherwise (changing it requires signing out). `Tr(english, italian)` picks the text.
The XAML markup is written in Italian; in English, the user-facing attribute values are replaced before
`XamlReader::Load`. Logs stay in Italian. The installer chooses its language the same way (Inno Setup detects the
UI language; `ShowLanguageDialog=no`, English first).

## Data files

All in `%LOCALAPPDATA%\VTabsExplorer`: `settings.ini`, `session.txt`, `closed.txt`, `navbar-groups.json`,
`colors\`, `logs\`, `runtime\`, `update\` while a new version is being installed, and `tray-exited.txt` while the app is
closed with Exit. The [README](README.md#privacy) lists what each one contains.

## Build and tests

- `build.ps1` loads the Visual Studio x64 environment, generates the projections and builds with CMake + Ninja
  into `build\bin`. It also restarts the tray app if it was running. With `-Installer` it makes the setup too.
- `tools\Make-Icon.ps1` draws the app icon, the tray icon on a dark tile, into `src\VTabsExplorer.ico` (used by the
  executable and the setup) and into the PNGs of the website and the README.
- `tools\Generate-Projections.ps1` runs `cppwinrt.exe` on the Windows SDK and on the metadata (`.winmd`) of the official
  Windows App SDK packages, at fixed versions and with their SHA-256 checked. The version is the one of the runtime that
  `explorer.exe` loads; public interfaces don't change afterwards, so the same code works with later runtimes. Nothing is
  read from what is installed on the PC: every machine generates the same code.
- The version number is written only in `installer\VTabsExplorer.iss`: CMake reads it from there and puts it into the app and the
  module (`Version.h`).
- `.github\workflows\build.yml` builds the app, the module and the setup on a machine hosted by GitHub, at every push to
  `main` and for every pull request. `tools\Test-Package.ps1` then checks that the three files have the same name, publisher
  and version, and that the app and the module contain no path of the PC that built them.
- `installer\VTabsExplorer.iss` is the Inno Setup script: per-user install, no admin rights, English and
  Italian. It offers to turn on the vertical tabs and the folders bar.
- `tools\test` contains the end-to-end tests:
  - `Run-Tests.ps1`: session, restore, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd>, back to top;
  - `Test-ClosedWindows.ps1`: the list of recently closed windows, through the real tray menu;
  - `Test-OpenInTabs.ps1`: folders opened by other apps;
  - `Test-ControlPanel.ps1`: Control Panel windows, and windows already open when the app starts;
  - `Test-Update.ps1`: updates, from the window to the installation, with a local server;
  - `vertical-tabs\*.ps1`: the module, in a separate `explorer.exe`, with the user's windows isolated.

  They test the build in `build\bin`. If another copy is running (the installed one), `Use-BuildTray` in `TestKit.ps1` puts
  the build in its place, and `Start-UserTray` brings the other one back at the end.
- `tools\stackdump`: prints live thread stacks of a process with symbols, for hangs. A thread is suspended only while its
  registers and stack are copied.
