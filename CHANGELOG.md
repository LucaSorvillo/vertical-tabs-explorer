# Changelog

## 1.7.0 — 2026-12-28

- New in the tray menu: **Recently closed windows**. It lists the windows you closed, the latest first: how many tabs
  they had, the names of their folders (the active tab's first) and when you closed them. One click reopens the whole
  window next to the ones already open. With File Explorer closed, only the window you picked opens. The others stay in
  the list.
- After a restart of the PC, the windows of the last session are in the list too, until File Explorer brings them back.
- The app now remembers the last 25 closed tabs **and** the last 15 closed windows. It used to remember 25 entries in
  all, so closing tabs pushed the windows out. Closing the same window twice no longer leaves two copies.

## 1.6.1 — 2026-12-28

- Fixed: **Control Panel could wipe the saved tabs.** Its windows look like File Explorer's to other programs, and the
  app counted them as such. Opened after a restart, Control Panel took the place of the saved session; closed last, it
  was the only thing that came back; and it could stay invisible for up to 10 seconds while the app tried to add tabs
  to it. The app now leaves Control Panel alone, and removes it from what older versions saved.
- Fixed: opening File Explorer after a restart, **before the app had started**, replaced the saved session with that
  window. The saved tabs now come back into it as soon as the app starts. If the app had been closed by hand, the saved
  windows go to the <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd> list instead.

## 1.6.0 — 2026-11-21

- Folders bar: new tray option **Open groups on mouse hover, without clicking** (off by default, right under
  "Navigation pane at the top"). Rest the pointer on a group of the bar for a moment and its list opens without a
  click; it closes when the pointer leaves the bar and the list. A list opened this way doesn't take the keyboard
  focus, and clicking its group keeps it open, as if you had clicked it in the first place.

## 1.5.1 — 2026-11-07

- Fixed: closing the app with **Exit** while a File Explorer window was being dragged, or while its system menu was
  open, could detach the window in the middle of that and make File Explorer crash when it ended. The module now
  waits for the window to be free (as in VTabsNotepad 1.3.0, where testing found this).

## 1.5.0 — 2026-11-07

- **Exit** now removes the app from File Explorer completely: the module puts back everything it changed and
  unloads itself, so nothing of the app stays loaded. Starting the app again brings everything back, tab colors
  included.
- Updates take effect at once: the setup closes the app, the old module leaves and the new one comes in, without
  restarting File Explorer (from this version on).

## 1.4.2 — 2026-11-07

- **Exit** in the tray menu now turns the vertical tabs and the folders bar off in the open windows right away
  (they used to stay until File Explorer restarted). They come back when you start the app again. Uninstalling
  the app does the same.

## 1.4.1 — 2026-11-07

- Folders bar: the text next to a folder dragged in from outside is always the classic "Pin to Quick access", also
  over a group or inside its list (it said "Add to <group>" there).

## 1.4.0 — 2026-11-07

- Folders bar: while you drag a folder in from File Explorer (or the desktop, or another app), stop on a group
  (or on "»") for a moment to open its list, like Chrome's bookmark folders. Then drop the folder exactly where
  you want it in the list, in a subgroup too. The lists close when you drop the folder or drag it away.
- Folders dragged from apps that only offer file paths (another file manager, an editor) are accepted too.

## 1.3.0 — 2026-11-07

- Folders bar: drag a folder from File Explorer (or the desktop, or another app) onto the bar to pin it to Quick
  Access right there, like a link dropped on Chrome's bookmarks bar. Dropped on the middle of a group, it goes into
  the group. A folder already in Quick Access moves there instead. The bar shows a line where the folder will go,
  and "Pin to Quick access" (or "Add to <group>") next to the dragged image. Files aren't accepted, and the dragged
  folder is never moved or copied.

## 1.2.0 — 2026-11-06

- <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd>: the reopened tab comes back in its place, like in VTabsNotepad (with the
  vertical tabs on).
- App icon: the tray icon on a dark tile, for the executable, the setup, the website and the README.
- The tray icon tooltip shows only the app name.

## 1.1.0 — 2026-11-06

- The app follows the Windows display language: Italian if Windows is in Italian, English otherwise. This covers
  the tray menu and notifications, the "Tab color" menu and its colors, the group menus, tooltips and
  accessibility names.
- The setup chooses its language the same way, without asking.
- Documentation and website with English screenshots. The website picks its language from the browser, with
  English as the fallback.

## 1.0.0 — 2026-11-06

First public release.

- Session restore: windows, tabs in order, active tab, positions and tab colors come back when File Explorer
  reopens, also after a restart of the PC. Windows appear complete.
- <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>T</kbd> reopens closed tabs and windows, up to 25, also after restarts.
- Folders opened by other apps go into a tab of the window used last, like links in Chrome.
- "Back to top" button in the file view.
- Vertical tabs in a column from the top of the window, with the title row hidden, the address bar next to
  the window buttons and the header in the title bar color. Drag to reorder, File Explorer's own tab menu,
  tab colors, collapse to icons, resizable width.
- Folders bar: the navigation pane as a bar like Chrome's bookmarks bar, with the Windows 11 context menu,
  drag reordering synced with Quick Access, and groups (nested, hover switching, drag into groups).
- Automatic suspension of the vertical tabs and the folders bar if File Explorer crashes with the module
  loaded.
- Per-user installer (English and Italian), no administrator rights needed. It offers to turn on the vertical
  tabs and the folders bar.
