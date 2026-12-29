# <img src="docs/assets/icon-128.png" alt="" width="40" height="40"> Vertical Tabs for File Explorer

**Chrome-style vertical tabs for Windows 11 File Explorer**, plus a folders bar like Chrome's bookmarks bar
(with groups), session restore, tab colors and <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd>.

**English** · [Italiano](README.it.md) · [Website](https://lucasorvillo.github.io/vertical-tabs-explorer/) ·
[Download](https://github.com/LucaSorvillo/vertical-tabs-explorer/releases/latest)

![File Explorer with the tabs in a column on the left and a folders bar at the top](docs/assets/explorer-hero.png)

VTabsExplorer is a small tray app for File Explorer. Some features work entirely from the outside:

- it remembers your windows and tabs and reopens them;
- <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd> reopens closed tabs, and the tray menu lists the windows you closed;
- folders opened by other apps go into a tab;
- a "back to top" button appears in long folders.

The **vertical tabs** and the **folders bar** go further: while the app runs, a module loaded into File
Explorer rebuilds the tab strip as a column and the navigation pane as a bar. Under the hood they are still
File Explorer's own tabs, menus and commands.

> [!NOTE]
> The app speaks the language of Windows: Italian if the Windows display language is Italian, English
> otherwise. The setup does the same.

## Features

### Vertical tabs

![Switching and reordering tabs](docs/assets/explorer-tabs.gif)

- **A column from the top of the window**, like the vertical tabs in Chrome and Edge. The empty title row is
  hidden: the address bar moves up next to the window buttons, and the window buttons are as tall as the
  address bar.
- **One frame around the folder.** The address bar and the command bar take the color of the title bar, the
  same as the column.
- **Same look as File Explorer's tabs**: icon and title, with the native font and colors. Follows the light and
  dark theme.
- **Click** to switch, **middle-click** or **X** to close, **+** for a new tab.
- **Drag to reorder.** The real tabs move too.
- **Right-click**: File Explorer's own tab menu (close, close others, close to the right, duplicate), plus
  **Tab color**.
- **Collapse** to icons with the button at the top. **Resize** by dragging the divider (double-click resets
  it). Width and state apply to all windows.

| Tab colors | Collapsed |
| --- | --- |
| ![The "Tab color" menu](docs/assets/explorer-tab-color.png) | ![Collapsing and expanding the column](docs/assets/explorer-collapse.gif) |

**Tab colors** are the colors of Chrome's tab groups. A color belongs to the tab, not to the folder: it
follows the tab when you reorder it or browse to another folder. It is saved with the session, and comes back
with it and with <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd>.

### Folders bar, with groups like Chrome's bookmark folders

![Groups: click, move to another group, open a subgroup, open a folder](docs/assets/explorer-groups.gif)

The navigation pane becomes a bar under the command bar, like Chrome's bookmarks bar. It works with or
without the vertical tabs.

- **The same items as the navigation pane**, in the same order and with the same icons: Home, Gallery,
  OneDrive, your Quick Access folders, This PC, Network, Linux... Items that don't fit go into the **»**
  list.
- **Click** opens the folder in the current tab. **Middle-click** (or <kbd>Ctrl</kbd>+click) opens it in a new
  tab.
- **Right-click** shows the **Windows 11 context menu**, the same one as the navigation pane, with "Show more
  options" for the classic menu.
- **Drag your Quick Access folders** to reorder them. The order is Windows' own: the navigation pane, Home
  and the taskbar jump list follow it.
- **Drag a folder from File Explorer** (or from the desktop, or another app) **onto the bar** to pin it to
  Quick Access right there, like a link dropped on Chrome's bookmarks bar. Drop it on the middle of a group to
  put it in that group, or stop on the group for a moment: its list opens, and you can drop the folder exactly
  where you want it, in a subgroup too (the same for the "»" list). Files aren't accepted, and the folder
  itself isn't moved or copied. Windows lists at most 50 Quick Access folders, and the bar shows the same ones.
- **Groups**: collect folders and other groups, nested as deep as you like.
  - Click a group to open its list. Once a list is open, hovering another group switches to it at once, like
    in Chrome. With **Open groups on mouse hover** in the tray menu (off by default), resting the pointer on a
    group for a moment opens its list without a click; it closes when the pointer leaves the bar and the list.
  - Middle-click a group to open all its folders in new tabs.
  - Right-click a group for "Open all", "New group…", "Rename…" and "Delete group".
  - Groups exist only in the bar: the folders stay in Quick Access.
- When the navigation pane is turned off (**View** › **Show** › **Navigation pane**), the bar is hidden too.

| Nested groups | Right-click on a folder |
| --- | --- |
| ![A group with a subgroup open](docs/assets/explorer-groups.png) | ![The Windows 11 context menu on a folder of the bar](docs/assets/explorer-context-menu.png) |

**Drag a folder onto a group** and stop for a moment: the group opens, and you can drop the folder exactly
where you want it. This works from the bar, from a group's list, from one group to another, and for folders
dragged in from File Explorer.

![Dragging a folder into a group](docs/assets/explorer-drag-group.gif)

### Your windows and tabs come back

File Explorer forgets everything when you close it, restart it or restart the PC. VTabsExplorer remembers
the session continuously:

- every window, its tabs **in order**, the active tab, the tab colors;
- the **position and size** of each window, maximized included.

When you open File Explorer again, the windows come back:

- If File Explorer opens on its start folder, that window becomes the first one of the session, and the others
  reopen where they were.
- If an app opens a specific folder ("Show in folder"), that folder stays the active tab and the session's
  tabs are added next to it.
- If you open File Explorer right after a restart, before the app has started, the tabs come back as soon as it
  starts.

Control Panel isn't part of the session: opening or closing it never changes your tabs.

Each window **appears complete**: it stays invisible while its tabs are built, then shows up all at once
(about 0.3 s more for each extra tab). Folders that no longer exist are skipped. **Reopen the last session
now** in the tray menu brings everything back on request.

### Reopen closed tabs (<kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd>)

![Closing a tab and reopening it](docs/assets/explorer-reopen.gif)

Like in a browser: the closed tab comes back **in its place**, with its color, and becomes the active tab
(with the vertical tabs on; otherwise it comes back at the end of the tab list). If you closed a whole window,
the whole window comes back, with all its tabs. Press again to go further back, through the last 25 tabs and the
last 15 windows. The history survives restarting File Explorer, the app or the PC.

The shortcut is taken only while a File Explorer window is active, so other apps (your browser, for example)
keep it.

### Pick a closed window from a list

![The list of recently closed windows in the tray menu](docs/assets/explorer-closed-windows.png)

**Recently closed windows** in the tray menu lists the last 15 windows you closed, the latest first, like
the history menu of Chrome. Each line says how many tabs the window had, the names of its folders (the active
tab's first) and when you closed it. One click reopens the whole window: tabs, active tab, colors, position and
size.

- The windows already open stay as they are. With File Explorer closed, only the window you picked opens, and
  the others stay in the list.
- After a restart of the PC, the windows of the last session are in the list too, until File Explorer brings
  them back.
- A window that only showed File Explorer's start folder isn't listed: there is nothing to reopen.

### Folders opened by other apps go into a tab

When another app opens a folder while File Explorer is open, the folder arrives as a **new tab** of the window
you used last, like links in Chrome. This covers "Show in folder" buttons, desktop shortcuts and Start
search. If the app wanted to show a file, the file is selected.

<kbd>Ctrl</kbd>+<kbd>N</kbd>, "Open in new window", <kbd>Win</kbd>+<kbd>E</kbd> and the taskbar icon still open
new windows.

### Back to top

![The back-to-top button](docs/assets/explorer-back-to-top.gif)

When you scroll down a folder, a round button with an arrow fades in at the bottom right. One click scrolls
back to the top without taking the focus away from File Explorer.

## Requirements

- Windows 11, 64-bit (x64), 22H2 or later (the File Explorer with tabs).
- Developed and tested on Windows 11 26H2 (build 26300). The vertical tabs and the folders bar rely on File
  Explorer's internal user interface, so a Windows update may break them. See [Safety](#safety) and
  [Limitations](#limitations).

## Installation

1. Download `VTabsExplorer-<version>-setup.exe` from the
   [latest release](https://github.com/LucaSorvillo/vertical-tabs-explorer/releases/latest).
2. Run it. No administrator rights are needed: it installs into `%LOCALAPPDATA%\Programs\VTabsExplorer`.
   Like the app, the setup follows the Windows language (Italian or English). It offers to:
   - start the app with Windows (needed to restore your folders after a restart);
   - turn on the vertical tabs;
   - turn on the folders bar.
3. The app starts in the notification area (tray). The vertical tabs and the folders bar appear in the
   File Explorer windows right away.

> [!IMPORTANT]
> The installer isn't code-signed yet ([code signing policy](#code-signing-policy)), so Windows SmartScreen may show
> "Windows protected your PC". Click **More info** › **Run anyway**. For the vertical tabs and the folders bar, the app
> loads a module into File Explorer: some security software may flag that behavior. The source code is all here:
> GitHub builds the files of every release from it, and you can build them yourself.

## Updates

![The window that offers a new version](docs/assets/explorer-update.png)

When the app starts, it checks whether there is a new version. If there is one, a window says what's new and asks:

- **Update now** downloads the new version (about 2.5 MB) and installs it. The app restarts by itself, and a
  notification confirms the version. Your File Explorer windows stay open: the vertical tabs and the folders bar go away for a few
  seconds, then come back.
- **Later** (or the X) closes the window. The app asks again the next time it starts. Until then, the first item of
  the tray menu is **Update to version …**.

The window doesn't take the keyboard away from what you are doing, and it waits while a program is full screen. If you
don't want the check, turn off **Check for updates at startup** in the tray menu.

An update runs only if it is the published one: every release comes with a signed description of its setup, and the app
checks that signature and the SHA-256 hash of the file before starting it.

Versions up to 1.7.0 don't have the check. Update them by hand, one last time: run the setup of the
[latest release](https://github.com/LucaSorvillo/vertical-tabs-explorer/releases/latest) over them. If a notification then
says that the open windows still have the old vertical tabs, restart the PC (or File Explorer) once.

## Usage

Everything is in the tray menu (right-click the icon):

![Tray menu](docs/assets/explorer-tray-menu.png)

| Menu item | Default |
| --- | --- |
| Update to version … | (when there is a new one) |
| Reopen your folders when File Explorer opens | on |
| Reopen the last session now | (when no window is open) |
| Recently closed windows | (when there are any) |
| Back-to-top button in the file view | on |
| Reopen closed tabs with Ctrl+Shift+T | on |
| Folders opened by other apps go into a tab (like Chrome) | on |
| Vertical tabs (column on the left) | chosen in the setup |
| Navigation pane at the top (folders bar) | chosen in the setup |
| Open groups on mouse hover, without clicking (folders bar) | off |
| Start with Windows | chosen in the setup |
| Check for updates at startup | on |
| Open settings and log folder | |
| Exit | |

Turning off the vertical tabs or the folders bar brings back File Explorer's normal tab strip and navigation
pane right away. **Exit** removes the app from File Explorer completely: every open window goes back to normal at
once, and nothing of the app stays loaded. Everything comes back, tab colors included, when you start the app again.

The app also accepts a few command-line options: `--restore-now`, `--reopen-tab`, `--exit`.

## Safety

The module that draws the vertical tabs and the folders bar runs inside `explorer.exe`, which also hosts the
taskbar and the desktop. So:

- Every event handler is guarded, and no exception leaves the module's code.
- The tray app watches every File Explorer process that has the module. If one ends with a crash code, the
  vertical tabs and the folders bar are **suspended at once**: a notification says so, and the module isn't
  loaded again until you turn the feature back on from the tray menu.
- **Exit** unloads the module: it first puts back everything it changed in File Explorer (windows, hooks, its
  threads), and leaves only when nothing of it is still in use. If something is (a menu of the bar still open,
  for example), it waits and tries again. Turning a feature off only restores File Explorer's normal interface.
  An update takes effect at once too: the setup closes the app, the old module leaves, the new one comes in.

Session restore, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd>, the list of closed windows, folders in tabs and the
back-to-top button don't load anything into File Explorer.

## Privacy

- The app sends nothing about you, your files or your folders: no telemetry, no accounts. It uses the network only for
  updates: when it starts, it asks GitHub for the latest version, telling it just the app's name and version, and it
  downloads the setup if you choose **Update now**. As with any download, GitHub sees your IP address. You can turn
  the check off in the tray menu; then the app makes no connection at all.
- It never reads the content of your files. It stores folder paths, because it needs them to reopen your
  windows.
- Everything stays in `%LOCALAPPDATA%\VTabsExplorer`:
  - `settings.ini`: the tray menu options, the column width and state.
  - `session.txt`: the open windows (folders of their tabs, positions, tab colors).
  - `closed.txt`: the last 25 closed tabs and the last 15 closed windows (folder paths, and when they were closed).
  - `navbar-groups.json`: the groups of the folders bar.
  - `colors\`: tab colors exchanged between the tray app and the module.
  - `logs\`: diagnostic logs. They contain folder paths: have a look before sharing them in an issue.
  - `runtime\`: a copy of the module loaded into File Explorer, so the app can be updated while File Explorer
    runs.
  - `update\`: the setup of a new version, only while it is being downloaded and installed.
  - `tray-exited.txt`: there only while the app is closed with **Exit**, so the open windows know to go back to
    normal.

## Code signing policy

The releases aren't code-signed yet. The plan is to have them signed by the SignPath Foundation, which does it for free for
open source projects. If the project is accepted: Free code signing provided by [SignPath.io](https://signpath.io/),
certificate by [SignPath Foundation](https://signpath.org/).

- **What gets signed**: the app, its module and the setup, and only the ones that
  [GitHub Actions](https://github.com/LucaSorvillo/vertical-tabs-explorer/actions/workflows/build.yml)
  builds from the source code in this repository. The files of every release since 1.8.1 are built that way.
- **Committer, reviewer and approver**: [LucaSorvillo](https://github.com/LucaSorvillo). Changes proposed by others are
  reviewed before they are merged, and every release is approved by hand before it is signed.
- **Privacy**: see [Privacy](#privacy). The only connection the app makes is the update check described there, which you
  can turn off.

## How it works

`VTabsExplorer.exe` follows File Explorer windows and tabs from the outside with the shell's COM interfaces
(`IShellWindows`, `IWebBrowser2`). It saves them and rebuilds windows and tabs when needed. While a window is
being rebuilt it is "veiled": layered with zero opacity, so it stays in the taskbar but can't be seen until all
its tabs are ready.

For the vertical tabs and the folders bar, it loads `VTabsExplorerMod.dll` into `explorer.exe`
(`CreateRemoteThread` + `LoadLibraryW`). Inside File Explorer, the module finds each window's WinUI 3 tab bar
by hooking a few virtual methods of the XAML runtime, without the XAML diagnostics API. It then builds the
column and the bar in its own XAML islands. The column is bound to File Explorer's tabs, and the bar reads the
same items as the navigation pane. `IAutomaticDestinationList` keeps the order of your Quick Access folders in
sync with Windows. The Windows 11 context menu is shown through the same presenter that the navigation pane
uses.

The details are in [ARCHITECTURE.md](ARCHITECTURE.md). The full development notes (in Italian) are in
[DESIGN-NOTES.it.md](DESIGN-NOTES.it.md).

## Building from source

You need:

- Windows 11 x64.
- Visual Studio 2022 or later with **Desktop development with C++**: MSVC x64, Windows SDK with C++/WinRT,
  CMake and Ninja (all included in the workload).
- [Inno Setup 6](https://jrsoftware.org/isinfo.php), only for the installer.

```powershell
.\build.ps1                     # Release build in build\bin (restarts the tray app if it is running)
.\build.ps1 -Config Debug       # debug build
.\build.ps1 -Installer          # Release build, plus the installer in dist\
```

The first build downloads the official Windows App SDK and WebView2 packages from nuget.org (about 100 MB), checks their
SHA-256 and keeps only their metadata (`.winmd`), from which it generates the C++/WinRT projections. No Microsoft file is
copied into the repository. [GitHub Actions](.github/workflows/build.yml) builds every change in the same way.

A copy you build yourself doesn't check for updates and has no such option in its menu: only an installed one does.

`tools\test\Run-Tests.ps1` and the scripts in `tools\test\vertical-tabs` are the automated tests. They put the
app in a test mode that only handles the windows they open on their own test folders; the vertical-tabs tests
also run in a separate `explorer.exe` process. Your own windows stay untouched.

## Uninstall

**Settings** › **Apps** › **Installed apps** › **Vertical Tabs for File Explorer** › **Uninstall**. The
uninstaller closes the tray app, so open windows go back to File Explorer's normal tabs right away, and asks
whether to delete the settings and saved data too.

## Limitations

- The vertical tabs and the folders bar depend on how File Explorer is built inside, which a Windows update
  can change. If something looks wrong, turn the feature off from the tray menu, and please
  [open an issue](https://github.com/LucaSorvillo/vertical-tabs-explorer/issues) with your Windows version
  (<kbd>Win</kbd>+<kbd>R</kbd> › `winver`).
- x64 only.

## Related

[Vertical Tabs for Notepad](https://github.com/LucaSorvillo/vertical-tabs-notepad): the same vertical tabs
for the Windows 11 Notepad.

## License

[MIT](LICENSE). This project isn't affiliated with or endorsed by Microsoft. Windows and File Explorer are
trademarks of Microsoft Corporation.
