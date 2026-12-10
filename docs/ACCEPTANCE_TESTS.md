# Acceptance-Tests — Autoit-WebView2-UDF

**Stand:** 2026-12-10 · **Meilensteine:** Seiten-Interaktion (Wave 3) bis Stufe 3 der Regeln (Wave 8) · **Spezifikation:** `SPEC_WALL.md`, für Abschnitt J `REGELWERK.md`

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

## J — Stufe 3 der Regeln (umgesetzt, nicht gemergt)

Diese Prüfungen wurden mit der Umsetzung verbindlich und mussten vor dem Bau rot sein
(Rot-Beleg-Pflicht, AT-72). Spez: `REGELWERK.md`; die Messwerte vor dem Bau: `EGM_STUFE2.md`.
Wo ein erwarteter Wert einen gemessenen hat, steht er dabei. Live-Prüfungen laufen auf
x64 und x86; die Sonden des Cross-Family-Audits (M1 bis M7, AutoIt 3.3.18.0) sind unter
AutoIt 3.3.16.1 auf beiden Architekturen wiederholt.

**Umgesetzt:** 2026-12-10. Die Tabelle nennt die Erwartungen, wie sie vor dem Bau
beschlossen wurden. Die Ergebnisse stehen in `docs/RELEASE_CHECKLIST.md`, der Beleg mit
den Abweichungen vom Regelwerk und den Restlücken in `docs/wave-8-Autoit-WebView2-UDF.md`.

| ID | Prüfung | Erwartet | Spez |
|---|---|---|---|
| AT-66 | `tests/au3/FrameNavigationSelfTest.au3` erweitert (ohne Browser) | 48 `PASS`-Zeilen: die 37 bisherigen und 11 neue. Der Rückruf bekommt den Namen zeichengleich als viertes Argument — inklusive Anführungszeichen, Zeilenumbruch, Unicode; ein namenloser Rahmen liefert `""`; zwei Rahmen desselben Namens entscheiden beide; ein Rückruf mit drei Parametern wird mit dreien gerufen und entscheidet, dazu eine Console-Zeile je Instanz; das weite Netz ruft den Rückruf nie und liest keinen Namen — unter einer Rückruf-Richtlinie bricht es ab; die Regel der Console-Zeile mit gegebenen Ereignissen: hat die Instanz keinen Rahmen mit eigenem Ereignis, schreibt das weite Ereignis die Zeile sofort; meldet der Rahmen-Handler dieselbe Kennung, bleibt sie aus; folgt ein zweites weites Ereignis, kommt sie — je Instanz höchstens eine; dabei löscht der Handler des Rahmens die Merkung in jeder Instanz mit derselben Kennung, ohne seine Instanz zu kennen; die Tabelle der Instanzen hat eine Zeile je Instanz und vergisst sie beim Schließen — ein Zeiger, den eine neue Instanz erhält, registriert neu; ein nachgebildeter Zeiger, dessen `QueryInterface` `ICoreWebView2_4` nicht kennt: Fehler 2/2, nichts registriert; der Rückruf des obersten Dokuments bleibt bei drei Argumenten; abgelehnte Eingaben (1/1, 1/2) unverändert | S-FNAV-7 … S-FNAV-12, S-FNAV-SEC-3, S-X-11, Fehlertabelle |
| AT-67 | `AutoIt3_x64.exe Examples/Example_FrameNavigation.au3 /proof <Verzeichnis>` erweitert | Exit-Code 0; 27 `PASS`-Zeilen: 17 bisherige, 10 neue. Der benannte Rahmen wird über die Rückruf-Entscheidung zugelassen, der Name kommt zeichengleich an, der Inhalt des Rahmens meldet sich; der namenlose wird abgebrochen; zwei Rahmen desselben Namens laden beide; die Richtlinie `"deny"` nach dem Laden gerufen bricht die nächste Navigation eines bestehenden Rahmens ab; die Richtlinie als Rückruf nach dem Laden gerufen: der bestehende Rahmen wird abgebrochen, und genau eine Console-Zeile ohne Seiteninhalt sagt es (heute: keine Zeile); nach dem Neuladen entscheidet der Rückruf mit dem Namen, ohne Zeile; ein gemischtes Dokument — ein alter Rahmen ohne eigenes Ereignis, ein neuer mit —: der neue lädt nach der Entscheidung des Rückrufs, der alte wird abgebrochen, die Zeile kommt beim nächsten weiten Ereignis; ein Rückruf mit drei Parametern läuft und entscheidet, eine Console-Zeile je Instanz (im Entwurf mit vier Pflichtparametern gemessen: `True` bei der Registrierung, läuft nie); nach 40 erzeugten und entfernten Rahmen wächst der Arbeitsspeicher nicht über das Rauschen (gemessen ohne Freigabe des Rahmen-Verweises: 180 KB je 200 Zyklen auf x64, 128 KB auf x86); eine eigene Zeile prüft die Reihenfolge — das weite Ereignis vor dem des Rahmens; kehrt eine Runtime sie um, fällt sie rot; `framenavigation.png` beginnt mit `89504E47` | S-FNAV-D-4 |
| AT-68 | dasselbe mit `AutoIt3.exe` (x86) | Exit-Code 0 und dieselben 27 `PASS`-Zeilen | S-FNAV-D-4 |
| AT-69 | `tests/au3/ScriptQueueSelfTest.au3` erweitert (ohne Browser) | 43 `PASS`-Zeilen: die 35 bisherigen und 8 neue. Nach der Übergabe einer Antwort ist der Inhalt der Zeile frei, und am nächsten Aufräumpunkt geht die Zeile weg; `_WebView2_ScriptQueuePending()` zählt nur Anfragen ohne Antwort (heute: jede Zeile); sie meldet keinen Fehler, auch bei leerer Schlange; Warten nach Nummer: ein Zeitgeber spielt die Runtime, antwortet eine andere Anfrage und räumt dabei eine Zeile davor weg — der Aufruf liefert die eigene Antwort oder Fehler 4 (heute: die Antwort der anderen Anfrage, M9); eine geschlossene Instanz: Kommt die Runtime mit `null`, läuft kein Rückruf, und die Zeile ist weg; antwortet sie nie, bleibt die Zeile und zählt weiter; 1 000 Anfragen lassen die Kapazität zehnmal wachsen (heute 999-mal); am Ende eines ruhigen Skripts steht höchstens eine erledigte Zeile ohne Inhalt | S-SQ-8, S-SQ-9, S-SQ-10, S-SQ-12 |
| AT-70 | `AutoIt3_x64.exe Examples/Example_ScriptQueue.au3 /proof <Verzeichnis>` erweitert | Exit-Code 0; 28 `PASS`-Zeilen: 21 bisherige, 7 neue. Drei asynchrone Aufrufe mit Rückruf: jeder Rückruf genau einmal, danach „queue open: 0" (heute: 3); ein asynchroner Aufruf ohne Rückruf: „queue open: 0" (heute: 1); ein Aufruf läuft ins Zeitlimit („queue open: 1"), nach der verspäteten Antwort zählt die Abfrage 0 ohne neuen Aufruf (heute: 1 bis zum nächsten Aufruf); Schließen mit einer offenen Anfrage (Script 5 s, Zeitlimit 300 ms): in Close und bis 2 s danach kein Rückruf, danach „queue open: 0" (heute: der Rückruf läuft in Close mit `null`, `True`); ein wartender Aufruf aus dem Nachrichten-Rückruf: sofort `@error = 4`, `@extended = 0x80010001`, eine Console-Zeile je Prozess (heute: erst nach 1003 ms, `@extended = 0`); zwei Instanzen: C hält beim Schließen eine Anfrage ohne Antwort, D antwortet derweil; in Close und danach kein Rückruf für C, die Anfrage von C ist nicht mehr gezählt, und D arbeitet weiter (heute bleibt sie gezählt und der Rückruf läuft in Close: M4, M8); ein hängender Renderer: der wartende Aufruf endet mit Fehler 4, Close kehrt zurück, danach kein Rückruf, „queue open: 0" (heute: 3) | S-SQ-9, S-SQ-11, S-SQ-D-2 |
| AT-71 | dasselbe mit `AutoIt3.exe` (x86), dazu `Examples/Example_ScriptQueue.au3 /soak` | Exit-Code 0 und dieselben 28 `PASS`-Zeilen; der Soak stellt 12 000 asynchrone Aufrufe in Blöcken je Architektur: die Zeit je Aufruf im letzten Block ist höchstens doppelt so hoch wie im ersten, am Ende stehen 0 Anfragen offen, der Zuwachs an Arbeitsspeicher steht im Bericht (Cross-Family-Audit: 1,80 → 25,71 → 39,74 ms je Aufruf, +25,9 MB, keine Zeile frei) | S-SQ-12 |
| AT-72 | Rot-Beleg | Vor dem Bau fallen die neuen Zeilen: AT-66 bei „mit dreien gerufen" und bei „2/2", AT-67 beim späteren Aufruf mit Rückruf und bei der Zeile des Rückrufs mit drei Parametern, AT-69 beim Warten nach Nummer und bei der geschlossenen Instanz, AT-70 bei „queue open: 0". Nach dem Bau, jeder Mutant für sich: der Rahmen-Rückruf wird nur mit vieren gerufen — AT-66 und AT-67 rot; der Handler des Rahmens schreibt bei erlaubt nichts — AT-66 rot (gemessen auf Runtime 158 bleibt AT-67 grün: die Runtime hebt den Abbruch des weiten Ereignisses von selbst auf, wenn das Ereignis des Rahmens einen Handler hat; der Selbsttest sieht den fehlenden Schreibvorgang an den nachgebildeten Argumenten); kein weites Netz — AT-67 beim späteren Aufruf rot; die Zählung zählt beantwortete Zeilen mit — AT-69 und AT-70 rot; aufgeräumt wird nur beim nächsten neuen Aufruf — AT-69 rot; ein Rückruf in Close — AT-70 rot; gewartet wird über den Index — AT-69 rot; keine Abfrage der Fähigkeit — AT-66 bei „2/2" rot; der Notify-Pfad liest `lParam` — AT-75 rot; die DLL-Suche fällt auf `@LocalAppDataDir` zurück — AT-76 rot; die Tabelle der Instanzen behält die geschlossene Instanz — AT-66 rot; der Handler des Rahmens löscht die Merkung nur in der ersten Instanz — AT-66 rot | — |
| AT-73 | Gates | `run_checks.py --au3check --autoit3` und `node tests/run-tests.js` grün, beide Architekturen; die Oberflächen-Prüfung zählt: 22 UDF-Dateien, 52 Funktionen ↔ 56 README-Zeilen ↔ 52 Wiki-Abschnitte (heute 19, 51 ↔ 55 ↔ 51); die Zahl der Selbsttests und ihrer Prüfungen je Architektur steht im Bericht (heute 14 und 761); `WebView2_Native.au3` hat höchstens 1230 Zeilen (heute 1220); `check_public_hygiene.py`: 0 Befunde | S-X-10, S-X-11, S-D-3 |
| AT-74 | `Examples/Example_FrameNavigation.au3 /soak` | 300 Rahmen erzeugt und entfernt, x64 und x86: kein Zuwachs über das Rauschen (gemessen ohne Freigabe des Rahmen-Verweises: 180 KB je 200 Zyklen auf x64, 128 KB auf x86); 50 Zyklen Erzeugen und Schließen, je mit und ohne Richtlinie: der Zuwachs an Arbeitsspeicher mit Richtlinie liegt höchstens 100 KB über dem ohne | S-FNAV-12, S-X-11 |
| AT-75 | Erzeugungsmeldung, gefälscht aus einem zweiten Prozess (Sandbox, x64 und x86) | die Erzeugung endet mit ihrem eigenen Ergebnis, `0x1234` erscheint nie (heute: als Umgebungszeiger angenommen, 1142 ms und 1198 ms nach dem Start); statische Regel in `run_checks.py`: keine Zeile in `WebView2_Notify.au3` und in den Warteschleifen liest `lParam` oder das Ergebnis aus `wParam` der beiden Meldungen | S-SEC-6 |
| AT-76 | DLL-Suche | statische Regel in `run_checks.py`: in `WebView2_Native.au3` und `WebView2_Callbacks.au3` steht keines der Makros `@SystemDir`, `@WindowsDir`, `@LocalAppDataDir` in einer DLL-Suche (heute: sieben Zeilen); der Selbsttest der Erzeugung: ein relativer `$sPath` wird gegen den Ordner des Skripts aufgelöst; Troubleshooting nennt die Suchorte | S-SEC-7 |
| AT-77 | Nachrichten-Rückruf | Selbsttest ohne Browser: ein Rückruf mit einem und mit zwei Parametern wird gerufen, die Herkunft ist das zweite Argument; live in `Example_WebMessage.au3 /proof`: die erzeugte Seite meldet die Herkunft `about:blank`, und die Beobachtung „nur das oberste Dokument erreicht das Ereignis" steht als `INFO`-Zeile im Bericht (gemessen auf Runtime 158) — ändert die Runtime das, fällt es auf; die Zahlen von AT-63 wachsen um die neuen Zeilen | S-SEC-8 |
| AT-78 | Der Standard-Ordner (Sandbox, x64 und x86) | ein Start nach dem erzwungenen Ende des Wirts wird frei — mit einer ruhigen Seite, mit 3 000 offenen Anfragen und nach einem abgebrochenen Soak; die Verweigerung meldet `@error = 4`, `@extended = 0x800700AA` (gemessen: neun Versuche von 0 s bis 48 s, frei bei 54 s; im zweiten Lauf nach 36 s); Fehlertabelle und Troubleshooting nennen „warten und erneut versuchen"; das Wiki nennt die wahre Vorgabe `@AppDataDir & "\WebView2UDF"` (heute `@LocalAppDataDir`); `SECURITY.md` sagt, was der Ordner teilt | S-UDF-1 |


## Beleg

Die Ergebnisse des Laufs stehen in `docs/RELEASE_CHECKLIST.md` und in
`docs/wave-3-Autoit-WebView2-UDF.md`; die der zwei Instanzen, der Erzeugung und des
Instanz-Arguments in `docs/wave-4-Autoit-WebView2-UDF.md`; die der neuen Fenster in
`docs/wave-5-Autoit-WebView2-UDF.md`; die der
NavigationStarting-Richtlinie in `docs/wave-6-Autoit-WebView2-UDF.md`; die der
Frame-Richtlinie und der Script-Warteschlange in
`docs/wave-7-Autoit-WebView2-UDF.md`; die der Stufe 3 der Regeln (Warteschlange nach
Nummer, die zwei Schichten des Rahmen-Ereignisses, die Verweigerung aus einem Rückruf,
die gefälschte Erzeugungsmeldung, die DLL-Suche und die Herkunft der Nachricht) in
`docs/wave-8-Autoit-WebView2-UDF.md`. Die Messwerte des Urteils über die nächste Welle
stehen in `EGM_STUFE2.md`. Die Prüfungen aus Abschnitt J, die bisher gelaufen sind
(AT-66 bis AT-78), stehen in `docs/RELEASE_CHECKLIST.md`.
