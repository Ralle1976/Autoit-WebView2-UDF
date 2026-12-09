# Wave 7 Handover — Autoit-WebView2-UDF (Frame-Richtlinie & Script-Warteschlange)

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Branch:** `fleet/job-mxfn8e2j-b95e2f`
**Base:** `main @ ec14460` (alle früheren Wellen sind gemergt)
**Datum:** 2026-12-09
**Job:** `job-mxfn8e2j-b95e2f`

> Zur Nummerierung: der Fleet-Auftrag nennt diese Etappe „Wave 4" und verlangt eine
> Notiz `wave-4-Autoit-WebView2-UDF.md`. Diese Datei existiert bereits und dokumentiert
> eine frühere, inhaltlich andere Etappe (`job-mxdz1x7t-4e0474`, Erzeugung und zwei
> Instanzen). Sie wurde **nicht** überschrieben; diese Notiz setzt die repo-eigene
> Zählung fort (`wave-2` … `wave-6`).

---

## 1. Stand

Zwei der offenen Punkte aus dem Auftrag sind als Produktfortschritt umgesetzt, nicht als
Doku:

| Umfang | Was jetzt gilt | Vorher |
|---|---|---|
| Frame-Navigation | `_WebView2_SetFrameNavigationPolicy()` entscheidet über jede Navigation eines Rahmens: `"deny"` (Vorgabe), `"allow"`, Zulassungsliste, Rückruf. Eigenes Modul `WebView2_FrameNavigation.au3` | Ein Rahmen navigierte sein eigenes Rechteck und erreichte die Richtlinie des obersten Dokuments nie (dokumentierte Grenze in `SECURITY.md`) |
| Script-Warteschlange | Jeder `ExecuteScript`-Aufruf hat ein eigenes Handler-Objekt (das seine Anfragenummer trägt) und eine eigene Zeile. Eine verspätete Antwort landet in der Zeile des Aufrufs, der aufgegeben hat, und wird verworfen | Ein gemeinsamer Handler und ein gemeinsames Flag: die verspätete Antwort eines Scripts wurde als Ergebnis des nächsten Aufrufs ausgegeben |
| Asynchroner Rückruf | `_WebView2_ExecuteScriptAsync()` ruft `$fCallback` mit `($sResult, $bSuccess)`; ein `$fCallback`, das keine Funktion ist, wird mit Fehler 4 abgelehnt | Der Parameter war dokumentiert als „wird nie aufgerufen" |
| Guard-Fehler | Der Guard `If $fCallback <> 0` verglich einen Text numerisch mit 0 und lief bei Namen nie; jetzt typgeprüft | Ein undefinierter Funktionsname wurde akzeptiert |

Der Guard-Fehler fiel erst im Live-Lauf auf: der Selbsttest prüfte ihn nicht, die
Korrektur ist jetzt in `ScriptQueueSelfTest.au3` abgedeckt und mutiert worden.

## 2. Geänderte Dateien

Gegen `main @ ec14460`: 23 Dateien, 9 neue und 14 geänderte, 2158 Zeilen dazu und
245 entfernt.

| Datei | Art | Inhalt |
|---|---|---|
| `Include/WebView2_FrameNavigation.au3` | **neu** | Die Rahmen-Richtlinie: `add_FrameNavigationStarting` (Index 17), eigener Handler, Entscheidung über `__WV2NAV_DecideFor` |
| `Include/WebView2_ScriptQueue.au3` | **neu** | Anfragen, Handler-Objekte mit Nummer, Antwort, Warten, Verwerfen |
| `Include/WebView2_Execute.au3` | geändert | Öffentliche Funktionen über die Warteschlange; `ExecuteScriptAsync` ruft den Rückruf; Fehler 4 mit HRESULT in `@extended` |
| `Include/WebView2_Callbacks.au3` | geändert | Der Script-Handler und `_WV2CB_WaitForScript` sind entfernt (sie liegen in der Warteschlange); der tote Poll auf `WV2Helper_GetScriptResult` ist weg |
| `Include/WebView2_Navigation.au3` | geändert | `__WV2NAV_DecideFor` als gemeinsame Entscheidung, `_WV2NAV_ReadArgs` und `_WV2NAV_Cancel` als gemeinsame Argumentlesung; `__WV2NAV_Decide` bleibt als Wrapper mit `SetError` |
| `Include/WebView2_Events.au3`, `Include/WebView2_Native.au3` | geändert | Ereignis-Bit `FRAMENAVSTART = 32`, Include des neuen Moduls |
| `tests/au3/FrameNavigationSelfTest.au3`, `tests/au3/ScriptQueueSelfTest.au3` | **neu** | 37 + 35 Prüfungen ohne Browser |
| `Examples/Example_FrameNavigation.au3`, `Examples/Example_ScriptQueue.au3` | **neu** | Live-Demos mit `/proof`, Bericht und Bild |
| `tests/lib/page-rules-tests.js` | geändert | Die Regel „nur eine Antwort mit Label zählt" prüft jetzt die neue Form (die Warteschlange hält fremde Antworten fern, das Label ist die zweite Linie) |
| `docs/assets/framenavigation-proof.png`, `docs/assets/scriptqueue-proof.png` | **neu** | Gerenderte Nachweise der Endläufe |
| `README.md`, `docs/wiki/API-Reference.md`, `SECURITY.md`, `CHANGELOG.md`, `ROADMAP.md`, `docs/SPEC_WALL.md` (§12), `docs/ACCEPTANCE_TESTS.md` (Abschnitt I), `docs/RELEASE_CHECKLIST.md` | geändert | Oberfläche, Grenzen, Zahlen |

## 3. Gates (alle grün, lokal verifiziert)

| Gate | Kommando | Ergebnis |
|---|---|---|
| Hygiene (Secrets/Pfade/AI-Artefakte) | `python scripts/run_checks.py` | **PASSED** — 0 Findings über 236 Dateien |
| Protocol vs. WebView2 SDK 1.0.3650.58 | `python scripts/check_protocol.py` | **PASSED** — 53 UDF-VTable-Zugriffe, 4 Helfer-Zugriffe, 5 Message-IDs, 8 DllCall-Signaturen, 3 Helfer-DLLs |
| JS-Syntax | `node --check` (via run_checks.py) | **PASSED** — 74 Dateien |
| AutoIt-Syntax | `run_checks.py --au3check <Au3Check.exe>` | **PASSED** — 79 Dateien |
| AutoIt-Selbsttests | `run_checks.py --au3check … --autoit3 <AutoIt3.exe>`, dann mit `AutoIt3_x64.exe` | **PASSED** — 14 Dateien, 761 Prüfungen, x86 und x64 |
| Öffentlicher Safety-Scan | `node tests/run-tests.js` | **PASSED** — 239 Dateien, 0 Probleme |
| Offline-Suite | via run-tests.js | **PASSED** — 13 Bridge + 11 Injection + 17/6/9 Page + 3 CSP, 0 fehlgeschlagen |
| Docs/UDF-Oberfläche | via run-tests.js | 19 UDF-Dateien, 51 Funktionen ↔ 55 README-Zeilen ↔ 51 Wiki-Abschnitte |

## 4. Live-Nachweis (WebView2 Runtime 158.0.4370.61, AutoIt 3.3.16.1)

| Nachweis | x64 | x86 |
|---|---|---|
| `Example_FrameNavigation.au3 /proof` | Exit 0, 17 PASS | Exit 0, 17 PASS |
| `Example_ScriptQueue.au3 /proof` | Exit 0, 21 PASS | Exit 0, 21 PASS |
| `Example_LiveSmoke.au3` | Exit 0, 16 PASS | — |
| `Example_PageInteraction.au3 /proof` | Exit 0, 121 PASS | — |
| `Example_ScriptDialogs.au3 /proof` | Exit 0, 51 PASS | — |
| `Example_NavigationPolicy.au3 /proof` | Exit 0, 48 PASS | — |
| `Example_TwoInstances.au3 /proof` | Exit 0, 82 PASS | — |
| `Example_WebMessage.au3 /proof` | callback=116, poll=115 | — |
| `Example_ScriptInjection.au3 /proof` | Exit 0 | — |

Die sieben bestehenden Beispiele laufen über den geänderten Script-Pfad und bleiben bei
ihren dokumentierten Zahlen.

**Messungen der neuen Beispiele**

| Messung | Ergebnis |
|---|---|
| Rahmen navigiert zu einer `data:`-Seite, Richtlinie `"allow"` | Ereignis feuert, Rahmen lädt, Nachricht des Rahmens kommt an |
| Dieselbe Navigation, Richtlinie `"deny"` | Ereignis feuert, Rahmen lädt nicht, keine Nachricht in 1,5 s |
| Zulassungsliste `["data"]`, Adresse `https://frame-proof.invalid/x` | abgebrochen |
| Rahmen-Richtlinie `"deny"`, das oberste Dokument navigiert | Das oberste Dokument navigiert weiter, `_WebView2_WaitForNavigation()` meldet Erfolg |
| Script läuft 800 ms, Zeitlimit 200 ms | `@error = 4`, `@extended = 0`, Anfrage bleibt offen |
| Nächster Aufruf danach | antwortet `"OWN"`, nie `"LATE"`; drei Aufrufe nach drei Zeitüberschreitungen antworten jeder für sich |
| Asynchroner Aufruf mit Rückruf | Rückruf einmal gerufen, mit Ergebnis und `True` |

## 5. Rot-Belege (die Prüfungen schlagen zu)

| Prüfung | Gegen eine kaputte Kopie | Ergebnis |
|---|---|---|
| `ScriptQueueSelfTest.au3` | Antwort geht in die neueste Zeile statt in die der Anfrage | 2 FAIL („die verspätete Antwort erreicht die wartende nicht", „die nächste Anfrage räumt die Zeile ab") |
| `FrameNavigationSelfTest.au3` | Rahmen-Politik liest die des obersten Dokuments | 15 FAIL |
| `ScriptQueueSelfTest.au3` | Guard wieder `$fCallback <> 0` | 2 FAIL (undefinierter Name, Name mit Klammern) |

Jede Mutation wurde gegen eine Kopie geprüft, die sich vom Original unterscheidet
(`diff -rq` meldet die Datei).

## 6. Restlücken für die nächste Welle

1. **Bildprüfung:** die beiden neuen Proof-Bilder sind über ihre Pixel (Tokens der
   `DESIGN.md`) und über das Readout geprüft, das die Prüfungen in die Seite schreiben.
   Ein Betrachter mit Bildeingabe hat sie nicht gesehen — auf diesem Knoten war kein
   solches Modell registriert (`mimo-visionary`: Provider fehlt). Nachzuholen.
2. **Rahmenname:** `add_FrameNavigationStarting` übergibt das WebView2 als Absender, nicht
   den Rahmen. Eine Richtlinie, die Rahmen unterscheiden muss, braucht
   `ICoreWebView2Frame::add_NavigationStarting` und die Rahmenliste — bewusst nicht
   gebaut.
3. **Anfragen ohne Antwort:** eine Zeile bleibt für die Prozesslaufzeit, weil die Runtime
   den Zeiger des Handler-Objekts noch halten kann. Die UDF hat keinen Weg, sie zu
   befreien; `_WV2SQ_Pending()` macht die Zahl sichtbar.
4. **Rückruf asynchron:** die Antwort kommt, sobald die UDF Nachrichten pumpt. Ein
   Skript, das in einer eigenen Schleife wartet und die UDF nicht aufruft, bekommt sie
   nie. Ein öffentliches „pumpe einmal" fehlt.
5. **Freigabe der Handler-Objekte:** die Antwort eines Skripts gibt sein Objekt frei; die
   gemeinsamen Handler (Rahmen, Navigation, Dialoge, Nachrichten) leben für den Prozess.
   `remove_FrameNavigationStarting` wird nicht gerufen.
6. **Geteilte Politiken:** Rahmen-Richtlinie, Navigations-Richtlinie, Dialog- und
   Neufenster-Richtlinie gelten je Prozess; die letzte gewinnt für alle Instanzen.
7. **Release:** Tag `v2.1.0`, PR und die Antwort auf Issue #1 warten auf die Freigabe der
   Maintainer; ältere `fleet/*`-Branches aufräumen.

## 7. Merge-Vorschlag

```
git checkout main && git merge --no-ff fleet/job-mxfn8e2j-b95e2f
```

Danach `docs/RELEASE_CHECKLIST.md` prüfen, PR öffnen, Tag `v2.1.0` nach Freigabe.

---

## Beleg-Kurzfassung (für Orchestrator/Hub)

- **Stand:** zwei Kernfunktionen umgesetzt und live verifiziert — die Richtlinie für
  Frame-Navigationen und die Warteschlange, die verspätete Script-Antworten vom nächsten
  Aufruf fernhält; dazu der asynchrone Rückruf und ein Guard-Fehler, der dabei auffiel.
- **Gates:** alle grün, beide Architekturen; 14 Selbsttests mit 761 Prüfungen; 19
  UDF-Dateien, 51 Funktionen.
- **Live:** zwei neue Beispiele je x64 und x86 mit Exit 0 (17 und 21 PASS), sieben
  bestehende Beispiele unverändert bei ihren Zahlen.
- **Rot-Belege:** drei Mutationen, jede schlägt an.
- **Produktreife:** ehrlich **76 % → 81 %** (geschätzt): die letzte dokumentierte
  Kernlücke der Navigation ist geschlossen und der rohe Script-Pfad ist sicher; offen
  bleiben der Rahmenname, die Freigabe der Handler-Objekte, ein öffentlicher Pump und das
  Release selbst.
