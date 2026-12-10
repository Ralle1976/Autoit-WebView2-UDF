# Wave 8 Handover — Autoit-WebView2-UDF (Stufe 3 der Regeln)

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Branch:** `fleet/job-mxh1x46m-e287d2`
**Base:** `main @ 6ce0daa` (alle früheren Wellen sind gemergt)
**Datum:** 2026-12-10
**Job:** `job-mxh1x46m-e287d2`

> Zur Nummerierung: der Fleet-Auftrag nennt diese Etappe „Wave 5". Diese Notiz setzt die
> repo-eigene Zählung fort (`wave-2` … `wave-7`), weil `docs/wave-5-Autoit-WebView2-UDF.md`
> bereits eine frühere Etappe dokumentiert.
>
> `hub_write` ist auf diesem Knoten nicht konfiguriert. Der Beleg liegt deshalb vollständig
> im Repo: in dieser Datei und in `docs/RELEASE_CHECKLIST.md`.

---

## 1. Stand

Stufe 3 ist in den acht Schnitten der verbindlichen Reihenfolge aus `docs/EGM_STUFE2.md`
Abschnitt 5 umgesetzt. Für sieben Schnitte ist der rote Lauf vor dem Schnitt protokolliert,
für den sechsten belegen die Mutanten den alten Zustand (Abschnitt 5). Es wurde kein
Subagent gespannt und kein Pump-Aufruf gebaut.

| Schnitt | Regel | Was jetzt gilt | Vorher |
|---|---|---|---|
| 1 | S-SQ-10 | Ein wartender Aufruf findet seine Zeile über die Anfragenummer (`Include/WebView2_ScriptQueue.au3`) | Der Aufruf behielt seinen Tabellenplatz; nach 21 ms kam die Antwort eines anderen Requests beim Wartenden an (M9) |
| 2 | S-SQ-8, S-SQ-9, S-SQ-12 | Beantwortete Zeilen werden an Aufräumpunkten frei, außerhalb des Rückrufs der Runtime. `_WebView2_Close()` meldet der Warteschlange das Schließen, und in `Close` läuft kein Rückruf. `_WebView2_ScriptQueuePending()` zählt die offenen Anfragen. Die Kapazität verdoppelt sich | Jede asynchrone Zeile blieb für die Laufzeit des Prozesses (M2). Ein Rückruf lief aus einem geschlossenen Steuerelement |
| 3 | S-FNAV-7 … 12, S-FNAV-SEC-3 | Zwei Schichten. Das weite Ereignis bleibt und deckt die Rahmen ohne eigenes. Jeder nach dem Richtlinienaufruf erzeugte Rahmen bekommt `add_NavigationStarting` am Rahmen selbst. Der Rückruf erhält den Namen als viertes Argument (`Include/WebView2_Frames.au3`, `Include/WebView2_FrameNavigation.au3`) | Ein weites Ereignis, das den Rahmen nicht kennt. Der Rückruf erhielt drei Argumente und nie den Namen |
| 4 | S-SQ-11 | Ein wartender Script-Aufruf aus einem Rückruf der UDF wird sofort abgelehnt: `@error = 4`, `@extended = 0x80010001`, eine Konsolenzeile je Prozess (`Include/WebView2_Reentrancy.au3`) | Er wartete bis zum Zeitlimit (M3: 1003 bis 1007 ms bei einem Limit von 1000 ms) |
| 5 | S-SEC-6 | Das Ergebnis eines Erzeugungsschritts kommt aus dem Handler dieser Erzeugung, über den neuen Export `WV2Helper_GetHandlerResult`. Ohne Helfer-DLL kommt es aus den Handlern von AutoIt, hinter einem Zaun. Die Fensternachricht weckt das Warten nur | Die Fensternachricht trug den Zeiger. Ein Fremdprozess konnte der UDF einen Zeiger unterjubeln (gemessen) |
| 6 | S-SEC-7 | Die Suche kennt den Ordner des Skripts, einen `bin`-Ordner dort und bis zu drei Ebenen darüber und einen `Include`-Ordner dort und eine Ebene darüber. Ein relativer Pfad zählt vom Ordner des Skripts | Dazu der Systemordner, `System32`, `SysWOW64` und der Profilordner. Ein relativer Pfad zählte vom Arbeitsverzeichnis |
| 7 | S-SEC-8 | Der Rückruf von `_WebView2_SetMessageCallback()` erhält die Herkunft: `Func _OnWebMessage($sMessage, $sSource)`. Ein Rückruf mit einem Parameter bleibt gültig (`Include/WebView2_WebMessage.au3`) | Nur der Text der Nachricht |
| 8 | `docs/REGELWERK.md` Abschnitt 6 | `README.md`, `SECURITY.md`, `CHANGELOG.md` und sechs Wikiseiten sagen den neuen Stand. Dazu `ROADMAP.md`, `INSTALL.md`, `CONTRIBUTING.md`, `tests/README.md` und `docs/SPEC_WALL.md` Abschnitt 13 | Zusagen an den alten Stand: verspätete Antwort, Rückruf des Rahmens, Standardordner |

Drei Dinge kamen ohne eigenen Schnitt dazu: die Regel S-X-9 in `scripts/check_protocol.py`
(kein Vtable-Zugriff an berechneter Stelle), die zwei statischen Regeln der UDF in
`scripts/check_udf_rules.py` und ein CI-Schritt, der sie ausführt.

## 2. Geänderte Dateien

Gegen `main @ 6ce0daa`: 63 Dateien, 17 neue und 46 geänderte, 6389 Zeilen dazu und
1227 entfernt.

| Datei | Art | Inhalt |
|---|---|---|
| `Include/WebView2_ScriptQueue.au3` | geändert | Eine Zeile je Anfrage mit ihrer Nummer. Aufräumen an Punkten außerhalb des Rückrufs der Runtime: `_WV2SQ_Closing`, `_WV2SQ_Reopen`, `_WV2SQ_Forget`, `_WV2SQ_Prune`. Die Kapazität verdoppelt sich |
| `Include/WebView2_Execute.au3` | geändert | Warten über die Anfragenummer, die Verweigerung aus einem Rückruf, `_WebView2_ScriptQueuePending()` |
| `Include/WebView2_Frames.au3` | **neu** | Die zwei Ereignisse der Rahmen, die Abfrage der Fähigkeit, die Marke des weiten Ereignisses, die zwei Konsolenzeilen und eine Tabelle mit einer Zeile je Instanz. Sie hält keinen Zeiger auf einen Rahmen |
| `Include/WebView2_FrameNavigation.au3` | geändert | Die Richtlinie entscheidet in dem Rahmen, der navigiert. Der Name ist das vierte Argument. Ein Rückruf mit drei Parametern bleibt gültig |
| `Include/WebView2_Reentrancy.au3` | **neu** | Der Zähler der Handler, die Benutzercode rufen (`_WV2RE_Call`), die Verweigerung (`_WV2RE_Refused`) und die eine Konsolenzeile |
| `Include/WebView2_WebMessage.au3` | **neu** | Das `WebMessageReceived`-Ereignis: Warteschlange, Rückruf und Herkunft je Instanz |
| `Include/WebView2_Callbacks.au3`, `WebView2_Notify.au3`, `WebView2_CreateHandlers.au3`, `WebView2_Events.au3` | geändert | Ergebnis aus dem Handler dieser Erzeugung, Zaun des Controller-Zustands, das Alter der Helfer-DLL, die Suchliste ohne System und Profil. Die Wartefunktionen liegen in `WebView2_Notify.au3`; die Ereignisse der Rahmen und der Nachricht sind eigene Module |
| `Include/WebView2_Native.au3` | geändert | Der Haken in `_WebView2_Close()` (sechs Zeilen), die Suchliste ohne System und Profil, ein relativer Pfad zählt vom Ordner des Skripts |
| `Include/WebView2_Dialog.au3`, `WebView2_Navigation.au3`, `WebView2_NewWindow.au3`, `WebView2_Dom.au3` | geändert | Die Handler rufen Benutzercode über `_WV2RE_Call`. Die Seitenfunktionen geben die Verweigerung weiter, statt „kein solches Element" zu melden |
| `src/WebView2Helper.c`, `src/WebView2Helper.def`, `bin/WebView2Helper.dll`, `bin/WebView2Helper_x64.dll`, `bin/WebView2Helper_x86.dll` | geändert | Der neue Export `WV2Helper_GetHandlerResult`. Die drei DLLs sind neu gebaut, ihre Größe ist unverändert |
| `scripts/check_udf_rules.py` | **neu** | Zwei statische Regeln: Nichts in `Include/` liest `wParam` oder `lParam` einer Fensternachricht. Keine Funktion, die eine DLL öffnet, nennt einen System- oder Profilordner |
| `scripts/check_protocol.py`, `scripts/run_checks.py` | geändert | S-X-9. `run_checks.py` führt die Regelprüfung aus |
| `.github/workflows/hygiene.yml` | geändert | Der `Public Hygiene Gate` führt die Regelprüfung aus |
| `tests/au3/ReentrancySelfTest.au3`, `HelperProtocolSelfTest.au3`, `WebMessageSelfTest.au3` | **neu** | 44 + 38 + 27 Prüfungen ohne Browser |
| `tests/au3/FakeFrameKit.au3` | **neu** | Die Nachbauten der Rahmen-Schnittstellen für den Selbsttest |
| `tests/au3/FrameNavigationSelfTest.au3`, `ScriptQueueSelfTest.au3`, `CreationSelfTest.au3`, `FakeInstanceKit.au3` | geändert | Zwei Schichten (50 Prüfungen), Warteschlange (43), Suche und Alter der DLL (43) |
| `Examples/Example_CreationMessage.au3`, `Examples/includes/CreationMessage_Forger.au3` | **neu** | Der Live-Nachweis der gefälschten Erzeugungsmeldung. Ein zweiter Prozess schreibt die Meldungen |
| `Examples/includes/FrameNavigation_Memory.au3`, `FrameNavigation_Page.au3`, `FrameNavigation_Proof.au3`, `ScriptQueue_Proof.au3`, `ScriptQueue_Soak.au3`, `WebMessage_Proof.au3` | **neu** | Seite, Nachweis und Soak der drei Beispiele |
| `Examples/Example_FrameNavigation.au3`, `Example_ScriptQueue.au3`, `Example_WebMessage.au3`, `Example_LiveSmoke.au3` | geändert | Zwei Schichten, Verweigerung, Herkunft, die abgelehnte Erzeugung |
| `docs/assets/framenavigation-proof.png`, `docs/assets/scriptqueue-proof.png` | geändert | Gerenderte Nachweise der Endläufe |
| `README.md`, `SECURITY.md`, `CHANGELOG.md`, `INSTALL.md`, `CONTRIBUTING.md`, `ROADMAP.md`, `tests/README.md`, `docs/wiki/` (sechs Seiten) | geändert | Oberfläche, Grenzen, Zahlen |
| `docs/SPEC_WALL.md` (Abschnitt 13), `docs/ACCEPTANCE_TESTS.md` (Abschnitt J), `docs/RELEASE_CHECKLIST.md` | geändert | Vermerk der Umsetzung, Belegverweis, Freigabeliste |

## 3. Gates (alle grün, lokal verifiziert)

| Gate | Kommando | Ergebnis |
|---|---|---|
| Hygiene (Secrets/Pfade/AI-Artefakte) | `python scripts/run_checks.py` | **PASSED** — 0 Findings über 257 Dateien |
| Protocol vs. WebView2 SDK 1.0.3650.58 | `python scripts/check_protocol.py` | **PASSED** — 63 UDF-VTable-Zugriffe, 4 Helfer-Zugriffe, 5 Message-IDs, 7 DllCall-Signaturen, 3 Helfer-DLLs |
| Regeln der UDF | `python scripts/check_udf_rules.py` | **PASSED** — 22 Dateien, 2 Regeln |
| JS-Syntax | `node --check` (via run_checks.py) | **PASSED** — 74 Dateien |
| AutoIt-Syntax | `run_checks.py --au3check <Au3Check.exe>` | **PASSED** — 94 Dateien (Au3Check 3.3.16.1) |
| AutoIt-Selbsttests | `run_checks.py --au3check … --autoit3 <AutoIt3.exe>`, dann mit `AutoIt3_x64.exe` | **PASSED** — 17 Dateien, 892 Prüfungen, x86 und x64 |
| Öffentlicher Safety-Scan | `node tests/run-tests.js` | **PASSED** — 257 Dateien, 0 Probleme |
| AutoIt-Statische Analyse | via run-tests.js | **PASSED** — 94 Dateien, 0 Fehler, 0 Warnungen |
| Offline-Suite | via run-tests.js | **PASSED** — 13 Bridge + 11 Injection + 17/6/9 Page + 3 CSP, 0 fehlgeschlagen |
| Docs/UDF-Oberfläche | via run-tests.js | 22 UDF-Dateien, 52 Funktionen ↔ 57 README-Zeilen ↔ 52 Wiki-Abschnitte |

Die 57. README-Zeile ist die Zeile zur Fehlerbehandlung der abgelehnten Erzeugung
(`_WebView2_Create()` answers error 4 with `@extended = 0x800700AA`), die wie eine
Funktionszeile beginnt. Die 52 Funktionen haben 52 Zeilen und 52 Wiki-Abschnitte.

Die drei Skripte des CI-Workflows laufen auch unter Python 3.12.10, der Version des
Workflows. Der neue CI-Schritt ist auf GitHub noch nicht gelaufen.

Die Zahl des Safety-Scans ist die Zahl der versionierten Dateien. Der Lauf zählt jede
Datei des Arbeitsbaums mit, auch eine ignorierte: den Bytecode-Cache, den Python nach einem
Lauf von `run_checks.py` in `scripts/__pycache__` hinterlässt (fünf Dateien). Mit ihm
meldet der Lauf 262.

## 4. Live-Nachweis (WebView2 Runtime 158.0.4370.61, AutoIt 3.3.16.1)

Alle Läufe nacheinander auf dem Stand von `9455bc1`: 20 Läufe je Architektur, jeder mit
Exit 0. Danach änderten sich nur Doku, der CI-Schritt, Kommentare und eine Ausgabezeile der
Selbsttests. Die Gates liefen auf dem Endstand noch einmal (Abschnitt 3).

| Nachweis | x64 | x86 |
|---|---|---|
| `Example_LiveSmoke.au3` | Exit 0, 16 PASS; mit `/nohelper` 16 PASS | Exit 0, 16 PASS; mit `/nohelper` 16 PASS |
| `Example_PageInteraction.au3 /proof` | Exit 0, 121 PASS | Exit 0, 121 PASS |
| `Example_ScriptDialogs.au3 /proof` | Exit 0, 51 PASS | Exit 0, 51 PASS |
| `Example_NewWindow.au3 /proof` | Exit 0, 30 PASS | Exit 0, 30 PASS |
| `Example_NavigationPolicy.au3 /proof` | Exit 0, 48 PASS | Exit 0, 48 PASS |
| `Example_FrameNavigation.au3 /proof` | Exit 0, 27 PASS | Exit 0, 27 PASS |
| `Example_FrameNavigation.au3 /soak` | Exit 0, 2 PASS. 300 Rahmen: +40 KB. 50 Zyklen: +420 KB ohne, +420 KB mit der Richtlinie | Exit 0, 2 PASS. +20 KB. +280 KB ohne, +260 KB mit |
| `Example_ScriptQueue.au3 /proof` | Exit 0, 28 PASS | Exit 0, 28 PASS |
| `Example_ScriptQueue.au3 /soak` | Exit 0, 2 PASS. 12 000 Rückrufe, 0 offen. 0,20 → 0,18 ms je Aufruf, +572 KB | Exit 0, 2 PASS. 0,27 → 0,21 ms, +484 KB |
| `Example_TwoInstances.au3 /proof` | Exit 0, 82 PASS; `/nohelper` 83 PASS | Exit 0, 82 PASS; `/nohelper` 83 PASS |
| `Example_CreationMessage.au3` | Exit 0, 11 PASS, sechsmal: Standard, `/nohelper`, `/variant 1` bis `4` | ebenso |
| `Example_WebMessage.au3 /proof` | Exit 0, 4 PASS; callback=116, poll=115 | Exit 0, 4 PASS; callback=116, poll=116 |
| `Example_ScriptInjection.au3 /proof` | Exit 0, 102 Nachrichten | Exit 0, 102 Nachrichten |

Die Beispiele der früheren Wellen laufen über die geänderten Pfade (Warteschlange,
Ereignisse, Erzeugung) und bleiben bei ihren Zahlen: Seite 121, Dialoge 51, Neufenster 30,
Navigations-Richtlinie 48, zwei Instanzen 82, Injektion 102. Der Rauchtest (16 PASS) und das
Nachrichten-Beispiel (4 PASS) enthalten die neuen Prüfungen.

**Messungen der Schnitte**

| Messung | Ergebnis |
|---|---|
| Eine Erzeugung, die die Runtime ablehnt (das Elternfenster ist keines) | Fehler 4, `@extended = 0x80070578`, nach 223 ms (x64) und 219 ms (x86). Vor Schnitt 5 dauerte die Ablehnung schon 248 ms (x64) und 258 ms (x86); ihr Ergebnis kam aber aus der Fensternachricht. Unter den vier gefälschten Meldungen zusammen war es der Zeiger des Fälschers: Fehler 3 nach 270 ms und 308 ms |
| Gefälschte Erzeugungsmeldung: ein zweiter Prozess schreibt 724 bis 3560 Meldungen | Beide Erzeugungen enden mit ihrem eigenen Ergebnis. Die UDF übernimmt keinen Zeiger und keinen Ergebniscode des Fälschers |
| Wartender Script-Aufruf aus dem Nachrichten-Rückruf | Fehler 4, `@extended = 0x80010001`, nach 0 ms. Vor Schnitt 4: 1002 ms (x64) und 1005 ms (x86), `@extended = 0` |
| Rahmen mit eigenem Ereignis | Er lädt unter `"allow"` und bleibt leer unter `"deny"`. Der Rückruf erhält den Namen |
| Herkunft einer Nachricht | 116 von 116 nennen `about:blank`. Über das eigene Objekt eines Rahmens kommt keine an (0 von 3). Über `parent.chrome.webview` kommen alle an (3 von 3), mit dem obersten Dokument als Herkunft |
| Soak der Warteschlange | 12 000 asynchrone Aufrufe in 24 Blöcken. Jeder Rückruf lief einmal, 0 offen |

**Bildnachweis:** die acht Bilder in `docs/assets/` sind am 2026-12-10 gesichtet worden, vom
ausführenden Agenten (ein Modell mit Bildeingabe), nicht von einem Menschen
(`livesmoke-proof.png`, `newwindow-proof.png`, `navigationproof.png`,
`scriptdialogs-proof.png`, `twoinstances-proof.png`, `scriptinjection-proof.png`,
`framenavigation-proof.png`, `scriptqueue-proof.png`). Jede Auslesung ist gefüllt, kein Bild
zeigt einen Fehler. Das Rahmen-Bild zeigt den abgelehnten Rahmen leer neben den drei geladenen.
Die Bilder stammen aus x64-Läufen; die x86-Läufe belegen ihre Protokolle. Damit ist die
„Bildprüfung" aus Welle 7 nachgeholt.

## 5. Rot-Belege (die Prüfungen schlagen zu)

| Prüfung | Gegen eine kaputte Kopie | Ergebnis |
|---|---|---|
| `ScriptQueueSelfTest.au3` | Die UDF vor Schnitt 1 | x64: 1 FAIL (42 bestanden). x86 war vor der Korrektur bereits grün (43) |
| `Example_ScriptQueue.au3 /proof` | Die UDF vor Schnitt 2 | 6 FAIL: 2 bis 9 offene Anfragen, ein Rückruf aus einem geschlossenen Steuerelement. Ein Lauf, die Architektur ist nicht vermerkt |
| `FrameNavigationSelfTest.au3` | Die UDF vor Schnitt 3 | 13 FAIL (35 bestanden, x64) |
| `ReentrancySelfTest.au3` | Die UDF vor Schnitt 4 | 8 FAIL (35 bestanden), x64 und x86 |
| `Example_WebMessage.au3 /proof` | Die UDF vor Schnitt 4 | 27 PASS, 1 FAIL: Fehler 4 nach 1002 ms (x64) und 1005 ms (x86), `@extended = 0` |
| `CreationSelfTest.au3` | Die UDF vor Schnitt 5 | 15 FAIL (37 bestanden), x64 und x86 |
| `Example_CreationMessage.au3` | Die UDF vor Schnitt 5 | Alle vier Arten zusammen: 4 FAIL auf x64 und x86. Eine Art allein: 1 bis 4 FAIL. `/variant 2`: kein Ergebnisteil nach `Controller created: 4660` |
| `WebMessageSelfTest.au3` | Die UDF vor Schnitt 7 | 9 FAIL (18 bestanden), x64 und x86 |

Nach dem jeweiligen Schnitt, je eine Mutation gegen die fertige UDF:

| Prüfung | Mutation | Ergebnis |
|---|---|---|
| `ScriptQueueSelfTest.au3` | Warten über den Tabellenplatz; beantwortete Zeilen werden mitgezählt; Aufräumen erst beim nächsten neuen Aufruf; Rückruf in `_WebView2_Close()` | 1 / 3 / 1 / 1 FAIL |
| `Example_ScriptQueue.au3 /proof` | Beantwortete Zeilen werden mitgezählt; Rückruf in `_WebView2_Close()` | 5 FAIL / 2 FAIL |
| `FrameNavigationSelfTest.au3` | Nur das eigene Ereignis; kein weites Netz; Marke nur in der ersten Instanz gelöscht; keine Abfrage der Fähigkeit; Entscheidung nicht geschrieben; Tabelle behält die Zeile | 3 / 2 / 1 / 1 / 1 / 1 FAIL |
| `Example_FrameNavigation.au3 /proof` | Nur das eigene Ereignis; kein weites Netz | 2 FAIL / 3 FAIL von 27 |
| `Example_FrameNavigation.au3 /soak` | Rahmenreferenz nicht freigegeben; Referenz bei jeder Entscheidung | +340 KB FAIL / +19 220 KB FAIL (Grenze 100 KB) |
| `ReentrancySelfTest.au3` | Sechzehn Kopien, zum Beispiel eine Tiefe, die nie fällt, und ein Guard, der in je einem Handler fehlt | 1 bis 21 FAIL |
| `CreationSelfTest.au3`, `HelperProtocolSelfTest.au3` | Fensterprozedur liest `lParam` oder `wParam`; das Warten liest die Meldung; die Helfer-DLL antwortet mit dem letzten Objekt; leerer Zaun; fehlendes Fenster | Regel: 1 Finding und 2 bis 5 FAIL. Helfer: 4 FAIL bzw. 1 FAIL. Zaun: 1 FAIL. Fenster: 1 + 1 FAIL |
| `check_udf_rules.py`, `CreationSelfTest.au3` | Fallback auf `@SystemDir` oder `@LocalAppDataDir`; ein relativer Pfad zählt vom Arbeitsverzeichnis | Regel: 1 Finding. Erzeugung: 3 FAIL (Lader) und 4 FAIL (Helfer) |
| `WebMessageSelfTest.au3` | Rückruf erhält nur die Nachricht; Argumente vertauscht; `get_Source` vom Platz von `get_WebMessageAsJson`; Ein-Parameter-Rückruf läuft nicht mehr | 9 / 9 / 6 FAIL (dazu der Protocol-Check) / 2 FAIL (dazu `InstanceSelfTest` 4 FAIL) |
| `check_protocol.py` | Zehn Mutanten des literalen Vtable-Index | Acht verworfen (1 Finding). Ein Kommentar und ein Struct ohne Vtable passen |

Zu Schnitt 6 ist kein eigener roter Lauf vor der Korrektur erhalten. Die Mutanten stellen den
alten Zustand aber jeweils wieder her: den System- und den Profilordner in der Suche und den
relativen Pfad vom Arbeitsverzeichnis. Jede schlägt an.

Der Live-Nachweis der Erzeugung bleibt gegen eine Fensterprozedur, die `lParam` liest, grün,
solange die Helfer-DLL läuft: Das Warten fragt den Handler. Ohne Helfer-DLL (`/nohelper`)
schlägt er mit drei Prüfungen an.

Die Mutations-Skripte prüfen, dass die Änderung genau einmal greift, und stellen jede Datei
bytegleich wieder her (sha256), was der Lauf auch tat.

## 6. Abweichungen vom Regelwerk und vom Auftrag

1. **Dritter Export statt Ergebniscode in den alten.** S-SEC-6 nennt einen Ergebniscode in
   den zwei bestehenden Exporten. Gebaut ist ein dritter Export, `WV2Helper_GetHandlerResult`;
   die zwei alten bleiben unverändert.
2. **Neuer Code in `WebView2_Callbacks.au3`.** S-X-10 verlangt, dass diese Datei keinen neuen
   Code bekommt. Dazu gekommen sind etwa ein Dutzend Zeilen: die Prüfung des Alters der
   Helfer-DLL und die Pfadregel des Schnitts 6. Die Datei ist von 492 auf 387 Zeilen geschrumpft.
3. **`WebView2_Native.au3`.** Der Haken in `_WebView2_Close()` braucht sechs Zeilen (Grenze
   zehn). Außerhalb von `Close` stehen drei Zeilen für die Pfadregel. Die Datei steht mit
   1230 Zeilen genau an der Grenze der AT-73.
4. **Schnitt 7 ist größer als die Herkunft.** Das ganze `WebMessageReceived`-Ereignis ist
   umgezogen (Warteschlange, Rückruf, Herkunft). `WebView2_Events.au3` ist von 499 auf 370
   Zeilen geschrumpft.
5. **`src/WebView2Helper.c`** ist von 527 auf 594 Zeilen gewachsen und nicht geteilt. Der
   Helfer ist eine Übersetzungseinheit mit einer `.def`-Datei; das Teilen ist eine eigene
   Aufgabe.
6. **Zahlen gegen das Regelwerk.** AT-66 nennt 48 Rahmen-Prüfungen, es sind 50. AT-73 nennt
   56 README-Zeilen, es sind 57. `WebView2_ScriptQueue.au3` hat 415 Zeilen statt der
   angestrebten etwa 370.
7. **Die statischen Regeln liegen in einer eigenen Datei**, `scripts/check_udf_rules.py`.
   AT-75 und AT-76 verorten sie in `check_protocol.py`. `run_checks.py` und der CI-Workflow
   führen sie aus.
8. **`SECURITY.md` ist ausführlicher als Abschnitt 4.4.** Fünf der sieben Einträge stimmen
   im Wesentlichen mit dem Eintragungstext überein. Der Eintrag zur Herkunft einer Nachricht
   und der zu Rahmennamen nennen zusätzlich die Messwerte. Dazu kam ein achter Eintrag: kein
   wartender Aufruf aus einem Rückruf.
9. **Der rote Lauf vor Schnitt 6 ist nicht erhalten** (Abschnitt 5).
10. **Nur gelesen oder einmal gemessen.** Der Profil-Fallback selbst war vor Schnitt 6 live
    nicht erreichbar, nur der relative Pfad vom Arbeitsverzeichnis. `0x800700AA` ließ sich nur
    nach einem Ende durch ein Zeitlimit-Kommando nachstellen. „1 000 offene Anfragen, danach
    `null` als Erfolg" ist einmal auf x64 gemessen.
11. **Der Zähler der Verschachtelung ist live nur im Nachrichten-Rückruf gemessen.** Der
    Selbsttest deckt jeden Rückruf ab.
12. **Der rote Selbsttest des Schnitts 1 war nur auf x64 rot** (1 von 43). x86 war vor der
    Korrektur bereits grün; der Grund wurde nicht untersucht.
13. **S-X-9 hat blinde Flecken.** Ein Vtable-Zugriff über einen Rückgabewert, über ein
    Array-Element oder in einem auskommentierten Block wird nicht erfasst.
14. **Der neue CI-Schritt ist auf GitHub noch nicht gelaufen.** Lokal ist er unter Python 3.12
    grün.
15. **Au3Check 3.3.16.1, nicht 3.3.18.0.** Die Freigabeliste nannte seit der Basis die
    neuere Version. Auf diesem Rechner gibt es nur die 3.3.16.1, und sie hat alle Gates
    dieser Welle geprüft. Die Zeile ist korrigiert.
16. **Gegenlesen.** Ein zweiter Lesedurchgang über die Zahlen hat drei committete Aussagen
    korrigiert. Das Änderungsprotokoll und der Kopf von `WebView2_Reentrancy.au3` nannten
    1000 bis 1010 ms, in jedem Rückruf gemessen; gemessen sind 1002 bis 1007 ms, im
    Skript- und im Nachrichten-Rückruf. Die README, die Wikiseite und die Funktionsköpfe
    nannten als Herkunft das Dokument, das die Nachricht gesendet hat; die Messung nennt das
    oberste Dokument, das das Ereignis auslöst. Der letzte Schritt der Freigabeliste nannte
    eine „Verified"-Zeile, die es nie gab.

## 7. Restlücken für die nächste Welle

1. **Herkunft ist keine Identität.** Die Herkunft nennt das oberste Dokument, das das
   Ereignis ausgelöst hat, nicht das Script, das lief. Ein Rahmen desselben Ursprungs
   postet über `parent.chrome.webview`, und die Herkunft nennt die Seite. Eine
   Zulassungsliste nach Ursprung bleibt ein Ansatzpunkt.
2. **`_WebView2_PollWebMessage()`** liefert die Nachricht ohne Herkunft.
3. **Rahmenname.** Der Name ist Seiteninhalt und keine Identität: zwei Rahmen können
   denselben Namen tragen. Ein Rahmen, der vor dem Richtlinienaufruf existierte, hat kein
   eigenes Ereignis, und eine Rückruf-Richtlinie bricht ihn ab.
4. **Später Controller.** Ohne Helfer-DLL existieren die zwei Handler von AutoIt einmal je
   Prozess. Eine Controller-Antwort einer früheren Erzeugung, die nach dem Zaun eintrifft,
   gälte als Antwort der nächsten. Dieses Zeitfenster wurde in keiner Messung erreicht.
5. **Anfragen, die nie beantwortet werden.** Eine Zeile ohne Antwort bleibt für die Laufzeit
   des Prozesses und wird gezählt. `_WebView2_Close()` beendet, was es kann. Der Fall, dass
   die Runtime nie antwortet (S-SQ-9), wurde nicht erreicht.
6. **Hängende Seite.** Aufrufe über die ersten tausend hinaus werden mit `null` als Erfolg
   beantwortet. Die Ursache ist nicht untersucht.
7. **Standardordner.** Ohne `$sUserDataFolder` teilen alle Anwendungen eines Benutzers
   einen Ordner. Ein zurückgelassener Browserprozess ist nur nachgestellt, wenn das
   Zeitlimit-Kommando des Läufers den Wirt beendet (zwei Läufe, Wirt x64): neun
   Erzeugungen von 1 s bis 49 s wurden abgelehnt, die bei 55 s war frei. Nach `taskkill /F`
   auf den Wirt (x64 und x86, mit ruhiger Seite, mit 3 000 offenen Anfragen und nach einem
   abgebrochenen Soak) und nach dem eigenen Ende des Scripts war die nächste Erzeugung
   frei. Nach einem fatalen Scriptfehler und nach einer Zugriffsverletzung endete der
   Browserprozess innerhalb einer Sekunde mit dem Wirt; eine Erzeugung danach lief nicht.
   Welches echte Ende den Prozess zurücklässt, ist offen.
8. **Handler-Objekte und Richtlinien.** Die gemeinsamen Handler leben für den Prozess, es
   gibt kein `remove_*`. Die Richtlinien gelten je Prozess: die letzte gewinnt für alle
   Instanzen.
9. **Pump.** Der öffentliche Pump-Aufruf ist verworfen. Die acht Warteschleifen prüfen
   `WM_QUIT` nicht (gelesen, nicht gemessen).
10. **Dateigröße.** `WebView2_Native.au3` steht an der Grenze von 1230 Zeilen: die nächste
    Zeile braucht ein neues Modul. `src/WebView2Helper.c` hat 594 Zeilen.
11. **CI.** Der Schritt der Regelprüfung muss auf GitHub einmal gelaufen sein.
12. **Release.** Tag `v2.1.0`, PR und die Antwort auf Issue #1 warten auf die Freigabe
    (`waiting_go`). Ältere `fleet/*`-Branches aufräumen.

## 8. Merge-Vorschlag

```
git checkout main && git merge --no-ff fleet/job-mxh1x46m-e287d2
```

Danach `docs/RELEASE_CHECKLIST.md` prüfen. Tag `v2.1.0`, PR und die Antwort auf Issue #1
warten auf die Freigabe.

---

## Beleg-Kurzfassung (für Orchestrator/Hub)

- **Stand:** Stufe 3 der Regeln in acht Schnitten umgesetzt, in der verbindlichen Reihenfolge:
  Warteschlange nach Anfragenummer mit Aufräumen und Schließ-Meldung, Rahmen-Richtlinie in
  zwei Schichten mit dem Namen als viertem Argument, sofortige Verweigerung aus einem Rückruf,
  Erzeugungsergebnis aus dem Handler statt aus einer Fensternachricht, DLL-Suche ohne System-
  und Profilordner (ein Bruch für Bestandsinstallationen), Herkunft einer Nachricht, Doku.
- **Gates:** alle grün, x86 und x64. 17 Selbsttests mit 892 Prüfungen. 22 UDF-Dateien,
  52 Funktionen. Hygiene: 0 Findings über 257 Dateien.
- **Live:** 20 Läufe je Architektur, alle Exit 0, auf WebView2 Runtime 158.0.4370.61 und
  AutoIt 3.3.16.1. Der Nachweis der gefälschten Erzeugungsmeldung besteht in sechs Arten
  auf beiden Architekturen. Acht Bilder gesichtet, keines zeigt einen Fehler.
- **Rot-Belege:** für sieben der acht Schnitte ist der rote Lauf vor dem Schnitt protokolliert
  (1 bis 15 fehlgeschlagene Prüfungen). Danach schlugen über fünfzig Mutanten an, je einzeln.
- **Produktreife:** ehrlich **81 % → 85 %** (geschätzt): die Lücken des Urteils sind im
  beschlossenen Umfang geschlossen und belegt. Offen bleiben die Herkunft als Identität,
  der späte Controller ohne Helfer-DLL, die Dateigröße von `WebView2_Native.au3`, der
  CI-Lauf auf GitHub und das Release selbst.
