# Changelog

## 1.8.1 — 2026-12-29

- The files of a release are now built by GitHub Actions from the source code in this repository, so anyone can see what
  they are made from. The app works as before.
- The module loaded into File Explorer (`VTabsExplorerMod.dll`) now carries the name, the version and the publisher of the app.
- Fixed: the module contained the paths of the source files on the PC that built it.
- New [code signing policy](README.md#code-signing-policy).

## 1.8.0 — 2026-12-29

- The app now **checks for a new version when it starts**. If there is one, a window says what's new and asks.
  **Update now** downloads and installs it: the app restarts by itself, and your File Explorer windows stay open.
  **Later** asks again at the next start; until then, the first item of the tray menu is "Update to version …". The
  window doesn't take the keyboard away, and it waits while a program is full screen.
- New tray option **Check for updates at startup**, on by default. The check sends nothing about you or your folders
  (see [Privacy](README.md#privacy)); with the option off, the app makes no connection at all.
- Every release now comes with a signed description of its setup: the app installs an update only if that signature and
  the SHA-256 hash of the file are right.
- Older versions can't offer this update: run the setup by hand, one last time.
- The app's executable now names its publisher and the project's page, and is built with Control Flow Guard and CET.
- Fixed: after an update, the module of the previous version could stay in the open windows until File Explorer restarted. The
  app now waits for it to leave, then loads its own.
- Fixed: **Exit** could leave the app's module inside File Explorer: with no window open, or after Windows had unloaded
  one of its own libraries. If the version you have now is already stuck like that, the open windows keep its vertical
  tabs after this update, and a notification asks you to restart the PC (or File Explorer), just this once.
- Fixed: File Explorer could crash, and close all its windows, when a window with several tabs became active while it
  was closing, for example when several windows were closed at once. It's a Windows bug, and it happens without the
  app too; with the vertical tabs or the folders bar on, it doesn't anymore.
- Fixed: File Explorer could slowly take up hundreds of megabytes more memory. In rare cases Windows' accessibility stops
  answering for a window, and from then on every question about its tabs leaves something in memory. The app kept
  asking; now it asks only when the tabs have changed, and less and less often if nothing answers.
- Fixed: in a window like that, the vertical tabs didn't come back when the app was started again or updated.
- Fixed: now and then a folder opened by another program stayed in a window of its own instead of opening in a tab,
  mostly with the PC busy.
- A tab moved to another place in the column is saved in the session at once.
- The vertical tabs and the folders bar appear a couple of seconds sooner after the app starts.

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
