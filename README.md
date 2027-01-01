# Änderungsbelege zum Materialstamm — Fiori Viewer (Code-Paket)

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

Ein reines Anzeige-Projekt (read-only): Die Änderungsbelege des
Materialstamms (Objektklasse `MATERIAL`) werden aus `CDHDR` / `CDPOS`
über CDS Views als OData-Service bereitgestellt und mit einer
Fiori-Elements-App (List Report + Object Page) dargestellt.

Alle Objekte sind generisch gehalten (neutrale Z-Namensräume,
keine unternehmensspezifischen Daten, nur fiktive Demo-Werte).

## Projektstruktur

Das Paket gliedert sich in einen Backend-Teil und einen
Frontend-Teil. Der Ordner `backend/` enthält sämtliche ABAP- und
CDS-Artefakte. Dazu gehören die Interface und Consumption Views,
die Custom Entities mit ihren Query-Provider-Klassen, die Service
Definition und die ABAP-Unit-Testklasse. Der Ordner `frontend/`
folgt dem Aufbau, den SAP Business Application Studio für eine
generierte Fiori-App anlegt. Der vollständige App-Descriptor
liegt als `manifest.json` in `frontend/webapp/`; daneben liegen
dort die `Component.js`, die `index.html` und der Ordner `i18n`,
und die lokalen Annotationendateien liegen im Unterordner
`frontend/webapp/annotations/`. Das Manifest beschreibt die App
des Custom-Entity-Pfads (OData V4 zu den Dateien 08 bis 13). Wer
stattdessen den klassischen CDS-Pfad (Dateien 01 bis 05) als App
bauen möchte, generiert die App im BAS und bindet die
Annotationen der Datei 06 ein; der App-Descriptor dieses Pfads
entsteht dabei im Generator. Eine kurze Notiz zum Aufbau des
Frontends und zur Tab-Übergabe steht in `frontend/README.md`.

## Inhalt

| Datei | Inhalt |
|---|---|
| `backend/01_ZI_MatChangeHeader.ddls` | Interface View auf `CDHDR`, gefiltert auf `OBJECTCLAS = 'MATERIAL'` |
| `backend/02_ZI_MatChangePosition.ddls` | Interface View auf `CDPOS` (Rohdaten, TABKEY als String) |
| `backend/03_ZI_MatChangePositionResolved.ddls` | **TABKEY-Zerlegung + Rücklesen der Quellsätze + Namensauflösung (MAKT, T001W, T001L, T006, TVKOT, TVTWT, T005T)** |
| `backend/04_ZC_MatChangeHeader.ddls` | Consumption View (Root) mit Assoziation zu den Positionen, `@OData.publish` |
| `backend/05_ZC_MatChangePosition.ddls` | Consumption View für die Positionen — auf Basis der aufgelösten View (03) |
| `frontend/webapp/annotations/06_annotations.xml` | Lokale Fiori-Elements-Annotationen (SelectionFields, LineItem, HeaderInfo, Facets) |
| `frontend/webapp/manifest.json` | **Vollständiger App-Descriptor** der Fiori-App (OData V4): Service und Annotationen in `sap.app`, Modelle und Routing mit dem Zwei-Tab-List-Report in `sap.ui5` |
| `frontend/webapp/Component.js` | App-Komponente der Fiori-App (`sap/fe/core/AppComponent`, verweist auf das Manifest) |
| `frontend/webapp/index.html` | Startseite der App (UI5-Bootstrap mit ComponentSupport) |
| `frontend/webapp/i18n/i18n.properties` | Resource Bundle der App (Titel und Beschreibung) |
| `backend/08_ZI_MatChangeHeaderCE.ddls` | **Custom Entity der Kopfebene** (nur Änderungsereignis: wer, wann, womit — bewusst ohne Materialnummer), `implementedBy` → Klasse 10 |
| `backend/09_ZI_MatChangePositionCE.ddls` | **Custom Entity der Positionsebene** (zerlegte Schlüssel, aufgelöste Namen, Alt → Neu, inkl. echtem Namen des Ändernden aus USR21 · ADRP), `implementedBy` → Klasse 11 |
| `backend/10_ZCL_MAT_CHANGE_HEADER_QP.abap` | Query Provider der Kopfebene: liest `CDHDR`, leitet die Änderungsart aus den Positionen ab |
| `backend/11_ZCL_MAT_CHANGE_POSITION_QP.abap` | Query Provider der Positionsebene: `CDPOS` lesen → TABKEY zerlegen → Quellsatz rücklesen → Namen auflösen → USERNAME vom Kopf lesen und per USR21 · ADRP zum echten Namen auflösen |
| `backend/12_ZCL_TABKEY_RESOLVER.abap` | Gemeinsame Engine der Provider: TABKEY-Zerlegung, Rücklesen und Namensauflösung als ABAP-Klasse (imperatives Gegenstück zu View 03), dazu `resolve_user_name` (USR21 · ADRP) |
| `backend/13_ZI_MatChangeService.ddls` | **Service Definition** über beide Custom Entities: zwei getrennte Entity Sets (`MatChangeHeader` / `MatChangePosition`), ein Set pro Tab |
| `frontend/webapp/annotations/14_annotations-custom-entity.xml` | Lokale Fiori-Elements-Annotationen für beide CE-Entity-Typen (Filter Bar + LineItem pro Ebene, Kopf bewusst ohne Materialnummer) |
| `frontend/README.md` | Kurze Notiz zum Frontend: Aufbau des Ordners und die Tab-Übergabe der Änderungsnummer, die sich im Manifest allein nicht ausdrücken lässt |
| `backend/16_ZCL_TABKEY_RESOLVER_TEST.abap` | **ABAP-Unit-Testklasse** zur TABKEY-Zerlegung (Klasse 12): sechs Fälle (MARM, MARC, MARD, MVKE, MBEW + zu kurzer Schlüssel), läuft ohne Customizing und ohne MM-Daten |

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
        │                                │
        │  Interface Views (VDM #BASIC)    │
        ▼                                ▼
  ZI_MatChangeHeader           ZI_MatChangePosition
                                         │
                                         │  Composite View (Datei 03)
                                         ▼
                        ZI_MatChangePositionResolved
                        ┌─────────────────────────────────────────┐
                        │ 1. TABKEY ZERLEGEN                      │
                        │    CASE auf TABNAME, substring() mit    │
                        │    den Schlüssel-Längen der Zieltabelle │
                        │    → Plant, StorageLocation, Unit, ...  │
                        │ 2. QUELLSATZ RÜCKLESEN                  │
                        │    Assoziationen auf MARM / MARC / MARD │
                        │    mit dem zerlegten Schlüssel          │
                        │ 3. NAMEN AUFLÖSEN                       │
                        │    Texttabellen zu jedem zerlegten      │
                        │    Schlüssel: MAKT → MaterialName,      │
                        │    T001W → PlantName, T001L →           │
                        │    StorageLocationName, T006 →          │
                        │    UnitOfMeasureText, TVKOT/TVTWT →     │
                        │    SalesOrg-/DistributionChannelName,   │
                        │    T005T → CountryName                  │
                        └──────────────────┬──────────────────────┘
                                           │
  ZC_MatChangeHeader ──[0..*]──► ZC_MatChangePosition   (Consumption)
                                           │
                        @OData.publish: true  (OData V2)
                        Service: ZC_MATCHANGEHEADER_CDS
                                           │
                        ┌──────────────────▼───────────────────┐
                        │  Fiori Elements                      │
                        │  List Report  ──► Object Page        │
                        │  (Filter: Material, User, Datum,     │
                        │   Tabelle, Feld, Werk)               │
                        └──────────────────────────────────────┘
```

Kopf und Positionen sind über `OBJECTCLAS + OBJECTID + CHANGENR`
verbunden (1:n): Ein Speichervorgang im Materialstamm erzeugt genau
einen CDHDR-Satz und pro geändertem Feld einen CDPOS-Satz — auch
wenn die Änderungen mehrere Tabellen betreffen (z. B. MARC und MBEW
in einem Vorgang teilen sich dieselbe CHANGENR).

### Durchgängiges Beispiel: MARM

Eine CDPOS-Zeile mit `TABNAME = 'MARM'`, `FNAME = 'UMREZ'`,
`VALUE_OLD = 1`, `VALUE_NEW = 12` und einem TABKEY der Form
`100` + Materialnummer (40 Stellen) + `KAR`:

1. **Zerlegung:** Aus den Stellen 44–46 des TABKEY wird
   `MEINH = 'KAR'` gelesen (siehe Offset-Tabelle unten).
2. **Rücklesen:** Die Assoziation `_UnitRecord` liest den Satz der
   MARM über `MATNR + MEINH` zurück. Damit steht der Mengeneinheiten-
   Satz (u. a. UMREZ/UMREN im Zusammenhang) hinter der Änderung.
3. **Anzeige:** Der Benutzer sieht nicht nur „UMREZ 1 → 12",
   sondern die Änderung **an der Einheit KAR dieses Materials**,
   inklusive Materialkurztext aus der MAKT.

Ehrliche Grenze des Rücklesens: Die Quelltabellen enthalten den
**heutigen** Satz, nicht den Satz zum Änderungszeitpunkt. Die
historische Wahrheit bleibt `VALUE_OLD` / `VALUE_NEW`; das
Rücklesen liefert Kontext (Nachbarfelder, Texte). Wurde der Satz
nach der Änderung gelöscht (oder ist die Änderung selbst eine
Löschung, `CHNGIND = 'D'`), findet die Assoziation nichts — das
ist korrektes Verhalten, kein Fehler.

### Von der Zerlegung zum Namen

Die Zerlegung allein liefert Codes: `WERKS = '1000'` sagt einem
Benutzer wenig — der Werksname schon. Deshalb gehört zu jedem
zerlegten Schlüssel genau **ein** beschreibendes Feld aus der
zugehörigen Text- oder Stammtabelle: nicht mehr (kein Voll-Join
der Quelltabelle), aber auch nicht weniger. Alle diese
Assoziationen sind `[0..1]` und greifen nur bei den Zeilen,
deren TABKEY das jeweilige Segment enthält; bei allen anderen
Tabellen bleiben sie leer.

| Zerlegter Schlüssel aus | Name aus | Feld im View |
|---|---|---|
| MATNR (alle Tabellen) | MAKT.MAKTX (Session-Sprache) | `MaterialName` |
| MARC.WERKS | T001W.NAME1 | `PlantName` |
| MARD.LGORT | T001L.LGOBE | `StorageLocationName` |
| MARM.MEINH | T006.MSEHT | `UnitOfMeasureText` |
| MBEW.BWKEY | T001W.NAME1 | `ValuationAreaName` |
| MVKE.VKORG | TVKOT.VTEXT (Session-Sprache) | `SalesOrgName` |
| MVKE.VTWEG | TVTWT.VTEXT (Session-Sprache) | `DistributionChannelName` |
| MLAN.ALAND | T005T.LANDX (Session-Sprache) | `CountryName` |
| USERNAME (CDHDR, Kopfebene — kein TABKEY-Segment) | USR21 · ADRP.NAME_LAST / NAME_FIRST | `UserRealName` (Position-CE 09; aufgelöst im Provider, Dateien 11/12) |

## Custom Entities pro Ebene (Dateien 08–12)

Die Views 01–05 sind der deklarative Weg. Die Dateien 08–12
bilden **dieselbe App in der Form nach, in der sie real gebaut
wurde**: Fiori Elements mit Filter Bar und einem Tab pro Ebene —
und hinter jedem Tab steht eine eigene **Custom Entity** mit
eigener **Query-Provider-Klasse**:

| Ebene (Tab) | Custom Entity | Query Provider | Beantwortet |
|---|---|---|---|
| Kopf | `ZI_MatChangeHeaderCE` (08) | `ZCL_MAT_CHANGE_HEADER_QP` (10) | „Welche Änderungsereignisse gibt es — wer, wann, womit?" |
| Position | `ZI_MatChangePositionCE` (09) | `ZCL_MAT_CHANGE_POSITION_QP` (11) | „Was genau hat sich an welchem Satz geändert?" |

Die Tabs sind **keine** flache Liste mit ausgeblendeten Spalten:
Jede Ebene ist ein eigenes Entity Set. Die App wechselt den Tab
= das Entity Set und übergibt die gewählte Änderungsnummer als
Filter an die Positionsebene.

**Warum Custom Entities?** Weil die Daten dieses Viewers als
Tabelle gar nicht existieren. Eine lesbare Position entsteht
erst zur Laufzeit: `CDPOS` lesen, TABKEY zerlegen, Quellsatz
rücklesen, Texte auflösen. Genau dafür sind Custom Entities in
RAP da: Die Entity deklariert nur die Felder, die Klasse
(`@ObjectModel.query.implementedBy`) bekommt Filter, Sortierung
und Paging vom Framework und liefert die fertigen Zeilen. Die
eigentliche Arbeit — Zerlegung, Rücklesen, Namensauflösung —
liegt in der gemeinsamen Engine `ZCL_TABKEY_RESOLVER` (12),
dem imperativen Gegenstück zur View 03: gleiche Offsets,
gleiche Texttabellen, gleiche ehrliche Grenze (Rücklesen =
heutiger Satz, Historie bleibt `VALUE_OLD` / `VALUE_NEW`).
*Eine Engine, Konfiguration pro Objekt:* Der `CASE` auf
`TABNAME` im Resolver ist die Konfiguration — eine neue Tabelle
bedeutet ein neuer Zweig dort, Entities und Provider bleiben
unangetastet.

**Ebenendisziplin:** Die Kopf-Entity hat bewusst **keine
Materialnummer** und keine Positionsfelder. Ein Kopfsatz
beschreibt ein Änderungs*ereignis* (ein Speichervorgang), kein
geändertes Objekt; er ist über `OBJECTCLAS + CHANGENR` vollständig
adressiert. Die Materialnummer ist eine Eigenschaft der
geänderten *Sätze* — sie gehört auf die Positionsebene, wo sie
aus `OBJECTID` / TABKEY zerlegt wird und erst dort mit Werk,
Lagerort und den aufgelösten Namen zusammenkommt. Wer die
Materialnummer in den Kopf zieht, vermischt Ereignis und Satz —
und genau diese Vermischung ist es, die flache Änderungslisten
unlesbar macht. Auch die Änderungsart steht nicht in `CDHDR`:
Der Kopf-Provider leitet sie aus den Positionen ab (eine
Position mit `FNAME = 'KEY'` und `CHNGIND = 'I'` markiert ein
Anlegen, alles andere eine Änderung).

**Filter in zwei Arten:** Auf Positionsebene gehen die
CDPOS-Filter (Material, Änderungsnummer, Tabelle, Feld) in den
`SELECT`. Die Segmentfilter (Werk, Lagerort, Einheit) können
das nicht — die Segmente existieren in keiner Spalte, sie werden
erst in der Zerlegung berechnet. Der Provider wendet sie deshalb
*nach* der Zerlegung auf den fertigen Zeilen an; Sortierung und
Paging laufen ebenfalls auf den fertigen Zeilen. Eine Custom
Entity rechnet erst und blättert zuletzt.

## Frontend zu den Custom Entities (Dateien 13, 14 und das Manifest)

Die Dateien 08–12 sind nur die halbe App: Ohne Frontend bliebe
als Frontend-Artefakt nur die Annotationendatei 06 des
klassischen CDS-Pfads (`@OData.publish`, OData V2) — ein List
Report mit Navigation auf eine Object Page, in dem Kopf und
Positionen eine flache Master-Detail-Beziehung bilden. Der
Custom-Entity-Pfad hat sein eigenes Frontend, und es sieht
anders aus:

- **Service Definition (13):** `ZI_MatChangeService` exponiert
  beide Custom Entities als **zwei getrennte Entity Sets** —
  `MatChangeHeader` und `MatChangePosition`, ohne Navigation
  dazwischen. Ein Service Binding (OData V4 – UI) macht daraus
  den Service. Der gemeinsame Vertrag der beiden Sets ist der
  Schlüssel `OBJECTCLAS + CHANGENR`, wie bei `CDHDR`/`CDPOS`
  selbst.
- **Annotationen (14):** Eine lokale Annotationendatei für
  beide Entity-Typen. Die **Filter Bar** kommt aus den
  `UI.SelectionFields` der Kopf-Entity (Änderungsnummer,
  Benutzer, Datum, Transaktion) — sie ist der Einstieg der
  ganzen App. Das `UI.LineItem` der Kopf-Entity enthält
  **bewusst keine Materialnummer** und keine Positionsfelder
  (Ebenendisziplin, siehe oben); das LineItem der Positions-
  Entity führt die zerlegten Segmente und die aufgelösten
  Namen. Gepflegt wird nur **eine** Quelle: entweder die
  `@UI`-Annotationen in den Entities 08/09 selbst oder diese
  lokale Datei.
- **Manifest (`frontend/webapp/manifest.json`):** Ein
  vollständiger App-Descriptor, wie ihn der BAS-Generator für
  den List-Report-Floorplan (OData V4) erzeugt: ein List Report
  mit **zwei Tabs/Views** (`views.paths`): Tab 1 „Change
  Events" auf dem Kopf-Set, Tab 2 „Changed Fields" auf dem
  Positions-Set — Kopf zuerst, Positionen danach, wie im
  echten Demo. Der Tabwechsel ersetzt den Drill-down der
  Object Page. Die gewählte Änderungsnummer wird aus dem
  Kopf-Tab als Filter in den Positions-Tab übergeben; diese
  Übergabe ist in der generierten App eine kleine
  List-Report-Erweiterung und steht als Konvention in der
  Notiz `frontend/README.md`, weil sie sich im Manifest allein
  nicht ausdrücken lässt.

**Warum bleibt 06 im Paket?** Die Annotationen sind das
Frontend-Artefakt des klassischen CDS-Pfads (01–05) und dort
weiterhin korrekt: Wer den Viewer deklarativ über
`@OData.publish` baut, generiert die App im BAS mit dem
List-Report-Floorplan und bindet die Datei 06 als lokale
Annotationen ein; der App-Descriptor dieses Pfads entsteht
dabei im Generator und liegt dem Paket nicht bei. Wer ihn so
baut, wie er real gebaut wurde — pro Ebene eine Custom
Entity —, nimmt 13, 14 und das vollständige `manifest.json`.
Zwei Pfade, zwei Frontends; die Logik (Zerlegung, Rücklesen,
Namensauflösung) ist in beiden dieselbe, gepflegt wird sie
pro Pfad an genau einem Ort (View 03 bzw. Klasse 12).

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
auf `TABNAME` und `substring()`. Segmente, die zur Tabelle nicht
gehören, bleiben initial — genau dadurch greifen auch die
Rücklese-Assoziationen nur für die jeweils passende Tabelle
(z. B. `_UnitRecord` nur bei `TABNAME = 'MARM'`).

Hinweis: `CDHDR-OBJECTID` enthält bei der Objektklasse MATERIAL
die Materialnummer im ALPHA-Format (ggf. führende Nullen) —
Filterwerte müssen im gleichen Format übergeben werden.

### Alternative: DDIC-getriebene Zerlegung

Die Views oben verwenden eine **fest verdrahtete** Zerlegung
(substring-Offsets pro Tabelle im CDS-`CASE`).

- *Fest verdrahtet (dieses Paket):* rein deklarativ in CDS, ohne
  ABAP-Code, schnell und direkt als OData/Fiori-Modell nutzbar.
  Dafür sind die S/4HANA-Feldlängen hart codiert (MATNR = 40; in
  ECC mit MATNR = 18 verschieben sich alle Offsets), und neue
  Tabellen brauchen einen zusätzlichen `CASE`-Zweig von Hand.

- *DDIC-getrieben (generisch):* Eine ABAP-Klasse oder ein AMDP liest
  die Schlüsselfelder und ihre Längen zur Laufzeit aus `DD03L` bzw.
  per `DDIF_FIELDINFO_GET` und zerlegt den TABKEY generisch.
  Das funktioniert für beliebige Tabellen — auch Z-Tabellen — und
  überlebt Schlüssel-Erweiterungen. Dafür verlässt man das reine
  CDS-Modell: mehr bewegliche Teile (Klasse/AMDP in der Strecke),
  aufwendiger zu testen und nicht mehr ohne Weiteres als reines
  Annotationen-Modell in Fiori Elements abbildbar.

## Berechtigungen (nur Anzeige)

- Die App ist **rein lesend**; es gibt keine Pflegefunktionen.
- Die CDS Views sind mit `@AccessControl.authorizationCheck: #CHECK`
  angelegt; passende DCL-Rollen können die Sicht z. B. auf Werk oder
  Materialart einschränken.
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
- Die List-Report-Filter (Material, Benutzer, Datum) sind genau
  dafür als SelectionFields gesetzt; ein leerer Einstieg ohne
  Selektion sollte in echten Projekten vermieden bzw. serverseitig
  begrenzt werden.
- Die Rücklese-Assoziationen in View 03 sind `[0..1]` und werden
  erst durch die Projektion der Consumption View wirksam; wer die
  Kontextfelder nicht braucht, projiziert sie nicht und zahlt die
  Joins nicht.

## Deployment-Schritte (Kurzfassung)

1. **ADT (Eclipse):** Die fünf DDL-Sources in der Reihenfolge
   01 → 02 → 03 → 04 → 05 anlegen und aktivieren.
2. **OData-Service:** Durch `@OData.publish: true` auf
   `ZC_MatChangeHeader` wird der Service `ZC_MATCHANGEHEADER_CDS`
   generiert; in `/IWFND/MAINT_SERVICE` registrieren und aktivieren.
   (Alternative: RAP Service Binding auf denselben Views.)
3. **Annotationen:** CDS-Annotationen aus den Views verwenden oder
   `06_annotations.xml` als lokale Annotation im Frontend-Projekt
   einbinden — nur **eine** Quelle pflegen.
4. **Fiori-App:** App mit dem List-Report-Floorplan generieren
   (BAS / Web IDE) und `06_annotations.xml` als lokale
   Annotationen einbinden — der Generator erzeugt den
   App-Descriptor dieses Pfads —, als BSP/UI5-App deployen
   und im Fiori Launchpad (Katalog, Gruppe, Target Mapping)
   zuweisen.
5. **Test:** Material in `MM02` ändern — am besten eine
   Mengeneinheit in der MARM (z. B. UMREZ) — → im List Report nach
   Materialnummer filtern → Object Page zeigt Kopf + Positionen mit
   zerlegtem Schlüssel (Einheit, Werk, Lagerort), Materialkurztext
   und Alt → Neu.
6. **Custom-Entity-Pfad (Dateien 08–12, Alternative zu Schritt 2):**
   Die beiden Custom Entities (08, 09) und die drei Klassen
   (10, 11, 12) in ADT anlegen und aktivieren — die Entities zeigen
   per `@ObjectModel.query.implementedBy` auf ihre Provider.
   Danach eine RAP Service Definition über beide Entities legen
   und per Service Binding als OData-Service bereitstellen; die
   Fiori-App bekommt pro Ebene/Tab ein eigenes Entity Set
   (Kopf und Position getrennt, Änderungsnummer als Filter
   übergeben) — Service Definition und Annotationen liegen als
   Dateien 13 und 14 bei, der App-Descriptor als vollständiges
   `manifest.json` in `frontend/webapp/`. Der CDS-Pfad (01–05) und der Custom-Entity-Pfad
   teilen sich dieselbe Logik und können parallel existieren —
   gepflegt wird die Zerlegung nur an einem Ort pro Pfad
   (View 03 bzw. Klasse 12).

## Wie man prüft, ob es läuft

Vier Stufen, von „läuft überall" bis „läuft echt":

1. **Aktivierung in ADT:** Alle Objekte (Views, Entities,
   Klassen) lassen sich auf jedem ABAP-System ohne Daten
   aktivieren — Syntax und Referenzen sind damit geprüft,
   mehr nicht.
2. **Unit Test der Zerlegung (Datei 16):** `decompose( )` ist
   reine String-Logik. Die Testklasse
   `ZCL_TABKEY_RESOLVER_TEST` baut die TABKEYs der Paket-
   Beispiele (MARM, MARC, MARD, MVKE, MBEW plus ein zu kurzer
   Schlüssel als Robustheitsfall) und prüft die Segmente —
   ohne Customizing, ohne MM-Daten, auf jedem System grün.
   **Ehrlicher Umfang:** Grüne Tests beweisen die Zerlegung.
   Sie beweisen weder das Rücklesen noch die Namensauflösung —
   beides liest echte Tabellen und braucht ein System mit Daten.
3. **Datenlage prüfen:** Data Preview auf `CDHDR` mit
   `OBJECTCLAS = 'MATERIAL'` zeigt, ob das System überhaupt
   Änderungsbelege zum Materialstamm trägt. Null Zeilen heißt:
   System ohne MM-Daten (z. B. reines ABAP-Cloud-Übungssystem) —
   die Abfragen laufen dann korrekt, aber leer.
4. **Echt Ende-zu-Ende:** Erst auf einem System mit MM-Daten:
   Material in `MM02` ändern (z. B. UMREZ in der MARM) → die
   Änderung erscheint im Viewer mit zerlegtem Schlüssel und
   aufgelösten Namen (Deployment-Schritt 5).

---

© 2027 Luisa Bieri. Alle Rechte vorbehalten. Ohne vorherige schriftliche Zustimmung der Autorin darf dieser Code weder kopiert noch kommerziell genutzt oder weiterverbreitet werden.

© 2027 Luisa Bieri. All rights reserved. This code may not be copied, used commercially, or redistributed without the author's prior written permission.
