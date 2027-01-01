# Frontend — notes

The app in this folder is the Fiori Elements frontend of the Custom
Entity path (backend files 08–13). It follows the layout that the
SAP Fiori application generator in Business Application Studio
(template "List Report Page", OData V4) creates:

- `webapp/manifest.json` — the complete app descriptor: service and
  annotations under `sap.app`, device types under `sap.ui`, models
  and routing under `sap.ui5`.
- `webapp/Component.js` — the component; it only points at the
  manifest (`sap/fe/core/AppComponent`).
- `webapp/index.html` — the standalone start page (UI5 bootstrap
  with ComponentSupport).
- `webapp/i18n/i18n.properties` — app title and description.
- `webapp/annotations/14_annotations-custom-entity.xml` — the local
  annotations of this app (filter bar and line items of both entity
  types), referenced from the manifest as data source `annotation0`.
- `webapp/annotations/06_annotations.xml` — the local annotations of
  the classic CDS path (backend files 01–05, OData V2). That path
  has no app descriptor in this package: its app is created with the
  BAS application generator, which writes the manifest itself.

## The two tabs and the ChangeNumber hand-over

The List Report carries two views (tabs), configured in the manifest
in the List Report target under `settings.views.paths`: tab 1
"Change Events" is bound to the entity set `MatChangeHeader`, tab 2
"Changed Fields" to `MatChangePosition`. Each tab's table is
configured separately under `controlConfiguration` from its own
entity set's `UI.LineItem`; the filter bar shown on entry comes from
the header entity's `UI.SelectionFields` (file 14).

When the user selects a change event in tab 1 and switches to
tab 2, the app passes the selected ChangeNumber as a filter into the
position tab. The two entity sets share `OBJECTCLAS + CHANGENR` as
their contract; there is no navigation property between them, and
there is deliberately no Object Page — the tab switch replaces the
drill-down.

This hand-over cannot be expressed in the manifest alone. In the
generated app it is a small List Report extension: a selection
handler that writes the selected ChangeNumber into the filter bar
of the position view when the tab changes. The manifest therefore
only configures the two tabs; the hand-over itself is a convention
of the app, recorded here.

## Not part of the package

`localService/mainService/metadata.xml` (referenced as the
`localUri` of the main service in the manifest) is the mock metadata
that the generator creates from the connected service. It is
generated per project and is not shipped here.
