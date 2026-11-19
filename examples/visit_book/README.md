# Visit Book

Counts how many times each player has visited the server, greets them by name as they join, and
writes the whole book out as a spreadsheet file for the host. It's small on purpose: it shows how a
server mod keeps its own data as plain files the host can open, read, and change.

- `Sql.run` keeps the visits in the mod's own SQLite file, `data/visit_book-sql.sqlite`, with
  values always passed as `:name` places, never written into the SQL.
- `Files.read` reads `data/visit_book/greeting.txt`, a line the host writes with any text editor
  (like `Good to see you`). Change it while the server runs: the next player who joins sees it.
- `visits_export` in the server window writes `data/visit_book/visits.csv` with `Files.write`, for
  the host to open in a spreadsheet.

Everything stays in the server's data folder on the host's computer. See the Files, Sql, and Your
server's data pages on the modding site.
