# Wave 5 Handover — Autoit-WebView2-UDF

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Branch:** `fleet/job-mxejpc3u-62c0de`
**Base:** `fleet/job-mxdz1x7t-4e0474` (steht auf `fleet/job-mxdq855e-bb7271` `151c7dc`,
`main @ ce92398`)
**Datum:** 2026-12-08
**Job:** `job-mxejpc3u-62c0de` (PR-Readiness: Restlücke #1 der Wellen 3/4 umgesetzt)

---

## 1. Stand

Der Branch enthält alles der Kette wave-3 (Skript-Dialoge) und wave-4 (Test, Audit,
Visual-Proof). Keine Meta-Welle: umgesetzt ist die geforderte Kernfunktion
**`NewWindowRequested`** — die Restlücke #1 beider Handover-Doks und RAHMENPLAN P2:

`_WebView2_SetNewWindowPolicy($vWebView2 [, $vPolicy = "deny"])`

- `"deny"` (Vorgabe) — das Fenster entsteht nie, `window.open()` liest `null`
- `"allow"` — die Runtime entscheidet (Verhalten vor dieser Welle)
- `"browser"` — eine Web-Adresse (http/https, ohne Anführungszeichen, Leerraum oder
  Steuerzeichen, max. 2048 Zeichen) öffnet im Systembrowser, alles andere bleibt drin
- Funktionsname/-referenz — `YourFunc($sUri, $bUserInitiated)` entscheidet je Anfrage;
  nur ein explizites `True` öffnet, alles andere blockiert

Ein Aufruf registriert das Ereignis einmal je Instanz (`$WV2_EVENT_NEWWINDOW = 8`) und
funktioniert auch auf einem Dokument, das schon navigiert hat. Politik pro Prozess wie
bei den Dialogen. Bewusst nicht drin: `put_NewWindow` und `GetDeferral` (synchrones API,
im Modul dokumentiert).

## 2. Neu

- `Include/WebView2_NewWindow.au3` — das Modul (included von `WebView2_Native.au3`)
- `tests/au3/NewWindowSelfTest.au3` — 57 Checks ohne Browser: Texte, Entscheidungen je
  Politik, Rückruf-Argumente zeichengleich (inkl. Anführungszeichen, U+2028, NUL),
  abgelehnte Eingaben 1/1 und 1/2 ohne Instanzberührung
- `Examples/Example_NewWindow.au3` + `includes/NewWindow_Page.au3` +
  `includes/NewWindow_Proof.au3` — Arbeitsbank-Demo mit Mess-Readout; `/proof` schreibt
  Bericht und `newwindow.png`
- `docs/assets/newwindow-proof.png` — gerendertes Proof-Bild (x64-Lauf)
- README (Feature, API, Usage, Troubleshooting), Wiki-API-Referenz, CHANGELOG,
  RAHMENPLAN P2 „erledigt", ROADMAP-Backlog-Eintrag entfernt

## 3. Gates (alle lokal verifiziert, beide Architekturen)

- `run_checks.py` x86 **und** x64: Hygiene 0 Befunde (220 Dateien), Protocol-Check
  PASSED (47 vtable-Zugriffe, Claims gepaart), `node --check` 74 Dateien, Au3Check 68
  Dateien ohne Warnung, Selbsttests 11 Dateien / 618 Checks
- `node tests/run-tests.js`: PASSED — UDF-Surface-Zeilen decken die neue Funktion ab
- Live: `Example_NewWindow.au3 /proof` **30 PASS, exit 0** auf x64 und x86; Stichprobe
  `Example_ScriptDialogs.au3 /proof` bleibt bei 51 PASS (keine Regression)
- Messung, nicht Annahme: die Runtime meldet auch den untrusted Klick des
  `_WebView2_ClickElement`-Helpers als `IsUserInitiated = True` (SDK 1.0.3650.58) —
  der Proof prüft das gemessene Verhalten

## 4. Restlücken

- `NavigationStarting` abbrechen (RAHMENPLAN P2) — offen
- roher `_WebView2_ExecuteScript`-Pfad mit verspäteten Antworten — offen (dokumentiert)
- Release: Tag, PR und Publikation warten auf Tango-GO (kein Auto-Merge, kein Publish)

## 5. Fleet

- **Geänderte Dateien:** 13 gegen den Wave-4-Branch (7 geändert, 6 neu)
- **Commit-SHA:** siehe `fleet_complete_job` (Branch `fleet/job-mxejpc3u-62c0de`)
- **Produktreife:** ehrlich **68 % → 73 %** (Ledger 62 %): neue Kernfunktion komplett
  messbar verifiziert (statisch, Self-Test, live x86+x64); offen bleiben
  `NavigationStarting`, roher Script-Pfad und das Release selbst
