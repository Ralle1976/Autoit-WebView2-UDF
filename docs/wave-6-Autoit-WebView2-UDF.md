# Wave 6 Summary — Autoit-WebView2-UDF

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Base:** `main @ 3b606b7` (New-Window Policy)
**Date:** 2026-12-08
**Feature:** `NavigationStarting` top-level navigation policy (`_WebView2_SetNavigationPolicy`)

---

## 1. Stand

Der Branch enthält die geforderte Kernfunktion **`NavigationStarting`** — den Abbruch
der Navigation des obersten Dokuments, die letzte offene P2-Lücke aus RAHMENPLAN und
beiden vorigen Handovers:

`_WebView2_SetNavigationPolicy($vWebView2 [, $vPolicy = "deny"])`

- `"deny"` (Vorgabe) — jede Navigation des obersten Dokuments wird abgebrochen, die Seite bleibt
- `"allow"` — die Runtime entscheidet (Verhalten vor dieser Welle)
- Feld von Origins — Zulassungsliste: Schema und Host ohne Groß-/Kleinschreibung, der
  Vorgabe-Port (80, 443) zählt nicht, ein Pfad ist kein Ursprung; ein Eintrag ohne `//`
  ist eine Schema-Regel (`"data"`), die auch Adressen ohne Ursprung erreicht
- Funktionsname/-referenz — `YourFunc($sUri, $bUserInitiated, $bIsRedirected)` entscheidet
  je Navigation; nur ein explizites `True` lässt sie zu

Ein Aufruf registriert das Ereignis einmal je Instanz (`$WV2_EVENT_NAVSTART = 16`) und
wirkt auch auf einem bereits geladenen Dokument. Politik je Prozess wie bei Dialogen und
neuen Fenstern. Eine abgebrochene Navigation endet mit fehlgeschlagenem Ergebnis:
`_WebView2_WaitForNavigation()` meldet `@error = 4`. Bewusst nicht drin:
`FrameNavigationStarting` (dokumentierte Grenze in `SECURITY.md`) und `GetDeferral`.

## 2. Neu und geändert

- `Include/WebView2_Navigation.au3` — das Modul (included von `WebView2_Native.au3`)
- `tests/au3/NavigationSelfTest.au3` — 71 Checks ohne Browser: Politik-Texte, Entscheidung
  jeder Politik, Ursprungs- und Schema-Regeln, Rückruf-Argumente (inkl. Anführungszeichen,
  U+2028, NUL) und abgelehnte Eingaben 1/1 und 1/2 ohne Instanzberührung
- `Examples/Example_NavigationPolicy.au3` + `includes/NavigationPolicy_Page.au3` +
  `includes/NavigationPolicy_Proof.au3` — Demo mit Status-Leiste; `/proof` schreibt
  Bericht und `navigation.png`
- `docs/assets/navigationproof.png` — gerendertes Proof-Bild (x64-Lauf)
- `docs/SPEC_WALL.md` §11, `docs/ACCEPTANCE_TESTS.md` Abschnitt H, `docs/RAHMENPLAN.md`
  (P2 abgeschlossen, Entscheidungen 31–34), `ROADMAP.md`, `README.md`,
  `docs/wiki/API-Reference.md`, `CHANGELOG.md`, `docs/RELEASE_CHECKLIST.md`
- Fix in dieser Welle: `NavigationPolicy_Proof.au3` inkludiert `NavigationPolicy_Page.au3`
  (Au3Check prüft die Datei eigenständig und meldete sonst zwei undefinierte Funktionen);
  `SECURITY.md` trägt jetzt die Grenze „nur oberstes Dokument"; die Release-Checklist
  nennt die gemessenen Zahlen (17 UDF-Dateien, 50 Funktionen, zwölf SelfTests)

## 3. Gates (alle lokal verifiziert, beide Architekturen)

- `run_checks.py` x86 **und** x64: Hygiene 0 Befunde (228 Dateien), Protocol-Check PASSED
  (52 UDF-vtable-Zugriffe, 4 Helper-Zugriffe, 5 Message-IDs), `node --check` 74 Dateien,
  Au3Check 73 Dateien ohne Warnung, Selbsttests 12 Dateien / 689 Checks
- `node tests/run-tests.js`: PASSED — 230 Dateien, 0 Probleme; UDF-Oberfläche 17 Dateien /
  50 Funktionen ↔ 54 README-Zeilen ↔ 50 Wiki-Abschnitte
- Live: `Example_NavigationPolicy.au3 /proof` **48 PASS, exit 0** auf x64 und x86
  (46 Live-Checks + 2 Capture-Checks), Runtime 158.0.4370.61, AutoIt 3.3.16.1
- Ohne Browser: `NavigationSelfTest.au3` **71 PASS, 0 FAIL**

## 4. Messungen (nicht Annahmen, Runtime 158.0.4370.61)

| Messung | Ergebnis |
|---|---|
| Seite fragt selbst eine `data:`-Adresse an (`location.href`) | `NavigationStarting` feuert nie; dreimal gemessen |
| Host bietet dieselbe `data:`-Seite an (`_WebView2_NavigateToString`) | Ereignis feuert einmal; die Adresse im Rückruf ist die `data:`-URL |
| Abgebrochene Navigation, `_WebView2_WaitForNavigation` wartet | `@error = 4`, Rückgabe `False` |
| Zulassungsliste ohne Schema-Regel `"data"` | die eigene `NavigateToString`-Seite wird abgebrochen; mit `"data"` läuft sie |
| Ein Klick von `_WebView2_ClickElement` (untrusted) | die Runtime meldet trotzdem `IsUserInitiated = True` |

## 5. Restlücken

- Release: Tag `v2.1.0`, PR und Antwort auf Issue #1 bleiben für die Maintainer-Freigabe offen
- Roher `_WebView2_ExecuteScript`-Pfad mit verspäteten Antworten — offen (dokumentiert)
- `FrameNavigationStarting` bleibt eine dokumentierte Grenze: ein Rahmen navigiert sein
  eigenes Rechteck und erreicht die Richtlinie nie

## 6. Zusammenfassung

- **Geänderte Dateien:** 18 gegen `main @ 3b606b7` (11 geändert, 7 neu)
- Die letzte offene P2-Kernfunktion ist umgesetzt und auf x86 wie x64 live verifiziert
  (statische Prüfungen, Self-Test, Live-Proof).
