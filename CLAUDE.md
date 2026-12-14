# Unpaged

Read `README.md` and `docs/RELEASE.md` first.

- Privacy is the product: never add a network entitlement, a networking API, analytics or crash reporting that sends data. `scripts/check.sh` fails if the app gets a network entitlement.
- Layout analysis belongs in `Unpaged/Extraction/Reflower.swift`, which stays free of PDFKit and AppKit so it can be unit tested. Add a test in `UnpagedTests` for every heuristic change.
- When extraction output changes, raise `Book.formatVersion` so cached books are rebuilt.
- Run `scripts/check.sh` before calling work done.
