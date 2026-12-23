# Changelog

Versions follow [Semantic Versioning](https://semver.org). Release builds are attached to the
[GitHub releases](https://github.com/agungkristd/Kueri/releases) with their SHA-256 checksum.

## 1.1.9

- `Kueri --shots <sqlite> <out dir>` renders the README screenshots from the app itself. The README pictures are refreshed from the current UI.

## 1.1.8

- Uninstall Kueri… also removes the settings and history left by pre-release builds.
- The Apple silicon libraries of the release build are pinned in `arm64-bottles.txt` and checked against it on every build.

## 1.1.7

- The release DMG is a universal build: Kueri, `pg_dump`, `pg_restore` and `psql` run natively on Apple silicon, so Rosetta is no longer needed.
- Settings › Privacy › Uninstall Kueri… deletes connections, settings and query history, moves the app to the Trash and quits. The README lists the same two locations for removal by hand.

## 1.1.6

- Long text values in the Details panel use the same text view as JSON, so a very long value no longer slows every row selection.
- Fixed: scrolling the Details panel could lock the app in a layout loop and end in a crash; each field no longer measures its own width.
- The database switcher reads the database list again each time it opens, so databases created outside Kueri appear.
- Fixed: a new connection tab opened right after the current tab instead of last, so with the first tab active it took the second slot and pushed the other tab along.

## 1.1.5

- Fixed: a details field that fit exactly in its collapsed height still offered Show all.
- Fixed: after running a query, a click on a result row whose index matched the previously selected row left the Details panel empty.

## 1.1.4

- Details panel: enum and boolean fields are pickers; every field has a menu (copy, expand, set
  NULL or empty string, revert; Pretty and Minify for JSON); JSON values show formatted in an
  editor. Values cut off by the panel get a one-click Show all / Show less.
- ⌘Z and ⇧⌘Z undo and redo unsaved cell edits, from the grid or the Details panel.
- A lost connection (sleep, Wi-Fi change, server restart) is detected within about 25 seconds on
  Postgres and shows a Reconnect banner; reconnecting keeps tabs, results and unsaved edits.
  Clicking the selected table again reloads it.
- Database Owner… (Postgres): hand the open database and everything in it — schemas, tables,
  views, sequences, functions, types — to another role, in one transaction.
- Sidebar and Details panel use solid dark backgrounds that don't change when the window loses
  focus; the content column is the lighter one.
- Fixed: expanding a large JSON value froze the app; a cell editor left open overwrote a NULL set
  in Details with the old text on save; Esc leaves a cell editor without a change.

## 1.1.3

- Delete rows from a table: one, or several picked with ⌘- or ⇧-click (Delete key or context menu),
  after a confirmation.
- Foreign-key cells show an arrow that opens the referenced table filtered to that value.
- Click a column header to sort ascending, again for descending; the query is rewritten to match.
- Results of a hand-written single-table `SELECT *` can be edited like a browsed table.
- Choose the grid and editor font (any monospaced family) in Settings, with a live preview.
- Settings is a native preferences window: switching panes no longer redraws or shifts the toolbar.
- ⌘T opens a tab directly; tabs are named after their connection.
- Connections can be reordered by dragging; New Connection sits at the bottom of the list.
- The database switcher (⌘K) opens without delay on servers with many databases.
- The workspace no longer repeats the connection name next to the connection bar; rename from the
  connection list (⇧⌘R).
- A zoomed-out diagram stays centred in the view.
- One sidebar toggle in the workspace toolbar instead of two.
- Faster diagram drawing and lower memory use for large results.

## 1.1.2

- Open source under the MIT License; the DMG now includes the license texts of the libraries it
  bundles (THIRD_PARTY_NOTICES.md).
- Filter the rows of a result (⌘F) without running a new query; edits still go to the right row.
- Syntax colours in the SQL editor.
- Database, table and history search by words in any order ("shop local" finds `shop_local`).
- Alternating rows in the connection list.
- Builds are signed with a stable identity when available, so macOS keeps the Local Network
  permission across updates; LAN connections refused right after launch are retried, and the
  error says what to allow when macOS blocks them.

## 1.1.1

- The connection form fills the window: header on top, fields below, actions along the bottom edge.
- README: limitations for the release build, diagrams, index and SQLite column editing.

## 1.1.0

First release with a downloadable, self-contained DMG.

- Settings (⌘,): theme, grid and editor font sizes, rows per page, result row limit, server-side
  query timeout, startup tabs, history privacy, editable keymap. View › Appearance switches theme.
- TLS for all server types, SSH tunnels, production mode.
- Export / import in every pg_dump format across PostgreSQL versions, TimescaleDB restore mode,
  MySQL/MariaDB dumper, SQLite dump and backup.
- Whole-database diagram with drag, pan and zoom; table details with inline editing of columns and
  indexes, saved together after the SQL is shown.
- Server processes with cancel query and kill connection; create database; connection bar;
  database dropdown; history in the sidebar; Test Connection.
- Fixed: a crash when a query finished while table names were being read; the app opening behind
  other windows; a Redis password sent over unverified TLS.

## 1.0

- Native client for PostgreSQL, MySQL/MariaDB, SQLite and Redis: grid with inline editing, row
  details with JSON, SQL editor with completion, structure view, foreign-key diagram, table actions,
  templates, per-database query history, connection tabs.
