# Änderungsbelege zum Materialstamm — Viewer (Code-Paket)

> **Wichtiger Hinweis:** Dieses Paket ist eine Referenzimplementierung
> und dient ausschließlich dem Studium und der Orientierung. Der Code
> wurde auf keinem realen SAP-System aktiviert oder getestet. Die
> Autorin hat die Logik sorgfältig ausgearbeitet und hält das Design
> für tragfähig. Sie kann jedoch nicht garantieren, dass der Code
> unverändert kompiliert oder fehlerfrei läuft. Wie sich das Paket in
> einem konkreten System verhält, hängt vom Releasestand, von den
> vorhandenen Daten, von den Berechtigungen und von der
> Systemkonfiguration ab. Wer den Code verwenden möchte, prüft ihn
> daher bitte zuerst im eigenen System und passt ihn bei Bedarf an
> die dortigen Gegebenheiten an.
>
> **Please note:** This package is a reference implementation that
> serves study and orientation purposes only. The code has not been
> activated or tested on a live SAP system. The author has worked out
> the logic with care and believes that the design is sound. She
> cannot, however, guarantee that the code compiles unchanged or runs
> without errors. How the package behaves in a concrete system depends
> on the release level, on the data that is available, on the
> authorizations in place, and on the system configuration. Anyone who
> wants to use the code should therefore verify it in their own system
> first and adapt it to local conditions where necessary.

> **Herkunft dieses Musters:** Die Fragestellung kommt aus dem
> echten Betrieb. Daten und Modell in diesem Paket sind ein
> eigener Nachbau. Der Code ist eine Referenzimplementierung und
> noch nicht auf einem echten System aktiviert.
>
> **Provenance of this pattern:** The question comes from real
> operations. The data and the model in this package are my own
> rebuild. The code is a reference implementation and has not yet
> been activated on a real system.

Ein reines Anzeige-Projekt (read-only): Die Änderungsbelege des
Materialstamms (Objektklasse `MATERIAL`) werden aus `CDHDR` / `CDPOS`
gelesen und als **einlagiges Änderungsprotokoll** bereitgestellt —
eine Filterleiste, ein Tab pro Tabelle (MARA, MAKT, MARM, MARC,
MARD, MBEW, MVKE, MLAN) und pro Tab die Spalten seiner Ebene. Das
Backend liefert dieses Protokoll über Custom Entities mit
Query-Provider-Klassen; das Frontend ist eine handgeschriebene
(Freestyle-)UI5-App, die genau diese Form rendert. Eine
Fiori-Elements-Variante desselben Service liegt als
Standard-Alternative bei, ebenso der klassische CDS-Pfad.

Alle Objekte sind generisch gehalten (neutrale Z-Namensräume,
keine unternehmensspezifischen Daten, nur fiktive Demo-Werte).

## Demo

Die Freestyle-App in diesem Paket zeigt das Änderungsprotokoll
zum Materialstamm als eine einzige Liste mit einer Filterleiste
und einem Tab pro Tabelle. Das Bild in diesem Abschnitt zeigt
diese Oberfläche genau so, wie sie der Code definiert. Es wurde
aus dem Code als Vorschau gerendert und ist kein Bildschirmfoto
von einem laufenden System, weil der Code noch nicht aktiviert
wurde. Die Zeilen in der Tabelle sind dieselben fiktiven
Demo-Werte, mit denen auch das Demo auf der Werkbank-Seite
arbeitet.

The freestyle app in this package shows the change protocol for
the material master as a single list with a filter bar and one
tab per table. The picture in this section shows this surface
exactly as the code defines it. It was rendered from the code as
a preview and is not a screenshot of a running system, because
the code has not been activated yet. The rows in the table hold
the same fictional demo values that the demo on the workbench
page uses.

![Änderungsprotokoll zur Ebene MARC – Vorschau der Freestyle-App aus dem Code](docs/demo-protokoll-material.png)

*Vorschau der App-Oberfläche aus dem Code in diesem Paket. Sie
zeigt die Filterleiste, den Hinweis zu den ebenenabhängigen
Filtern, die Tabs pro Tabelle und das Protokoll der MARC-Ebene
mit fiktiven Demo-Werten.*

*Preview of the app surface from the code in this package. It
shows the filter bar, the note on the level-dependent filters,
one tab per table, and the protocol of the MARC level with
fictional demo values.*

**Die Interaktion lässt sich auf der Werkbank-Seite live
ausprobieren:** [Änderungsbeleg-Werkbank](https://luisabieri91-ctrl.github.io/aenderungsbeleg-werkbank/)

**You can try the interaction live on the workbench page:**
[Change Document Workbench](https://luisabieri91-ctrl.github.io/aenderungsbeleg-werkbank/)

## Projektstruktur

Das Paket gliedert sich in einen Backend-Teil und einen
Frontend-Teil. Der Ordner `backend/` enthält sämtliche ABAP- und
CDS-Artefakte: die Interface und Consumption Views des klassischen
Pfads, die Custom Entities mit ihren Query-Provider-Klassen, die
Service Definition und die ABAP-Unit-Testklasse. Der Ordner
`frontend/` enthält zwei Apps. Die Haupt-App steht in
`frontend/freestyle/` und ist eine Freestyle-UI5-App mit View,
Controller und vollständigem App-Descriptor. Die
Fiori-Elements-Variante steht in `frontend/fiori-elements/` und
folgt dem Aufbau, den SAP Business Application Studio für eine
generierte Fiori-App anlegt. Eine kurze Notiz zum Aufbau beider
Frontends und zum Filtervertrag zwischen App und Provider steht
in `frontend/README.md`.

## Inhalt

| Datei | Inhalt |
|---|---|
| `backend/01_ZI_MatChangeHeader.ddls` | Interface View auf `CDHDR`, gefiltert auf `OBJECTCLAS = 'MATERIAL'` (klassischer Pfad) |
| `backend/02_ZI_MatChangePosition.ddls` | Interface View auf `CDPOS` (Rohdaten, TABKEY als String) |
| `backend/03_ZI_MatChangePositionResolved.ddls` | **TABKEY-Zerlegung + Rücklesen der Quellsätze + Namensauflösung (MAKT, T001W, T001L, T006, TVKOT, TVTWT, T005T)** |
| `backend/04_ZC_MatChangeHeader.ddls` | Consumption View (Root) mit Assoziation zu den Positionen, `@OData.publish` |
| `backend/05_ZC_MatChangePosition.ddls` | Consumption View für die Positionen — auf Basis der aufgelösten View (03) |
| `frontend/fiori-elements/webapp/annotations/06_annotations.xml` | Lokale Fiori-Elements-Annotationen des klassischen CDS-Pfads (SelectionFields, LineItem, HeaderInfo, Facets) |
| `backend/08_ZI_MatChangeHeaderCE.ddls` | **Custom Entity der Kopfebene** (nur Änderungsereignis: wer, wann, womit — bewusst ohne Materialnummer), `implementedBy` → Klasse 10 |
| `backend/09_ZI_MatChangePositionCE.ddls` | **Custom Entity der Positionsebene** — die Zeile des einlagigen Protokolls: zerlegte Schlüssel, aufgelöste Namen, echter Name und Datum des Ändernden vom Kopf, MARC-/MARD-Kontext, Alt → Neu roh und formatiert, dazu das Filter-Only-Element `FullTextSearch` |
| `backend/10_ZCL_MAT_CHANGE_HEADER_QP.abap` | Query Provider der Kopfebene: liest `CDHDR`, leitet die Änderungsart aus den Positionen ab |
| `backend/11_ZCL_MAT_CHANGE_POSITION_QP.abap` | Query Provider der Positionsebene: `CDPOS` lesen → TABKEY zerlegen → Quellsatz rücklesen → Namen auflösen → USERNAME, Datum und Uhrzeit vom Kopf übernehmen → Anzeigewerte formatieren → **ebenensensitive Segmentfilter** anwenden |
| `backend/12_ZCL_TABKEY_RESOLVER.abap` | Gemeinsame Engine der Provider: TABKEY-Zerlegung, Rücklesen und Namensauflösung als ABAP-Klasse (imperatives Gegenstück zu View 03), dazu `resolve_user_name` (USR21 · ADRP), die **Ebenenentscheidung der Filter** (`level_filter_applies` / `passes_level_filters`) und die **Werteformatierung** (`format_change_value`) |
| `backend/13_ZI_MatChangeService.ddls` | **Service Definition** über beide Custom Entities: zwei getrennte Entity Sets (`MatChangeHeader` / `MatChangePosition`); die Haupt-UI bindet nur das Positions-Set, das Kopf-Set bleibt der Ereignis-Einstieg |
| `frontend/freestyle/webapp/manifest.json` | **App-Descriptor der Freestyle-App** (OData V4): Service in `sap.app`, Modelle und Routing in `sap.ui5`, eine Route auf die Main-View |
| `frontend/freestyle/webapp/view/Main.view.xml` | Die Form des Viewers: Filterleiste mit neun Feldern und Start-Button, Hinweiszeile zu den ebenensensitiven Filtern, Tab-Leiste pro Tabelle, Protokolltabelle, Aufklappbereich unter der Tabelle |
| `frontend/freestyle/webapp/controller/Main.controller.js` | Tab- und Spaltenwechsel, die Zähler je Tab (`$count`-Reads mit denselben Filtern), das Rendern des Aufklappbereichs (TABKEY-Zerlegung mit Quellen), der Werk-Link zurück in die Filterleiste |
| `frontend/freestyle/webapp/Component.js` | App-Komponente der Freestyle-App (`sap.ui.core.UIComponent`, verweist auf das Manifest) |
| `frontend/freestyle/webapp/index.html` | Startseite der Freestyle-App (UI5-Bootstrap mit ComponentSupport) |
| `frontend/freestyle/webapp/i18n/` | Resource Bundles der Freestyle-App (Deutsch und Englisch) |
| `frontend/fiori-elements/webapp/manifest.json` | App-Descriptor der Fiori-Elements-Variante (OData V4): Zwei-Tab-List-Report über beide Entity Sets |
| `frontend/fiori-elements/webapp/annotations/14_annotations-custom-entity.xml` | Lokale Fiori-Elements-Annotationen für beide CE-Entity-Typen (Filter Bar + LineItem pro Ebene) |
| `frontend/README.md` | Notiz zum Frontend: Aufbau beider Apps, der Filtervertrag und die Tab-Übergabe der Änderungsnummer in der Fiori-Elements-Variante |
| `backend/16_ZCL_TABKEY_RESOLVER_TEST.abap` | **ABAP-Unit-Testklasse** zur TABKEY-Zerlegung und zur Ebenenentscheidung der Filter (Klasse 12): sechs Zerlegungsfälle plus die Filtermatrix (MARA überlebt einen Werk-Filter, MARC mit fremdem Werk nicht), läuft ohne Customizing und ohne MM-Daten |

## Architektur — der echte Ablauf

Der Kern dieses Pakets: `CDPOS-TABKEY` ist **kein Anzeigestring**.
Der TABKEY ist der Primärschlüssel des geänderten Datensatzes als
ein zusammenhängender String — als solcher weder für Benutzer
lesbar noch für einen Join auf die Quelltabelle verwendbar. Der
Ablauf ist deshalb immer dreistufig:

```
  CDHDR (Kopf)                     CDPOS (Positionen)
  OBJECTCLAS / OBJECTID            TABNAME / TABKEY / FNAME
  CHANGENR / USERNAME              CHNGIND / VALUE_OLD / _NEW
  UDATE / UTIME                          │
        │                                │  Query Provider (Datei 11)
        │  USERNAME, Datum und           ▼
        │  Uhrzeit je CHANGENR     ZI_MatChangePositionCE (Datei 09)
        └──────────────►         ┌─────────────────────────────────┐
                                 │ 1. TABKEY ZERLEGEN              │
                                 │    CASE auf TABNAME, Offsets    │
                                 │    der Zieltabelle              │
                                 │    → Plant, StorageLocation,    │
                                 │      Unit, ...                  │
                                 │ 2. QUELLSATZ RÜCKLESEN          │
                                 │    MARM / MARC / MARD (Kontext),│
                                 │    MARA / MBEW (Einheit/Währung)│
                                 │ 3. NAMEN AUFLÖSEN               │
                                 │    Texttabellen zu jedem        │
                                 │    Segment: MAKT, T001W, T001L, │
                                 │    T006A, TVKOT/TVTWT, T005T;   │
                                 │    USERNAME → USR21 · ADRP      │
                                 │ 4. WERTE FORMATIEREN           │
                                 │    Menge/Betrag mit Einheit     │
                                 │    bzw. Währung (DD03L/TCURX)   │
                                 │ 5. EBENENSENSITIV FILTERN       │
                                 │    Segmentfilter nur auf den    │
                                 │    Ebenen, die das Segment      │
                                 │    tragen (siehe unten)         │
                                 └────────────────┬────────────────┘
                                                  │
                        Service Definition (Datei 13)
                        OData V4, Entity Set MatChangePosition
                                                  │
                        ┌─────────────────────────▼──────────────────┐
                        │  Freestyle-UI5-App (frontend/freestyle/)   │
                        │  Filterleiste → Tab pro Tabelle →          │
                        │  Protokoll mit den Spalten der Ebene →     │
                        │  Aufklappbereich mit der Zerlegung         │
                        └────────────────────────────────────────────┘
```

Kopf und Positionen sind über `OBJECTCLAS + OBJECTID + CHANGENR`
verbunden (1:n): Ein Speichervorgang im Materialstamm erzeugt genau
einen CDHDR-Satz und pro geändertem Feld einen CDPOS-Satz — auch
wenn die Änderungen mehrere Tabellen betreffen (z. B. MARC und MBEW
in einem Vorgang teilen sich dieselbe CHANGENR). Die Position trägt
USERNAME, Datum und Uhrzeit ihres Kopfes als eigene Felder (Datei
09); genau deshalb kommt die Haupt-UI mit einem einzigen Entity
Set aus.

### Ebenensensitive Segmentfilter — die Signatur des Viewers

Werk, Lagerort, Verkaufsorganisation und Mengeneinheit stehen in
keiner CDPOS-Spalte; sie entstehen erst in der Zerlegung. Ein
naiver Filter auf der fertigen Zeile würde jede Zeile verwerfen,
deren Ebene das Segment gar nicht kennt: Wer das Werk 1000
eingibt, sähe keine einzige MARA-Zeile mehr, weil MARA kein Werk
hat. Der Viewer verhält sich anders, und das Backend bildet genau
dieses Verhalten ab:

> **Ein Segmentfilter verwirft eine Zeile nur, wenn die Ebene der
> Zeile dieses Segment trägt und der Wert der Zeile außerhalb des
> Filters liegt.** Der Werk-Filter beißt auf MARC und MARD und
> lässt MARA, MAKT, MARM, MBEW, MVKE und MLAN unberührt; der
> Verkaufsorganisations-Filter beißt nur auf MVKE, der
> Lagerort-Filter nur auf MARD, der Einheiten-Filter nur auf MARM.

Die Entscheidung steht als Konfiguration im Resolver (Datei 12,
`level_filter_applies` / `passes_level_filters`) — an derselben
Stelle wie der `CASE`, der die Segmente zerlegt — und ist per
Unit Test gepinnt (Datei 16). Die Hinweiszeile in der App sagt
dem Benutzer in einem Satz, was das für ihn bedeutet.

### Die Filter der Filterleiste — wo jeder landet

| Feld der App | Filter auf | Behandlung im Provider (Datei 11) |
|---|---|---|
| Benutzer | `UserName` | Kopfwert (CDHDR), nach Schritt 2b zeilenweise angewendet; die Auswahl zeigt „CODE · Nachname, Vorname" aus der Auflösung per USR21 · ADRP |
| Änderungsart | `ChangeIndicator` | CDPOS-Spalte `CHNGIND`, geht in den `SELECT` |
| Material / Artikel | `MaterialNumber` | Ein einzelner EQ-Wert wird als **Teilstring** der Materialnummer gematcht (Verhalten der Zielform); BT- und Mehrfach-Ranges gehen als Range in den `SELECT` |
| Werk | `Plant` | **ebenensensitiv**: nur MARC / MARD |
| Verkaufsorganisation | `SalesOrg` | **ebenensensitiv**: nur MVKE |
| Lagerort | `StorageLocation` | **ebenensensitiv**: nur MARD |
| Datum von / bis | `ChangeDate` | Kopfwert (CDHDR-UDATE), zeilenweise als Range angewendet; die Position trägt Datum und Uhrzeit als eigene Felder |
| Suche | `FullTextSearch` | Filter-Only-Element der Entity (Datei 09): Teilstring über Belegnummer, Tabelle, Feld, Materialnummer, Roh-TABKEY, Benutzername und echter Name |
| Tab | `TableName` | Ein Read pro Tab; die Zähler in den Tabs sind `$count`-Reads mit denselben Filtern |

### Anzeigewerte: Was formatiert wird — und was roh bleibt

Die Position führt beide Formen: `ValueOld` / `ValueNew` roh, exakt
wie CDPOS sie speichert, und `ValueOldFormatted` /
`ValueNewFormatted` als Anzeigewerte. Die Formatierung
(`format_change_value`, Datei 12) liest zu jedem geänderten Feld
die DDIC-Fakten aus `DD03L` (Datentyp, Dezimalstellen,
Referenzfeld) und formatiert Mengen-, Betrags- und Dezimalfelder
mit der Locale-Zahlform. Eine Menge erhält ihre Einheit und ein
Betrag seine Währung, wenn die Referenz aus der Zeile selbst
erreichbar ist: die eigene Schlüsseleinheit einer MARM-Zeile, die
Basiseinheiten der MARA aus dem Rücklesen (GEWEI, VOLEH), die
Basiseinheit der MARA (MEINS) für die Mengenfelder der MARC und die
Währung des Bewertungsbereichs (T001K) für die MBEW-Beträge, deren
Dezimalstellen aus `TCURX` kommen. Alles andere — Texte, Daten,
Codes und die `KEY`-Zeilen eines Anlegens oder Löschens — bleibt
bewusst roh. So entsteht „1,250 KG" statt der internen
Zeichenkette, ohne dass ein Wert je umgedeutet würde.

### Durchgängiges Beispiel: MARM

Eine CDPOS-Zeile mit `TABNAME = 'MARM'`, `FNAME = 'UMREZ'`,
`VALUE_OLD = 1`, `VALUE_NEW = 12` und einem TABKEY der Form
`100` + Materialnummer (40 Stellen) + `KAR`:

1. **Zerlegung:** Aus den Stellen 44–46 des TABKEY wird
   `MEINH = 'KAR'` gelesen (siehe Offset-Tabelle unten).
2. **Rücklesen:** Der Resolver liest den Satz der MARM über
   `MATNR + MEINH` zurück. Damit steht der Mengeneinheiten-
   Satz (u. a. UMREZ/UMREN im Zusammenhang) hinter der Änderung.
3. **Anzeige:** Der Benutzer sieht nicht nur „UMREZ 1 → 12",
   sondern die Änderung **an der Einheit KAR dieses Materials**,
   inklusive Materialkurztext aus der MAKT.

Ehrliche Grenze des Rücklesens: Die Quelltabellen enthalten den
**heutigen** Satz, nicht den Satz zum Änderungszeitpunkt. Die
historische Wahrheit bleibt `VALUE_OLD` / `VALUE_NEW`; das
Rücklesen liefert Kontext (Nachbarfelder, Texte). Wurde der Satz
nach der Änderung gelöscht (oder ist die Änderung selbst eine
Löschung, `CHNGIND = 'D'`), findet das Rücklesen nichts — das
ist korrektes Verhalten, kein Fehler.

### Von der Zerlegung zum Namen

Die Zerlegung allein liefert Codes: `WERKS = '1000'` sagt einem
Benutzer wenig — der Werksname schon. Deshalb gehört zu jedem
zerlegten Schlüssel genau **ein** beschreibendes Feld aus der
zugehörigen Text- oder Stammtabelle: nicht mehr (kein Voll-Join
der Quelltabelle), aber auch nicht weniger. Alle diese
Auflösungen greifen nur bei den Zeilen, deren TABKEY das
jeweilige Segment enthält; bei allen anderen Tabellen bleiben
sie leer.

| Zerlegter Schlüssel aus | Name aus | Feld in der Position |
|---|---|---|
| MATNR (alle Tabellen) | MAKT.MAKTX (Session-Sprache) | `MaterialName` |
| MARC.WERKS | T001W.NAME1 | `PlantName` |
| MARD.LGORT | T001L.LGOBE | `StorageLocationName` |
| MARM.MEINH | T006A.MSEHL | `UnitOfMeasureText` |
| MBEW.BWKEY | T001W.NAME1 | `ValuationAreaName` |
| MVKE.VKORG | TVKOT.VTEXT (Session-Sprache) | `SalesOrgName` |
| MVKE.VTWEG | TVTWT.VTEXT (Session-Sprache) | `DistributionChannelName` |
| MLAN.ALAND | T005T.LANDX (Session-Sprache) | `CountryName` |
| USERNAME (CDHDR, Kopfebene — kein TABKEY-Segment) | USR21 · ADRP.NAME_LAST / NAME_FIRST | `UserRealName` (Position-CE 09; aufgelöst im Provider, Dateien 11/12) |

## Custom Entities pro Ebene (Dateien 08–12)

Die Dateien 08–12 sind der Hauptpfad des Pakets. Hinter jedem
Entity Set steht eine eigene **Custom Entity** mit eigener
**Query-Provider-Klasse**:

| Ebene | Custom Entity | Query Provider | Beantwortet |
|---|---|---|---|
| Kopf | `ZI_MatChangeHeaderCE` (08) | `ZCL_MAT_CHANGE_HEADER_QP` (10) | „Welche Änderungsereignisse gibt es — wer, wann, womit?" |
| Position | `ZI_MatChangePositionCE` (09) | `ZCL_MAT_CHANGE_POSITION_QP` (11) | „Was genau hat sich an welchem Satz geändert?" |

**Warum Custom Entities?** Weil die Daten dieses Viewers als
Tabelle gar nicht existieren. Eine lesbare Position entsteht
erst zur Laufzeit: `CDPOS` lesen, TABKEY zerlegen, Quellsatz
rücklesen, Texte auflösen, Kopfwerte übernehmen, Werte
formatieren. Genau dafür sind Custom Entities in RAP da: Die
Entity deklariert nur die Felder, die Klasse
(`@ObjectModel.query.implementedBy`) bekommt Filter, Sortierung
und Paging vom Framework und liefert die fertigen Zeilen. Die
eigentliche Arbeit liegt in der gemeinsamen Engine
`ZCL_TABKEY_RESOLVER` (12), dem imperativen Gegenstück zur
View 03: gleiche Offsets, gleiche Texttabellen, gleiche
ehrliche Grenze (Rücklesen = heutiger Satz, Historie bleibt
`VALUE_OLD` / `VALUE_NEW`). *Eine Engine, Konfiguration pro
Objekt:* Der `CASE` auf `TABNAME` im Resolver ist die
Konfiguration — eine neue Tabelle bedeutet ein neuer Zweig
dort, Entities und Provider bleiben unangetastet.

**Ebenendisziplin — und ihre eine bewusste Ausnahme:** Die
Kopf-Entity hat bewusst **keine Materialnummer** und keine
Positionsfelder. Ein Kopfsatz beschreibt ein
Änderungs*ereignis* (ein Speichervorgang), kein geändertes
Objekt; er ist über `OBJECTCLAS + CHANGENR` vollständig
adressiert. Die Materialnummer ist eine Eigenschaft der
geänderten *Sätze* — sie gehört auf die Positionsebene. Die
Ausnahme läuft in die andere Richtung: Die Position trägt
USERNAME, Datum und Uhrzeit **ihres Kopfes** mit, weil das
einlagige Protokoll jede Zeile für sich beantworten muss —
wer hat geändert, und wann. Wer umgekehrt die Materialnummer
in den Kopf zieht, vermischt Ereignis und Satz — und genau
diese Vermischung ist es, die flache Änderungslisten unlesbar
macht. Auch die Änderungsart des Ereignisses steht nicht in
`CDHDR`: Der Kopf-Provider leitet sie aus den Positionen ab
(eine Position mit `FNAME = 'KEY'` und `CHNGIND = 'I'`
markiert ein Anlegen, alles andere eine Änderung).

**Filter in vier Arten:** Auf Positionsebene gehen die
CDPOS-Filter (Änderungsnummer, Tabelle, Feld, Änderungskennzeichen
und Material als echte Range) in den `SELECT`. Der Material-
Text, die Kopf-Filter (Benutzer, Datum) und die Segmentfilter
können das nicht — ihre Werte existieren in keiner Spalte des
Reads. Der Provider wendet sie deshalb *nach* Zerlegung und
Kopf-Read auf den fertigen Zeilen an, die Segmentfilter
ebenensensitiv (siehe oben); Sortierung und Paging laufen
ebenfalls auf den fertigen Zeilen. Eine Custom Entity rechnet
erst und blättert zuletzt.

## Frontend zu den Custom Entities (Dateien 13, 14 und die Apps)

- **Service Definition (13):** `ZI_MatChangeService` exponiert
  beide Custom Entities als **zwei getrennte Entity Sets** —
  `MatChangeHeader` und `MatChangePosition`, ohne Navigation
  dazwischen. Ein Service Binding (OData V4 – UI) macht daraus
  den Service. Der gemeinsame Vertrag der beiden Sets ist der
  Schlüssel `OBJECTCLAS + CHANGENR`, wie bei `CDHDR`/`CDPOS`
  selbst.
- **Die Haupt-App ist die Freestyle-App**
  (`frontend/freestyle/`): Sie bindet ausschließlich das
  Positions-Set und rendert das einlagige Protokoll — Filterleiste,
  Tab pro Tabelle mit Live-Zähler, Spaltensatz je Ebene,
  Aufklappbereich mit der Zerlegung und den Quellen, Werk-Link
  zurück in die Filterleiste. Diese Form lässt sich mit den
  Fiori-Elements-Floorplans nicht bauen: Dort ist der
  Spaltensatz pro Entity-Typ fix, und eine Multi-View-Tab-Leiste
  zeigt keine Zähler. Wer die Zielform will, braucht die
  handgeschriebene App; ihr Filtervertrag mit dem Provider
  steht oben und in `frontend/README.md`.
- **Die Fiori-Elements-Variante** (`frontend/fiori-elements/`,
  Annotationen in Datei 14, vollständiges `manifest.json`) bleibt
  die Standard-Alternative: ein List Report mit **zwei
  Tabs/Views** — Tab 1 „Change Events" auf dem Kopf-Set, Tab 2
  „Changed Fields" auf dem Positions-Set. Die gewählte
  Änderungsnummer wird aus dem Kopf-Tab als Filter in den
  Positions-Tab übergeben; diese Übergabe ist in der generierten
  App eine kleine List-Report-Erweiterung und steht als
  Konvention in `frontend/README.md`, weil sie sich im Manifest
  allein nicht ausdrücken lässt. Gepflegt wird nur **eine**
  Annotationsquelle pro Variante: entweder die
  `@UI`-Annotationen in den Entities 08/09 selbst oder die
  lokale Datei 14.
- **Der klassische CDS-Pfad** (Dateien 01–06, `@OData.publish`,
  OData V2) bleibt als deklarative Alternative dokumentiert:
  List Report mit Navigation auf eine Object Page. Seine App
  wird im BAS generiert, der App-Descriptor entsteht dabei im
  Generator und liegt dem Paket nicht bei.

Die Logik (Zerlegung, Rücklesen, Namensauflösung) ist in allen
Pfaden dieselbe, gepflegt wird sie pro Pfad an genau einem Ort
(View 03 bzw. Klasse 12).

## TABKEY-Zerlegung

`CDPOS-TABKEY` enthält den Primärschlüssel des geänderten
Datensatzes als **einen zusammenhängenden String** (inkl. Mandant).
Beim Materialstamm beginnt er immer mit `MANDT + MATNR` und wächst
mit der organisatorischen Ebene (Längen = S/4HANA):

| Zeichen | Segment | Länge | Gilt für |
|---|---|---|---|
| 1–3 | MANDT | 3 | alle Tabellen |
| 4–43 | MATNR | 40 | alle Tabellen |
| 44–45 | SPRAS | 2 | MAKT |
| 44–46 | MEINH | 3 | MARM |
| 44–47 | WERKS | 4 | MARC, MARD |
| 48–51 | LGORT | 4 | MARD |
| 44–47 | BWKEY | 4 | MBEW |
| 48–57 | BWTAR | 10 | MBEW (oft leer) |
| 44–47 | VKORG | 4 | MVKE |
| 48–49 | VTWEG | 2 | MVKE |
| 44–46 | ALAND | 3 | MLAN |

Die Zerlegung erfolgt in `ZI_MatChangePositionResolved` per `CASE`
auf `TABNAME` und `substring()` und in der Klasse 12 per
String-Offsets. Segmente, die zur Tabelle nicht gehören, bleiben
initial — genau dadurch greifen auch die Rücklese-Assoziationen
und die ebenensensitiven Filter nur für die jeweils passende
Tabelle (z. B. `_UnitRecord` nur bei `TABNAME = 'MARM'`, der
Werk-Filter nur bei MARC und MARD).

Hinweis: `CDHDR-OBJECTID` enthält bei der Objektklasse MATERIAL
die Materialnummer im ALPHA-Format (ggf. führende Nullen) —
Filterwerte müssen im gleichen Format übergeben werden. Der
Material-Text der App matcht als Teilstring und findet die
Nummer in beiden Formen.

### Alternative: DDIC-getriebene Zerlegung

Die Views und die Klasse oben verwenden eine **fest verdrahtete**
Zerlegung (substring-Offsets pro Tabelle im CDS-`CASE` bzw. in
der Klasse).

- *Fest verdrahtet (dieses Paket):* rein deklarativ in CDS bzw.
  als reine String-Logik in ABAP, schnell und direkt als
  OData-Modell nutzbar. Dafür sind die S/4HANA-Feldlängen hart
  codiert (MATNR = 40; in ECC mit MATNR = 18 verschieben sich
  alle Offsets), und neue Tabellen brauchen einen zusätzlichen
  `CASE`-Zweig von Hand.

- *DDIC-getrieben (generisch):* Eine ABAP-Klasse oder ein AMDP liest
  die Schlüsselfelder und ihre Längen zur Laufzeit aus `DD03L` bzw.
  per `DDIF_FIELDINFO_GET` und zerlegt den TABKEY generisch.
  Das funktioniert für beliebige Tabellen — auch Z-Tabellen — und
  überlebt Schlüssel-Erweiterungen. Dafür verlässt man das reine
  CDS-Modell: mehr bewegliche Teile (Klasse/AMDP in der Strecke),
  aufwendiger zu testen und nicht mehr ohne Weiteres als reines
  Annotationen-Modell abbildbar. Die Werteformatierung (Datei 12)
  nutzt DD03L bereits punktuell — für Datentyp, Dezimalstellen
  und Referenzfeld des geänderten Felds.

## Berechtigungen (nur Anzeige)

- Die App ist **rein lesend**; es gibt keine Pflegefunktionen.
- Die CDS Views des klassischen Pfads sind mit
  `@AccessControl.authorizationCheck: #CHECK` angelegt; passende
  DCL-Rollen können die Sicht z. B. auf Werk oder Materialart
  einschränken. **Konkrete DCL-Rollen sind in diesem Paket nicht
  enthalten** — das Berechtigungskonzept steht hier als
  Beschreibung, nicht als Code. Die Custom Entities sind mit
  `#NOT_REQUIRED` angelegt; ein produktiver Einsatz muss die
  Prüfung im Provider oder auf Binding-Ebene ergänzen.
- Generischer Hinweis für echte Projekte: Änderungsbelege sind
  audit-relevant. Der Zugriff sollte zusätzlich über die üblichen
  Mechanismen abgesichert werden (z. B. Prüfung auf `S_TABU_DIS`
  bzw. objektspezifische Berechtigungsobjekte) und nur den Gruppen
  gegeben werden, die Änderungen fachlich nachvollziehen müssen
  (Support, Fachbereich, Revision). Keine konkreten Rollen oder
  Werte sind in diesem Paket enthalten.

## Performance

`CDHDR` und vor allem `CDPOS` gehören zu den größten Tabellen im
System. Deshalb gilt:

- **Immer** mit `OBJECTCLAS` + `OBJECTID` (Materialnummer) filtern —
  beide Felder sind Teil des Primärschlüssels.
- Datumsbereich (`UDATE`) zusätzlich einschränken, keine
  ungefilterten Vollscans.
- Die Filter der App (Material, Benutzer, Datum) sind genau dafür
  da; ein leerer Einstieg ohne Selektion sollte in echten
  Projekten vermieden bzw. serverseitig begrenzt werden.
- Die Rücklese-Assoziationen in View 03 sind `[0..1]` und werden
  erst durch die Projektion der Consumption View wirksam; wer die
  Kontextfelder nicht braucht, projiziert sie nicht und zahlt die
  Joins nicht.
- Der Positions-Provider (Datei 11) liest Rücklesen und
  Textauflösungen bewusst **zeilenweise**, weil so der Ablauf
  sichtbar bleibt. Eine produktive Fassung sammelt die
  Segmentwerte und liest Namen und Kontexte gesammelt
  (`FOR ALL ENTRIES` / Join), statt pro Zeile einzeln zu lesen;
  bei sehr großen Ergebnismengen ist das der erste
  Optimierungsschritt. Die ebenensensitiven Filter bleiben auch
  dann Nachfilter auf den fertigen Zeilen — sie sind es per
  Definition, weil die Segmente erst nach der Zerlegung
  existieren.

## Deployment-Schritte (Kurzfassung)

1. **ADT (Eclipse):** Die beiden Custom Entities (08, 09), die
   drei Klassen (10, 11, 12) und die Service Definition (13)
   anlegen und aktivieren — die Entities zeigen per
   `@ObjectModel.query.implementedBy` auf ihre Provider.
2. **Service Binding:** In ADT ein Service Binding über der
   Service Definition (13) anlegen (Binding-Typ OData V4 – UI)
   und lokal publizieren. Das Binding selbst ist ein ADT-Artefakt
   und liegt dem Paket nicht bei.
3. **Freestyle-App:** Das Projekt `frontend/freestyle/` in BAS
   öffnen, als UI5-App deployen und im Fiori Launchpad
   zuweisen (Katalog, Gruppe, Target Mapping). Die App bindet
   den Service aus Schritt 2 und braucht keine Annotationen.
4. **Test:** Material in `MM02` ändern — am besten eine
   Mengeneinheit in der MARM (z. B. UMREZ) und ein Werk-Feld in
   der MARC — → in der App erscheinen die Änderungen in den Tabs
   MARM und MARC mit zerlegtem Schlüssel, aufgelösten Namen und
   formatierten Werten; ein Werk-Filter auf ein drittes Werk
   lässt die MARM-Zeile stehen und blendet die MARC-Zeile aus
   (ebenensensitiv).
5. **Klassischer Pfad (Alternative):** Die fünf DDL-Sources in
   der Reihenfolge 01 → 02 → 03 → 04 → 05 anlegen und
   aktivieren; durch `@OData.publish: true` auf
   `ZC_MatChangeHeader` wird der Service
   `ZC_MATCHANGEHEADER_CDS` generiert, der in
   `/IWFND/MAINT_SERVICE` zu registrieren ist. Die
   Fiori-Elements-Variante (Dateien 13, 14 und
   `frontend/fiori-elements/`) läuft über dasselbe Binding wie
   Schritt 2. Die Pfade teilen sich dieselbe Logik und können
   parallel existieren — gepflegt wird die Zerlegung nur an
   einem Ort pro Pfad (View 03 bzw. Klasse 12).

## Wie man prüft, ob es läuft

Vier Stufen, von „läuft überall" bis „läuft echt":

1. **Aktivierung in ADT:** Alle Objekte (Views, Entities,
   Klassen) lassen sich auf jedem ABAP-System ohne Daten
   aktivieren — Syntax und Referenzen sind damit geprüft,
   mehr nicht.
2. **Unit Test (Datei 16):** `decompose( )` und die
   Ebenenentscheidung der Filter sind reine Logik ohne
   Datenbankzugriff. Die Testklasse `ZCL_TABKEY_RESOLVER_TEST`
   baut die TABKEYs der Paket-Beispiele (MARM, MARC, MARD,
   MVKE, MBEW plus ein zu kurzer Schlüssel als Robustheitsfall)
   und prüft die Segmente; dazu prüft sie die Filtermatrix —
   eine MARA-Zeile überlebt einen Werk-Filter, eine MARC-Zeile
   mit fremdem Werk nicht, der VKORG-Filter beißt nur auf
   MVKE — ohne Customizing, ohne MM-Daten, auf jedem System
   grün. **Ehrlicher Umfang:** Grüne Tests beweisen die
   Zerlegung und die Filterentscheidung. Sie beweisen weder
   das Rücklesen noch die Namensauflösung — beides liest echte
   Tabellen und braucht ein System mit Daten.
3. **Datenlage prüfen:** Data Preview auf `CDHDR` mit
   `OBJECTCLAS = 'MATERIAL'` zeigt, ob das System überhaupt
   Änderungsbelege zum Materialstamm trägt. Null Zeilen heißt:
   System ohne MM-Daten (z. B. reines ABAP-Cloud-Übungssystem) —
   die Abfragen laufen dann korrekt, aber leer.
4. **Echt Ende-zu-Ende:** Erst auf einem System mit MM-Daten:
   Material in `MM02` ändern (z. B. UMREZ in der MARM) → die
   Änderung erscheint im Viewer mit zerlegtem Schlüssel und
   aufgelösten Namen (Deployment-Schritt 4).

---

© 2027 Luisa Bieri. Alle Rechte vorbehalten. Ohne vorherige schriftliche Zustimmung der Autorin darf dieser Code weder kopiert noch kommerziell genutzt oder weiterverbreitet werden.

© 2027 Luisa Bieri. All rights reserved. This code may not be copied, used commercially, or redistributed without the author's prior written permission.
