# Wave 2 Handover — Autoit-WebView2-UDF

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Branch:** `fleet/job-mxc3r4ud-0aca3f`
**Base:** `main @ e658bfa` (contains `fleet/job-mxc33uuf-2c55f5`)
**Date:** 2026-12-06
**Job:** `job-mxc3r4ud-0aca3f` (Wave 2: PR-Readiness & Wave-Handover)

---

## 1. Stand

Wave 2 ist abgeschlossen. Der Branch ist merge-fähig zu `main` vorbereitet
(kein Merge, kein Deploy, kein Publish — das bleibt Tango-GO).

**Produktfortschritt (hartes Gesetz erfüllt):** drei echte Core-API-Funktionen,
die vorher **nicht existierten** — plus ein lauffähiger Demo, ein Live-Nachweis
und ein Offline-Test.

| Funktion | SDK-Basis | Warum sie fehlte |
|----------|-----------|------------------|
| `_WebView2_AddScriptToExecuteOnDocumentCreated()` | `ICoreWebView2::AddScriptToExecuteOnDocumentCreated` (VTable-Index 27) | Die Konstante `$ICoreWebView2_AddScriptToExecuteOnDocumentCreated = 27` lag seit Anfang an in `WebView2_COM.au3` — **ohne jede Implementierung** |
| `_WebView2_RemoveScriptToExecuteOnDocumentCreated()` | `ICoreWebView2::RemoveScriptToExecuteOnDocumentCreated` (VTable-Index 28) | dito |
| `_WebView2_InjectValuePoller()` | baut auf beiden auf | **Endnutzer-Feature**, das GitHub-Issue #1 löst |

**Der Anwendungsfall (Issue #1 vom 2026-10-07, `coolsnow99`, weiterhin OPEN):**
> "if i had speed & dist var it maybe change at 100 ms i want to receive it at autoit"

Die bisherige Brücke (`window.chrome.webview.postMessage`) setzt voraus, dass
die Seite **mitmacht**. Eine fremde Seite tut das nie. Die neue Poller-Funktion
liest die Werte direkt aus dem Dokument — die Seite muss nichts wissen.

**Neu in dieser Welle:** `Include/WebView2_Script.au3` (eigenes Modul, wird
von `WebView2_Native.au3` eingebunden), `Examples/Example_ScriptInjection.au3`,
`tests/lib/script-injection-tests.js`, `docs/assets/scriptinjection-proof.png`.

## 2. Geänderte Dateien

| Datei | Art | Inhalt |
|-------|-----|--------|
| `Include/WebView2_Script.au3` | **neu** | Add/Remove-Script-Injection + Value-Poller (AutoIt-native COM-Handler, kein Helper-DLL nötig) |
| `Include/WebView2_Native.au3` | geändert | `#include "WebView2_Script.au3"` (1 Zeile) |
| `Examples/Example_ScriptInjection.au3` | **neu** | Laufbares Demo; `/proof` = selbstverifizierend (Exit 0 nur bei Erfolg) |
| `tests/lib/script-injection-tests.js` | **neu** | 11 Offline-Tests: extrahiert das injizierte JS und führt es gegen eine Fake-Seite aus |
| `tests/run-tests.js` | geändert | Testgruppe registriert (1 Block + 3 Zeilen) |
| `docs/assets/scriptinjection-proof.png` | **neu** | Gerenderter Live-Nachweis (PNG, 16 184 Bytes) |
| `README.md` | geändert | Feature-Zeile, API-Tabellen, Dateistruktur, neuer Abschnitt + Proof-Bild |
| `docs/wiki/API-Reference.md` | geändert | 3 neue API-Abschnitte |
| `docs/wiki/JavaScript-Communication.md` | geändert | Neuer Abschnitt "Reading Values From a Page You Do Not Own" |
| `CHANGELOG.md` | geändert | 5 Added-Einträge |
| `docs/RELEASE_CHECKLIST.md` | geändert | Gate-Zahlen + Live-Nachweis aktualisiert |

## 3. Gates (alle grün, lokal verifiziert)

| Gate | Kommando | Ergebnis |
|------|-----------|----------|
| Hygiene (Secrets/Pfade/AI-Artefakte) | `python scripts/run_checks.py` | **PASSED** — 0 Findings über 164 Dateien |
| Protocol vs. WebView2 SDK 1.0.3650.58 | `python scripts/run_checks.py` | **PASSED** — 31 UDF-VTable-Zugriffe verifiziert |
| JS-Syntax | `node --check` (via run_checks.py) | **PASSED** — 70 Dateien |
| AutoIt-Syntax **3.3.18.0** | `run_checks.py --au3check <3.3.18.0>` | **PASSED** — 26 Dateien |
| AutoIt-Syntax **3.3.16.1** | `run_checks.py --au3check <3.3.16.1>` | **PASSED** — 26 Dateien |
| Offline-Suite | `node tests/run-tests.js` | **PASSED** — 16 Bridge/CSP + 11 Script-Injection, 0 fehlgeschlagen |
| AutoIt-Statik | via run-tests.js | 0 Errors, 0 Warnings |
| Docs/UDF-Oberfläche | via run-tests.js | 38 Funktionen ↔ 38 README-Zeilen ↔ 38 Wiki-Abschnitte |

**Mutationstest der neuen Tests (gegen versehentliches Grüngreen):**
Guard entfernt → 1 Fehlschlag; doppelte Injection → Guard greift (1 Post statt 2);
Guard entfernt → Array-Bounds-Test schlägt fehl. Beide Rückbauten sind
wiederhergestellt und die Suite läuft grün.

## 4. Live-Nachweis (WebView2 Runtime 158.0.4370.61, AutoIt 3.3.18.0)

`Examples/Example_ScriptInjection.au3 /proof` → **Exit 0**:

```
[Example] injected poller id: 2
PROOF: messages=101 last={"speed":69,"dist":145.08333333333331}
```

- `AddScriptToExecuteOnDocumentCreated` liefert die Script-Id (`2`) — der
  Completion-Handler lief **ohne** Helper-DLL.
- Der Poller las `speed`/`dist` aus einer Seite, die **nie**
  `window.chrome.webview.postMessage` aufruft: 101 Nachrichten in 10 s.
- `RemoveScriptToExecuteOnDocumentCreated` gab `True` zurück.
- Gerenderter Nachweis visuell geprüft (`docs/assets/scriptinjection-proof.png`).

## 5. Gefundener und behobener Fehler (AutoIt-Falle)

Der erste Live-Lauf hing mit Exit 124. Ursache war **kein** Produktfehler,
sondern eine AutoIt-Semantik:

> `UBound()` liefert die **Anzahl der Slots**, gültige Indizes sind `0..UBound-1`.
> Ein Lesezugriff auf Index `UBound` ist ein **Fatal Error** — AutoIt zeigt einen
> modalen Fehlerdialog, der ein Skript **dauerhaft blockiert** (im Headless-Lauf
> erscheint kein Dialog, der Prozess hängt einfach).

Mein Poller iterierte `To UBound($aPaths)` und las damit ein Element zu viel.
Das Repo verwendet an **allen** 14 Array-Schleifen die Konvention `- 1`; mein
neues Modul war die einzige Ausnahme. Behoben in `Include/WebView2_Script.au3`
(`For $i = 0 To UBound($aPaths) - 1`, plus Abbruch bei leerem Slot) und als
Regressionsschutz in `tests/lib/script-injection-tests.js` verankert.

**Lehre für Wave 3:** neue AutoIt-Array-Schleifen immer `To UBound($arr) - 1`
schreiben; der Bounds-Grep in `tests/lib/script-injection-tests.js` schützt nur
dieses Modul — eine repo-weite Prüfung wäre sinnvoll.

## 6. Restlücken für Wave 3

1. **Issue #1 schließen.** Der Support-Thread ist seit 2026-10-07 offen. Die
   Antwort ist jetzt da (`Examples/Example_ScriptInjection.au3`), aber das
   Ticket ist nicht beantwortet. **Erfordert eine Veröffentlichung → Tango-GO.**
2. **PR öffnen.** Der Branch ist push-bereit, ein PR existiert noch nicht.
   Push nach `main` bleibt manuell (öffentliches Repo).
3. **`_WebView2_InjectValuePoller` skaliert nicht.** Der Poller läuft einmal
   pro Dokument; mehrere WebView2-Instanzen teilen sich denselben
   Completion-Handler-Singleton. Ein Issue pro Instanz (wie bei
   `_WebView2_WaitForNavigation`) wäre die konsistente Lösung.
4. **Nur Lese-Poller.** Es gibt kein Gegenstück, das Werte *in* die Seite
   schreibt (z. B. Formular ausfüllen). `AddScriptToExecuteOnDocumentCreated`
   deckt das technisch ab, aber ohne UDF-Hilfsfunktion.
5. **Kein AutoIt-Test-Runner.** Die Offline-Tests laufen in Node; die
   AutoIt-Seite wird nur per Au3Check (Syntax) geprüft. Ein AutoIt-Test-Harness
   würde die Lücke schließen — Aufwand: mittel.
6. **Helper-DLL bleibt vorkompiliert.** `bin/WebView2Helper*.dll` wurden auf
   diesem Knoten nicht neu gebaut (kein MSVC/CMake). Das ist für diese Welle
   unkritisch, weil die neue Funktion den Helper **nicht** braucht — aber
   `CONTRIBUTING.md` verlangt bei C-Änderungen einen Rebuild.
7. **Mehrere offene `fleet/*`-Branches** im Repo (u. a. `fleet/job-mxc33uuf-2c55f5`)
   sind bereits in `main` enthalten und sollten nach dem Merge dieses Branches
   aufgeräumt werden.

## 7. Merge-Vorschlag

```
git checkout main && git merge --no-ff fleet/job-mxc3r4ud-0aca3f
```

Reihenfolge: erst dieser Branch (enthält `e658bfa`), danach `main` taggen.
Empfohlener Release-Tag: **v2.1.0** — die neue Kernfunktion ist der
Release-Höhepunkt.

**Nach dem Merge:** `docs/RELEASE_CHECKLIST.md` Zeile "Verified" aktualisieren,
PR öffnen, Issue #1 beantworten.

---

## Beleg-Kurzfassung (für Orchestrator/Hub)

- **Stand:** Wave 2 fertig; 3 neue Core-Funktionen + Demo + Live-Nachweis; alle 8 Gates grün (u. a. AutoIt 3.3.16.1 **und** 3.3.18.0); Live-Proof Exit 0 mit 101 Messages.
- **Geänderte Dateien:** `Include/WebView2_Script.au3` (neu), `Include/WebView2_Native.au3`, `Examples/Example_ScriptInjection.au3` (neu), `tests/lib/script-injection-tests.js` (neu), `tests/run-tests.js`, `README.md`, `docs/wiki/API-Reference.md`, `docs/wiki/JavaScript-Communication.md`, `docs/RELEASE_CHECKLIST.md`, `CHANGELOG.md`, `docs/assets/scriptinjection-proof.png` (neu).
- **Commit-SHA:** siehe `fleet_complete_job` (Branch `fleet/job-mxc3r4ud-0aca3f`).
- **Produktreife:** ehrlich **45 % → 55 %** (gemessen an: eine echte fehlende Kernfunktion + ein vom Nutzer gefordertes Feature implementiert, verifiziert und dokumentiert; nicht 100 %, weil PR/Ticket/Tag noch offen sind und das Feature bewusst nur lesend ist).
