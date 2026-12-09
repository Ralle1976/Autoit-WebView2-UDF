# Acceptance-Tests — Autoit-WebView2-UDF

**Stand:** 2026-12-08 · **Meilenstein:** Seiten-Interaktion (Wave 3) · **Spezifikation:** `SPEC_WALL.md`

Jede Prüfung ist beobachtbar und ohne Zugriff auf interne Zustände wiederholbar.
Platzhalter in spitzen Klammern sind Pfade zu einer lokalen AutoIt-Installation; sie
gehören nie ins Repository.

## A — Offline (ohne AutoIt, ohne WebView2)

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-01 | `node tests/run-tests.js` | alle Gruppen grün; im Abschnitt „Page interaction tests" melden `page-interaction`, `page-rules` und `page-text` je `0 failed` | S-DOM, S-J, S-SEC |
| AT-02 | `tests/lib/page-interaction-tests.js`: Script-Templates gegen ein nachgebautes Seitenmodell (Objekte, kein Browser) | Templates sind gültiges JavaScript; Selector und Wert erreichen `document.querySelector` beziehungsweise den Setter zeichengleich; abgelehnter Selector liefert `{s: …}` mit der Meldung der Seite; fehlendes Element liefert `false`; fehlendes Attribut, fehlende Eigenschaft, fehlendes `value` liefern `1`; Ausnahme liefert `{e: …}`; Setter kommt vom Prototyp, nicht von der Instanz — ein nachgebauter Framework-Tracker bemerkt die Zuweisung nicht, die naive Zuweisung `e.value = v` schon; `input` vor `change`, beide bubelnd, keine weiteren Ereignisse; Abweisungen liefern `2`, `4`, `5`, `6`, `7`; verändert der Browser den Wert (Zeilenumbruch im einzeiligen `input`, CRLF in `textarea`, Text im Zahlen-Feld), liefert das Template `8` ohne Ereignis; ein einzelnes Surrogat wird in Text, Wert, Attribut und Eigenschaft zu U+FFFD, auch ohne `toWellFormed`; ein vollständiges Paar bleibt | S-V-2 … S-V-9, S-V-11, S-V-12 |
| AT-03 | Statische Regeln in `tests/lib/page-rules-tests.js` | jedes Template enthält `__SELECTOR__` genau einmal; nur die Templates Attribut, Eigenschaft und Wert enthalten `__ARG__`, je genau einmal; jede Text-Rückgabe der Templates läuft durch `w(`; `_WV2DOM_Fill` zerlegt das Template (`StringSplit`) statt zu ersetzen; jede dynamische Stelle läuft durch `_WebView2_JsonQuote`; `_WV2DOM_Run` stellt der Antwort `["<Nummer>",` voran und prüft die Antwort darauf; in `WebView2_Dom.au3` und `WebView2_DomScripts.au3` steht in keiner `Return`-Zeile ein Aufruf einer internen Funktion außer den Template-Bausteinen `_WV2DOM_Js…` | S-SEC-1, S-SEC-2, S-V-5, S-X-5 |
| AT-04 | `tests/lib/page-text-tests.js`: das Text-Template gegen dasselbe Seitenmodell, ergänzt um `textContent` und `checkVisibility()` | ein dargestelltes Element gibt seinen angezeigten Text, Zeilenumbrüche eingeschlossen; ein verstecktes Element und ein Element in einem eingeklappten Abschnitt geben ihren Rohtext; ein dargestelltes Element lässt den Text versteckter Kinder aus; ohne Text bleibt es leer; `checkVisibility()` wird nur für ein Element gefragt, das nichts anzeigt und Rohtext hat; fehlt `checkVisibility()`, bleibt es beim angezeigten Text; seine Ausnahme kommt als `{e: …}`; ein einzelnes Surrogat im Rohtext wird U+FFFD, auch ohne `toWellFormed` | S-DOM-3, S-V-12, S-V-14 |
| AT-05 | Mutationen der Text-Regel, je einzeln im Text-Template | AT-04 schlägt fehl: Rückfall entfernt (5 Prüfungen: verstecktes und eingeklapptes Element leer, `checkVisibility` nie gefragt, Ausnahme und Surrogate); `textContent` immer bei leerem `innerText` (4); `checkVisibility()` nicht gefragt (4); Wächter `textContent !== ""` entfernt (1); `typeof`-Wächter entfernt (1, ohne `checkVisibility()` kommt eine Ausnahme) | S-V-14 |
| AT-06 | API-Namen | alle acht DOM-Funktionen und `_WebView2_JsonUnquote` existieren als `Func` und stehen im `#CURRENT#`-Block; die drei verschobenen Funktionen stehen nur noch in ihren neuen Dateien | S-DOM, S-J-1, S-J-4, S-X-1 |
| AT-07 | Oberflächen-Prüfung | jede `#CURRENT#`-Funktion hat eine README-Zeile und einen Wiki-Abschnitt; jede Include-Datei steht im README-Baum | S-D-3 |
| AT-08 | AutoIt-Statik | 0 Fehler, 0 Warnungen | S-X-2 |
| AT-09 | Mutation: `_WV2DOM_Fill` auf `StringReplace` zurückbauen | AT-03 und AT-15 schlagen fehl: ein Selector, der das Wort `__ARG__` enthält, wird beschädigt, und ein wiederholtes `__ARG__` fällt nicht auf | S-SEC-2 |
| AT-10 | Mutation: Prototyp-Lauf im Wert-Template entfernen, `e.value = v` zuweisen | AT-02 schlägt fehl: „Setter kommt vom Prototyp" (der Tracker auf der Instanz sieht die Zuweisung) und „Element ohne Setter gibt 2" | S-V-6 |
| AT-11 | Mutation: `_WV2DOM_Run` endet auf `Return _WV2DOM_Classify(…)` | AT-03 schlägt fehl; live meldet jede fehlgeschlagene DOM-Prüfung `@error = 0` | S-X-5 |

## B — AutoIt-Syntax und AutoIt-Selbsttests (brauchen eine AutoIt-Installation)

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-12 | `python scripts/run_checks.py --au3check <Au3Check.exe>` | Hygiene, Protokoll, JS-Syntax und AutoIt-Syntax grün | — |
| AT-13 | `python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>` | zusätzlich „AutoIt self-tests" grün | S-J, S-SEC-2, S-X-5 |
| AT-14 | `tests/au3/JsonSelfTest.au3` | alle Fluchtfolgen, Ersatzpaar, jede Ungültigkeitsart mit Position — bei `\u` die des ersten Zeichens, das keine ASCII-Hexadezimalziffer ist, auch bei zu kurzer Folge und bei Vollbreite-Ziffer —; NUL wird als `\u0000` kodiert; Round-Trip mit `_WebView2_JsonQuote` für feindseligen Text, 20 000 Fluchtfolgen in unter einer Sekunde | S-J-1 … S-J-5 |
| AT-15 | `tests/au3/DomSelfTest.au3` | `_WV2DOM_Fill`: Platzhalter-Wörter im Selector und im Wert bleiben erhalten, auch das Wort `__ARG__` im Selector; leeres Argument, Template ohne Platzhalter; die sieben Templates nehmen einen feindseligen Selector; Zuordnung der Script-Ergebnisse auf die Fehlercodes (`true`, `false`, `1` bis `8`, String, `{s: …}`, `{e: …}`, Unsin); ungültige Eingaben (1/1 bis 1/5) für alle acht Funktionen, auch ein Feld mit zwei Elementen und ein zweidimensionales Feld; der Fehler kommt beim Aufrufer an | S-SEC-2, S-X-5, Fehlertabelle |
| AT-16 | Ohne AutoIt | die AutoIt-Schritte melden `SKIPPED`, der Exit-Code bleibt 0; CI ohne AutoIt unverändert grün | — |

## C — Live-Nachweis (braucht die WebView2-Runtime)

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-17 | `AutoIt3_x64.exe Examples/Example_PageInteraction.au3 /proof <Verzeichnis>` | Exit-Code 0; 121 `PASS`-Zeilen (119 Prüfungen des Nachweises und 2 zum Bild), keine `FAIL`-Zeile; `report.txt` endet mit `RESULT: ALL CHECKS PASSED` | S-D-1 |
| AT-18 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0, dieselbe Zahl an `PASS`-Zeilen | S-D-1 |
| AT-19 | Berichtzeilen, Regelbetrieb | das Formular erscheint spät und wird erwartet; ein Wert mit Anführungszeichen, Backslash, Zeilenumbruch und Unicode kommt über `textarea` und über ein Attribut unverändert zurück; die Abweichung beim einzeiligen `input` steht im Bericht; `select` nimmt einen Wert an; Text, Attribut und Eigenschaft werden gelesen; das `value`-Attribut bleibt nach dem Füllen unset (5/1), während das Attribut des Bereichs-Reglers weiter das Markup zeigt; ein nachgebauter Framework-Tracker mit eigenem Setter sieht die Zuweisung der UDF nicht und die einfache Zuweisung im Vergleich schon, bei der kein Ereignis ausgelöst wird; ein Label im eingeklappten Abschnitt wird gelesen, ein verstecktes Element als Rohtext, ein dargestelltes lässt seinen versteckten Teil aus; der Klick löst das Absenden aus; Nachrichten kommen während des Wartens an; ein Text mit 70 000 Zeichen kommt vollständig | S-V-1, S-V-2, S-V-6, S-V-7, S-V-10, S-V-11, S-V-13, S-V-14 |
| AT-20 | Berichtzeilen, Fehlerpfade | nicht gefunden (4); Attribut nicht gesetzt (5/1); Eigenschaft fehlt (5/1); Timeout (3) nach dem Budget; abgelehnter Selector schnell (2/1, weit unter dem vollen Timeout); akzeptierter Selector ohne Treffer (4); Ausnahme der Seite (2/4); Abweisungen 5/5 bis 5/7; deaktiviertes Element (5/4) beim Klicken und beim Setzen; veränderter Wert (5/8) bei Zeilenumbruch, CRLF, Zahlen- und Bereichs-Feld; ungültige Eingaben (1/1 bis 1/5); eine verspätete Antwort verändert den nächsten Aufruf nicht — nach einer Pause, allein beim Warten und zusammen mit der eigenen Antwort; blockierte Seite (2/2) erst nach dem Budget; Warten auf einer 7 s blockierten Seite endet mit `True`; ein einzelnes Surrogat im Text, gelesen aus dem eingeklappten Abschnitt, wird U+FFFD | Fehlertabelle, S-V-3 … S-V-5, S-V-7, S-V-8, S-V-9, S-V-12, S-V-14 |
| AT-21 | Console-Ruhe | zwischen zwei Markierungen bleiben 20 erfolgreiche DOM-Aufrufe und ein roher Aufruf ohne Zeile; die Fehler-Traces bleiben; die Zeile über eine verworfene verspätete Antwort nennt keinen Seiteninhalt | S-X-3, S-V-5 |
| AT-22 | Regression | `Example_LiveSmoke.au3`, `Example_ScriptInjection.au3 /proof` und `Example_WebMessage.au3 /proof` bleiben grün; ein rohes `_WebView2_ExecuteScript` liefert Ergebnis und Fehlercode wie vor dem Umzug | S-X-1, S-X-7 |

Der Nachweis des Beispiels liegt in `Examples/includes/PageInteraction_Proof.au3` (Lesen
und Schreiben, Text), `PageInteraction_ProofEdges.au3` (Abweisungen, verspätete
Antworten, blockierte Seite) und `PageInteraction_ProofKit.au3` (Zählen und Vergleichen);
die Demo-Seite ist `PageInteraction_Page.au3`.

## D — Auge, Doku, Leck-Scan

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-23 | `pageinteraction.png` | ein frischer, kontextloser Betrachter vergibt `PASS` gegen `DESIGN.md`, kein `REJECT: AI-SLOP` | S-D-4 |
| AT-24 | 15-Minuten-Test von Hand | drei Zeilen füllen das Formular im Beispiel | SPEC_WALL § 1 |
| AT-25 | `python scripts/check_public_hygiene.py` und Safety-Scan | 0 Befunde: keine Secrets, keine absoluten lokalen Pfade, keine KI-Artefakte | — |

## E — Wave 4: Skript-Dialoge

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-26 | `tests/au3/DialogSelfTest.au3` (ohne Browser) | Die Richtlinie entscheidet wie spezifiziert: `False` verwirft, `True` nimmt an, ein Rückruf entscheidet je Dialog; `True` nimmt an, `False` und keine Rückgabe verwerfen, ein Text nimmt an und wird Ergebnistext, jede andere Rückgabe verwirft; die vier Argumente erreichen den Rückruf zeichengleich und in dieser Reihenfolge; Art-Nummern werden auf `alert`, `confirm`, `prompt`, `beforeunload` und `unknown` abgebildet; ungültige Eingaben (1/1, 1/2) kommen beim Aufrufer an, ohne die Instanz zu verändern | S-DLG-5, S-DLG-7, S-DLG-8, Fehlertabelle |
| AT-27 | `AutoIt3_x64.exe Examples/Example_ScriptDialogs.au3 /proof <Verzeichnis>` | Exit-Code 0; alle `PASS`-Zeilen, keine `FAIL`-Zeile; `report.txt` endet mit `RESULT: ALL CHECKS PASSED`; `scriptdialogs.png` beginnt mit `89504E47` | S-DLG-D-1 |
| AT-28 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselbe Zahl an `PASS`-Zeilen | S-DLG-D-1 |
| AT-29 | Berichtzeilen: Richtlinien | Vorgabe `False`: `confirm` liefert `false`, `prompt` liefert `null`; `True`: `confirm` `true`, `prompt` den Vorgabetext; Rückruf: eigene Entscheidung, eigener `prompt`-Text; ein zweiter Aufruf der Funktion registriert kein zweites Ereignis (Rückruf zählt einmal); ein Dialog in einem per `_WebView2_ClickElement` ausgelösten Script blockiert den Klick nicht; ein Dialog, den eine Seite während `_WebView2_WaitForElement` öffnet, lässt das Warten mit Fehler 3 enden, nicht mit 2/2 | S-DLG-3 … S-DLG-5, S-DLG-9 |
| AT-30 | Berichtzeilen: Unvertrautes und Fehler | Meldung mit Anführungszeichen, Backslash, Zeilenumbruch und Unicode erreicht den Rückruf unverändert; ein nicht definierter Funktionsname wird mit 1/2 abgelehnt; ein ungültiger Zeiger mit 1/1; ein Rückruf ohne Rückgabe verwirft; zwischen zwei Markierungen steht keine Zeile mit Seiteninhalt auf der Console | S-DLG-7, S-DLG-8, S-DLG-10, S-DLG-SEC-1 |
| AT-31 | Regression | `Example_PageInteraction.au3 /proof` bleibt bei 121 `PASS`-Zeilen, Exit-Code 0; `Example_LiveSmoke.au3`, `Example_ScriptInjection.au3 /proof` und `Example_WebMessage.au3 /proof` bleiben grün | S-DLG-2 |
| AT-32 | Gates | `python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>` und `node tests/run-tests.js` grün; die Oberflächen-Prüfung zählt die neue Funktion in README und Wiki | S-DLG-D-2, S-DLG-D-3 |
| AT-33 | `scriptdialogs.png` | ein frischer, kontextloser Betrachter vergibt `PASS` gegen `DESIGN.md`, kein `REJECT: AI-SLOP` | S-DLG-D-1 |
| AT-34 | 15-Minuten-Test von Hand | eine Zeile beantwortet die Dialoge des Beispiels; das Formular lässt sich ausfüllen, ohne dass ein Dialog hängt | SPEC_WALL § 9.1 |

## F — Wave 4: zwei Instanzen, Erzeugung, Instanz-Argument

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-35 | `python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>` | „AutoIt self-tests" green: ten files, among them Argument, Bounds, Capture, Creation, Instance and MessageQueue; none of them needs a browser | — |
| AT-36 | `AutoIt3_x64.exe Examples/Example_TwoInstances.au3 /proof <Verzeichnis>` | Exit-Code 0; 82 `PASS`-Zeilen, keine `FAIL`-Zeile; `report.txt` endet mit `RESULT: ALL CHECKS PASSED` | — |
| AT-37 | dasselbe mit `/nohelper` | Exit-Code 0; 83 `PASS`-Zeilen | — |
| AT-38 | dasselbe mit `AutoIt3.exe` (x86), mit und ohne `/nohelper` | Exit-Code 0 und dieselben Zahlen | — |
| AT-39 | `Example_LiveSmoke.au3 <Verzeichnis>`, x64 und x86, mit und ohne `/nohelper` | Exit-Code 0; 16 `PASS`-Zeilen; die `INFO`-Zeilen nennen die Dauer der Ordner-Prüfung (Fehler 7), der verweigerten und der erfolgreichen Erzeugung | — |
| AT-40 | Regression | PageInteraction 121 und ScriptDialogs 51 `PASS`-Zeilen, Exit-Code 0; `Example_ScriptInjection.au3 /proof` und `Example_WebMessage.au3 /proof` grün | — |
| AT-41 | `twoinstances.png`, `livesmoke-proof.png`, `scriptdialogs-proof.png`, `scriptinjection-proof.png` | ein frischer, kontextloser Betrachter vergibt `PASS` gegen `DESIGN.md`, kein `REJECT: AI-SLOP` | — |

## G — Wave 5: neue Fenster

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-42 | `tests/au3/NewWindowSelfTest.au3` (ohne Browser) | 57 `PASS`-Zeilen: die drei Politik-Texte gelten, `""` und eine Zahl werden abgelehnt; „deny" blockiert jede Anfrage, „allow" lässt die Runtime entscheiden, „browser" meldet nur eine Web-Adresse (http/https) als Systembrowser-Wechsel; Funktionsname und -referenz entscheiden je Anfrage gleich, nur ein explizites `True` öffnet; der Rückruf bekommt Adresse und Nutzerentscheidung zeichengleich — inklusive Anführungszeichen, U+2028 und NUL — in dieser Reihenfolge; ein undefinierter Rückrufname blockiert und meldet 1/1; ungültige Eingaben (1/1, 1/2) kommen ohne jede Instanzberührung an | — |
| AT-43 | `AutoIt3_x64.exe Examples/Example_NewWindow.au3 /proof <Verzeichnis>` | Exit-Code 0; 30 `PASS`-Zeilen, keine `FAIL`-Zeile; `report.txt` endet mit `RESULT: ALL CHECKS PASSED`; `newwindow.png` beginnt mit `89504E47` | — |
| AT-44 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselben 30 `PASS`-Zeilen | — |
| AT-45 | Berichtzeilen | abgelehnte Eingabe ohne Fenster (1/1, 1/2); „deny": `window.open()` liest `null`, das Fenster entsteht nie, nachfolgende Navigation läuft; Rückruf: eine Anfrage, ein Rückruf, die Adresse kommt zeichengleich, ein zweites `window.open()` ein zweiter Rückruf; „browser": die zweite Zeile meldet den Systembrowser-Wechsel, im Fenster bleibt dieselbe Seite; ein Ereignis während `_WebView2_WaitForElement` lässt das Warten mit Fehler 3 im Budget enden (gemessen, nicht verlängert) | — |
| AT-46 | Regression | `run_checks.py --autoit3` meldet elf Selbsttests, darunter Dialog und MessageQueue unverändert; Stichprobe `Example_ScriptDialogs.au3 /proof` x64 bleibt bei 51 `PASS`-Zeilen, Exit-Code 0 | — |
| AT-47 | Gates | `run_checks.py --au3check --autoit3` und `node tests/run-tests.js` grün; die Oberflächen-Prüfung zählt die neue Funktion: 16 UDF-Dateien, 49 Funktionen ↔ 53 README-Zeilen ↔ 49 Wiki-Abschnitte | — |
| AT-48 | `newwindow-proof.png` | ein frischer, kontextloser Betrachter vergibt `PASS` gegen `DESIGN.md`, kein `REJECT: AI-SLOP` | — |

## H — Wave 6: NavigationStarting

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-49 | `tests/au3/NavigationSelfTest.au3` (ohne Browser) | 71 `PASS`-Zeilen: `"deny"` und `"allow"` gelten, ein Feld von Origins und ein Funktionsname gelten; der Politik-Text wird kleingeschrieben gespeichert, ein Listeneintrag als sein Ursprung, eine Schema-Regel als ihr Wort; ein undefinierter Funktionsname, ein leerer Name, eine Zahl, `Null`, ein Name mit Klammern, Operator oder Zeilenumbruch, eine leere oder zweidimensionale Liste, ein leerer oder nicht adressartiger Listeneintrag werden abgelehnt (1/2); „deny" bricht ab, „allow" lässt die Runtime entscheiden, ein gelisteter Ursprung lässt seine Seiten durch — Schema und Host ohne Groß-/Kleinschreibung, der Vorgabe-Port 443 zählt auf beiden Seiten nicht —, derselbe Host auf einem anderen Port ist ein anderer Ursprung, `about:` ohne passende Schema-Regel wird abgebrochen, die Schema-Regel `"data"` lässt jede `data:`-Adresse durch | S-NAV-6, S-NAV-7, Fehlertabelle |
| AT-50 | `AutoIt3_x64.exe Examples/Example_NavigationPolicy.au3 /proof <Verzeichnis>` | Exit-Code 0; 48 `PASS`-Zeilen, keine `FAIL`-Zeile; `report.txt` endet mit `RESULT: ALL CHECKS PASSED`; `navigation.png` beginnt mit `89504E47` | S-NAV-D-1 |
| AT-51 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselben 48 `PASS`-Zeilen | S-NAV-D-1 |
| AT-52 | Berichtzeilen | abgelehnte Eingabe ohne Instanzberührung (1/1, 1/2); Rückruf: die `NavigateToString`-Seite reist als `data:`-Adresse, ein Klick auf den Link meldet die Adresse, nach der der Link fragt, die `.invalid`-Navigationen des Links, eines Scripts und des Hosts bleiben abgebrochen und die Marke der Seite bleibt, die erzeugte Seite wird durchgelassen und antwortet; eine abgebrochene Host-Navigation endet als Fehler, das Warten meldet `@error = 4`; Schema-Regel: der https:-Klick wird abgebrochen, die `data:`-Seite läuft ohne einen einzigen Rückruf; Ursprungsliste: die `data:`-Adresse ohne Ursprung wird abgebrochen (Ende-zu-Ende mit Fehler 4), ein Ursprung außerhalb der Liste bleibt abgebrochen, der Rückruf bleibt stumm | S-NAV-6 … S-NAV-10 |
| AT-53 | Regression | `run_checks.py --autoit3` meldet zwölf Selbsttests, darunter Dialog und NewWindow unverändert; Stichprobe `Example_ScriptDialogs.au3 /proof` x64 bleibt bei 51 `PASS`-Zeilen, Exit-Code 0 | — |
| AT-54 | Gates | `run_checks.py --au3check --autoit3` und `node tests/run-tests.js` grün; die Oberflächen-Prüfung zählt die neue Funktion: 17 UDF-Dateien, 50 Funktionen ↔ 54 README-Zeilen ↔ 50 Wiki-Abschnitte | — |
| AT-55 | `navigationproof.png` | ein frischer, kontextloser Betrachter vergibt `PASS` gegen `DESIGN.md`, kein `REJECT: AI-SLOP` | — |

## I — Wave 7: FrameNavigationStarting und die Script-Warteschlange

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-56 | `tests/au3/FrameNavigationSelfTest.au3` (ohne Browser) | 37 `PASS`-Zeilen: die Vorgabe ist `allow` und registriert kein Ereignis; `deny` bricht auch den leeren Rahmen (`about:blank`) ab; eine Ursprungsliste und eine Schema-Regel entscheiden wie bei der obersten Seite; ein Rückruf lässt nur ein explizites `True` durch, ein undefinierter Name wird gemeldet und bricht ab; die drei Argumente kommen unverändert und in dieser Reihenfolge an; die Rahmen-Politik und die Politik des obersten Dokuments sind zwei Werte; abgelehnte Eingaben 1/1 und 1/2 berühren keine Instanz | S-FNAV-1 … S-FNAV-6 |
| AT-57 | `AutoIt3_x64.exe Examples/Example_FrameNavigation.au3 /proof <Verzeichnis>` | Exit-Code 0; 17 `PASS`-Zeilen, keine `FAIL`-Zeile; `report.txt` endet mit `RESULT: ALL CHECKS PASSED`; `framenavigation.png` beginnt mit `89504E47` | S-FNAV-D-1 |
| AT-58 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselben 17 `PASS`-Zeilen | S-FNAV-D-1 |
| AT-59 | `tests/au3/ScriptQueueSelfTest.au3` (ohne Browser) | 35 `PASS`-Zeilen: jede Anfrage hat eine Nummer und ein eigenes Handler-Objekt, das seine Nummer trägt; die Antwort erreicht die eigene Anfrage; die verspätete Antwort einer Anfrage, die aufgegeben hat, erreicht die wartende nicht; ein Timeout und eine fehlgeschlagene Komplettierung sind zu unterscheiden (Fehler 2 und 3, der HRESULT in `@extended`); der Rückruf einer asynchronen Anfrage wird genau einmal gerufen, der einer aufgegebenen nicht; ein undefinierter Name, eine Zahl und ein Name mit Klammern werden mit Fehler 4 abgelehnt | S-SQ-1 … S-SQ-7 |
| AT-60 | `AutoIt3_x64.exe Examples/Example_ScriptQueue.au3 /proof <Verzeichnis>` | Exit-Code 0; 21 `PASS`-Zeilen; `report.txt` endet mit `RESULT: ALL CHECKS PASSED`; `scriptqueue.png` beginnt mit `89504E47`; das langsame Script endet mit Fehler 4, der nächste Aufruf antwortet `"OWN"` und nie `"LATE"`, drei Aufrufe nach drei Zeitüberschreitungen antworten jeder für sich | S-SQ-D-1 |
| AT-61 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselben 21 `PASS`-Zeilen | S-SQ-D-1 |
| AT-62 | Rot-Beleg | Gegen eine Kopie, deren Antwort in die neueste Zeile statt in die der Anfrage geht, fallen „die verspätete Antwort erreicht die wartende nicht" und „die nächste Anfrage räumt die Zeile ab"; gegen eine Kopie, deren Rahmen-Politik die des obersten Dokuments liest, fallen 15 Prüfungen; gegen eine Kopie mit dem Guard `$fCallback <> 0` fallen die beiden Prüfungen zu undefinierten Namen | — |
| AT-63 | Regression | alle sieben Live-Beispiele bleiben bei ihren Zahlen: LiveSmoke 16, PageInteraction 121, ScriptDialogs 51, NavigationPolicy 48, TwoInstances 82, WebMessage callback=116/poll=115, ScriptInjection Exit-Code 0 | — |
| AT-64 | Gates | `run_checks.py --au3check --autoit3` und `node tests/run-tests.js` grün; die Oberflächen-Prüfung zählt die neue Funktion: 19 UDF-Dateien, 51 Funktionen ↔ 55 README-Zeilen ↔ 51 Wiki-Abschnitte; 14 Selbsttests mit 761 Prüfungen je Architektur | — |
| AT-65 | `framenavigation-proof.png` und `scriptqueue-proof.png` | ein frischer, kontextloser Betrachter vergibt `PASS` gegen `DESIGN.md`, kein `REJECT: AI-SLOP`; die Pixel tragen die Tokens der `DESIGN.md` und die Seite zeigt die gemessenen Werte | — |

## J — Nächste Welle (Entwurf, geplant)

Diese Prüfungen werden mit der Umsetzung verbindlich und müssen vor dem Fix
fehlschlagen (Rot-Beleg-Pflicht). Spez: `SPEC_WALL.md` § 13; Grundlage:
`LANDKARTE.md`.

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-66 | `tests/au3/FrameNavigationSelfTest.au3` erweitert (ohne Browser) | die Rahmenliste trägt Name und Zeiger je Rahmen; der Rückruf bekommt den Namen zeichengleich als viertes Argument — inklusive Anführungszeichen, Zeilenumbruch, Unicode; ein namenloser Rahmen liefert `""`; zwei Rahmen desselben Namens werden beide durchgereicht; der Rückruf des obersten Dokuments bleibt bei drei Argumenten; abgelehnte Eingaben (1/1, 1/2) unverändert | S-FNAV-7 … S-FNAV-10 |
| AT-67 | `AutoIt3_x64.exe Examples/Example_FrameNavigation.au3 /proof <Verzeichnis>` erweitert | Exit-Code 0; der benannte Rahmen wird über die Rückruf-Entscheidung zugelassen, der namenlose abgebrochen; die Status-Leiste zeigt Name und Adresse; die PASS-Zahl der neuen Prüfungen wird hier festgehalten; `framenavigation.png` beginnt mit `89504E47` | S-FNAV-D-4 |
| AT-68 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselben PASS-Zahlen | S-FNAV-D-4 |
| AT-69 | `tests/au3/ScriptQueueSelfTest.au3` erweitert (ohne Browser) | `_WebView2_ScriptQueuePending()` zählt offene Zeilen und fällt nach Antworten auf 0; eine beantwortete aufgegebene Zeile räumt `_WebView2_Pump()` ab, ohne dass ein neuer Aufruf nötig ist; `_WebView2_Pump()` ohne WebView2 liefert 0 ohne Fehler | S-SQ-8, S-PUMP-1 … S-PUMP-4 |
| AT-70 | `Examples/Example_ScriptQueue.au3 /proof` erweitert | der eigene Nachrichtenkreis des Beispiels ruft `_WebView2_Pump()` und empfängt den asynchronen Rückruf (Rezept Issue #1); das Readout zeigt die offenen Zeilen; Exit-Code 0, beide Architekturen | S-PUMP-D-1 |
| AT-71 | Sandbox-Messung zum Schließen | x64 und x86: was geschieht mit einem Handler nie antwortender Anfrage nach dem Schließen der Instanz? Der Messwert entscheidet S-SQ-9 und wird in `SPEC_WALL.md` § 13.3 nachgetragen | S-SQ-9 |
| AT-72 | Rot-Beleg | gegen eine Kopie, deren Rahmen-Rückruf mit drei Argumenten gerufen wird, fallen die Name-Prüfungen von AT-66; gegen eine Kopie ohne Abräumen im Pump fallen die AT-69-Zeilen; gegen eine Kopie, deren Zählung auch beantwortete Zeilen mitzählt, fällt AT-69 | — |
| AT-73 | Gates | `run_checks.py --au3check --autoit3` und `node tests/run-tests.js` grün, beide Architekturen; die Oberflächen-Prüfung zählt die neuen Funktionen in README und Wiki | S-PUMP-D-2 |

## Beleg

Die Ergebnisse des Laufs stehen in `docs/RELEASE_CHECKLIST.md` und in
`docs/wave-3-Autoit-WebView2-UDF.md`; die der zwei Instanzen, der Erzeugung und des
Instanz-Arguments in `docs/wave-4-Autoit-WebView2-UDF.md`; die der neuen Fenster in
`docs/wave-5-Autoit-WebView2-UDF.md`; die der
NavigationStarting-Richtlinie in `docs/wave-6-Autoit-WebView2-UDF.md`; die der
Frame-Richtlinie und der Script-Warteschlange in
`docs/wave-7-Autoit-WebView2-UDF.md`.
