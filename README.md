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
>
> **请注意：** 本代码包是一份参考实现，仅供学习与参考使用。全部代码
> 尚未在真实的 SAP 系统上激活或测试。作者已经认真推敲了实现逻辑，
> 并认为整体设计是成立的，但无法保证代码无需修改即可编译或成功
> 运行。代码在具体系统中的实际表现取决于系统版本、现有数据、权限
> 设置和系统配置。使用者请先在自己的系统中进行验证，并根据实际
> 情况作出必要调整。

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
generierte Fiori-App anlegt. Die beiden Manifest-Dateien liegen in
`frontend/webapp/`, und die lokalen Annotationendateien liegen im
Unterordner `frontend/webapp/annotations/`. Beide Manifest-Dateien
bleiben bewusst Snippets, denn sie bilden keine vollständige App
ab. Wer die App erzeugen möchte, generiert sie im BAS und
übernimmt die Snippets und die Annotationen in das erzeugte
Projekt.

## Inhalt

| Datei | Inhalt |
|---|---|
| `backend/01_ZI_MatChangeHeader.ddls` | Interface View auf `CDHDR`, gefiltert auf `OBJECTCLAS = 'MATERIAL'` |
| `backend/02_ZI_MatChangePosition.ddls` | Interface View auf `CDPOS` (Rohdaten, TABKEY als String) |
| `backend/03_ZI_MatChangePositionResolved.ddls` | **TABKEY-Zerlegung + Rücklesen der Quellsätze + Namensauflösung (MAKT, T001W, T001L, T006, TVKOT, TVTWT, T005T)** |
| `backend/04_ZC_MatChangeHeader.ddls` | Consumption View (Root) mit Assoziation zu den Positionen, `@OData.publish` |
| `backend/05_ZC_MatChangePosition.ddls` | Consumption View für die Positionen — auf Basis der aufgelösten View (03) |
| `frontend/webapp/annotations/06_annotations.xml` | Lokale Fiori-Elements-Annotationen (SelectionFields, LineItem, HeaderInfo, Facets) |
| `frontend/webapp/07_manifest-snippet.json` | Routing- und EntitySet-Konfiguration für die Fiori-App |
| `backend/08_ZI_MatChangeHeaderCE.ddls` | **Custom Entity der Kopfebene** (nur Änderungsereignis: wer, wann, womit — bewusst ohne Materialnummer), `implementedBy` → Klasse 10 |
| `backend/09_ZI_MatChangePositionCE.ddls` | **Custom Entity der Positionsebene** (zerlegte Schlüssel, aufgelöste Namen, Alt → Neu, inkl. echtem Namen des Ändernden aus USR21 · ADRP), `implementedBy` → Klasse 11 |
| `backend/10_ZCL_MAT_CHANGE_HEADER_QP.abap` | Query Provider der Kopfebene: liest `CDHDR`, leitet die Änderungsart aus den Positionen ab |
| `backend/11_ZCL_MAT_CHANGE_POSITION_QP.abap` | Query Provider der Positionsebene: `CDPOS` lesen → TABKEY zerlegen → Quellsatz rücklesen → Namen auflösen → USERNAME vom Kopf lesen und per USR21 · ADRP zum echten Namen auflösen |
| `backend/12_ZCL_TABKEY_RESOLVER.abap` | Gemeinsame Engine der Provider: TABKEY-Zerlegung, Rücklesen und Namensauflösung als ABAP-Klasse (imperatives Gegenstück zu View 03), dazu `resolve_user_name` (USR21 · ADRP) |
| `backend/13_ZI_MatChangeService.ddls` | **Service Definition** über beide Custom Entities: zwei getrennte Entity Sets (`MatChangeHeader` / `MatChangePosition`), ein Set pro Tab |
| `frontend/webapp/annotations/14_annotations-custom-entity.xml` | Lokale Fiori-Elements-Annotationen für beide CE-Entity-Typen (Filter Bar + LineItem pro Ebene, Kopf bewusst ohne Materialnummer) |
| `frontend/webapp/15_manifest-tabs-snippet.json` | OData-V4-Manifest-Snippet: List Report mit zwei Tabs/Views auf den beiden Entity Sets (Kopf-Tab zuerst, Positions-Tab danach) |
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

## Frontend zu den Custom Entities (Dateien 13–15)

Die Dateien 08–12 sind nur die halbe App: Ohne Frontend blieben
die alten Artefakte 06/07 auf den klassischen CDS-Pfad
(`@OData.publish`, OData V2) verdrahtet — ein List Report mit
Navigation auf eine Object Page, in dem Kopf und Positionen
eine flache Master-Detail-Beziehung bilden. Der Custom-Entity-
Pfad hat sein eigenes Frontend, und es sieht anders aus:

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
- **Manifest (15):** Ein List Report (OData V4) mit **zwei
  Tabs/Views** (`views.paths`): Tab 1 „Change Events" auf dem
  Kopf-Set, Tab 2 „Changed Fields" auf dem Positions-Set —
  Kopf zuerst, Positionen danach, wie im echten Demo. Der
  Tabwechsel ersetzt den Drill-down der Object Page. Die
  gewählte Änderungsnummer wird aus dem Kopf-Tab als Filter
  in den Positions-Tab übergeben; diese Übergabe ist im
  generierten App eine kleine List-Report-Erweiterung und im
  Snippet als Konvention beschrieben (im Manifest allein nicht
  ausdrückbar).

**Warum bleiben 06/07 im Paket?** Sie sind das Frontend des
klassischen CDS-Pfads (01–05) und dort weiterhin korrekt: Wer
den Viewer deklarativ über `@OData.publish` baut, nimmt 06/07.
Wer ihn so baut, wie er real gebaut wurde — pro Ebene eine
Custom Entity —, nimmt 13–15. Zwei Pfade, zwei Frontends; die
Logik (Zerlegung, Rücklesen, Namensauflösung) ist in beiden
dieselbe, gepflegt wird sie pro Pfad an genau einem Ort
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
   (BAS / Web IDE), Routing und EntitySets aus
   `07_manifest-snippet.json` übernehmen, als BSP/UI5-App deployen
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
   übergeben) — Service Definition, Annotationen und das
   Tab-Manifest liegen als Dateien 13–15 bei. Der CDS-Pfad (01–05) und der Custom-Entity-Pfad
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

## 中文摘要

这是一个**只读**的物料主数据变更记录查看器，全部为虚构/通用内容，
不含任何真实公司信息。v2 的关键修正：`TABKEY` 不再被当成展示
字符串原样交付，而是按真实做法**拆解后再用**：

- **后端（CDS）三层**：接口层 `ZI_*` 在 `CDHDR` / `CDPOS` 上只做
  过滤（对象类 = `MATERIAL`）；中间层 `ZI_MatChangePositionResolved`
  做三件事——① 按 `TABNAME` 用 `CASE` + `substring()`（S/4HANA
  字段长度）把 TABKEY 拆成工厂、库存地点、计量单位、评估范围等
  键段；② 用拆出的键**回读源表**（MARM 以物料号+单位回读，
  MARC/MARD 同理），让旧值→新值带上记录上下文；③ 通过文本表
  关联为每个拆出的键解析**名称**（MAKT 物料描述、T001W 工厂名、
  T001L 库存地点名、T006 单位文本、TVKOT/TVTWT 销售组织/渠道名、
  T005T 国家名）——拆解只得到代码，这一步才把代码变成人能读的
  名字。消费层 `ZC_*` 在此之上用
  `@OData.publish` 发布 OData 服务。
- **Custom Entity 版（文件 08–12，与真实应用同构）**：同一套逻辑
  的命令式版本——前端是 Filter Bar + 每层一个 Tab，每个 Tab 是
  一个独立的 Custom Entity，各有自己的 Query Provider 类：
  头层 Entity 只装变更事件（谁、何时、哪个事务），**刻意不放
  物料号**，物料号是「被改记录」的属性、属于行项目层；行项目
  Provider 读 CDPOS 后调用共享引擎类 `ZCL_TABKEY_RESOLVER`
  完成拆键 → 回读 → 解析名称（与 View 03 同一套偏移和文本表）。
  用 Custom Entity 是因为这些数据并不存在于任何表里，是运行时
  算出来的。
- **MARM 贯穿例**：一条 MARM 的 UMREZ 变更，TABKEY 拆出
  `MEINH` 后回读 MARM 记录，用户看到的不只是「1 → 12」，而是
  「这个物料的 KAR 单位换算从 1 改为 12」。
- **诚实边界**：回读的是源表**当前**记录，历史真相仍在
  CDPOS 的旧/新值里；记录已删除时关联为空，属正确行为。
  README 里还对比了另一种做法：用 DD03L / DDIF_FIELDINFO_GET
  在 ABAP 类或 AMDP 里按 DDIC 动态拆键（通用但更重）与本包
  固定 substring 映射（简单但写死 S/4HANA 长度）的取舍。
- **Custom Entity 版的前端（文件 13–15）**：服务定义
  `ZI_MatChangeService` 把两个 Custom Entity 暴露为两个独立的
  Entity Set（无导航关联，共同契约是对象类+变更号）；注解文件
  14 中，Filter Bar 来自头层 Entity 的 SelectionFields，头层
  LineItem **刻意不含物料号**，行项目 LineItem 才带拆出的键段
  与解析出的名称；manifest 15 是 OData V4 的 List Report，
  两个 Tab 分别绑定头/行项目 Set（头 Tab 在前），在头 Tab 选中
  的变更号作为过滤条件传入行项目 Tab——Tab 切换代替了经典
  路径的 Object Page 下钻。经典 CDS 路径的前端（06 注解 +
  07 manifest，OData V2）作为替代路径保留在包里，两条路径
  二选一，各自只有一份注解来源。
- **前端（Fiori Elements）**：List Report 做筛选与列表，
  Object Page 的明细表展示「表 / 物料描述 / 工厂 / 库存地点 /
  单位 / 字段 / 旧值 → 新值」，全部靠注解驱动。
- **可运行性验证（文件 16）**：包里带一个 ABAP Unit 测试类
  `ZCL_TABKEY_RESOLVER_TEST`，专测拆键这一步——`decompose( )`
  是纯字符串逻辑，六个用例（MARM/MARC/MARD/MVKE/MBEW + 一个
  过短键的健壮性用例）在任何 ABAP 系统上都能跑绿，不需要
  配置、不需要 MM 数据；但它只能证明拆键正确，回读与解析
  名称仍需在有真实数据的系统上做 MM02 端到端验证。
- **注意点**：`CDPOS` 是超大表，必须用对象类+物料号+日期收窄
  查询；变更记录属审计数据，真实项目里要再加权限控制
  （本包仅给通用提示）。
