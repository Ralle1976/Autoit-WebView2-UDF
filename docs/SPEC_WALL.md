# SPEC WALL — Meilensteine „Seiten-Interaktion" (Wave 3) und „Skript-Dialoge" (Wave 4)

**Stand:** 2026-12-08 · **Rahmen:** `RAHMENPLAN.md` · **Prüfungen:** `ACCEPTANCE_TESTS.md`

Die Abschnitte 1 bis 8 sind das Lastenheft des Meilensteins „Seiten-Interaktion" (Wave 3).
Abschnitt 9 kommt aus Wave 4: Skript-Dialoge, die erste Funktion des dortigen Meilensteins.

Dies ist das Lastenheft des Meilensteins. Jede Anforderung trägt eine Kennung (S-…) und
wird in `ACCEPTANCE_TESTS.md` nachgeprüft. Mit „gemessen" markierte Aussagen beruhen auf
Messungen an der echten Runtime; die Messwerte stehen in Abschnitt 8.

## 1. Nutzerwert

Ein AutoIt-Skript füllt ein Formular auf einer fremden Seite in drei Zeilen — auch wenn
das Formular erst nach dem Laden erscheint — und liest das Ergebnis, ohne selbst
JavaScript zu schreiben oder JSON-Anführungszeichen zu entfernen.

## 2. API-Vertrag (`Include/WebView2_Dom.au3`)

Alle Funktionen nehmen den Rückgabewert von `_WebView2_Create` oder einen rohen
`ICoreWebView2`-Zeiger. `$sSelector` ist ein CSS-Selector, wie ihn
`document.querySelector` versteht. Gesucht wird nur im obersten Dokument.

| Kennung | Funktion | Rückgabe bei Erfolg |
|---|---|---|
| S-DOM-1 | `_WebView2_WaitForElement($vWebView2, $sSelector [, $iTimeout = 30000])` | `True`, sobald das Element existiert |
| S-DOM-2 | `_WebView2_ElementExists($vWebView2, $sSelector)` | `True` oder `False`, beides ohne Fehler |
| S-DOM-3 | `_WebView2_GetElementText($vWebView2, $sSelector)` | `innerText`: der Text, wie er angezeigt wird. Zeigt das Element nichts (versteckt, in einem eingeklappten Abschnitt), sein `textContent` (S-V-14) |
| S-DOM-4 | `_WebView2_GetElementValue($vWebView2, $sSelector)` | `value` als Text |
| S-DOM-5 | `_WebView2_GetElementAttribute($vWebView2, $sSelector, $sName)` | Attributwert aus dem Markup als Text |
| S-DOM-6 | `_WebView2_GetElementProperty($vWebView2, $sSelector, $sName)` | Eigenschaft des Elements als Text |
| S-DOM-7 | `_WebView2_SetElementValue($vWebView2, $sSelector, $sValue)` | `True`: das Element hält den Wert, wie er gegeben wurde |
| S-DOM-8 | `_WebView2_ClickElement($vWebView2, $sSelector)` | `True` |

`_WebView2_SetElementValue` nimmt Text oder eine Zahl; eine Zahl wird so gesetzt, wie
AutoIt sie schreibt (`42` wird zu `"42"`). Ein Bool wird nicht angenommen, denn AutoIt
würde daraus den Text `True` machen. Große berechnete Zahlen kann AutoIt in
Exponentenschreibweise übergeben; wer sich darauf nicht verlassen will, übergibt Text.

### Fehlertabelle

| `@error` | `@extended` | Bedeutung | Funktionen |
|---|---|---|---|
| 1 | 1 | Kein gültiger WebView2-Zeiger: kein Zeiger, oder ein Feld mit weniger als drei Elementen oder mit mehreren Dimensionen | alle |
| 1 | 2 | Selector fehlt oder ist kein Text | alle |
| 1 | 3 | Timeout ist keine Zahl oder negativ | WaitForElement |
| 1 | 4 | Name fehlt oder ist kein Text | GetElementAttribute, GetElementProperty |
| 1 | 5 | Wert ist weder Text noch Zahl | SetElementValue |
| 2 | 1 | Die Seite lehnt den Selector ab (eine Zeile auf der Console) | alle |
| 2 | 2 | Die Seite hat nicht geantwortet (Timeout, oder eine Antwort ohne Text) | alle |
| 2 | 3 | Unerwartetes Ergebnis (eine Zeile auf der Console) | alle |
| 2 | 4 | Die Seite hat beim Ausführen eine Ausnahme geworfen (eine Zeile auf der Console) | alle |
| 3 | 0 | Timeout abgelaufen | WaitForElement |
| 4 | 0 | Element nicht gefunden | alle außer WaitForElement |
| 5 | 1 | Element hat kein `value`; Attribut ist nicht gesetzt; Eigenschaft gibt es nicht | Get/SetElementValue, GetElementAttribute, GetElementProperty |
| 5 | 2 | `value` hat keinen Setter | SetElementValue |
| 5 | 3 | Element hat keine `click`-Methode | ClickElement |
| 5 | 4 | Element ist deaktiviert; es passiert nichts | ClickElement, SetElementValue |
| 5 | 5 | `input type="file"`: der Browser lässt das Setzen nicht zu | SetElementValue |
| 5 | 6 | Checkbox oder Radio: gestellt wird über `_WebView2_ClickElement` | SetElementValue |
| 5 | 7 | `select` hat keine Option mit diesem Wert | SetElementValue |
| 5 | 8 | Der Browser hat den Wert nicht genommen, wie er gegeben wurde; das Element hält dann einen anderen Wert, und es wurde kein Ereignis ausgelöst | SetElementValue |

Bei einem Fehler ist der Rückgabewert `False` beziehungsweise `""`. Ein leerer Text ist
kein Fehler: `""` mit `@error = 0` ist ein gelesenes, leeres Ergebnis. Fehlt das Element,
liefert `_WebView2_ElementExists` `False` mit `@error = 0`; alle anderen Funktionen
melden dann den Fehler 4.

## 3. Verhalten

| Kennung | Anforderung |
|---|---|
| S-V-1 | `_WebView2_WaitForElement` prüft sofort, danach alle 50 ms, bis das Element existiert oder `$iTimeout` ms vergangen sind. `$iTimeout = 0` heißt: genau eine Prüfung, die höchstens 5000 ms dauert. |
| S-V-2 | Jeder Aufruf ist genau ein Script. Es sucht das Element und führt die Aktion aus, ohne Zwischenschritt (gemessen: ein Aufruf kostet rund 21 ms). Suche und Aktion sehen dasselbe Dokument. |
| S-V-3 | Was ein gültiger Selector ist, entscheidet die Seite. Wirft die Suche (gemessen zum Beispiel bei `#`), folgt der Fehler 2/1 sofort — auch im Warten. Akzeptiert die Seite einen Selector und findet damit nichts (gemessen zum Beispiel bei `[unclosed`), folgt der Fehler 4 oder am Ende das Timeout. |
| S-V-4 | Eine einzelne Prüfung im Warten bekommt höchstens 5000 ms, nie mehr Zeit, als das Warten noch hat, und nie weniger als 50 ms. Sagt die Seite „nicht da" (Fehler 4) oder antwortet sie nicht (2/2 nach verstrichener Prüfungszeit), prüft das Warten weiter, bis das Budget aufgebraucht ist — auch über 5 s hinaus (gemessen: 7 s blockierte Seite, Budget 20 s, `True` nach 6,9 s). Ist das Budget aufgebraucht, endet das Warten wie seine letzte Prüfung: mit 3, wenn die Seite „nicht da" sagte, mit 2/2, wenn sie nicht antwortete. Jeder andere Fehler beendet das Warten sofort, und 2/2 auch dann, wenn die Prüfung vorzeitig ohne Antwort blieb. |
| S-V-5 | Jedes Script kennzeichnet sein Ergebnis mit einer laufenden Nummer als Feld: `["<Nummer>",<Ergebnis>]` — als Feld, weil WebView2 die Schlüssel eines Objekts alphabetisch sortiert (gemessen). Eine verspätete Antwort eines früheren Aufrufs gilt nie als Ergebnis des aktuellen Aufrufs (gemessen in drei Lagen). Trifft sie allein ein, während ein Aufruf wartet, wird sie verworfen und mit einer Zeile gemeldet. Trifft sie zusammen mit der eigenen Antwort ein, überschreibt die eigene sie. Trifft sie ein, während kein Aufruf wartet, sieht der nächste Aufruf sie nicht. |
| S-V-6 | `_WebView2_SetElementValue` setzt den Wert über den Setter in der Prototyp-Kette der Elementklasse, nicht durch eine einfache Zuweisung `e.value = …`. Ein eigener Setter auf dem Instanz-Element — so hält etwa React den letzten Wert fest — wird übergangen: Der nachgebaute Tracker sieht die Zuweisung nicht (gemessen). Das ist Absicht: React 18.3.1 sieht am `input`-Ereignis einen geänderten Wert, und `onChange` feuert einmal (gemessen); nach einer einfachen Zuweisung feuert es nicht. Danach werden `input` und `change` ausgelöst, beide bubelnd; keine weiteren Ereignisse. Eine Seite, die nur auf Tasten oder auf `blur` reagiert, bemerkt die Änderung nicht. |
| S-V-7 | `_WebView2_SetElementValue` funktioniert für `input`, `textarea`, `select` und `output`. `True` heißt: das Element hält den Wert Zeichen für Zeichen, und `input` sowie `change` wurden ausgelöst. Verändert der Browser den Wert, meldet die Funktion 5/8 (gemessen): Das Element hält dann den veränderten Wert, und es wurde kein Ereignis ausgelöst. Ein einzeiliges `input` entfernt Zeilenumbrüche aus dem Wert; `textarea` wandelt CRLF in LF; ein Zahlen-Feld lehnt Text ab; ein Bereichs-Regler (`type="range"`) lehnt Werte zwischen den Schritten ab. Schreibgeschützte Elemente (`readonly`) werden gesetzt. |
| S-V-8 | `_WebView2_SetElementValue` lehnt ab, was die Seite nicht als Wert annimmt — Datei-Eingabe, Checkbox, Radio, `select` ohne passende Option (5/5 bis 5/7) und ein deaktiviertes Element (5/4) — statt etwas anderes zu tun als das Verlangte. In diesen Fällen bleibt das Element unverändert. |
| S-V-9 | `_WebView2_ClickElement` ruft `click()` auf — dasselbe wie ein Klick, nur mit `isTrusted = false`. Auf einem deaktivierten Element passiert nichts; die Funktion meldet den Fehler 5/4. |
| S-V-10 | Während des Wartens werden die Windows-Nachrichten des Fensters weiter verteilt (gemessen: `WM_TIMER`-Handler laufen). Der eigene `GUIGetMsg`-Kreis des Skripts steht still, bis der Aufruf zurückkehrt. |
| S-V-11 | Selector, Wert und Name dürfen beliebige Zeichen enthalten (Anführungszeichen, Backslash, Zeilenumbruch, Unicode, NUL, die Platzhalter-Wörter der Templates) und erreichen die Seite unverändert (gemessen, auch für NUL). |
| S-V-12 | Jeder Text, der die Seite verlässt, ersetzt ein einzelnes Surrogat durch U+FFFD. Grund (gemessen): Die Runtime liefert ein Ergebnis mit einzelnem Surrogat nicht; der Aufruf liefe bis zum Timeout. Ein vollständiges Paar, etwa ein Emoji, bleibt unverändert. NUL kommt unverändert zurück. |
| S-V-13 | Ein gelesener Text wird bei 16 777 216 Zeichen abgeschnitten (gemessen: 70 000 und 4 000 000 Zeichen kommen vollständig an). Bis Wave 2 war die Grenze 65 536. |
| S-V-14 | `_WebView2_GetElementText` liest ein Element, das nichts anzeigt — versteckt oder in einem eingeklappten Abschnitt wie einem geschlossenen `<details>` — wie `textContent`. Grund (gemessen): Der Browser liefert `innerText` für alles in einem eingeklappten Abschnitt leer, für ein verstecktes Element seinen `textContent`. Entscheidend ist `checkVisibility()`: Ein dargestelltes Element behält seinen angezeigten Text, auch wenn der leer ist (versteckte Kinder bleiben ausgeschlossen); ein nicht dargestelltes mit `textContent` wird als Rohtext gelesen. Der Rohtext ist nicht formatiert: keine Zeilenumbrüche, versteckte Kinder eingeschlossen. Fehlt `checkVisibility()`, bleibt es beim angezeigten Text. |

## 4. JSON-Dekoder (`Include/WebView2_Json.au3`)

| Kennung | Anforderung |
|---|---|
| S-J-1 | `_WebView2_JsonUnquote($sJson)` dekodiert ein JSON-String-Literal samt Anführungszeichen — genau die Form, die `_WebView2_ExecuteScript` für Text-Ergebnisse liefert. |
| S-J-2 | Dekodiert werden `\"`, `\\`, `\/`, `\b`, `\f`, `\n`, `\r`, `\t` und `\uXXXX`. Ersatzpaare (Surrogates) werden als zwei Code-Einheiten durchgereicht. |
| S-J-3 | Ungültige Eingabe liefert `""` mit `@error = 1`; `@extended` ist die 1-basierte Position des Fehlers in `$sJson`. Ungültig: nicht in Anführungszeichen, rohes Anführungszeichen im Inhalt, unbekannte Fluchtfolge (Position: das Fluchtzeichen), Fluchtfolge verschluckt das Schlusszeichen, fehlerhafte `\u`-Folge (Position: das erste Zeichen, das keine ASCII-Hexadezimalziffer ist — bei einer zu kurzen Folge also das Schlusszeichen). Nur ASCII-Hexadezimalziffern zählen (gemessen: `StringIsXDigit` nimmt auch Vollbreite-Zeichen an). |
| S-J-4 | `_WebView2_JsonEscape` und `_WebView2_JsonQuote` ziehen aus `WebView2_Native.au3` in diese Datei. Aufrufer merken keinen Unterschied, weil `WebView2_Native.au3` die Datei einbindet. Eine Änderung: `_WebView2_JsonEscape` kodiert NUL als `\u0000` (gemessen: ein Script mit rohem NUL endet für die Seite am NUL). |
| S-J-5 | Ein Text mit tausenden Fluchtfolgen wird je Fluchtfolge in einem Block angehängt, nicht Zeichen für Zeichen (gemessen: 20 000 Fluchtfolgen in 94 ms, x64). |

## 5. Script-Ausführung und Struktur (`Include/WebView2_Execute.au3`)

| Kennung | Anforderung |
|---|---|
| S-X-1 | `_WebView2_ExecuteScript` und `_WebView2_ExecuteScriptAsync` ziehen aus `WebView2_Native.au3` in `WebView2_Execute.au3`. Signatur, Fehlercodes, Rückgaben und das Zeitverhalten bleiben identisch. Sichtbar ändern sich nur drei Dinge: keine Trace-Zeile je Aufruf (S-X-3), ein wahrer Kopf bei `_WebView2_ExecuteScriptAsync` (S-X-4) und Remarks, die die Grenzen nennen. |
| S-X-2 | Der Include-Graph bleibt azyklisch: Native → Execute, Json, Dom und die übrigen; Dom → Execute, DomScripts; Execute → COM und Callbacks; DomScripts → Json; Json → nichts. |
| S-X-3 | Pro Aufruf von `_WebView2_ExecuteScript` erscheint keine Trace-Zeile mehr auf der Console. Was bleibt: die Fehler-Traces (Timeout, fehlgeschlagener Code, fehlende Callback-Registrierung) und die Zeile über eine verworfene verspätete Antwort — aber nur, wenn diese allein eintrifft (S-V-5). Die Zeile nennt keinen Inhalt der Antwort: der gehört zur Seite. |
| S-X-4 | `_WebView2_ExecuteScriptAsync` ruft das übergebene `$fCallback` nicht auf. Das war schon vor diesem Meilenstein so; ab jetzt steht es in der Funktions-Doku. Die Funktion selbst bleibt unverändert. |
| S-X-5 | Jede Rückgabe, die einen Fehler an den Aufrufer weitergibt, erfolgt über `SetError`: ein `Return` ohne `SetError` setzt `@error` und `@extended` in AutoIt auf 0 zurück (gemessen). |
| S-X-6 | Neue Code-Zeilen kommen nur in Module, die von 500 Zeilen Abstand halten; nähert sich ein Modul der Grenze, wird geteilt (`WebView2_Dom.au3` und `WebView2_DomScripts.au3` statt einer Datei mit 512 Zeilen). `WebView2_Native.au3` und `WebView2_Callbacks.au3` nehmen keinen neuen Code auf. |
| S-X-7 | `_WV2COM_PtrToWStr` in `WebView2_COM.au3` übernimmt Zeichenketten bis 16 777 216 Zeichen statt bis 65 536. Eine geänderte Zeile; ein beschädigter Zeiger meldet weiterhin keine längere Kette. |
| S-X-8 | Das rohe `_WebView2_ExecuteScript` ist nicht gegen eine verspätete Antwort geschützt (gemessen): Sie kommt als Ergebnis des nächsten Aufrufs zurück, wenn sie eintrifft, während dieser wartet und bevor dessen eigene Antwort da ist. Die Funktions-Doku und `SECURITY.md` sagen das und nennen die Seiten-Interaktion als sicheren Weg. |

## 6. Sicherheit

| Kennung | Invariante |
|---|---|
| S-SEC-1 | Dynamischer Text gelangt nur als mit `_WebView2_JsonQuote` erzeugtes String-Literal ins Script, nie durch Verkettung in einen JavaScript-Text. |
| S-SEC-2 | Das Script wird aus dem Template zusammengesetzt, nicht durch Ersetzen: Ein Wert, der selbst `__SELECTOR__` oder `__ARG__` heißt, darf nicht umgeschrieben werden. |
| S-SEC-3 | Gelesene Texte, Werte, Eigenschaften und Attribute gelten als unvertraut (Seiteninhalt). |
| S-SEC-4 | Meldungen der Seite werden vor der Console-Ausgabe von Steuerzeichen befreit und gekürzt. Eine Zeile der Seite kann so keine eigenen Zeilen vortäuschen. |
| S-SEC-5 | Die UDF bindet Eingaben nicht an eine Herkunft. Vor dem Ausfüllen vertraulicher Daten vergleicht das aufrufende Skript `_WebView2_GetSource` mit der erwarteten Adresse. Das Rezept steht in der Funktions-Doku und in `SECURITY.md`. |

## 7. Nachweis, Hilfe, Demo

| Kennung | Anforderung |
|---|---|
| S-D-1 | `Examples/Example_PageInteraction.au3` zeigt den 15-Minuten-Test. `Example_PageInteraction.au3 /proof <Verzeichnis>` läuft ohne Interaktion, schreibt `report.txt` und `pageinteraction.png`; der Exit-Code ist die Zahl der fehlgeschlagenen Prüfungen. |
| S-D-2 | README: Feature-Zeile, Dateistruktur, API-Tabellen, Abschnitt „Element Access". Wiki: API-Referenz, JavaScript Communication (ersetzt das falsche manuelle Entfernen der Anführungszeichen), Examples, Dateistruktur auf der Startseite. |
| S-D-3 | Die Dokumentation nennt nur Funktionen, die existieren; die Oberflächen-Prüfung erzwingt das in beiden Richtungen. |
| S-D-4 | Sichtbare Flächen (Demo-Seite, Nachweisbild) halten `DESIGN.md` ein. |

## 8. Gemessene Grundlagen

Gemessen am 2026-12-07 und 2026-12-08 mit AutoIt 3.3.16.1 (x64 und x86) und der WebView2-Runtime
158.0.4370.61 gegen eine eigene Seite aus `_WebView2_NavigateToString`. Weichen die
Werte der Architekturen ab, stehen beide.

| Messung | Ergebnis |
|---|---|
| Ein Aufruf `_WebView2_ExecuteScript` hin und zurück | rund 21 ms |
| Objekt als Script-Ergebnis | Schlüssel alphabetisch sortiert: `{"r":false,"t":"00000001"}` — deshalb die Nummer im Feld |
| Von der Seite abgelehnte Selector | `#`, `div >> p`, `..`, `[`, `a[`, `:bogus(1)`, `p:first`, leer, `,`, `a b)`, in Anführungszeichen gesetzt, `:has(>` |
| Akzeptiert, ohne Treffer | `[unclosed`, `a::before` |
| Werte im Browser | `<input>` entfernt CR und LF aus `value`; `<textarea>` wandelt CRLF in LF; `type="number"` lehnt `"abc"` ab und nimmt `"12"`; `type="range"` mit Schritt 1 lehnt `"3.5"` ab und nimmt `"4"`; Attribute behalten jedes Zeichen; NUL bleibt in `value` und im Attribut |
| Framework-artiger Tracker (eigener Setter auf der Instanz, nachgebaut) | Bei Zuweisung über den Prototyp-Setter bleibt seine Zuweisungsliste leer, und das Ereignisprotokoll der Seite zeigt `input`, `change`; bei einfacher Zuweisung steht `value = raw` in seiner Liste, und kein Ereignis kommt; der Wert ist in beiden Fällen lesbar. |
| `value`-Attribut nach dem Füllen | `<input id="name">` ohne `value` im Markup: `getAttribute("value")` bleibt `null` (Fehler 5/1); `<input type="range" value="3">` behält das Attribut `3`, während der Wert `4` ist. |
| `innerText` nach Darstellung (Länge `innerText` / `textContent`) | geschlossenes `<details>`: `0/4` für ein verborgenes `div` mit Emoji, `0/4` für `<output>` nach `value = "done"`; offen: `4/4` und `4/4`; versteckt außerhalb: `3/3`; `display: none`: `1/1`; `visibility: hidden`: `0/3`. `checkVisibility()`: `false` für eingeklappt und versteckt, `true` für dargestellt und für `visibility: hidden`. |
| Echtes React 18.3.1 (Messung der zweiten Kritikrunde) | `onChange` feuert einmal bei Zuweisung über den Prototyp-Setter, gar nicht bei naiver Zuweisung `e.value = …` mit `input` |
| Warten, Element fehlt, Budget 1000 ms | Fehler 3 nach 1049 ms (x64) und 1067 ms (x86); 15 Prüfungen, also eine alle rund 70 ms |
| Warten, Seite 1,2 s blockiert, Budget 20 s | `True` nach 1111 ms |
| Warten, Seite 7 s blockiert, Budget 20 s | `True` nach 6913 ms: die erste Prüfung (5 s) blieb ohne Antwort, die zweite fand das Element |
| Warten, Seite 4 s blockiert, Budget 1500 ms | Fehler 2/2 nach 1504 ms (x64) und 1507 ms (x86) |
| Abgelehnter Selector im Warten, Budget 30 s | Fehler 2/1 in unter 1 s |
| Nachrichten im Warten | mindestens 5 `WM_TIMER`-Nachrichten in 1,2 s |
| Verspätete Antwort, roher Aufruf | Das Script des nächsten Aufrufs blockiert 300 ms: Der Aufruf liefert die verspätete Antwort als seine eigene. Nach einer Pause von 2,5 s oder bei sofort eigener Antwort liefert er seine eigene. |
| Verspätete Antwort, Seiten-Interaktion | nach einer Pause von 2,5 s, allein beim Warten und zusammen mit der eigenen Antwort: immer die eigene Antwort, nie die fremde |
| Console zwischen zwei Markierungen (20 erfolgreiche DOM-Aufrufe, ein roher Aufruf) | 0 Zeilen |
| Ein einzelnes Surrogat im Ergebnis | roh: die Antwort kommt nie an, Fehler 4 nach dem Timeout. Die Runtime reicht sie erst beim Schließen des Controllers weiter, dann als `null` (Messung der zweiten Kritikrunde mit instrumentiertem Callback). Seiten-Interaktion: `a` + U+FFFD + `b` in 21 ms, danach ist die WebView weiter verwendbar; als Wert gegeben: wird angenommen |
| Langes Ergebnis | roh: 4 000 000 Zeichen vollständig in 80 ms (x64) und 91 ms (x86); Text über die Seiten-Interaktion: 4 000 000 Zeichen in rund 805 ms |
| NUL im rohen Script | Die Seite sieht das Script nur bis zum NUL: `1+1` NUL `+1` ergibt 2 |
| `StringIsXDigit` | nimmt auch das Vollbreite-Zeichen `ａ` an |
| `@error` nach `Return` ohne `SetError` | 0 |

Die Sandbox-Skripte der Messungen gehören nicht zum Repository; wiederholbar sind die
Werte über die Prüfungen in Abschnitt C von `ACCEPTANCE_TESTS.md`.

## 9. Wave 4: Skript-Dialoge

### 9.1 Nutzerwert

Eine Seite, die `alert`, `confirm` oder `prompt` aufruft, blockiert heute die Seite, bis
ein Mensch den Dialog der Runtime wegklickt. In einer Automatisierung klickt niemand:
Jeder Aufruf der Seiten-Interaktion läuft dann in sein Zeitlimit, und ein `confirm`
vor dem Absenden macht den 15-Minuten-Test unmöglich. Playwright und Puppeteer
beantworten Dialoge deshalb von sich aus: Sie verwerfen sie, solange kein Handler
registriert ist. Die UDF bekommt dieselbe Fähigkeit als eine Funktion.

### 9.2 API-Vertrag (`Include/WebView2_Dialog.au3`)

| Kennung | Funktion | Rückgabe bei Erfolg |
|---|---|---|
| S-DLG-1 | `_WebView2_SetScriptDialogCallback($vWebView2 [, $vCallback = False])` | `True` |

`$vCallback` bestimmt, was mit jedem Dialog geschieht:

| Wert | Verhalten |
|---|---|
| `False` (Vorgabe) | Jeder Dialog wird verworfen: `confirm` ergibt `false`, `prompt` ergibt `null`, `beforeunload` hält die Seite |
| `True` | Jeder Dialog wird angenommen: `confirm` ergibt `true`, `prompt` ergibt seinen Vorgabetext, `beforeunload` lässt die Navigation zu |
| Name einer AutoIt-Funktion | Die Funktion entscheidet je Dialog (S-DLG-5) |

### 9.3 Verhalten

| Kennung | Anforderung |
|---|---|
| S-DLG-2 | Bis die Funktion aufgerufen wird, ändert sich nichts: Die Dialoge der Runtime bleiben eingeschaltet, es wird kein Ereignis registriert. |
| S-DLG-3 | Der Aufruf schaltet die Standard-Dialoge der Runtime für diese Instanz ab — nur dann meldet die Runtime das Ereignis (SDK-Doku zu `add_ScriptDialogOpening`) — und registriert den Ereignis-Empfänger einmal je Instanz. Er muss nach `_WebView2_Create` und vor der ersten Navigation erfolgen: Die Runtime liest die Einstellung beim Erzeugen eines Dokuments, ein bereits geladenes Dokument behält seine Dialoge (gemessen), spätere Dokumente derselben Instanz sind abgedeckt. Die Richtlinie selbst lässt sich jederzeit ändern. Ein zweiter Aufruf registriert kein zweites Ereignis (gemessen). |
| S-DLG-4 | Die Vorgabe verwirft jeden Dialog, wie Playwright und Puppeteer es ohne Handler tun. |
| S-DLG-5 | Eine Funktion als `$vCallback` wird mit vier Texten aufgerufen: Art (`"alert"`, `"confirm"`, `"prompt"`, `"beforeunload"`; künftige Arten als `"unknown"`), Meldung, Adresse der Seite, Vorgabetext des Dialogs. Rückgabe `True` nimmt an, `False` oder keine Rückgabe verwirft, ein Text nimmt an und setzt ihn als Ergebnis von `prompt`. Jede andere Rückgabe verwirft. |
| S-DLG-6 | Die Funktion läuft auf dem UI-Thread, während die Seite wartet. Sie darf keine WebView2-Funktion aufrufen (kein verschachteltes Script) und soll nur entscheiden. Steht in der Funktions-Doku. |
| S-DLG-7 | Ein Name, der keine definierte AutoIt-Funktion ist, wird vor jeder Änderung mit 1/2 abgelehnt. |
| S-DLG-8 | Meldung, Adresse und Vorgabetext erreichen die Funktion unverändert, auch mit Anführungszeichen, Backslash, Zeilenumbruch und Unicode (gemessen). Eine Meldung endet an einem NUL: Die Runtime liefert sie als C-Zeichenkette, und der Text dahinter ist nicht Teil der Zeichenkette. |
| S-DLG-9 | Ein Dialog wird innerhalb des laufenden Aufrufs beantwortet: Ein Klick oder ein Script, das einen Dialog auslöst, kehrt normal zurück. Öffnet die Seite einen Dialog, während `_WebView2_WaitForElement` auf Windows-Nachrichten wartet, beantwortet der Empfänger ihn; das Warten endet danach wie seine letzte Prüfung und nicht mit 2/2 (gemessen). |
| S-DLG-10 | Kein Dialog erzeugt eine Console-Zeile; Seitentext steht nie auf der Console. Nur ein nicht aufrufbarer Rückruf erzeugt eine Zeile ohne Inhalt. |
| S-DLG-11 | Eine Richtlinie gilt je Prozess; je Instanz wird ein Ereignis registriert. Zwei Instanzen mit verschiedenen Richtlinien teilen sich die zuletzt gesetzte (dokumentiert, wie die übrigen gemeinsamen Empfänger). |

### 9.4 Fehlertabelle

| `@error` | `@extended` | Bedeutung |
|---|---|---|
| 1 | 1 | Kein gültiger WebView2-Zeiger: kein Zeiger, oder ein Feld mit weniger als drei Elementen oder mit mehreren Dimensionen |
| 1 | 2 | `$vCallback` ist weder `True` noch `False` noch der Name einer definierten Funktion |
| 2 | 1 | Die Einstellung der Instanz ließ sich nicht ändern (`get_Settings` oder `put_AreDefaultScriptDialogsEnabled`) |
| 2 | 2 | Das Ereignis ließ sich nicht registrieren (`add_ScriptDialogOpening`) |

Bei einem Fehler ist der Rückgabewert `False`. Wird ein Fehler mit 1/2 gemeldet, hat der
Aufruf die Instanz nicht verändert.

### 9.5 Sicherheit

| Kennung | Invariante |
|---|---|
| S-DLG-SEC-1 | Meldung, Adresse und Vorgabetext sind Seiteninhalt und gelten als unvertraut; die UDF schreibt sie nicht auf die Console und gibt sie nur an den vom Aufrufer registrierten Rückruf. |
| S-DLG-SEC-2 | Die Vorgabe verwirft Dialoge; Annehmen ist eine bewusste Entscheidung des Aufrufers, weil `beforeunload` sonst die Seite verlassen dürfte. |
| S-DLG-SEC-3 | Der Rückruf läuft in der Autorisierung des Aufrufers; die UDF übergibt keine Zeiger an ihn, nur Texte. |

### 9.6 Nachweis, Hilfe

| Kennung | Anforderung |
|---|---|
| S-DLG-D-1 | `Examples/Example_ScriptDialogs.au3` zeigt den Dialog-Fall: verwerfen, annehmen, eigener Rückruf. `/proof <Verzeichnis>` läuft ohne Interaktion, schreibt `report.txt` und `scriptdialogs.png`; der Exit-Code ist die Zahl der fehlgeschlagenen Prüfungen. |
| S-DLG-D-2 | README: Feature-Zeile, Dateistruktur, API-Tabelle, Abschnitt mit dem Drei-Zeilen-Rezept. Wiki: API-Referenz, Troubleshooting („Seite hängt bei alert"), JavaScript Communication nennt die Grenze. |
| S-DLG-D-3 | `tests/au3/DialogSelfTest.au3` prüft die Entscheidungsregeln und die Fehlereingänge ohne Browser; `run_checks.py` findet die Datei über `*SelfTest.au3`. |

### 9.7 Gemessene Grundlagen (Live-Nachweis 2026-12-08)

| Messung | Ergebnis |
|---|---|
| Ereignis ohne abgeschaltete Standard-Dialoge | Es feuert nicht; die Runtime zeigt ihren eigenen Dialog (SDK-Doku, nicht eigens provoziert) |
| Einstellung nach dem Laden gesetzt | Das geladene Dokument behält seine Dialoge; das Script läuft in sein Zeitlimit (gemessen) |
| Einstellung vor der Navigation gesetzt | Der Dialog wird in 32 ms beantwortet, auf jeder späteren Navigation derselben Instanz erneut (gemessen) |
| `confirm` mit Vorgabe `False` | `false`, Aufruf kehrt in wenigen Millisekunden zurück |
| `confirm` mit `True` | `true` |
| `prompt` mit `False` / `True` / Text-Rückgabe | `null` / Vorgabetext / der zurückgegebene Text |
| Zweiter Aufruf der Funktion | Ereignis feuert einmal, nicht zweimal |
| Meldung mit Anführungszeichen, Backslash, Zeilenumbruch, Unicode | erreicht den Rückruf zeichengleich |
| Adresse im Dialog bei `_WebView2_NavigateToString` | die `data:`-URL der Seite; `_WebView2_GetSource` meldet für dasselbe Dokument `about:blank` (gemessen) |
| Dialog während `_WebView2_WaitForElement` | Warten endet mit Fehler 3 nach dem Budget, nicht mit 2/2 |
| Console über einen Nachweis-Lauf | keine Zeile mit Seiteninhalt |

Die Messwerte des Laufs (PASS-Zahl, Dauer, Architekturen) stehen im Handover
`docs/wave-3-Autoit-WebView2-UDF.md` und in `docs/RELEASE_CHECKLIST.md`.

## 10. Nachweis der Wave-4-Prüfungen

Die Prüfungen stehen in Abschnitt E von `ACCEPTANCE_TESTS.md`. Sie messen den Vertrag
aus Abschnitt 9 an der echten Runtime (x64 und x86), ohne die Seite zu blockieren.

## 11. Wave 6: NavigationStarting

### 11.1 Nutzerwert

Eine Seite kann das oberste Dokument woandershin bewegen: ein Link, ein abgeschicktes
Formular, ein Script, das `location.href` setzt. Eine Automatisierung, die auf Elemente
der alten Seite wartet, läuft dann in ihr Zeitlimit, weil die Seite unter ihr weg
navigiert ist. Die Richtlinie gibt AutoIt das Sagen: Vorgabe ist, dass keine Navigation
stattfindet; eine Zulassungsliste lässt eigene Adressen zu, und ein Rückruf entscheidet
je Navigation.

### 11.2 API-Vertrag (`Include/WebView2_Navigation.au3`)

| Kennung | Funktion | Rückgabe bei Erfolg |
|---|---|---|
| S-NAV-1 | `_WebView2_SetNavigationPolicy($vWebView2 [, $vPolicy = "deny"])` | `True` |

`$vPolicy` bestimmt, was mit jeder Navigation des obersten Dokuments geschieht:

| Wert | Verhalten |
|---|---|
| `"deny"` (Vorgabe) | Jede Navigation wird abgebrochen: Die Seite bleibt, wo sie ist |
| `"allow"` | Die Runtime entscheidet |
| Feld von Origins | Zulassungsliste: Eine Adresse mit passendem Ursprung oder passender Schema-Regel wird durchgelassen, jede andere abgebrochen (S-NAV-6) |
| Name einer AutoIt-Funktion | Die Funktion entscheidet je Navigation (S-NAV-7) |

### 11.3 Verhalten

| Kennung | Anforderung |
|---|---|
| S-NAV-2 | Bis die Funktion aufgerufen wird, ändert sich nichts: Es wird kein Ereignis registriert, Navigationen laufen, wie die Runtime sie entscheidet. |
| S-NAV-3 | Der Aufruf registriert den Empfänger für `NavigationStarting` einmal je Instanz und wirkt auch auf einem bereits geladenen Dokument — anders als die Skript-Dialoge braucht die Richtlinie kein neues Dokument, denn sie hängt am Ereignis, nicht an einer Einstellung des Controllers. Ein zweiter Aufruf ändert nur die Richtlinie, es wird kein zweites Ereignis registriert (gemessen). |
| S-NAV-4 | Die Vorgabe `"deny"` bricht jede Navigation des obersten Dokuments ab; die Seite bleibt, wo sie ist. |
| S-NAV-5 | Nur das oberste Dokument: Ein Rahmen innerhalb der Seite navigiert sein eigenes Rechteck; die Richtlinie sieht ihn nicht (siehe `SECURITY.md`). |
| S-NAV-6 | Ein Eintrag der Zulassungsliste ist ein Ursprung wie `"https://example.org"` oder `"https://example.org:8443"`: Schema und Host zählen ohne Groß-/Kleinschreibung, der Vorgabe-Port (80, 443) zählt auf beiden Seiten nicht, ein Pfad ist kein Teil des Ursprungs und wird ignoriert. Ein Eintrag ohne `//` ist eine Schema-Regel wie `"data"`; Adressen ohne Ursprung (`about:`, `data:`, `file:`) treffen nur auf sie, und der Rückruf sieht ihre volle Adresse. |
| S-NAV-7 | Eine Funktion als `$vPolicy` wird mit drei Argumenten aufgerufen: die Adresse, ob ein Klick die Navigation anfragte (`$bUserInitiated`), und ob sie aus einer Navigation umgeleitet wurde, die die Richtlinie bereits beantwortet hat (`$bIsRedirected`). Rückgabe `True` lässt sie zu, `False` oder jede andere Rückgabe bricht sie ab. |
| S-NAV-8 | Die Funktion läuft auf dem UI-Thread, während die Seite wartet. Sie darf keine WebView2-Funktion aufrufen (kein verschachteltes Script) und soll nur entscheiden. Steht in der Funktions-Doku. |
| S-NAV-9 | `_WebView2_WaitForNavigation()` meldet `@error = 4` und `False` für eine Navigation, die die Richtlinie abgebrochen hat: Sie endet mit einem fehlgeschlagenen Ergebnis. |
| S-NAV-10 | Eine Seite kann eine `data:`-Navigation selbst nicht einmal anfragen: Der Browser feuert `NavigationStarting` dafür nie (gemessen, drei Läufe). Solche Seiten bietet der Host selbst an, mit `_WebView2_NavigateToString()`; sie reist als `data:`-Adresse und braucht in einer Zulassungsliste die Schema-Regel `"data"`. |
| S-NAV-11 | Eine Richtlinie gilt je Prozess; je Instanz wird ein Ereignis registriert. Zwei Instanzen mit verschiedenen Richtlinien teilen sich die zuletzt gesetzte (dokumentiert, wie die übrigen gemeinsamen Empfänger). |

### 11.4 Fehlertabelle

| `@error` | `@extended` | Bedeutung |
|---|---|---|
| 1 | 1 | Kein gültiger WebView2-Zeiger: kein Zeiger, oder ein Feld mit weniger als drei Elementen oder mit mehreren Dimensionen |
| 1 | 2 | `$vPolicy` ist weder `"deny"` noch `"allow"` noch ein Feld von Origins noch der Name einer definierten Funktion |
| 2 | 1 | Das Ereignis ließ sich nicht registrieren (`add_NavigationStarting`) |

Bei einem Fehler ist der Rückgabewert `False`. Wird ein Fehler mit 1/2 gemeldet, hat der
Aufruf die Instanz nicht verändert.

### 11.5 Sicherheit

| Kennung | Invariante |
|---|---|
| S-NAV-SEC-1 | Die Richtlinie sieht nur das oberste Dokument. Ein Rahmen innerhalb der Seite navigiert sein eigenes Rechteck, ohne dass die Richtlinie ihn sieht; die UDF verspricht keine Sandbox. |
| S-NAV-SEC-2 | `"deny"` bricht jede Navigation ab, die das Ereignis erreicht. Seiten-getriebene `data:`-Navigationen erreichen es nie — sie finden aber auch nicht statt, weil der Browser sie selbst blockiert (gemessen). |
| S-NAV-SEC-3 | Die Adresse im Rückruf ist Seiteninhalt und gilt als unvertraut; die UDF schreibt sie nicht auf die Console und gibt sie nur an den vom Aufrufer registrierten Rückruf. Nur ein nicht aufrufbarer Rückruf erzeugt eine Zeile ohne Inhalt. |

### 11.6 Nachweis, Hilfe

| Kennung | Anforderung |
|---|---|
| S-NAV-D-1 | `Examples/Example_NavigationPolicy.au3` zeigt die Richtlinien an einer Seite: eigener Rückruf, der die erzeugte `data:`-Seite durchlässt und alles andere abbricht. `/proof <Verzeichnis>` läuft ohne Interaktion, schreibt `report.txt` und `navigation.png` und endet mit `RESULT: ALL CHECKS PASSED`: 46 Prüfungen live, dazu zwei für den Screenshot; der Exit-Code ist die Zahl der fehlgeschlagenen Prüfungen. |
| S-NAV-D-2 | README: Feature-Zeile, Dateistruktur, API-Tabelle, Rezept-Abschnitt, Verify-Absatz mit dem Bild der Status-Leiste, Troubleshooting-Zeile zur `data:`-Adresse. Wiki: API-Referenz. |
| S-NAV-D-3 | `tests/au3/NavigationSelfTest.au3` prüft die Richtlinien-Texte, die Entscheidung jeder Richtlinie, die Ursprungs- und Schema-Regeln, die Rückruf-Argumente und die Fehleingänge ohne Browser; `run_checks.py` findet die Datei über `*SelfTest.au3`. |

### 11.7 Gemessene Grundlagen (Live-Nachweis 2026-12-08)

| Messung | Ergebnis |
|---|---|
| Seite fragt selbst eine `data:`-Adresse an (Button, `location.href`) | `NavigationStarting` feuert nie; die Zählung bleibt bei 0, dreimal gemessen auf Runtime 158.0.4370.61 |
| Host bietet dieselbe `data:`-Seite an (`_WebView2_NavigateToString`) | Das Ereignis feuert einmal; die Adresse im Rückruf ist die `data:`-URL, `_WebView2_GetSource` meldet für dasselbe Dokument `about:blank` |
| Navigation abgebrochen, `_WebView2_WaitForNavigation` wartet | `@error = 4`, Rückgabe `False`; die Navigation endet mit fehlgeschlagenem Ergebnis |
| Zulassungsliste ohne die Schema-Regel `"data"` | Die eigene `NavigateToString`-Seite wird abgebrochen; mit `"data"` läuft sie |

Die Messwerte des Laufs (PASS-Zahl, Dauer, Architekturen) stehen im Handover
`docs/wave-6-Autoit-WebView2-UDF.md` und in Abschnitt H von `ACCEPTANCE_TESTS.md`.

## 12. Wave 7: FrameNavigationStarting und die Script-Warteschlange

### 12.1 Nutzerwert

Ein Rahmen innerhalb der Seite navigiert sein eigenes Rechteck: ein Link im `<iframe>`,
ein Formular darin, ein Script, das die Adresse des Rahmens setzt. Die Richtlinie des
obersten Dokuments sieht ihn nie — eine Automatisierung, die einen Rahmen festhält, hat
dafür bisher nichts in der Hand. Die zweite Richtlinie gibt AutoIt das Sagen über die
Rahmen.

Ein Script, das länger läuft als sein Zeitlimit, antwortet später. Die Antwort landete
bisher im nächsten Aufruf und wurde dort als dessen Ergebnis ausgegeben — ein Aufruf
bekam den Text eines fremden Scripts. Jeder Aufruf hat jetzt einen eigenen Empfänger und
eine eigene Anfrage.

### 12.2 API-Vertrag (`Include/WebView2_FrameNavigation.au3`, `Include/WebView2_ScriptQueue.au3`)

| Kennung | Funktion | Rückgabe bei Erfolg |
|---|---|---|
| S-FNAV-1 | `_WebView2_SetFrameNavigationPolicy($vWebView2 [, $vPolicy = "deny"])` | `True` |
| S-SQ-1 | `_WebView2_ExecuteScript($pWebView2, $sScript [, $iTimeout = 5000])` | das Ergebnis als JSON-Text |
| S-SQ-2 | `_WebView2_ExecuteScriptAsync($pWebView2, $sScript [, $fCallback = 0])` | `True` |

`$vPolicy` der Rahmen-Richtlinie hat dieselben vier Formen wie bei der obersten Seite
(`"deny"`, `"allow"`, Feld von Origins, Funktionsname).

### 12.3 Verhalten

| Kennung | Anforderung |
|---|---|
| S-FNAV-2 | Bis die Funktion aufgerufen wird, ändert sich nichts: kein Ereignis wird registriert, Rahmen navigieren, wie die Runtime entscheidet. Der Aufruf registriert `add_FrameNavigationStarting` einmal je Instanz. |
| S-FNAV-3 | Die Regeln einer Richtlinie sind die Regeln von `S-NAV-6` und `S-NAV-7`: Ursprung ohne Groß-/Kleinschreibung und ohne Vorgabe-Port, Schema-Regel ohne `//`, Rückruf mit Adresse, Klick-Kennzeichen und Umleitungs-Kennzeichen; nur ein explizites `True` lässt die Navigation zu. |
| S-FNAV-4 | Die Richtlinie der Rahmen und die des obersten Dokuments sind zwei Werte: ein Aufruf der einen ändert die andere nicht. Ein Rahmen erreicht die erste nicht, das oberste Dokument die zweite nicht. |
| S-FNAV-5 | Eine abgebrochene Rahmen-Navigation endet im Rahmen allein; das oberste Dokument bleibt unberührt und `_WebView2_WaitForNavigation()` meldet sie nicht. |
| S-FNAV-6 | Ein Rahmen, den eine Seite anlegt und leer lässt, navigiert nach `about:blank`; `"deny"` bricht auch das ab. Eine Seite, die ihre Rahmen mit Script baut, braucht die Schema-Regel `"about"` oder `"allow"`. Der Name des Rahmens gehört nicht zum Ereignis: `add_FrameNavigationStarting` übergibt das WebView2 als Absender. |
| S-SQ-3 | Jeder Aufruf von `ExecuteScript` bekommt ein eigenes Handler-Objekt, das die Nummer seiner Anfrage trägt, und eine eigene Zeile in der Warteschlange. Die Antwort einer Anfrage kann nur in ihrer Zeile landen. |
| S-SQ-4 | Gibt ein Aufruf nach Ablauf des Zeitlimits auf, bleibt seine Zeile bestehen: Die verspätete Antwort füllt sie und wird mit ihr verworfen. Der nächste Aufruf wartet auf seine eigene Antwort und kann eine verspätete nie als Ergebnis bekommen. |
| S-SQ-5 | Eine Zeile wird erst entfernt, wenn ihre Antwort angekommen ist — die Runtime hält den Zeiger des Handler-Objekts bis dahin. Eine Anfrage, die nie antwortet, bleibt für die Prozesslaufzeit in der Warteschlange (`_WV2SQ_Pending()` zählt sie). |
| S-SQ-6 | `_WebView2_ExecuteScriptAsync()` ruft `$fCallback` mit `($sResult, $bSuccess)` auf, auf dem UI-Thread innerhalb des Completion-Handlers; ohne Rückruf wird die Antwort verworfen. Die Antwort kommt, sobald die UDF das nächste Mal Nachrichten pumpt. |
| S-SQ-7 | Ein `$fCallback`, das weder 0 noch eine Funktion ist, wird mit `@error = 4` abgelehnt, bevor ein WebView2 berührt wird. |

### 12.4 Fehlertabelle

| Funktion | `@error` | `@extended` | Bedeutung |
|---|---|---|---|
| `_WebView2_SetFrameNavigationPolicy` | 1 | 1 | Kein gültiger WebView2-Zeiger |
| `_WebView2_SetFrameNavigationPolicy` | 1 | 2 | Keine Richtlinie: keiner der beiden Texte, kein Feld von Origins, keine definierte Funktion |
| `_WebView2_SetFrameNavigationPolicy` | 2 | 1 | Das Ereignis konnte nicht registriert werden |
| `_WebView2_ExecuteScript` | 4 | 0 | Zeitlimit abgelaufen; das Script läuft in der Seite weiter |
| `_WebView2_ExecuteScript` | 4 | HRESULT | Die Komplettierung hat einen Fehler gemeldet |
| `_WebView2_ExecuteScriptAsync` | 4 | 0 | `$fCallback` ist weder 0 noch eine Funktion |

### 12.5 Sicherheit

| Kennung | Invariante |
|---|---|
| S-FNAV-SEC-1 | Keine der beiden Richtlinien ist eine Sandbox. Inhalt, der gar nicht navigieren darf, gehört in einen eigenen Prozess oder wird nicht geladen. |
| S-FNAV-SEC-2 | Die Adresse im Rückruf ist Seiteninhalt und gilt als unvertraut; die UDF schreibt sie nicht auf die Console. |
| S-SQ-SEC-1 | Der Text einer verspäteten Antwort wird nicht auf die Console geschrieben; die Warteschlange reicht ihn nur an den Aufruf weiter, der ihn angefragt hat. |

### 12.6 Nachweis, Hilfe

| Kennung | Anforderung |
|---|---|
| S-FNAV-D-1 | `Examples/Example_FrameNavigation.au3` zeigt die Richtlinien an einer Seite mit Rahmen: `/proof <Verzeichnis>` läuft ohne Interaktion, schreibt `report.txt` und `framenavigation.png` und endet mit `RESULT: ALL CHECKS PASSED`: 15 Prüfungen live, dazu zwei für den Screenshot. |
| S-SQ-D-1 | `Examples/Example_ScriptQueue.au3` zeigt die Warteschlange: ein Script, das länger läuft als sein Zeitlimit, danach ein Aufruf, der seine eigene Antwort bekommt. `/proof <Verzeichnis>` schreibt `report.txt` und `scriptqueue.png`: 19 Prüfungen live, dazu zwei für den Screenshot. |
| S-FNAV-D-2, S-SQ-D-2 | README: Feature-Zeile, Dateistruktur, API-Tabelle, Troubleshooting-Zeile. Wiki: API-Referenz. `SECURITY.md` nennt beide Richtlinien und ihre Grenze. |
| S-FNAV-D-3, S-SQ-D-3 | `tests/au3/FrameNavigationSelfTest.au3` und `tests/au3/ScriptQueueSelfTest.au3` prüfen ohne Browser; `run_checks.py` findet beide über `*SelfTest.au3`. |

### 12.7 Gemessene Grundlagen (Live-Nachweis 2026-12-09)

| Messung | Ergebnis |
|---|---|
| Rahmen navigiert zu einer `data:`-Seite, Richtlinie `"allow"` | Das Ereignis feuert, der Rahmen lädt, die Seite meldet die Nachricht des Rahmens |
| Dieselbe Navigation, Richtlinie `"deny"` | Das Ereignis feuert, der Rahmen lädt nicht, keine Nachricht in 1,5 s |
| Zulassungsliste `["data"]`, Adresse `https://frame-proof.invalid/x` | Abgebrochen, keine Nachricht |
| Richtlinie `"deny"` für Rahmen, das oberste Dokument navigiert | Das oberste Dokument navigiert weiter, `_WebView2_WaitForNavigation()` meldet Erfolg |
| Script läuft 800 ms, Zeitlimit 200 ms | `@error = 4`, `@extended = 0`; die Anfrage bleibt offen |
| Nächster Aufruf nach diesem Zeitlimit | Antwortet `"OWN"`, nie `"LATE"`; drei Aufrufe nach drei Zeitüberschreitungen antworten jeder für sich |
| Asynchroner Aufruf mit Rückruf | Der Rückruf wird einmal gerufen, mit dem Ergebnis und `True` |

Die Messwerte des Laufs (PASS-Zahl, Architekturen) stehen im Handover
`docs/wave-7-Autoit-WebView2-UDF.md` und in Abschnitt I von `ACCEPTANCE_TESTS.md`.

## 13. Entwurf für die nächste Welle — nicht gebaut

**Stand:** Entwurf, 2026-12-10 (Blueprint-Stage, kein Produktcode). Diese Kennungen
werden mit der Umsetzung verbindlich; die Messwerte entstehen dann hier. Grundlage:
`RAHMENPLAN.md` Abschnitte 8 und 9, `LANDKARTE.md`, SDK 1.0.3650.58 aus dem
Repository-Lieferstand (`bin/webview2.nupkg`). S-FNAV-2 wird berichtigt: die
Registrierung betrifft `FrameCreated` und je Rahmen `add_NavigationStarting`
(S-FNAV-8), nicht mehr das WebView2-weite Ereignis.

### 13.1 Nutzerwert

Ein Rückruf, der Rahmen unterscheiden muss, sieht den Namen des Rahmens. Die offenen
Anfragen der Warteschlange sind öffentlich sichtbar, und beantwortete aufgegebene
Zeilen räumen sich ab, ohne dass ein neuer Aufruf nötig ist. Ein Skript im eigenen
Nachrichtenkreis empfängt asynchrone Antworten, indem es einmal pumpt — der Nutzer-Fall
aus Issue #1: Werte, die sich alle rund 100 ms ändern, aus einer Seite, die man nicht
besitzt.

### 13.2 API-Vertrag

| Kennung | Funktion | Rückgabe bei Erfolg |
|---|---|---|
| S-PUMP-1 | `_WebView2_Pump()` | die Zahl der verteilten Nachrichten |
| S-SQ-8 | `_WebView2_ScriptQueuePending()` | die Zahl der offenen Zeilen |

Der Vertrag der Rahmen-Richtlinie ändert sich:

| Kennung | Änderung |
|---|---|
| S-FNAV-7 | Der Rückruf wird mit vier Argumenten gerufen: `$sUri`, `$bUserInitiated`, `$bIsRedirected`, `$sFrameName`. Nur ein explizites `True` lässt die Navigation zu. Der Rückruf des obersten Dokuments bleibt bei drei Argumenten (S-NAV-7 unverändert). |
| S-FNAV-8 | Die Rahmenliste wächst über `ICoreWebView2_4::add_FrameCreated` (der Rahmen kommt aus `get_Frame`); sie schrumpft, wenn der Rahmen zerstört wird. Je Rahmen registriert `ICoreWebView2Frame2::add_NavigationStarting`; der Name kommt aus `ICoreWebView2Frame::get_Name`. Das WebView2-weite `add_FrameNavigationStarting` wird von dieser Richtlinie nicht mehr registriert — es kann den Rahmen nicht benennen. |
| S-FNAV-9 | Rahmen, die vor dem ersten Aufruf der Richtlinie bestanden, bleiben ohne sie: das SDK hat keine Rahmen-Enumeration. Die Doku nennt das Muster „Richtlinie vor der ersten Navigation rufen" — wie bei den Skript-Dialogen (S-DLG-3). Für jedes Dokument, das nach dem Aufruf geladen wird, gilt die Richtlinie vollständig, Vorgabe `"deny"` inbegriffen. |
| S-FNAV-10 | Der Name ist Seiteninhalt: er erreicht nur den Rückruf, nie die Console. Er ist keine Identität — zwei Rahmen dürfen denselben Namen tragen; ein namenloser Rahmen liefert `""`. |

### 13.3 Verhalten

| Kennung | Anforderung |
|---|---|
| S-PUMP-2 | Der Aufruf verteilt alle bereitliegenden Nachrichten des Threads einmal — ohne Schlaf, ohne Warteschleife — und räumt danach die beantworteten aufgegebenen Zeilen der Warteschlange ab (heute geschieht das erst beim nächsten neuen Aufruf). |
| S-PUMP-3 | Asynchrone Rückrufe kommen während des Pumpens an: der Empfang hängt an der Nachrichtenverteilung. Ein Skript im eigenen `GUIGetMsg`- oder `Sleep`-Kreis ruft `_WebView2_Pump()` zyklisch und empfängt so die Antworten von `_WebView2_ExecuteScriptAsync`. |
| S-PUMP-4 | Der Aufruf ist ohne WebView2 erlaubt: keine Nachricht, Rückgabe 0, kein Fehler. |
| S-SQ-9 | Die Freigabe einer Zeile ohne Antwort bleibt gesperrt, bis eine Sandbox-Messung (x64 und x86) belegt, wie sich die Runtime nach dem Schließen der Instanz verhält. Belegt die Messung, dass kein Aufruf mehr kommt, gibt das Schließen die Zeilen dieser Instanz frei; sonst bleibt es bei der Zählung und der Grenze in der Doku. Der Messwert wird hier nachgetragen. |

### 13.4 Fehlertabelle (Entwurf)

| Funktion | `@error` | Bedeutung |
|---|---|---|
| `_WebView2_Pump` | — | meldet keinen Fehler |
| `_WebView2_ScriptQueuePending` | — | meldet keinen Fehler |

Die Fehleingänge der Rahmen-Richtlinie bleiben (1/1, 1/2, 2/1).

### 13.5 Sicherheit (Entwurf)

| Kennung | Invariante |
|---|---|
| S-FNAV-SEC-4 | Der Rahmenname ist Seiteninhalt und gilt als unvertraut; die UDF schreibt ihn nicht auf die Console und gibt ihn nur an den vom Aufrufer registrierten Rückruf. |
| S-PUMP-SEC-1 | Pumpen verteilt Nachrichten; Seiteninhalt bleibt in den Zeilen der Warteschlange, und auf der Console steht er auch danach nicht. |
| S-SQ-SEC-2 | Ein Zeiger wird nur freigegeben, wenn die Messung den Weg frei gibt (S-SQ-9); ohne Messung bleibt die Zeile. |

### 13.6 Nachweis, Hilfe (Entwurf)

| Kennung | Anforderung |
|---|---|
| S-FNAV-D-4 | `Examples/Example_FrameNavigation.au3` zeigt den Namen: ein benannter Rahmen wird über die Rückruf-Entscheidung zugelassen, ein namenloser abgebrochen, zwei Rahmen desselben Namens werden beide durchgereicht. Die Status-Leiste zeigt je Entscheidung Name und Adresse. |
| S-PUMP-D-1 | `Examples/Example_ScriptQueue.au3` erhält den Pump-Fall: der eigene Nachrichtenkreis des Beispiels ruft `_WebView2_Pump()` und empfängt den asynchronen Rückruf; die offenen Zeilen stehen im Readout. |
| S-PUMP-D-2 | README: API-Zeilen. Wiki: API-Referenz, „JavaScript Communication" mit dem Issue-#1-Rezept, Troubleshooting („Mein asynchroner Rückruf kommt nie"). `SECURITY.md` nennt den Rahmennamen als Seiteninhalt. Die Oberflächen-Prüfung zählt beide neuen Funktionen. |
| S-PUMP-D-3 | `tests/au3/FrameNavigationSelfTest.au3` und `tests/au3/ScriptQueueSelfTest.au3` wachsen um die neuen Regeln; die Messung von S-SQ-9 wird vor der Entscheidung über die Freigabe geführt und ihr Wert in 13.3 nachgetragen. |
