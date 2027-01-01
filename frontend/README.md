# Frontend — notes

This folder carries **two** frontends for the same Custom Entity
service (backend files 08–13). They are alternatives, not layers:
a real project runs one of them.

## 1. The main frontend: the freestyle app (`freestyle/`)

`freestyle/webapp/` is a hand-written (freestyle) UI5 application.
It renders the viewer in the form the package targets — a
**single-layer protocol** over the position entity set
`MatChangePosition`:

- one **filter bar** with the nine fields of the viewer
  (Benutzer, Änderungsart, Material / Artikel, Werk,
  Verkaufsorganisation, Lagerort, Datum von / bis, Suche) and a Start
  button,
- a hint strip explaining the **level-aware** segment filters
  (a plant filter bites only on MARC / MARD rows, a storage-location
  filter only on MARD, a sales-org filter only on MVKE — the rule
  itself is implemented in the backend, files 11/12),
- one **tab per table** (MARA, MAKT, MARM, MARC, MARD, MBEW,
  MVKE, MLAN), each tab showing its live filtered row count,
- a protocol **table whose columns follow the tab's level**
  (each level shows one combined resolved-name column — its
  names joined with " · " — and MARC/MARD carry a dedicated
  plant column behind it),
- a **row expansion** under the table: the raw TABKEY, its
  segments one by one with their resolved names and sources
  (MAKT · MAKTX, T001W · NAME1, USR21 · ADRP, …), and a
  clickable plant value that sets the Werk filter and jumps
  to the MARC tab.

Files:

- `freestyle/webapp/manifest.json` — the app descriptor
  (app id `zmatchangeviewer.freestyle`, OData V4 model on the
  service of file 13, one route to the main view).
- `freestyle/webapp/Component.js` — `sap.ui.core.UIComponent`.
- `freestyle/webapp/index.html` — standalone start page
  (UI5 bootstrap with ComponentSupport).
- `freestyle/webapp/view/Main.view.xml` — filter bar, hint
  strip, tab bar, table and detail panel.
- `freestyle/webapp/controller/Main.controller.js` — tab and
  column switching, the per-tab `$count` reads behind the tab
  counters, the expansion rendering, the plant link.
- `freestyle/webapp/i18n/` — resource bundles: `i18n.properties`
  and `i18n_en.properties` (English), `i18n_de.properties`
  (German).

Why freestyle? The target form — tabs per table with counts,
columns that change per level, a decomposition view inside the
row expansion — is behaviour the Fiori Elements floorplans do
not offer: their column set is fixed per entity type, and a
multi-view tab strip shows no counters. The backend was built
for this form (single-layer position entity with level-aware
filters, file 11); this app is its matching frontend.

Filter contract (what the controller sends, what the provider
does with it — file 11 documents the provider side):

| UI field | Filter on | Provider behaviour |
|---|---|---|
| Benutzer | `UserName` EQ | applied per row after the CDHDR read |
| Änderungsart | `ChangeIndicator` EQ | CDPOS column, goes into the SELECT |
| Material / Artikel | `MaterialNumber` EQ | a single EQ is matched as a **substring** of the material number |
| Werk | `Plant` EQ | **level-aware**: bites only on MARC / MARD rows |
| Verkaufsorganisation | `SalesOrg` EQ | **level-aware**: bites only on MVKE rows |
| Lagerort | `StorageLocation` EQ | **level-aware**: bites only on MARD rows |
| Datum von / bis | `ChangeDate` GE / LE | per row, from CDHDR (file 09) |
| Suche | `FullTextSearch` EQ | substring across Belegnr., Feld, Benutzer, Name, Objekt (filter-only element, file 09) |
| Tab | `TableName` EQ | one read per tab; the counters use the same filters with `$count` |

The Benutzer dropdown options ("CODE · Nachname, Vorname") are
collected from a capped initial read of the position set and
deduplicated in the controller. A productive version would
expose a dedicated value-help entity for the users instead;
the pattern is marked in the controller.

## 2. The standard alternative: the Fiori Elements app (`fiori-elements/`)

`fiori-elements/webapp/` is the generated-style Fiori Elements
frontend of the same service, following the layout that the SAP
Fiori application generator in Business Application Studio
(template "List Report Page", OData V4) creates:

- `fiori-elements/webapp/manifest.json` — the app descriptor:
  service and annotations under `sap.app`, device types under
  `sap.ui`, models and routing under `sap.ui5`.
- `fiori-elements/webapp/Component.js` — the component; it only
  points at the manifest (`sap/fe/core/AppComponent`).
- `fiori-elements/webapp/index.html` — the standalone start page.
- `fiori-elements/webapp/i18n/i18n.properties` — app title and
  description.
- `fiori-elements/webapp/annotations/14_annotations-custom-entity.xml`
  — the local annotations of this app (filter bar and line
  items of both entity types), referenced from the manifest as
  data source `annotation0`.
- `fiori-elements/webapp/annotations/06_annotations.xml` — the
  local annotations of the classic CDS path (backend files
  01–05, OData V2). That path has no app descriptor in this
  package: its app is created with the BAS application
  generator, which writes the manifest itself.

### The two tabs and the ChangeNumber hand-over (Fiori Elements variant only)

The List Report carries two views (tabs), configured in the
manifest in the List Report target under `settings.views.paths`:
tab 1 "Change Events" is bound to the entity set
`MatChangeHeader`, tab 2 "Changed Fields" to
`MatChangePosition`. Each tab's table is configured separately
under `controlConfiguration` from its own entity set's
`UI.LineItem`; the filter bar shown on entry comes from the
header entity's `UI.SelectionFields` (file 14).

When the user selects a change event in tab 1 and switches to
tab 2, the app passes the selected ChangeNumber as a filter
into the position tab. The two entity sets share
`OBJECTCLAS + CHANGENR` as their contract; there is no
navigation property between them, and there is deliberately no
Object Page — the tab switch replaces the drill-down.

This hand-over cannot be expressed in the manifest alone. In
the generated app it is a small List Report extension: a
selection handler that writes the selected ChangeNumber into
the filter bar of the position view when the tab changes. The
manifest therefore only configures the two tabs; the hand-over
itself is a convention of the app, recorded here. The freestyle
app does not need it — its single layer has no second tab to
hand anything over to.

## Not part of the package

`localService/mainService/metadata.xml` (referenced as the
`localUri` of the main service in both manifests) is the mock
metadata that the generator creates from the connected
service. It is generated per project and is not shipped here —
without a live service (Service Binding over file 13) neither
app can run, not even as a mock.
