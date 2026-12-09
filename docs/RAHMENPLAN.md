# Rahmenplan — Autoit-WebView2-UDF

**Stand:** 2026-12-08 · **Meilensteine:** Seiten-Interaktion (Wave 3), Skript-Dialoge (Wave 4), Neue Fenster (Wave 5), NavigationStarting (Wave 6) · **Ziel-Branch:** `main`

Der Rahmenplan ist der interne Plan des Projekts: wohin das Produkt soll, woran es
gemessen wird, was es nicht sein soll und in welcher Reihenfolge fehlende Kernfunktionen
geschlossen werden. Die Nutzer-Doku bleibt README und Wiki; hier steht das Warum.

## 1. Vision

Eine AutoIt-Anwendung steuert eine moderne Webseite so, wie es früher mit dem
Internet Explorer möglich war: Element finden, darauf warten, es lesen, ausfüllen,
anklicken — nativ über die Edge-WebView2-Runtime, ohne ActiveX und ohne Drittanbieter-OCX.

## 2. Benchmark

Gemessen wird an zwei realen Referenzprodukten:

| Referenz | Stärke | Grenze |
|---|---|---|
| **AutoIt `IE.au3`** | Drei Zeilen für ein Formular (`_IEGetObjById` → `_IEFormElementSetValue` → `_IEAction`), gleicher Namensstil | Läuft nur mit der IE-Engine |
| **Playwright / Puppeteer** | `waitForSelector`, `fill`, `click`, `textContent`, `getAttribute`; `fill` funktioniert auch mit React & Co. | Braucht eine Node-Laufzeit, kein AutoIt |

### Der 15-Minuten-Test

> „Auf einer Seite, die ich nicht besitze, ein Formular ausfüllen, das erst nach einer
> Sekunde erscheint, und das Ergebnis lesen."

| Weg | Aufwand | Fallstricke |
|---|---|---|
| `IE.au3` | 3 Zeilen | IE-Engine |
| Playwright | 3 Zeilen | Node statt AutoIt |
| **UDF bis Wave 2** | 15–30 Zeilen pro Formular: Handgeschriebenes JavaScript, `Sleep`-Raten, Entfernen der JSON-Anführungszeichen von Hand | Das Wiki zeigte ein falsches Entfernen (Anführungszeichen im Wert, `\"` und `\n` bleiben kodiert); Frameworks bekommen die Änderung nicht mit; kein Warten auf spät gerenderte Elemente |
| **UDF ab Wave 3** | 3 Zeilen: `_WebView2_WaitForElement` → `_WebView2_SetElementValue` → `_WebView2_GetElementText` | — |

### Fähigkeiten-Matrix

| Fähigkeit | `IE.au3` | Playwright | UDF bis Wave 2 | UDF ab Wave 3 |
|---|---|---|---|---|
| Auf ein Element warten | `_IELoadWait` (nur Dokument) | `waitForSelector` | von Hand | `_WebView2_WaitForElement` |
| Element prüfen | — | `isVisible`, `count` | von Hand | `_WebView2_ElementExists` |
| Text lesen | `_IEPropertyGet(…, "innertext")` | `textContent` | von Hand | `_WebView2_GetElementText` |
| Formularwert lesen / schreiben | `_IEFormElementGetValue` / `…SetValue` | `inputValue` / `fill` | von Hand | `_WebView2_GetElementValue` / `…SetElementValue` |
| Attribut lesen | `_IEPropertyGet` (fester Satz) | `getAttribute` | von Hand | `_WebView2_GetElementAttribute` |
| Eigenschaft lesen (`checked`, `selectedIndex`) | direkt am Objekt | `isChecked`, `evaluate` | von Hand | `_WebView2_GetElementProperty` |
| Klicken | `_IEAction(…, "click")` | `click` | von Hand | `_WebView2_ClickElement` |
| Skript-Dialoge (`alert`, `confirm`, `prompt`) | blockieren den Aufrufer | `page.on('dialog')`, ohne Handler automatisch verworfen | blockieren die Seite, bis ein Mensch klickt | `_WebView2_SetScriptDialogCallback` |
| Script-Ergebnis dekodieren | — | — | von Hand, im Wiki falsch | `_WebView2_JsonUnquote` |
| Fremde Seite auslesen, ohne dass sie mitwirkt | — | — | `_WebView2_InjectValuePoller` (Wave 2) | unverändert |

### Priorisierte Lücken

| Prio | Lücke | Status |
|---|---|---|
| P1 | Seiten-Interaktion (warten, lesen, schreiben, klicken) und Dekoder für Script-Ergebnisse | **Wave 3 — dieser Meilenstein** |
| P1 | Console-Rauschen: Trace-Zeilen je `_WebView2_ExecuteScript`-Aufruf | erledigt in Wave 3: gemeldet wird nur ein gescheitertes Script und ein verworfenes verspätetes Ergebnis |
| P1 | Die AutoIt-Seite hat keine ausführbaren Tests, nur eine Syntaxprüfung | Grundstein in Wave 3; zehn Selbsttests mit 561 Prüfungen je Architektur in der Test-Welle (`tests/README.md`) |
| P2 | Script-Dialoge (`alert` / `confirm` / `prompt` blockieren die Seite) | **Wave 4 — erste Funktion in diesem Branch** |
| P2 | `NewWindowRequested` (`target="_blank"`) | **erledigt in Wave 5**: `_WebView2_SetNewWindowPolicy` (blockieren / Runtime entscheiden lassen / Systembrowser / Rückruf je Anfrage) |
| P2 | Abbruch in `NavigationStarting` (allow-list of origins) | **erledigt in Wave 6**: `_WebView2_SetNavigationPolicy` (blockieren / Runtime entscheiden lassen / Origin-Liste mit Schema-Regeln / Rückruf je Navigation) |
| P2 | Globale Singletons: ein verspätetes Ergebnis nach einem Timeout kann beim rohen `_WebView2_ExecuteScript` als Ergebnis des nächsten Aufrufs zurückkommen (gemessen). Die Funktionen der Seiten-Interaktion sind durch die Nummer im Ergebnis geschützt. Fix-Skizze: vor jedem Start einmal Nachrichten pumpen und eine bereits fertige Antwort verwerfen; das schließt nur die Lage „Antwort liegt schon bereit". Ein Script, das noch läuft, ist ohne Kennzeichnung nicht von dem des eigenen Aufrufs zu unterscheiden | dokumentiert in Funktions-Doku und `SECURITY.md`; Fix offen |
| P2 | `$fCallback` von `_WebView2_ExecuteScriptAsync` wird nie aufgerufen (dokumentiert, nicht behoben) | offen |
| P2 | Ursprungs-Bindung: Eingaben nur an ein Dokument mit erwarteter Adresse (heute Rezept in der Doku) | offen |
| P3 | Downloads, `PrintToPdf`, Cookies und Profile | offen |

## 3. Rollenbefragung

Befragt wurde, bevor Code entstand. Ergebnis je Rolle:

| Rolle | Befund | Umsetzung im Meilenstein |
|---|---|---|
| Produktleitung | Nach Wave 2 liest die UDF Werte aus fremden Seiten, kann aber nichts hineinschreiben (Restlücke 4 aus `wave-2-Autoit-WebView2-UDF.md`) | Schreib- und Klickfunktionen |
| Fach-Analytik | Ablauf „warten → prüfen → lesen/schreiben → klicken". Fehlerzustände: nicht gefunden, Selector ungültig, Timeout, Script gescheitert, Element hat die Eigenschaft nicht | Ein Script je Aufruf, eine Fehlertabelle für alle Funktionen |
| Architektur | `_WebView2_ExecuteScript` steckt in der Schirmdatei `WebView2_Native.au3`; ein Modul darüber, das Native einbindet, wäre ein Include-Kreis | Script-Ausführung als eigene Schicht (Abschnitt 4) |
| UX und Handling | Ein Include genügt; gleiche Fehlercodes wie `WebView2_Script.au3`; ein Warten, das rund 14 Scripts pro Sekunde sendet (gemessen), darf die Console nicht fluten | Native bindet alles ein; Trace-Zeilen je Aufruf entfernt |
| Security | Selector, Wert und Attributname sind halb-vertraut; alles, was aus der Seite kommt, ist unvertraut | Dynamischer Text nur als JSON-String-Literal; `SECURITY.md` |
| Präsentation | README, Wiki, Beispiel und Nachweis müssen dasselbe zeigen | Selbstverifizierendes Beispiel mit `/proof` |
| QA | Neue Tests müssen vor dem Fix fehlschlagen; Live-Nachweis mit echter WebView2-Runtime; Screenshot-Prüfung | `ACCEPTANCE_TESTS.md` |

## 4. Schichtenplan

```
WebView2_Json.au3          JSON-String-Literale: Escape, Quote, Unquote   (keine Abhängigkeit)
WebView2_COM.au3           COM-Helfer und Konstanten
WebView2_Callbacks.au3     Handler und Warteschleifen
WebView2_Execute.au3       Script ausführen (aus Native herausgelöst)     → COM, Callbacks
WebView2_Capture.au3       Screenshot
WebView2_Runtime.au3       Runtime-Erkennung
WebView2_Script.au3        Script in jedes Dokument injizieren
WebView2_DomScripts.au3    Script-Templates und Zuordnung der Ergebnisse  → Json
WebView2_Dom.au3           Seiten-Interaktion                            → Execute, DomScripts
WebView2_Dialog.au3        Skript-Dialoge beantworten                   → Callbacks, COM, Events
WebView2_Events.au3        Tabelle: welches gemeinsame Ereignis ist auf welcher Instanz registriert   → COM, Callbacks
WebView2_Notify.au3        Fenster der UDF, auf dem die Helfer-DLL meldet, wie eine Erzeugung endete   → Callbacks
WebView2_CreateHandlers.au3   Empfänger für Umgebung und Controller      → COM, Callbacks, Notify
WebView2_UserDataFolder.au3   Blick auf den Benutzerdaten-Ordner, bevor die Erzeugung die Runtime startet   (keine Abhängigkeit)
WebView2_Native.au3        Schirm: bindet alle Module ein
```

Der Pfeil zeigt, wen ein Modul einbindet. Der Graph ist azyklisch. Neue Module werden
unterhalb von `WebView2_Native.au3` angesiedelt und dort eingebunden; `WebView2_Native.au3`
und `WebView2_Callbacks.au3` sind historisch gewachsen und größer als 500 Zeilen, `WebView2_COM.au3`
mittlerweile auch — neuen Code nehmen sie nicht mehr auf, nur Umzüge heraus.

## 5. Nicht-Ziele

- Kein vollständiger JSON-Parser (dafür `Json.au3`); `_WebView2_JsonUnquote` dekodiert nur String-Literale.
- Keine eigene Selector-Engine — `document.querySelector` entscheidet, was gültig ist.
- Keine Eingabe-Simulation über Tastatur oder Maus: kein „Tippen", kein Scrollen, keine Sichtbarkeits- oder Aktivierbarkeitsprüfung.
- Keine `contenteditable`-Elemente, kein Schreiben in Kinder-Frames, kein Shadow DOM.
- Keine Vertrauensstufe für Klicks: `click()` erzeugt ein unvertrautes Ereignis.
- Keine Ursprungs-Bindung von Eingaben an eine Adresse; die Doku nennt das Rezept (siehe Lücken P2).

## 6. Meilensteine

| Meilenstein | Inhalt | Stand |
|---|---|---|
| Wave 2 | Script-Injection, Value-Poller | abgeschlossen |
| Wave 3 | Seiten-Interaktion, JSON-Dekoder, Schicht für Script-Ausführung, Grundstein AutoIt-Selbsttests | abgeschlossen |
| Wave 4 | Script-Dialoge, zwei Instanzen in einem Prozess, Erzeugung ohne Hängbleiben (Test-Welle: zehn Selbsttests, Live-Matrix x64 und x86) | abgeschlossen |
| Wave 5 | `NewWindowRequested`: `_WebView2_SetNewWindowPolicy` | abgeschlossen |
| Wave 6 | `NavigationStarting`: `_WebView2_SetNavigationPolicy` | abgeschlossen |
| Release | Tag v2.1.0 | Entscheidung des Maintainers; kein automatisches Publish |

## 7. Kritik und Entscheidungen

Vor dem Code standen zwei Kritikrunden am Entwurf von Spezifikation und Rahmenplan:

- **Erste Runde — Spezifikationskritik ohne Vorwissen, vor der Messkampagne.** Urteil:
  weitermachen mit Änderungen, 25 Befunde, davon drei Blocker. Ihr Wortlaut wurde nicht
  im Repository abgespeichert. Erhalten sind die Entscheidungen, die aus der Auswertung
  in die Spezifikation eingegangen sind. Die Tabelle nennt deshalb zu jeder Entscheidung
  den Anlass, aber keine Nummer eines Befunds: diese Zuordnung ist nicht mehr belegbar.
- **Zweite Runde — Logik-Kritik am Entwurf durch einen unabhängigen Reviewer**, der
  seine Feststellungen selbst nachmaß: AutoIt 3.3.16.1 (x64), WebView2-Runtime, Node,
  Fuzzing des Dekoders gegen `JSON.parse`, echtes React 18.3.1. Urteil: „With these
  fixes the design is implementable." 20 Befunde: 1 Blocker, 8 Major, 7 Minor, 4 Nits.
  Die Entscheidungen 15 bis 24 sind daraus entstanden; jede ist im Sandkasten gegen die
  echte Runtime nachgemessen (x64 und x86: je 99 von 99 Prüfungen bestanden).

Die Module wurden vor jeder Zeile im Repository in einer Sandbox gegen die echte Runtime
gemessen (x64 und x86: je 99 von 99 Prüfungen bestanden, Console still). Der Nachweis im
Repository (`Examples/Example_PageInteraction.au3 /proof`) bestand am 2026-12-08 mit x64
und x86 je 121 `PASS`-Zeilen ohne Fehlschlag; die Entscheidungen 25 und 26 stammen aus
seinem ersten Lauf, der sechs Prüfungen fehlschlagen ließ. Die Messwerte
stehen in Abschnitt 8 der `SPEC_WALL.md`.

| Nr | Entscheidung | Anlass | Verworfener Weg |
|---|---|---|---|
| 1 | Ein Script je Aufruf, das Element sucht und die Aktion ausführt | Entwurfsprüfung: zwei Round-Trips, das Element kann dazwischen verschwinden | Zwei-Schritt-Protokoll |
| 2 | Ergebnis als Feld `["<Nummer>",<Ergebnis>]` | Messung: WebView2 sortiert die Schlüssel eines Objekts alphabetisch, die Nummer als Schlüssel stand nicht vorn | Objekt mit Nummer als Schlüssel |
| 3 | Fehler nur über `SetError` zurückgeben; ein statischer Test wacht darüber | Sandbox: 16 Prüfungen schlugen mit `@error = 0` fehl, weil `Return _WV2DOM_Classify(…)` die Makros zurücksetzt | Aufruf direkt zurückgeben |
| 4 | `_WebView2_GetElementText` liefert `innerText`, für ein Element, das nichts anzeigt, `textContent` | Entwurfsprüfung: `textContent` enthält Skript-Text und Verstecktes und nicht das, was der Nutzer sieht. Erster Lauf des Nachweises: drei Prüfungen lasen ein leeres Ergebnis, weil der Browser `innerText` in einem eingeklappten Abschnitt leer liefert (siehe 26) | `textContent` |
| 5 | `_WebView2_GetElementProperty` als achte Funktion | Entwurfsprüfung: `checked` und `selectedIndex` sind Eigenschaften, keine Attribute | Ohne bleiben nur rohe Scripts |
| 6 | Klick auf ein deaktiviertes Element meldet 5/4 | Entwurfsprüfung: `True` hätte verschwiegen, dass nichts passiert ist | `True` |
| 7 | Setzen lehnt ab: Datei-Eingabe, Checkbox, Radio, `select` ohne passende Option (5/5 bis 5/7) | Entwurfsprüfung: still etwas anderes tun als das Verlangte wäre eine Falle | Auf `click()` umleiten |
| 8 | Wert ist Text oder Zahl, kein Bool | Messung: AutoIt macht aus `True` den Text `True` | Bool annehmen |
| 9 | Timeout streng prüfen (`IsNumber`, sonst 1/3) | Maßstab `WebView2_Script.au3`: eine Zahl in Textform lehnt die UDF dort ebenfalls ab | Text-Zahl umwandeln |
| 10 | Mindestens 50 ms je Prüfung im Warten | Messung: die letzte Prüfung bekam 2 ms Rest und druckte eine Timeout-Zeile | Rest-Budget unverändert |
| 11 | Keine Ursprungs-Bindung als API | Entwurfsprüfung: kein Referenzprodukt hat sie; das Risiko gehört in die Doku, die Funktion in das Backlog | Parameter mit erwarteter Adresse |
| 12 | `WebView2_Dom.au3` und `WebView2_DomScripts.au3` statt einer Datei | Governance: die eine Datei hatte 512 Zeilen | Eine Datei |
| 13 | Der Schutz vor verspäteten Antworten steckt in einem eigenen internen Helfer; `_WebView2_ExecuteScript` bleibt unverändert | Entwurfsprüfung: S-X-1 verspricht identisches Verhalten | Matching in `_WebView2_ExecuteScript` einbauen |
| 14 | `$fCallback` von `_WebView2_ExecuteScriptAsync` wird ehrlich dokumentiert, nicht eingebaut | Befund beim Lesen des Codes: der Parameter wird nie aufgerufen; die Funktion liegt außerhalb des Meilensteins | Feature einbauen |
| 15 | `\uXXXX` wird mit `Dec($sHex, 1)` dekodiert; die vier Ziffern werden einzeln geprüft, nur ASCII-Hexadezimalziffern zählen, und der Fehler nennt die Position des ersten falschen Zeichens | Kritik, zweite Runde (Blocker): `Dec("0x41")` ergibt 0 in AutoIt, jede Fluchtfolge wäre zu NUL geworden (543 von 543 Fuzz-Vektoren falsch). Die Position zeigte auf den Backslash; `StringIsXDigit` nimmt Vollbreite-Ziffern an | `Dec("0x" & $sHex)`, die ganze Folge auf einmal prüfen |
| 16 | Das Warten gibt nach einer verlorenen Prüfung nicht auf. Es prüft weiter, bis das Budget aufgebraucht ist; eine Prüfung bekommt höchstens 5000 ms, nie mehr, als das Warten noch hat, und nie weniger als 50 ms | Kritik, zweite Runde: auf einer 6 s blockierten Seite endete das Warten mit 2/2 nach 5011 ms trotz 15 s Budget. Mit der neuen Regel gemessen: 7 s blockiert, Budget 20 s, `True` nach 6,9 s | Eine verlorene Prüfung als Fehler werten |
| 17 | Der Schutz vor verspäteten Antworten gilt für die Seiten-Interaktion. Beim rohen `_WebView2_ExecuteScript` bleibt die Gefahr und wird gemessen dokumentiert (S-X-8). Die Zeile über eine verworfene Antwort nennt keinen Inhalt | Kritik, zweite Runde: Ein Aufruf bekam die Antwort eines früheren als Erfolg; ein Auszug von 100 Zeichen Seitentext stand ungeprüft auf der Console | Rohe Scripts ebenfalls kennzeichnen (ändert den Geltungsbereich von Script-Variablen) |
| 18 | Jeder Text, der die Seite verlässt, läuft durch `w()` und ersetzt ein einzelnes Surrogat durch U+FFFD | Kritik, zweite Runde, mit instrumentiertem Callback nachgemessen: Ein Ergebnis mit einzelnem Surrogat kommt nie an, die Runtime reicht es erst beim Schließen des Controllers weiter. Nachgebaut: Der rohe Aufruf läuft bis zum Timeout (Fehler 4) | Auf der Host-Seite wiederherstellen (die Runtime liefert nichts) |
| 19 | `_WebView2_JsonEscape` kodiert NUL als `\u0000` | Messung: Ein Script mit rohem NUL endet für die Seite am NUL (`1+1` NUL `+1` ergibt 2) | NUL als Eingabe ablehnen |
| 20 | `True` beim Setzen heißt: Das Element hält den Wert Zeichen für Zeichen. Sonst 5/8 ohne Ereignis; das Element hält dann den veränderten Wert | Kritik, zweite Runde: Das Script meldete `true`, obwohl der Browser den Wert geändert hatte (Zeilenumbruch, Zahlen-Feld) | `true` unabhängig vom Element; den Wert stillschweigend zurücksetzen |
| 21 | Setzen auf ein deaktiviertes Element meldet 5/4, wie der Klick | Kritik, zweite Runde: Deaktivierte Elemente nahmen den Wert an | Setzen erlauben |
| 22 | Die Zeiger-Prüfung lehnt Felder mit weniger als drei Elementen und mehrdimensionale Felder ab (1/1) | Kritik, zweite Runde: Ein Feld mit zwei Elementen brach mit einem fatalen AutoIt-Fehler ab | Feld ohne Längenprüfung |
| 23 | Grenzen werden benannt, nicht still geduldet: Warte-Abstand von rund 70 ms; `0` heißt eine Prüfung von höchstens 5 s; Zahlen können in Exponentenschreibweise übergeben werden; nur `input` und `change`, keine Tasten- oder `blur`-Ereignisse; rohe Steuerzeichen im String-Literal akzeptiert der Dekoder (über WebView2 unerreichbar) | Kritik, zweite Runde: Zeitverhalten, Zahlenform, Ereignisse, Milde des Dekoders | Obere Grenze für Timeouts; `InputEvent` mit `composed` |
| 24 | Der Framework-Test heißt „framework-artiger Tracker" und führt die naive Zuweisung als Gegenprobe mit; echtes React nennt die Doku als Messung der Kritikrunde | Kritik, zweite Runde: Mit echtem React 18.3.1 feuert `onChange` über den Prototyp-Setter einmal, bei naiver Zuweisung gar nicht | „React-kompatibel" ohne Gegenprobe |
| 25 | Die Spezifikation (S-V-6) begründet den Prototyp-Setter richtig: Ein eigener Setter auf der Instanz wird übergangen, nicht benachrichtigt. Das ist Absicht — das Framework sieht am `input`-Ereignis einen geänderten Wert | Erster Lauf des Nachweises: Die Gegenprobe (naive Zuweisung) meldete „none", und die Spezifikation behauptete das Gegenteil. Ursache war die Demo-Seite, die ihre Anzeige nur bei Ereignissen auffrischte; die Messung der Kritikrunde und der nachgebaute Tracker zeigen beide in dieselbe Richtung | Spezifikation stehen lassen; Erwartung des Nachweises senken |
| 26 | `_WebView2_GetElementText` liest ein Element, das nichts anzeigt, als `textContent`; entscheidend ist `checkVisibility()` (S-V-14) | Erster Lauf des Nachweises: Label, `<output>` und Rohtexte im geschlossenen `<details>` kamen leer zurück. Messung: `innerText` ist dort für jedes Element leer, für ein verstecktes Element draußen gleich `textContent`; `checkVisibility()` unterscheidet beide von einem dargestellten Element | Erwartung senken; immer `textContent` |

### Wave 4: Entscheidungen zu den Skript-Dialogen

| Nr | Entscheidung | Anlass | Verworfener Weg |
|---|---|---|---|
| 27 | Nur eine Funktion, `_WebView2_SetScriptDialogCallback`, mit drei Richtlinien: `False` (Vorgabe, verwerfen), `True` (annehmen), Funktionsname (je Dialog entscheiden) | Benchmark: Playwright und Puppeteer verwerfen Dialoge ohne Handler; IE.au3 hatte keine Antwortmöglichkeit. Ein Modus-Schalter und ein separater Rückruf wären zwei Funktionen für denselben Entschluss | Zwei Funktionen (`SetMode` plus `SetHandler`), numerische Modi |
| 28 | Die Funktion schaltet die Standard-Dialoge der Runtime ab und registriert das Ereignis erst bei ihrem Aufruf | SDK-Doku: `ScriptDialogOpening` feuert nur, wenn `AreDefaultScriptDialogsEnabled` `FALSE` ist. Bis zum Aufruf bleibt das Verhalten der UDF unverändert; ein stilles Abschalten beim Erzeugen wäre eine Überraschung | Dialoge beim `_WebView2_Create` immer abschalten |
| 29 | Der Rückruf bekommt vier Texte und entscheidet synchron; er darf keine WebView2-Funktion aufrufen | Der Empfänger läuft im Fenster-Nachrichtenkreis, während die Seite auf die Antwort wartet. Ein verschachtelter Script-Aufruf würde den gemeinsamen Antwort-Empfänger derselben UDF benutzen. Bei Playwright ist der Handler ebenfalls synchron | Deferral und asynchrone Entscheidung; ein Objekt statt vier Texte |
| 30 | Ein nicht definierter Funktionsname wird vor jeder Änderung abgelehnt (1/2); eine fehlgeschlagene Rückruf-Ausführung verwirft den Dialog und meldet eine Zeile ohne Inhalt | S-DLG-7, S-DLG-10: eine halb gesetzte Richtlinie wäre schwer zu erkennen; ein Seiteninhalt auf der Console wäre ein Leck | Erst umstellen, dann prüfen; Fehler des Rückrufs annehmen |

### Rollenbefragung Wave 4

| Rolle | Befund | Umsetzung |
|---|---|---|
| Produktleitung | Dialoge sind der letzte harte Blocker des 15-Minuten-Tests: jedes `confirm` vor dem Absenden hängt die Automatisierung | Eine Zeile beantwortet sie, ein Rückruf entscheidet |
| Architektur | Der Empfänger darf nicht in `WebView2_Native.au3` oder `WebView2_Callbacks.au3` wachsen (S-X-6); Ereignis und Einstellung sind zwei Schnittstellen | Eigenes Modul `WebView2_Dialog.au3`, eingebunden vom Schirm |
| UX und Handling | Drei Richtlinien genügen; die Vorgabe muss dem Benchmark entsprechen (verwerfen) | `False` als Vorgabe, `True`, Funktionsname |
| Security | Dialogtexte sind Seiteninhalt; Annehmen von `beforeunload` ist eine Entscheidung des Aufrufers | Keine Console-Ausgabe, `SECURITY.md`-Abschnitt |
| QA | Der Vertrag ist ohne Browser prüfbar (Entscheidungsregeln); die Verdrahtung braucht die echte Runtime | `DialogSelfTest.au3` plus Live-Nachweis mit Screenshot |

### Wave 6: Entscheidungen zur NavigationStarting-Richtlinie

| Nr | Entscheidung | Anlass | Verworfener Weg |
|---|---|---|---|
| 31 | Nur eine Funktion, `_WebView2_SetNavigationPolicy`, mit vier Richtlinien: `"deny"` (Vorgabe, jede Navigation des obersten Dokuments abbrechen), `"allow"` (die Runtime entscheidet), ein Feld von Origins (Zulassungsliste), ein Funktionsname (je Navigation entscheiden) | Wie Entscheidung 27: ein Entschluss, eine Funktion; Playwright fängt Navigationen im Handler, `IE.au3` kannte den Abbruch nicht | Zwei Funktionen (`SetMode` plus `SetHandler`), numerische Modi |
| 32 | Ein Eintrag der Liste ist ein Ursprung: Schema und Host ohne Groß-/Kleinschreibung, der Vorgabe-Port (80, 443) zählt auf beiden Seiten nicht, ein Pfad ist kein Teil des Ursprungs. Ein Eintrag ohne `//` ist eine Schema-Regel (`"data"`); Adressen ohne Ursprung erreichen nur sie, und der Rückruf sieht ihre volle Adresse | `NavigateToString` reist als `data:`-Adresse ohne Ursprung: ohne Schema-Regel hält die Liste nicht einmal die eigene Seite | Einzelne Adressen samt Pfad vergleichen |
| 33 | Der durchgelassene Fall des Beispiels ist host-getrieben: Eine Seite kann eine `data:`-Navigation selbst nicht einmal anfragen — der Browser feuert `NavigationStarting` dafür nie | Messung auf der echten Runtime 158.0.4370.61, drei Läufe: kein Ereignis für die seiten-getriebene Navigation; der host-getriebene Weg feuert normal (`SPEC_WALL.md` 11.7) | Seiten-getriebene `data:`-Navigation als durchgelassenen Fall zeigen |
| 34 | Der Rückruf entscheidet synchron mit drei Argumenten (`$sUri`, `$bUserInitiated`, `$bIsRedirected`) und darf keine WebView2-Funktion aufrufen | Wie Entscheidung 29: der Empfänger läuft im Fenster-Nachrichtenkreis, während die Seite auf die Antwort wartet; ein verschachtelter Aufruf würde den gemeinsamen Antwort-Empfänger benutzen | Deferral und asynchrone Entscheidung |

### Design & Architecture Summary (v2.1.0 Navigation Policy)

| Area | Finding | Implementation |
|---|---|---|
| Product | Blocking `NavigationStarting` closes the remaining P2 gap: nothing stopped a loaded page from leaving the document | Single policy call sets the rule, optional callback decides per navigation |
| Specification | Allow-list entries are origins (no paths); originless URIs use scheme rules | Origin list with scheme rules; callback receives full URI |
| Architecture | Matches the new-window policy pattern: one public function, one instance event, one process policy | Dedicated `WebView2_Navigation.au3` module included by `WebView2_Native.au3` |
| UX & Handling | Default must fail closed: no unintended navigation unless explicitly permitted | `"deny"` default; example status bar shows each policy decision |
| Security | Applies only to the top-level document: inner frames navigate independently; page-initiated `data:` does not fire `NavigationStarting` | Explicit boundary documented in `SECURITY.md`; not a sandbox |
| QA | Chromium event behavior measured rather than assumed; contract testable offline and live | Measurement log in `SPEC_WALL.md` 11.7; `NavigationSelfTest.au3` + live `/proof` capture |

## 8. Rollenbefragung der nächsten Welle (Reverse Grill-ME, 2026-12-10)

Befragt wurde vor dem Entwurf, ohne den Nutzer zu unterbrechen. Die vollständige
Landkarte mit Workflow-, Randfall- und Lücken-Verzeichnis steht in `LANDKARTE.md`; die
Kollision der Wellen-Zählung (Fleet „Wave 5", Repo-Etappe nach `wave-7`) ist dort in
Abschnitt 4 dokumentiert.

| Rolle | Befund | Umsetzung im Entwurf |
|---|---|---|
| Produktleitung | Der Kern trägt den 15-Minuten-Test. Die nächste echte Nutzwert-Lücke ist der Rahmenname (Rahmen unterscheiden, die man nicht besitzt) und der Empfang häufig wechselnder Werte — Issue #1, offen seit 2026-10-07 | V1: Rahmenname, sichtbare Warteschlange, Pump (`LANDKARTE.md` Abschnitt 6) |
| Benchmark | Freie WebDriver- und CDP-UDFs decken viel ab, brauchen aber externes Fenster und Treiber; die Einbettung bleibt die Differenzierung | Postur in `LANDKARTE.md` Abschnitt 1 |
| Fach-Analytik | Randfälle: Rahmen vor der Registrierung, namenlose Rahmen, zwei Rahmen mit gleichem Namen, ein Rahmen, der während seiner Navigation zerstört wird, eine Zeile ohne Antwort, der eigene Nachrichtenkreis des Aufrufers | je eine Regel im Entwurf `SPEC_WALL.md` § 13 |
| Architektur | Die Ereignisquelle muss wechseln: den Namen gibt es nur am Rahmen (`ICoreWebView2Frame::get_Name`, `ICoreWebView2Frame2::add_NavigationStarting`, Liste über `ICoreWebView2_4::add_FrameCreated` — gelesen im SDK-Lieferstand 1.0.3650.58; keine Rahmen-Enumeration). `WebView2_Callbacks.au3` nimmt keinen neuen Code (S-X-6): der Pump-Aufruf landet in `WebView2_Execute.au3`, die Rahmen-Tabelle in `WebView2_FrameNavigation.au3` (201 Zeilen) | Entscheidungen 35–36; der Schichtenplan bleibt unverändert |
| UX und Handling | Der Rückruf-Vertrag ändert sich (drei zu vier Argumenten): `Call` scheitert bei abweichender Argumentzahl und würde die Navigation still abbrechen — der Wechsel muss laut sein (Doku, CHANGELOG, Selbsttest, Rot-Beleg). Das Rezept für Issue #1 gehört in Wiki und Troubleshooting | Entscheidung 40; Nachweis-Abschnitt des Entwurfs |
| Security | Der Rahmenname ist Seiteninhalt (unvertraut, nie Console) und keine Identität: zwei Rahmen dürfen denselben Namen tragen. Die Freigabe von Handler-Objekten nur nach Messung | Entscheidungen 37 und 39; `SPEC_WALL.md` § 13.5 |
| QA | Neue Prüfungen müssen vor dem Fix fehlschlagen. Die Close-Freigabe wird erst nach Sandbox-Messung entschieden. Die Oberflächen-Prüfung zählt die neuen Funktionen, beide Architekturen | Abschnitt J in `ACCEPTANCE_TESTS.md` |

Reflexion (vier Linsen): **Experte** — der Event-Quellwechsel ist der einfache Weg, den
das SDK vorgibt; ein Doppelpfad (altes plus neues Ereignis) würde jeden Rahmen doppelt
melden und wurde verworfen. **Blind-Spot-Scan** — der Wechsel bricht einen Vertrag
(Rückruf-Signatur), eine Grenze bleibt (Rahmen vor der Registrierung), und die Freigabe
von Handler-Objekten ist messungs-gated statt angenommen. **3D-Blick** — nah: drei
Regeln je Feature; mittel: keine neuen Module, der Schichtenplan bleibt; fern: die
Haken (B) andocken ohne Umbau. **Advocatus Diaboli** — „das Pump-once macht ein
verstecktes Message-Pump zur öffentlichen API": richtig, und es ist genau das, was
AutoIt-Skripte mit `GUIGetMsg` ohnehin tun; die UDF versteckt es heute, der Aufrufer
braucht es sichtbar. Alle vier im RAHMENPLAN verankert (Entscheidungen 35–40).
`DESIGN.md` bleibt bewusst unverändert: seine Regeln für Beispiel- und Nachweisflächen
decken die geplanten Erweiterungen der beiden Beispiele bereits ab.

## 9. Entscheidungen der nächsten Welle

| Nr | Entscheidung | Anlass | Verworfener Weg |
|---|---|---|---|
| 35 | Die Rahmen-Richtlinie wechselt die Ereignisquelle: `add_FrameCreated` baut die Rahmenliste, je Rahmen registriert `ICoreWebView2Frame2::add_NavigationStarting`, der Rückruf bekommt `$sFrameName` als viertes Argument | Das WebView2-weite Ereignis übergibt den WebView2 als Absender — den Namen gibt es nur am Rahmen (S-FNAV-6); gelesen im SDK-Lieferstand 1.0.3650.58 | Den Namen aus dem WebView2-Ereignis ableiten — unmöglich, der Absender ist der WebView2; beide Ereignisse parallel — ein doppelter Rückruf je Rahmen |
| 36 | Rahmen, die vor dem ersten Richtlinien-Aufruf bestanden, bleiben ohne die Rahmen-Richtlinie; das Muster „Richtlinie vor der ersten Navigation rufen" steht in der Doku | Das SDK hat keine Rahmen-Enumeration (0 Treffer im Header); nur `FrameCreated` wächst die Liste. Für jedes Dokument, das nach dem Aufruf geladen wird, gilt die Richtlinie vollständig, `"deny"` inbegriffen | Die Liste nachträglich füllen — es gibt keinen Weg dazu |
| 37 | Der Rahmenname ist Seiteninhalt und keine Identität: er erreicht nur den Rückruf, nie die Console; die Richtlinie filtert in dieser Welle nicht nach Name | Zwei Rahmen dürfen denselben Namen tragen; ein Namens-Filter wäre ein Schein-Siegel gegen Seiteninhalt | Namens-Zulassungsliste in dieser Welle — Haken (B), die Tabelle trägt den Namen von Anfang an |
| 38 | `_WebView2_Pump()` verteilt die bereitliegenden Nachrichten des Threads einmal — ohne Schlaf, ohne Warteschleife —, räumt danach die beantworteten aufgegebenen Zeilen der Warteschlange ab und liefert die Zahl der verteilten Nachrichten | Issue #1: Werte alle rund 100 ms empfangen; der asynchrone Rückruf kommt nur, wenn jemand Nachrichten verteilt (Wave-7-Restlücke 4) | Verstecktes Pumpen in anderen Aufrufen — Überraschung, unkontrollierbares Timing; ein eigener Thread — AutoIt läuft in einem Thread |
| 39 | `_WebView2_ScriptQueuePending()` macht die offenen Zeilen öffentlich. Die Freigabe nie antwortender Zeilen beim Schließen einer Instanz wird nur gebaut, wenn eine Sandbox-Messung (x64 und x86) belegt, dass die Runtime nach dem Schließen nicht mehr in den Handler ruft; sonst bleibt es bei der Zählung und der Grenze in der Doku | S-SQ-5: die Runtime hält den Zeiger des Handler-Objekts; eine blinde Freigabe wäre use-after-free — gemessen, nicht angenommen | Nach dem Zeitlimit blind freigeben |
| 40 | Der Rahmen-Rückruf wechselt in v2.1.0 (unveröffentlicht) auf vier Argumente; der Rückruf des obersten Dokuments bleibt bei drei. Der Wechsel geht laut: CHANGELOG, Berichtigung von S-FNAV-3, Selbsttest, Rot-Beleg | `Call` scheitert bei abweichender Argumentzahl, und der defensive Pfad bricht dann die Navigation ab — ein stiller Wechsel würde bestehende Skripte unbemerkt ändern | Beide Signaturen unterstützen — AutoIt-`Call` kennt keine variablen Signaturen; das vierte Argument optional machen |
