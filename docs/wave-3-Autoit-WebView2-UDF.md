# Wave 3 Handover — Autoit-WebView2-UDF

**Repo:** `Ralle1976/Autoit-WebView2-UDF` (public)
**Branch:** `fleet/job-mxdq855e-bb7271`
**Base:** `main @ ce92398`
**Datum:** 2026-12-08
**Job:** `job-mxdq855e-bb7271` (Wave 3: Roadmap-Feature & Umsetzung, plus erste Wave-4-Funktion)

---

## 1. Stand

Wave 3 (Seiten-Interaktion) ist fertig, und die erste Kernfunktion von Wave 4
(Skript-Dialoge) ist im selben Branch umgesetzt. Kein Merge, kein Deploy, kein Publish —
das bleibt Tango-GO.

**Produktfortschritt (hartes Gesetz erfüllt):**

| Umfang | Was neu ist | Vorher |
|---|---|---|
| Wave 3 | Acht Funktionen der Seiten-Interaktion (`_WebView2_WaitForElement`, `_WebView2_ElementExists`, `_WebView2_GetElementText`, `_WebView2_GetElementValue`, `_WebView2_GetElementAttribute`, `_WebView2_GetElementProperty`, `_WebView2_SetElementValue`, `_WebView2_ClickElement`) | Nur handgeschriebene Scripts, `Sleep`-Raten, JSON-Anführungszeichen von Hand entfernen |
| Wave 3 | `_WebView2_JsonUnquote`, eigenes Ausführungsmodul, Selbsttest-Runner für AutoIt, verspätete Antworten werden verworfen | Kein Dekoder, kein ausführbarer AutoIt-Test, rohe Scripts konnten die Antwort eines früheren Aufrufs liefern |
| Wave 4 | `_WebView2_SetScriptDialogCallback`: `alert`, `confirm`, `prompt`, `beforeunload` werden ohne Menschen beantwortet | Jeder Dialog blockierte die Seite bis zum Timeout |

Der 15-Minuten-Test ist damit erfüllt: Formular füllen, das erst spät erscheint, Ergebnis
lesen — und eine Seite mit `confirm()` vor dem Absenden hängt nicht mehr.

## 2. Geänderte Dateien

| Datei | Art | Inhalt |
|---|---|---|
| `Include/WebView2_Dialog.au3` | **neu** | Skript-Dialoge: Ereignis-Empfänger, Richtlinien, Rückruf; eigenes Modul, vom Schirm eingebunden |
| `Include/WebView2_Dom.au3`, `WebView2_DomScripts.au3` | neu (Wave 3) | Seiten-Interaktion und Script-Templates |
| `Include/WebView2_Execute.au3`, `WebView2_Json.au3` | neu (Wave 3) | Ausführungsschicht, JSON-String-Literale |
| `Include/WebView2_COM.au3` | geändert | Enum `COREWEBVIEW2_SCRIPT_DIALOG_KIND` (4 Konstanten) |
| `Include/WebView2_Native.au3` | geändert | `#include "WebView2_Dialog.au3"` (1 Zeile) |
| `Examples/Example_ScriptDialogs.au3` | **neu** | Laufbares Demo mit drei Richtlinien; `/proof` = selbstverifizierend |
| `Examples/includes/ScriptDialogs_Page.au3` | **neu** | Demo-Seite (Workbench-Layout nach `DESIGN.md`) |
| `Examples/includes/ScriptDialogs_Proof.au3` | **neu** | 49 Prüfungen des Nachweises, nutzt den vorhandenen Proof-Kit |
| `Examples/Example_PageInteraction.au3` + `includes/PageInteraction_*` | neu (Wave 3) | Demo und Nachweis der acht DOM-Funktionen |
| `tests/au3/DialogSelfTest.au3` | **neu** | 41 Prüfungen der Entscheidungsregeln ohne Browser |
| `tests/au3/JsonSelfTest.au3`, `DomSelfTest.au3`, `SelfTestKit.au3` | neu (Wave 3) | Selbsttests, vom `run_checks.py`-Glob gefunden |
| `tests/lib/page-*.js` | neu (Wave 3) | Offline-Tests der Templates gegen ein nachgebautes Dokument |
| `README.md`, `docs/wiki/*`, `docs/WebView2_UDF_Manual.html`, `INSTALL.md`, `SECURITY.md`, `CHANGELOG.md` | geändert | Feature-Zeile, API-Tabellen, Abschnitt „Answering page dialogs", Fehlerbild „Page hängt bei alert()", Vertrauensmodell |
| `docs/SPEC_WALL.md`, `docs/ACCEPTANCE_TESTS.md`, `docs/RAHMENPLAN.md`, `ROADMAP.md` | geändert | Wave-4-Abschnitt (S-DLG, AT-26…AT-34), Rollenbefragung, Entscheidungen 27–30, Messwerte |
| `docs/assets/scriptdialogs-proof.png` | **neu** | Gerenderter Live-Nachweis (32 826 Bytes) |
| `docs/RELEASE_CHECKLIST.md` | geändert | Gate-Zahlen und Live-Nachweise für diesen Branch |

## 3. Gates (alle grün, lokal verifiziert)

| Gate | Kommando | Ergebnis |
|---|---|---|
| Hygiene (Secrets/Pfade/AI-Artefakte) | `python scripts/run_checks.py` | **PASSED** — 0 Findings über 192 Dateien |
| Protocol vs. WebView2 SDK 1.0.3650.58 | `python scripts/run_checks.py` | **PASSED** — 40 UDF-VTable-Zugriffe, 5 Message-IDs, 13 DllCall-Signaturen |
| JS-Syntax | `node --check` (via run_checks.py) | **PASSED** — 74 Dateien |
| AutoIt-Syntax 3.3.16.1 | `run_checks.py --au3check <Au3Check.exe>` | **PASSED** — 43 Dateien |
| AutoIt-Selbsttests | `run_checks.py --autoit3 <AutoIt3.exe>` | **PASSED** — 3 Dateien (Dialog: 41 von 41) |
| Offline-Suite | `node tests/run-tests.js` | **PASSED** — 13 Bridge + 11 Injection + 17/6/9 Page + 3 CSP, 0 fehlgeschlagen |
| Docs/UDF-Oberfläche | via run-tests.js | 48 Funktionen ↔ 50 README-Zeilen ↔ 48 Wiki-Abschnitte |

## 4. Live-Nachweis (WebView2 Runtime 158.0.4370.61, AutoIt 3.3.16.1)

| Nachweis | Ergebnis |
|---|---|
| `Example_ScriptDialogs.au3 /proof` x64 | **Exit 0, 51 PASS, 0 FAIL**, `RESULT: ALL CHECKS PASSED`, PNG 32 826 Bytes |
| dasselbe x86 | **Exit 0, 51 PASS, 0 FAIL** |
| `Example_PageInteraction.au3 /proof` x64 | **Exit 0, 121 PASS** (Regression unverändert) |
| `Example_LiveSmoke.au3` | **RESULT: ALL CHECKS PASSED** |
| `Example_ScriptInjection.au3 /proof` | **Exit 0**, 101 Nachrichten aus einer Seite ohne `postMessage` |
| `Example_WebMessage.au3 /proof` | **Exit 0**, callback=116 poll=115 |

Screenshot visuell geprüft: `docs/assets/scriptdialogs-proof.png` — Graphit-Fläche, eine
Akzentfarbe nur für die Hauptaktion, Zeilen statt Karten, Mono-Werte rechts, Statusfarbe
`#4ade80` für das Ergebnis. Kein `REJECT: AI-SLOP`.

Leck-Prüfung des Nachweis-Protokolls: keine Zeile mit Seiteninhalt (Meldungen, Adressen
oder Werte erscheinen nicht auf der Console).

## 5. Gefundene und behobene Punkte aus diesem Lauf

1. **`IsFunc()` nimmt in AutoIt 3.3.16.1 ein Funktionsobjekt, keinen Namen.** Ein
   `IsFunc("_OnDialog")` ist immer 0. Die Prüfung wandelt deshalb zuerst einen reinen
   Identifier (`^[A-Za-z_][A-Za-z0-9_]*\z`) und lässt `Execute("IsFunc(" & $name & ")")`
   das Objekt auflösen. Der Guard hält `Execute` und `Call` frei von Code; der Selbsttest
   prüft `"Func()"`, `"A & B"` und einen Namen mit Zeilenumbruch als abgelehnt.
2. **Die Runtime liest `AreDefaultScriptDialogsEnabled` beim Erzeugen eines Dokuments.**
   Wird die Funktion nach `_WebView2_WaitForNavigation` aufgerufen, bleibt die geladene
   Seite bei ihren Dialogen und das Script läuft in sein Zeitlimit (gemessen: 5 s Timeout).
   Vor der Navigation installiert, antwortet der Rückruf in 32 ms — und auf jeder späteren
   Navigation derselben Instanz erneut. Die Reihenfolge steht in Funktions-Doku, README,
   Wiki, Handbuch, SECURITY.md und im Beispiel; der Nachweis nutzt sie.
3. **`_WebView2_GetSource` meldet `about:blank` für `NavigateToString`-Seiten**, das
   Dialog-Ereignis liefert dagegen die `data:`-URL der Seite. Der Nachweis prüft das
   Schema statt Gleichheit; der Messwert steht in der SPEC_WALL.
4. **Ein NUL in einer Dialog-Meldung beendet den Text.** Die Runtime liefert die Meldung
   als C-Zeichenkette; der Text dahinter gehört nicht mehr dazu. Die Spezifikation sagt
   das jetzt, statt NUL-Durchreichung zu versprechen.
5. **Ein Test-Helfer stürzte ab, wenn er ein Array statt eines Zeigers bekam.** Die
   öffentliche Funktion löst das Array vorher auf; der Helfer ist intern und erwartet den
   rohen Zeiger. (Kein Produktfehler, aber im Sandkasten sichtbar geworden.)

## 6. Restlücken für Wave 4/5

1. **`NewWindowRequested`** — erledigt in Wave 5 (`_WebView2_SetNewWindowPolicy`, Branch
   `fleet/job-mxejpc3u-62c0de`): blockieren / Runtime entscheiden lassen / Systembrowser /
   Rückruf je Anfrage.
2. **`NavigationStarting` abbrechen**: eine Allow-List von Ursprüngen wäre der nächste
   Sicherheitsbaustein (die Doku nennt heute nur das Rezept mit `_WebView2_GetSource`).
3. **`_WebView2_ExecuteScript` und verspätete Antworten**: die Seiten-Interaktion ist
   geschützt, der rohe Aufruf nicht (dokumentiert und gemessen).
4. **`$fCallback` von `_WebView2_ExecuteScriptAsync` wird nie aufgerufen** (dokumentiert).
5. **Release**: Tag `v2.1.0`, PR und die Antwort auf Issue #1 warten auf Tango-GO.
6. **Aufräumen**: ältere `fleet/*`-Branches, die bereits in `main` stecken.

## 7. Merge-Vorschlag

```
git checkout main && git merge --no-ff fleet/job-mxdq855e-bb7271
```

Danach: `docs/RELEASE_CHECKLIST.md` prüfen, PR öffnen, Tag `v2.1.0` nach Tango-GO.

---

## Beleg-Kurzfassung (für Orchestrator/Hub)

- **Stand:** Wave 3 fertig + erste Wave-4-Kernfunktion (Skript-Dialoge); alle Gates grün; Live-Nachweis x64/x86 je 51 PASS, Exit 0; Regression PageInteraction 121 PASS, LiveSmoke/ScriptInjection/WebMessage grün.
- **Neue Kernfunktion:** `_WebView2_SetScriptDialogCallback` — verwirft/akzeptiert Dialoge oder entscheidet je Dialog; vor der ersten Navigation installiert; 51 Live-Prüfungen, 41 Selbsttests.
- **Geänderte Dateien:** siehe Abschnitt 2 (neu: `Include/WebView2_Dialog.au3`, `Examples/Example_ScriptDialogs.au3`, `Examples/includes/ScriptDialogs_*`, `tests/au3/DialogSelfTest.au3`, `docs/assets/scriptdialogs-proof.png`; Doku/Spec aktualisiert).
- **Commit-SHA:** siehe `fleet_complete_job` (Branch `fleet/job-mxdq855e-bb7271`).
- **Produktreife:** ehrlich **55 % → 62 %** (Seiten-Interaktion schließt die P1-Lücken, Dialoge eine P2-Lücke; offen bleiben Release-Tag/PR/Issue, `NewWindowRequested`, `NavigationStarting`, Ursprungs-Bindung und der rohe Script-Pfad).
