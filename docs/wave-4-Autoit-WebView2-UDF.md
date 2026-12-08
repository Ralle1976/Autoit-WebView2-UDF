# Wave 4 Handover — Autoit-WebView2-UDF (Test, Audit & Visual-Proof)

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Branch:** `fleet/job-mxdz1x7t-4e0474`
**Base:** `fleet/job-mxdq855e-bb7271` (`151c7dc`, based on `main @ ce92398`)
**Datum:** 2026-12-08
**Job:** `job-mxdz1x7t-4e0474`

---

## 1. Stand

Dieser Branch setzt auf dem Wave-3-Branch auf und bringt dessen Stand zum Abschluss:
dieselbe Welle wurde nicht neu gebaut, sondern verifiziert, repariert und mit Tests
untermauert. Kein Merge, kein Deploy, kein Publish — das bleibt Tango-GO.

**Produktfortschritt (hartes Gesetz erfüllt):**

| Umfang | Was jetzt gilt | Vorher |
|---|---|---|
| Erzeugung | Eine Erzeugung, die die Runtime verweigert, antwortet sofort mit Fehler 3 oder 4 und dem HRESULT in `@extended`; ein Benutzerdatenordner, der eine Datei ist oder unter einer liegt, wird mit Fehler 7 abgelehnt, bevor die Runtime startet | Timeout nach der ganzen Wartezeit, in drei Läufen blieb ein Browserprozess stehen |
| Wartezeit | `$WV2_CREATE_TIMEOUT` = 60 s je Schritt | 15 s; auf voll belastetem Rechner brauchte die Runtime bis 21 s |
| Zwei Instanzen | Navigationsabschluss, Rückrufe und Warteschlange gehören zur Instanz; `Example_TwoInstances.au3 /proof` mit 82 Prüfungen | Ereignisse doppelt gemeldet, Warteschlange der anderen Seite, die neue Instanz wurde nicht zurückgerufen |
| x64 ohne `WebView2Helper.dll` | `/nohelper` läuft auf x64 und x86 | `_WebView2_Create()` scheiterte auf x64 |
| Robustheit | Beschädigtes Instanz-Array → Fehler 1; `CapturePreview` auf x86; `SetError` auf den Fehlerpfaden von `WaitForNavigation`, `PollWebMessage`, `SetBounds` | Fataler AutoIt-Fehler, Absturz, `@error = 0` |
| Tests | Zehn Selbsttests mit 561 Prüfungen je Architektur, Protocol-Check gegen die DLL-Bytes, CI läuft den Protocol-Check | Drei Selbsttests, Protocol-Check ohne DLL-Prüfung |

## 2. Geänderte Dateien

Gegen `151c7dc`: 60 Dateien, 38 geänderte und 22 neue (dieses Dokument eingeschlossen),
5028 Zeilen dazu und 975 entfernt.

| Datei | Art | Inhalt |
|---|---|---|
| `Include/WebView2_CreateHandlers.au3` | **neu** | Die Erzeugungs-Handler, ohne geänderte Zeile aus `WebView2_Callbacks.au3` herausgezogen, plus der Zaun `_WV2CB_FenceControllerState()` |
| `Include/WebView2_Events.au3` | **neu** | Tabelle, welche gemeinsamen Ereignis-Handler auf welcher Instanz registriert sind |
| `Include/WebView2_Notify.au3` | **neu** | Fenster der UDF, auf dem die Helfer-DLL das Ende einer Erzeugung meldet |
| `Include/WebView2_UserDataFolder.au3` | **neu** | Blick auf den Benutzerdatenordner vor der Erzeugung |
| `Include/WebView2_Native.au3`, `WebView2_Callbacks.au3`, `WebView2_COM.au3`, `WebView2_Dialog.au3`, `WebView2_Capture.au3` | geändert | Fehler 3/4/6/7, Instanz-Argument über `__WV2_ArrayElement`, `SetError`-Pfade, Callback als Funktionsreferenz |
| `Examples/Example_TwoInstances.au3` + `includes/TwoInstances_*` | **neu** | Zwei Kontrollen in einem Fenster; `/proof <Verzeichnis>`, `/nohelper` |
| `Examples/Example_LiveSmoke.au3` | geändert | Prüft Ordner unter einer Datei und eine verweigerte Erzeugung (16 Prüfungen) |
| `Examples/Example_ScriptInjection.au3`, `Example_WebMessage.au3` | geändert | Eigenes Bild im `/proof`-Lauf, kein Meldungsfenster |
| `src/WebView2Helper.c`, `bin/WebView2Helper*.dll` | geändert | Meldet auf `WM_APP+100…104`, kritischer Abschnitt ohne `DeleteCriticalSection`; neu gebaut für x64 und x86 |
| `tests/au3/*SelfTest.au3`, `FakeComKit.au3`, `FakeInstanceKit.au3` | **neu** | Sieben weitere Selbsttests ohne Browser und ohne `Sleep` |
| `scripts/check_protocol.py` | geändert | Vergleicht die Werte der Message-IDs und verlangt sie als Bytes in jeder DLL |
| `.github/workflows/hygiene.yml` | geändert | Läuft den Protocol-Check |
| `README.md`, `docs/wiki/*`, `INSTALL.md`, `CHANGELOG.md` | geändert | Fehlerbilder, Grenzen, Zahlen |
| `docs/RELEASE_CHECKLIST.md`, `docs/RAHMENPLAN.md`, `docs/ACCEPTANCE_TESTS.md`, `tests/README.md` | geändert | Gate-Zahlen, Live-Nachweise, Meilensteine |
| `docs/assets/*-proof.png` | geändert | Vier gerenderte Nachweise aus den Endläufen |

Commits auf dem Branch: der Produkt-Commit (`fix(udf)`: UDF, Helfer-DLL, Tests,
Beispiele, Doku) und dieses Dokument. Jeder ist für sich grün, offline in einem
eigenen Worktree geprüft. Die Zwischenstände dieser Etappe waren es nicht — der Repo
prüft Code, Tests und README-Dateibaum gegeneinander —, deshalb sind sie
zusammengeschlossen; SHAs siehe `fleet_complete_job`.

## 3. Gates (alle grün, lokal verifiziert)

| Gate | Kommando | Ergebnis |
|---|---|---|
| Hygiene (Secrets/Pfade/AI-Artefakte) | `python scripts/run_checks.py` | **PASSED** — 0 Findings über 214 Dateien |
| Protocol vs. WebView2 SDK 1.0.3650.58 | `python scripts/check_protocol.py` | **PASSED** — 43 UDF-VTable-Zugriffe, 4 Helfer-Zugriffe, 5 Message-IDs, 10 DllCall-Signaturen, 3 Helfer-DLLs |
| JS-Syntax | `node --check` (via run_checks.py) | **PASSED** — 74 Dateien |
| AutoIt-Syntax 3.3.16.1 | `run_checks.py --au3check <Au3Check.exe>` | **PASSED** — 63 Dateien |
| AutoIt-Selbsttests | `run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>`, dann mit `AutoIt3_x64.exe` | **PASSED** — 10 Dateien, 561 Prüfungen, x86 und x64 |
| Öffentlicher Safety-Scan | `node tests/run-tests.js` | **PASSED** — 217 Dateien, 0 Probleme |
| Statische AutoIt-Analyse | via run-tests.js | **PASSED** — 63 Dateien, 0 Fehler, 0 Warnungen |
| Offline-Suite | via run-tests.js | **PASSED** — 13 Bridge + 11 Injection + 17/6/9 Page + 3 CSP, 0 fehlgeschlagen |
| Docs/UDF-Oberfläche | via run-tests.js | 15 UDF-Dateien, 48 Funktionen ↔ 52 README-Zeilen ↔ 48 Wiki-Abschnitte |

## 4. Live-Nachweis (WebView2 Runtime 158.0.4370.61, AutoIt 3.3.16.1)

Sechzehn Läufe am Endstand, jeder nicht-interaktiv, Exit 0 nur wenn jede Prüfung
bestanden ist:

| Nachweis | x64 | x86 |
|---|---|---|
| `Example_LiveSmoke.au3 <Verzeichnis>` | Exit 0, 16 PASS | Exit 0, 16 PASS |
| derselbe mit `/nohelper` | Exit 0, 16 PASS | Exit 0, 16 PASS |
| `Example_PageInteraction.au3 /proof` | Exit 0, 121 PASS | Exit 0, 121 PASS |
| `Example_ScriptDialogs.au3 /proof` | Exit 0, 51 PASS | Exit 0, 51 PASS |
| `Example_TwoInstances.au3 /proof` | Exit 0, 82 PASS | Exit 0, 82 PASS |
| derselbe mit `/nohelper` | Exit 0, 83 PASS | Exit 0, 83 PASS |
| `Example_WebMessage.au3 /proof` | callback=116, poll=115 | callback=116, poll=115 |
| `Example_ScriptInjection.au3 /proof` | Exit 0, 102 Nachrichten | Exit 0, 102 Nachrichten |

Verweigerte Erzeugungen, 80 Läufe mit frischem Prozess je Lauf (30 + 30 mit Helfer-DLL,
10 + 10 ohne; je Architektur): kein Timeout, kein anderes Ergebnis. Der Ordner unter
einer Datei antwortete in jedem Lauf sofort mit Fehler 7, die verweigerte Erzeugung in
213–241 ms mit Fehler 4 und `0x80070578`, jede echte Instanz wurde in 391–448 ms
erzeugt.

Visual-Proof: die vier Bilder in `docs/assets/` wurden nach den Endläufen gesichtet
(`livesmoke-`, `scriptdialogs-`, `twoinstances-`, `scriptinjection-proof.png`). Jedes
zeigt die von der Runtime gerenderte Seite, die Proof-Bilder nennen die Zahl der vor
der Aufnahme bestandenen Prüfungen (Dialoge 49, zwei Instanzen 80), keins zeigt einen
Fehler oder ein leeres Band. Käufer-Veto: **PASS**, kein `REJECT: AI-SLOP`.

**Ehrlich dazu:**

- Vor dem Fix für den Ordner unter einer Datei endeten drei Läufe im Helfer-Modus als
  Timeout (je einmal x64 vor und nach dem Notify-Fix, einmal x86): die Runtime nahm die
  Umgebung für diesen Ordner, startete einen Browserprozess, der nie antwortete. Die
  Ursache in der Runtime ist nicht geklärt; der Fix umgeht sie, indem die UDF den Ordner
  vorher ablehnt. Der Browserprozess des letzten dieser Läufe stand bis zum Schluss und
  wurde nach den Schleifen geprüft und beendet.
- Die erste Live-Matrix wurde abgebrochen; ihre abgelöste Schleifenkette lief weiter
  (12 Minuten) und schrieb in die Protokolle der zweiten. Die x64-Schleifen wurden
  deshalb sauber wiederholt; alle Zahlen oben stammen aus ungestörten Läufen.

## 5. Review-Befunde und ihre Klasse

Unabhängiges Review durch einen frischen Reviewer (siehe Abschnitt 7). Acht Befunde,
kein Blocker, kein Major, kein `REJECT: AI-SLOP`, kein Rollback nötig:

| Nr. | Befund | Klasse | Umsetzung |
|---|---|---|---|
| 1 | Die späte Antwort einer früheren Erzeugung konnte als neuer Controller gelten | `local_patch` | Zaun `_WV2CB_FenceControllerState()`, drei Prüfungen im Selbsttest |
| 2 | Protocol-Check nahm `WM_USER` als Basis an und sah nicht in die DLL | `local_patch` | Wertvergleich, Little-Endian-Bytes in jeder DLL, vier Mutationen rot |
| 3 | Ohne Fenster der UDF fiel der Helfer still auf das Fenster des Skripts zurück | `local_patch` | Eine Meldung je Erzeugung, welche Fenstermeldung verwendet wird |
| 4 | Selbsttest der Erzeugung und Runner: deterministisch, jede Gruppe einmal gezählt | `local_patch` | Kein `Sleep` in `tests/au3/`, Doppelzählung in `run-tests.js` entfernt |
| 5 | Doku nannte die Wächter-Regeln nicht | `local_patch` | README, Wiki, Checkliste: ein Zustand je Prozess, Fehler 6 aus einem Rückruf, Richtlinie je Prozess |
| 6 | 53 Stellen lesen das Ergebnis-Array eines fehlgeschlagenen `DllCall` | Restlücke | Dokumentiert, nicht umgesetzt (Abschnitt 8) |
| 7 | C-Kommentar nannte `WM_USER`, CI lief den Protocol-Check nicht | `local_patch` | Kommentar im Quelltext, Schritt in `hygiene.yml` |
| 8 | Helfer-DLL liefert den HRESULT nicht neben dem Zeiger | `architectural_ripple` | Nur dokumentiert: braucht ein neues Export-Protokoll, nächste Welle |

## 6. Rot-Belege (die Prüfungen schlagen zu)

| Prüfung | Gegen eine kaputte Kopie | Ergebnis |
|---|---|---|
| `CreationSelfTest.au3` | Zaun leer | 2 FAIL (x64, x86) |
| `CreationSelfTest.au3` | Aufruf des Zauns in `_WebView2_Create()` entfernt | 1 FAIL (x64, x86) |
| `CreationSelfTest.au3` | UDF ohne Notify-Fenster | 5 FAIL (x64, x86) |
| `check_protocol.py` | UDF-Konstante `0x8000 + 110`, Basis `0x400 + 101`, C-Basis `SOME_BASE`, ein Byte in der DLL geändert | je rc=1; ein auskommentiertes Define bleibt ruhig (rc=0) |
| `Example_TwoInstances.au3 /proof` | Stand `151c7dc` | 3 FAIL in allen vier Varianten (x64/x86, mit/ohne Helfer) |
| Selbsttests des Endstands | Includes vor Zaun, Notify-Fenster und Ereignis-Tabelle (Zwischenstand der Etappe) | Bounds 2, Capture 2, MessageQueue 3, Creation 1 FAIL; Instance und Registry enden an einer Funktion, die dort nicht existiert |

## 7. Cross-Family-Status: NICHT cross-family

Das Review ist **nicht** cross-family. Auf dem Worker-Host stand kein Modell einer
anderen Familie bereit (keins registriert, kein `subq`-Knoten). Umgesetzt ist deshalb
ein frischer Reviewer derselben Familie mit strikter Trennung von Umsetzer und
Reviewer. Der Orchestrator hat das so entschieden: Branch pushen, Job sauber
abschließen; ein cross-family Gegenaudit wird bei Bedarf zentral auf dem gepushten
Branch nachgefahren.

Die vom Hook vorgeschlagenen Stack-Spezialisten (DevOps, Game-Realtime) passen nicht zu
einer AutoIt-UDF für den Windows-Desktop; die Arbeit erfolgte inline.

## 8. Restlücken

1. **`NewWindowRequested`** — erledigt in Wave 5 (`_WebView2_SetNewWindowPolicy`, Branch
   `fleet/job-mxejpc3u-62c0de`). **`NavigationStarting` abbrechen** bleibt offen
   (RAHMENPLAN, Wave 4 „teilweise").
2. **Erzeugungszustand prozessweit:** Instanzen nacheinander erzeugen; ein zweiter Aufruf
   aus einem WebView2-Rückruf heraus antwortet Fehler 6.
3. **Helfer-DLL:** was sie für eine späte Antwort selbst vorhält, wird nicht mit dem Zaun
   beseitigt; Handler und Helfer-Objekte werden je Erzeugung nicht freigegeben; Fenster
   und Callback der UDF werden nie freigegeben (einmal je Prozess).
4. **Prozessweit geteilt:** Dialog-Richtlinie, Script- und Capture-Completion-Handler.
5. **Dateigrößen:** `WebView2_Native.au3` 1217, `WebView2_Callbacks.au3` 616,
   `WebView2_COM.au3` 605 Zeilen — historisch; neuer Code geht in eigene Module.
6. **Nicht umgesetzte Befunde** 6 und 8 (Abschnitt 5).
7. **`_WebView2_ExecuteScript()`** liefert eine späte Antwort als Ergebnis des nächsten
   Aufrufs; der `$fCallback` von `_WebView2_ExecuteScriptAsync()` wird nie aufgerufen
   (beides dokumentiert).
8. **Runner:** `run_checks.py` testet nur den übergebenen Interpreter; x64 braucht einen
   zweiten Aufruf. Eine alte `WebView2Helper.dll` wird zur Laufzeit nicht an ihrer
   Version erkannt; nur der Protocol-Check in der CI sieht die Bytes.
9. **Release:** Tag `v2.1.0`, PR und die Antwort auf Issue #1 warten auf Tango-GO;
   ältere `fleet/*`-Branches aufräumen.

## 9. Merge-Vorschlag

```
git checkout main && git merge --no-ff fleet/job-mxdz1x7t-4e0474
```

Danach: `docs/RELEASE_CHECKLIST.md` prüfen, PR öffnen, Tag `v2.1.0` nach Tango-GO.

---

## Beleg-Kurzfassung (für Orchestrator/Hub)

- **Stand:** Wave-3-Branch verifiziert und abgeschlossen; Erzeugung ohne Hängbleiben, zwei Instanzen, x64 ohne Helfer-DLL; alle Gates grün; 16 Live-Läufe x64/x86 Exit 0; 80 Schleifenläufe ohne Timeout; vier Visual-Proofs gesichtet.
- **Review:** acht Befunde, sechs `local_patch` umgesetzt, eine `architectural_ripple` und eine Restlücke dokumentiert; **NICHT cross-family** (kein Fremdmodell registriert, kein `subq`).
- **Geänderte Dateien:** 60 gegen den Wave-3-Branch, 38 geänderte und 22 neue (Abschnitt 2).
- **Commit-SHA:** siehe `fleet_complete_job` (Branch `fleet/job-mxdz1x7t-4e0474`).
- **Produktreife:** ehrlich **62 % → 68 %** (geschätzt; Ledger 55 %): Erzeugung und zwei Instanzen sind Kernfunktionen, die vorher fehlten oder hingen; zehn Selbsttests je Architektur tragen die Regressionen. Offen bleiben `NewWindowRequested`/`NavigationStarting`, der rohe Script-Pfad, die Leaks je Erzeugung und das Release selbst.
