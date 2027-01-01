sap.ui.define([
    "sap/ui/core/mvc/Controller",
    "sap/ui/model/json/JSONModel",
    "sap/ui/model/Filter",
    "sap/ui/model/FilterOperator",
    "sap/ui/core/Item",
    "sap/m/Column",
    "sap/m/ColumnListItem",
    "sap/m/Text",
    "sap/m/Label",
    "sap/m/VBox",
    "sap/m/HBox",
    "sap/m/Link",
    "sap/m/ObjectStatus"
], function (Controller, JSONModel, Filter, FilterOperator, Item,
    Column, ColumnListItem, Text, Label, VBox, HBox, Link, ObjectStatus) {
    "use strict";

    // All tables shown as tabs, in display order.
    var TABLES = ["MARA", "MAKT", "MARM", "MARC", "MARD", "MBEW", "MVKE", "MLAN"];

    return Controller.extend("zmatchangeviewer.freestyle.controller.Main", {

        /* =========================================================== */
        /* Lifecycle                                                   */
        /* =========================================================== */

        onInit: function () {
            // Local view state: filter defaults and the active table tab.
            var oViewModel = new JSONModel({
                plant: "1000",
                salesOrg: "1000",
                activeTable: "MARA"
            });
            this.getView().setModel(oViewModel, "view");

            this._mCounts = {};
            this._aColumnConfig = [];

            // Build the MARA columns up front so the table has a header
            // even before the first search returns.
            this._buildColumns("MARA");

            // Fill the user dropdown from the data, then run the first search.
            // The search runs even if the user read fails, so the table is
            // never blocked by the dropdown.
            var that = this;
            this._loadUserOptions().then(function () {
                that.onSearch();
            }, function () {
                that.onSearch();
            });
        },

        /* =========================================================== */
        /* User dropdown (BENUTZER)                                    */
        /* =========================================================== */

        /**
         * Reads a capped set of positions, keeps only UserName and
         * UserRealName, dedupes client-side and appends one Select item
         * per user: key = UserName, text = "UserName - UserRealName".
         * Note: this is a pragmatic reference implementation. A productive
         * version would expose a dedicated value-help entity for users
         * instead of deriving the list from position data.
         * @returns {Promise} resolves when the dropdown is filled
         */
        _loadUserOptions: function () {
            var oModel = this.getView().getModel();
            var oSelect = this.byId("userSelect");
            var oBinding = oModel.bindList("/MatChangePosition", null, null, null, {
                $select: "UserName,UserRealName",
                $top: 500
            });

            return oBinding.requestContexts(0, 500).then(function (aContexts) {
                var mSeen = {};
                aContexts.forEach(function (oContext) {
                    var oData = oContext.getObject();
                    var sUser = oData.UserName;
                    if (!sUser || mSeen[sUser]) {
                        return;
                    }
                    mSeen[sUser] = true;
                    var sRealName = oData.UserRealName || "";
                    // Skip nothing but the empty user above; a missing real
                    // name simply yields "CODE" without a suffix.
                    var sText = sRealName ? (sUser + " \u00B7 " + sRealName) : sUser;
                    oSelect.addItem(new Item({
                        key: sUser,
                        text: sText
                    }));
                });
                oBinding.destroy();
            }, function () {
                oBinding.destroy();
            });
        },

        /* =========================================================== */
        /* Filter construction                                         */
        /* =========================================================== */

        /**
         * Builds the OData V4 filter array from the current filter-bar
         * values. The provider understands plain EQ filters only; the
         * level-aware semantics for Plant and SalesOrg (they only restrict
         * the levels whose key contains them) are implemented server-side.
         * @param {boolean} bForCount true when the filters are built for a
         *        $count read (same filters, kept as a separate parameter so
         *        count and table reads can diverge later if needed)
         * @param {string} sTable table name for the mandatory TableName EQ
         * @returns {sap.ui.model.Filter[]} the filter array
         */
        _buildFilters: function (bForCount, sTable) {
            var aFilters = [];

            var sUser = this.byId("userSelect").getSelectedKey();
            if (sUser) {
                aFilters.push(new Filter("UserName", FilterOperator.EQ, sUser));
            }

            var sChangeInd = this.byId("changeIndSelect").getSelectedKey();
            if (sChangeInd) {
                aFilters.push(new Filter("ChangeIndicator", FilterOperator.EQ, sChangeInd));
            }

            // MaterialNumber EQ is a substring match by provider convention.
            var sMaterial = this.byId("materialInput").getValue().trim();
            if (sMaterial) {
                aFilters.push(new Filter("MaterialNumber", FilterOperator.EQ, sMaterial));
            }

            var sPlant = this.byId("plantInput").getValue().trim();
            if (sPlant) {
                aFilters.push(new Filter("Plant", FilterOperator.EQ, sPlant));
            }

            var sSalesOrg = this.byId("salesOrgInput").getValue().trim();
            if (sSalesOrg) {
                aFilters.push(new Filter("SalesOrg", FilterOperator.EQ, sSalesOrg));
            }

            // The DatePickers use valueFormat "yyyy-MM-dd", which matches
            // the Edm.Date format the provider expects for GE / LE.
            var sDateFrom = this.byId("dateFromPicker").getValue();
            if (sDateFrom) {
                aFilters.push(new Filter("ChangeDate", FilterOperator.GE, sDateFrom));
            }
            var sDateTo = this.byId("dateToPicker").getValue();
            if (sDateTo) {
                aFilters.push(new Filter("ChangeDate", FilterOperator.LE, sDateTo));
            }

            var sSearch = this.byId("searchInput").getValue().trim();
            if (sSearch) {
                aFilters.push(new Filter("FullTextSearch", FilterOperator.EQ, sSearch));
            }

            // Every read is scoped to exactly one table (one tab).
            aFilters.push(new Filter("TableName", FilterOperator.EQ, sTable));

            return aFilters;
        },

        /* =========================================================== */
        /* Search: per-table counts, then the active table             */
        /* =========================================================== */

        /**
         * Start button (and initial load): refresh the row count of every
         * tab, then load the rows of the active table.
         */
        onSearch: function () {
            var oModel = this.getView().getModel();
            var oTabBar = this.byId("tableTabs");
            var that = this;

            var aCountPromises = TABLES.map(function (sTable) {
                var aFilters = that._buildFilters(true, sTable);

                // $count mechanism: a headless list binding that requests
                // zero rows still asks the server for the total count
                // ($count=true is set by the OData V4 model for list
                // bindings). After requestContexts(0, 0) the binding knows
                // the total via getLength(), without transferring any rows.
                // The temporary binding is destroyed right after use.
                var oBinding = oModel.bindList("/MatChangePosition", null, null, aFilters);
                return oBinding.requestContexts(0, 0).then(function () {
                    var iCount = oBinding.getLength();
                    that._mCounts[sTable] = iCount;
                    oTabBar.getItems().forEach(function (oTab) {
                        if (oTab.getKey() === sTable) {
                            oTab.setText(sTable + " (" + iCount + ")");
                        }
                    });
                    oBinding.destroy();
                }, function () {
                    oBinding.destroy();
                });
            });

            Promise.all(aCountPromises).then(function () {
                that._loadTable();
            }, function () {
                that._loadTable();
            });
        },

        /**
         * Tab switch: remember the table, rebuild its columns, reload.
         * @param {sap.ui.base.Event} oEvent the IconTabBar select event
         */
        onTabSelect: function (oEvent) {
            var sTable = oEvent.getParameter("key");
            if (!sTable && oEvent.getParameter("item")) {
                sTable = oEvent.getParameter("item").getKey();
            }
            if (!sTable || sTable === this._getActiveTable()) {
                return;
            }
            this.getView().getModel("view").setProperty("/activeTable", sTable);
            this.byId("detailPanel").setVisible(false);
            this._buildColumns(sTable);
            this._loadTable();
        },

        _getActiveTable: function () {
            return this.getView().getModel("view").getProperty("/activeTable");
        },

        /* =========================================================== */
        /* Column and cell configuration per table                     */
        /* =========================================================== */

        /**
         * Column configuration for a table: shared leading columns, the
         * per-level columns of that table, then the shared trailing
         * columns. kind drives how the cell template is built:
         * text | user | date | twoLine | changeInd | valueOld | valueNew.
         * @param {string} sTable table name
         * @returns {object[]} column configuration entries
         */
        _getColumnConfig: function (sTable) {
            var aColumns = [
                { headerKey: "colChangeNumber", kind: "text", path: "ChangeNumber" },
                { headerKey: "colUser", kind: "user" },
                { headerKey: "colDate", kind: "date", path: "ChangeDate" },
                { headerKey: "colField", kind: "text", path: "FieldName" }
            ];

            var mMaterialName = { headerKey: "colMaterialName", kind: "text", path: "MaterialName" };

            switch (sTable) {
                case "MAKT":
                    aColumns.push(mMaterialName);
                    aColumns.push({ headerKey: "colLanguage", kind: "text", path: "LanguageKey" });
                    break;
                case "MARM":
                    aColumns.push(mMaterialName);
                    aColumns.push({
                        headerKey: "colUnit", kind: "twoLine",
                        path: "UnitOfMeasure", namePath: "UnitOfMeasureText"
                    });
                    break;
                case "MARC":
                    aColumns.push({
                        headerKey: "colPlant", kind: "twoLine",
                        path: "Plant", namePath: "PlantName"
                    });
                    aColumns.push(mMaterialName);
                    break;
                case "MARD":
                    aColumns.push({
                        headerKey: "colPlant", kind: "twoLine",
                        path: "Plant", namePath: "PlantName"
                    });
                    aColumns.push({
                        headerKey: "colStorageLocation", kind: "twoLine",
                        path: "StorageLocation", namePath: "StorageLocationName"
                    });
                    aColumns.push(mMaterialName);
                    break;
                case "MBEW":
                    aColumns.push({
                        headerKey: "colValuationArea", kind: "twoLine",
                        path: "ValuationArea", namePath: "ValuationAreaName"
                    });
                    aColumns.push({ headerKey: "colValuationType", kind: "text", path: "ValuationType" });
                    aColumns.push(mMaterialName);
                    break;
                case "MVKE":
                    aColumns.push({
                        headerKey: "colSalesOrg", kind: "twoLine",
                        path: "SalesOrg", namePath: "SalesOrgName"
                    });
                    aColumns.push({
                        headerKey: "colDistributionChannel", kind: "twoLine",
                        path: "DistributionChannel", namePath: "DistributionChannelName"
                    });
                    aColumns.push(mMaterialName);
                    break;
                case "MLAN":
                    aColumns.push({
                        headerKey: "colCountry", kind: "twoLine",
                        path: "DepartureCountry", namePath: "CountryName"
                    });
                    aColumns.push(mMaterialName);
                    break;
                case "MARA":
                default:
                    aColumns.push(mMaterialName);
                    break;
            }

            aColumns.push({ headerKey: "colChangeInd", kind: "changeInd" });
            aColumns.push({ headerKey: "colValueOld", kind: "valueOld" });
            aColumns.push({ headerKey: "colValueNew", kind: "valueNew" });

            return aColumns;
        },

        /**
         * Rebuilds the sap.m.Table columns for the given table.
         * @param {string} sTable table name
         */
        _buildColumns: function (sTable) {
            var oTable = this.byId("positionTable");
            this._aColumnConfig = this._getColumnConfig(sTable);

            oTable.removeAllColumns();
            this._aColumnConfig.forEach(function (oConfig) {
                oTable.addColumn(new Column({
                    header: new Text({ text: "{i18n>" + oConfig.headerKey + "}" })
                }));
            });
        },

        /**
         * Builds one cell control for a column configuration entry.
         * @param {object} oConfig column configuration entry
         * @returns {sap.ui.core.Control} the cell control
         */
        _buildCell: function (oConfig) {
            switch (oConfig.kind) {
                case "user":
                    // Two lines: user code (bold via Label) and real name.
                    return new VBox({
                        items: [
                            new Label({ text: "{UserName}" }),
                            new Text({ text: "{UserRealName}" })
                        ]
                    });
                case "date":
                    return new Text({
                        text: { path: "ChangeDate", formatter: ".fmtDate" }
                    });
                case "twoLine":
                    return new VBox({
                        items: [
                            new Text({ text: "{" + oConfig.path + "}" }),
                            new Text({ text: "{" + oConfig.namePath + "}" })
                        ]
                    });
                case "changeInd":
                    return new ObjectStatus({
                        state: { path: "ChangeIndicator", formatter: ".fmtChangeIndState" },
                        text: { path: "ChangeIndicator", formatter: ".fmtChangeIndText" }
                    });
                case "valueOld":
                    return new Text({
                        text: {
                            parts: [{ path: "ValueOldFormatted" }, { path: "ValueOld" }],
                            formatter: ".fmtValueOld"
                        }
                    });
                case "valueNew":
                    return new Text({
                        text: {
                            parts: [{ path: "ValueNewFormatted" }, { path: "ValueNew" }],
                            formatter: ".fmtValueNew"
                        }
                    });
                case "text":
                default:
                    return new Text({ text: "{" + oConfig.path + "}" });
            }
        },

        /**
         * Binds the table to the positions of the active table with the
         * current filters and updates the table header text.
         */
        _loadTable: function () {
            var sTable = this._getActiveTable();
            var oTable = this.byId("positionTable");
            var that = this;

            var aCells = this._aColumnConfig.map(function (oConfig) {
                return that._buildCell(oConfig);
            });

            var oTemplate = new ColumnListItem({
                type: "Active",
                cells: aCells
            });

            oTable.bindItems({
                path: "/MatChangePosition",
                filters: this._buildFilters(false, sTable),
                template: oTemplate,
                templateShareable: false
            });

            this._setTableHeader(sTable);
        },

        _setTableHeader: function (sTable) {
            var oHeaderText = this.byId("tableHeaderText");
            var iCount = this._mCounts[sTable] || 0;
            var oBundle = this._getBundle();
            if (oBundle && typeof oBundle.getText === "function") {
                oHeaderText.setText(oBundle.getText("tableHeader", [iCount, sTable]));
            } else if (oBundle && typeof oBundle.then === "function") {
                oBundle.then(function (oResolvedBundle) {
                    oHeaderText.setText(oResolvedBundle.getText("tableHeader", [iCount, sTable]));
                });
            } else {
                oHeaderText.setText("Change Documents (" + iCount + ") - " + sTable);
            }
        },

        _getBundle: function () {
            var oModel = this.getView().getModel("i18n");
            return oModel ? oModel.getResourceBundle() : null;
        },

        _getBundleText: function (sKey, sFallback) {
            var oBundle = this._getBundle();
            if (oBundle && typeof oBundle.getText === "function") {
                return oBundle.getText(sKey);
            }
            return sFallback;
        },

        /* =========================================================== */
        /* Formatters (referenced as ".fmt..." from the cell bindings) */
        /* =========================================================== */

        fmtDate: function (sDate) {
            if (!sDate) {
                return "";
            }
            // Edm.Date arrives as "yyyy-MM-dd"; display as dd.MM.yyyy.
            var aParts = String(sDate).split("-");
            if (aParts.length === 3) {
                return aParts[2] + "." + aParts[1] + "." + aParts[0];
            }
            return sDate;
        },

        fmtChangeIndState: function (sIndicator) {
            switch (sIndicator) {
                case "I":
                    return "Success";
                case "U":
                    return "Information";
                case "D":
                    return "Error";
                default:
                    return "None";
            }
        },

        fmtChangeIndText: function (sIndicator) {
            switch (sIndicator) {
                case "I":
                    return this._getBundleText("changeIndNew", "New");
                case "U":
                    return this._getBundleText("changeIndChanged", "Changed");
                case "D":
                    return this._getBundleText("changeIndDeleted", "Deleted");
                default:
                    return sIndicator || "";
            }
        },

        fmtValueOld: function (sFormatted, sRaw) {
            // Prefer the provider-formatted value; fall back to the raw one.
            return sFormatted ? sFormatted : (sRaw || "");
        },

        fmtValueNew: function (sFormatted, sRaw) {
            return sFormatted ? sFormatted : (sRaw || "");
        },

        /* =========================================================== */
        /* Row detail: TABKEY, key segment chips, context values       */
        /* =========================================================== */

        /**
         * Key segment configuration per table. Each entry maps a TABKEY
         * segment to the resolved entity field, its display name field
         * (if any) and the source table/field the name comes from.
         * @param {string} sTable table name
         * @returns {object[]} segment configuration entries
         */
        _getSegmentConfig: function (sTable) {
            var aSegments = [
                {
                    segment: "MATNR", label: "MATNR \u00B7 Material",
                    field: "MaterialNumber", nameField: "MaterialName",
                    source: "MAKT \u00B7 MAKTX"
                }
            ];

            switch (sTable) {
                case "MAKT":
                    aSegments.push({
                        segment: "SPRAS", label: "SPRAS \u00B7 Language",
                        field: "LanguageKey", nameField: null,
                        source: "Tabelle MAKT"
                    });
                    break;
                case "MARM":
                    aSegments.push({
                        segment: "MEINH", label: "MEINH \u00B7 Unit",
                        field: "UnitOfMeasure", nameField: "UnitOfMeasureText",
                        source: "T006 \u00B7 MSEHT"
                    });
                    break;
                case "MARC":
                    aSegments.push({
                        segment: "WERKS", label: "WERKS \u00B7 Werk",
                        field: "Plant", nameField: "PlantName",
                        source: "T001W \u00B7 NAME1"
                    });
                    break;
                case "MARD":
                    aSegments.push({
                        segment: "WERKS", label: "WERKS \u00B7 Werk",
                        field: "Plant", nameField: "PlantName",
                        source: "T001W \u00B7 NAME1"
                    });
                    aSegments.push({
                        segment: "LGORT", label: "LGORT \u00B7 Storage Location",
                        field: "StorageLocation", nameField: "StorageLocationName",
                        source: "T001L \u00B7 LGOBE"
                    });
                    break;
                case "MBEW":
                    aSegments.push({
                        segment: "BWKEY", label: "BWKEY \u00B7 Valuation Area",
                        field: "ValuationArea", nameField: "ValuationAreaName",
                        source: "T001W \u00B7 NAME1"
                    });
                    aSegments.push({
                        segment: "BWTAR", label: "BWTAR \u00B7 Valuation Type",
                        field: "ValuationType", nameField: null,
                        source: "Tabelle MBEW"
                    });
                    break;
                case "MVKE":
                    aSegments.push({
                        segment: "VKORG", label: "VKORG \u00B7 Sales Organization",
                        field: "SalesOrg", nameField: "SalesOrgName",
                        source: "TVKOT \u00B7 VTEXT"
                    });
                    aSegments.push({
                        segment: "VTWEG", label: "VTWEG \u00B7 Distribution Channel",
                        field: "DistributionChannel", nameField: "DistributionChannelName",
                        source: "TVTWT \u00B7 VTEXT"
                    });
                    break;
                case "MLAN":
                    aSegments.push({
                        segment: "ALAND", label: "ALAND \u00B7 Country",
                        field: "DepartureCountry", nameField: "CountryName",
                        source: "T005T \u00B7 LANDX"
                    });
                    break;
                default:
                    break;
            }

            return aSegments;
        },

        /**
         * Extra context values shown in the detail panel, per table.
         * @param {string} sTable table name
         * @returns {object[]} entries with field and i18n label key
         */
        _getContextConfig: function (sTable) {
            switch (sTable) {
                case "MARM":
                    return [
                        { field: "UnitConvNumerator", labelKey: "contextNumerator" },
                        { field: "UnitConvDenominator", labelKey: "contextDenominator" }
                    ];
                case "MARC":
                    return [
                        { field: "PlantMrpType", labelKey: "contextMrpType" },
                        { field: "PlantSafetyStock", labelKey: "contextSafetyStock" }
                    ];
                case "MARD":
                    return [
                        { field: "StorageBin", labelKey: "contextStorageBin" }
                    ];
                default:
                    return [];
            }
        },

        /**
         * Row press: fill and show the detail panel for the pressed row.
         * @param {sap.ui.base.Event} oEvent the table itemPress event
         */
        onRowPress: function (oEvent) {
            var oItem = oEvent.getParameter("listItem") || oEvent.getSource();
            var oContext = oItem.getBindingContext();
            if (!oContext) {
                return;
            }
            var oData = oContext.getObject();
            var sTable = oData.TableName || this._getActiveTable();
            var that = this;

            // Raw TABKEY, shown in a monospace font.
            var oTabkey = this.byId("detailTabkey");
            oTabkey.setText(oData.TableKey || "");
            oTabkey.addStyleClass("sapUiMonoFont");

            // Key segment chips: label, value, resolved name, source.
            var oSegmentBox = this.byId("segmentBox");
            oSegmentBox.removeAllItems();
            this._getSegmentConfig(sTable).forEach(function (oSegment) {
                var sValue = oData[oSegment.field];
                if (sValue === null || sValue === undefined || sValue === "") {
                    return;
                }
                oSegmentBox.addItem(that._buildSegmentChip(oSegment, sValue, oData));
            });

            // User chip, appended after the key segments.
            oSegmentBox.addItem(this._buildUserChip(oData));

            // Context values of this level, when present.
            var oContextBox = this.byId("contextBox");
            oContextBox.removeAllItems();
            this._getContextConfig(sTable).forEach(function (oEntry) {
                var vValue = oData[oEntry.field];
                if (vValue === null || vValue === undefined || vValue === "") {
                    return;
                }
                oContextBox.addItem(new HBox({
                    alignItems: "Center",
                    items: [
                        new Label({
                            text: "{i18n>" + oEntry.labelKey + "}",
                            design: "Bold"
                        }).addStyleClass("sapUiSmallMarginEnd"),
                        new Text({ text: String(vValue) })
                    ]
                }).addStyleClass("sapUiTinyMarginBottom"));
            });

            this.byId("detailPanel").setVisible(true);
        },

        /**
         * Builds one segment chip. The WERKS value is a link that jumps
         * to the MARC tab filtered by that plant; all other values are
         * plain text.
         */
        _buildSegmentChip: function (oSegment, sValue, oData) {
            var that = this;
            var aItems = [new Label({ text: oSegment.label, design: "Bold" })];

            if (oSegment.segment === "WERKS") {
                aItems.push(new Link({
                    text: sValue,
                    press: function () {
                        that._onPlantLinkPress(sValue);
                    }
                }));
            } else {
                aItems.push(new Text({ text: sValue }));
            }

            if (oSegment.nameField && oData[oSegment.nameField]) {
                aItems.push(new Text({ text: oData[oSegment.nameField] }));
            }
            aItems.push(new Text({ text: oSegment.source }));

            return new VBox({
                items: aItems
            }).addStyleClass("sapUiSmallMarginEnd sapUiSmallMarginBottom");
        },

        _buildUserChip: function (oData) {
            var aItems = [
                new Label({
                    text: "{i18n>userLabel}",
                    design: "Bold"
                }),
                new Text({ text: oData.UserName || "" })
            ];
            if (oData.UserRealName) {
                aItems.push(new Text({ text: oData.UserRealName }));
            }
            aItems.push(new Text({ text: "USR21 \u00B7 ADRP" }));

            return new VBox({
                items: aItems
            }).addStyleClass("sapUiSmallMarginEnd sapUiSmallMarginBottom");
        },

        /**
         * WERKS link in the detail panel: adopt the plant as the WERK
         * filter, switch to the MARC tab and re-run the search.
         * @param {string} sPlant the plant value of the pressed link
         */
        _onPlantLinkPress: function (sPlant) {
            this.byId("plantInput").setValue(sPlant);
            var oViewModel = this.getView().getModel("view");
            oViewModel.setProperty("/plant", sPlant);
            oViewModel.setProperty("/activeTable", "MARC");

            this.byId("tableTabs").setSelectedKey("MARC");
            this._buildColumns("MARC");
            this.onSearch();
        }
    });
});
