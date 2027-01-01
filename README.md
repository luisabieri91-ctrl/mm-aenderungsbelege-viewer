# Änderungsbelege zum Materialstamm — Fiori Viewer (Code-Paket)

Ein reines Anzeige-Projekt (read-only): Die Änderungsbelege des
Materialstamms (Objektklasse `MATERIAL`) werden aus `CDHDR` / `CDPOS`
über CDS Views als OData-Service bereitgestellt und mit einer
Fiori-Elements-App (List Report + Object Page) dargestellt.

Alle Objekte sind generisch gehalten (neutrale Z-Namensräume,
keine unternehmensspezifischen Daten, nur fiktive Demo-Werte).

## Inhalt

| Datei | Inhalt |
|---|---|
| `01_ZI_MatChangeHeader.ddls` | Interface View auf `CDHDR`, gefiltert auf `OBJECTCLAS = 'MATERIAL'` |
| `02_ZI_MatChangePosition.ddls` | Interface View auf `CDPOS` inkl. TABKEY-Dokumentation |
| `03_ZC_MatChangeHeader.ddls` | Consumption View (Root) mit Assoziation zu den Positionen, `@OData.publish` |
| `04_ZC_MatChangePosition.ddls` | Consumption View für die Positionen (ein Datensatz = ein geändertes Feld) |
| `05_annotations.xml` | Lokale Fiori-Elements-Annotationen (SelectionFields, LineItem, HeaderInfo, Facets) |
| `06_manifest-snippet.json` | Routing- und EntitySet-Konfiguration für die Fiori-App |

## Architektur

```
                 S/4HANA
  ┌──────────────────────────────────────────────────────────┐
  │  CDHDR (Kopf)                CDPOS (Positionen)          │
  │  OBJECTCLAS / OBJECTID       TABNAME / TABKEY / FNAME    │
  │  CHANGENR / USERNAME         CHNGIND / VALUE_OLD / _NEW  │
  └───────────────┬──────────────────────┬───────────────────┘
                  │  Interface Views (VDM #BASIC)
                  ▼                      ▼
        ZI_MatChangeHeader      ZI_MatChangePosition
                  │                      │
                  └──────────┬───────────┘
                             │  Consumption Views (VDM #CONSUMPTION)
                             ▼
               ZC_MatChangeHeader ──[0..*]──► ZC_MatChangePosition
                             │
                             │  @OData.publish: true  (OData V2)
                             │  Service: ZC_MATCHANGEHEADER_CDS
                             ▼
               ┌──────────────────────────────┐
               │  Fiori Elements              │
               │  List Report  ──► Object Page│
               │  (Filter: Material, User,    │
               │   Datum, Tabelle, Feld)      │
               └──────────────────────────────┘
```

Kopf und Positionen sind über `OBJECTCLAS + OBJECTID + CHANGENR`
verbunden (1:n): Ein Speichervorgang im Materialstamm erzeugt genau
einen CDHDR-Satz und pro geändertem Feld einen CDPOS-Satz — auch wenn
die Änderungen mehrere Tabellen betreffen (z. B. MARC und MBEW in
einem Vorgang teilen sich dieselbe CHANGENR).

## Umgang mit dem TABKEY

`CDPOS-TABKEY` enthält den Primärschlüssel des geänderten Datensatzes
als **einen zusammenhängenden String** (inkl. Mandant). Beim
Materialstamm beginnt er immer mit `MANDT + MATNR` und wächst mit der
organisatorischen Ebene:

| Tabelle | TABKEY-Aufbau |
|---|---|
| MARA | MANDT + MATNR |
| MAKT | MANDT + MATNR + SPRAS |
| MARC | MANDT + MATNR + WERKS |
| MARD | MANDT + MATNR + WERKS + LGORT |
| MBEW | MANDT + MATNR + BWKEY + BWTAR (BWTAR oft leer) |
| MVKE | MANDT + MATNR + VKORG + VTWEG |
| MLAN | MANDT + MATNR + ALAND |
| MARM | MANDT + MATNR + MEINH |

Die Views liefern den TABKEY bewusst als Ganzes aus. Ein Aufsplitten
in Segmente (Werk, Lagerort, Bewertungskreis …) ist optional und
gehört in die Consumption-Schicht, weil der Aufbau von `TABNAME`
abhängt. Hinweis: `CDHDR-OBJECTID` enthält bei der Objektklasse
MATERIAL die Materialnummer im ALPHA-Format (ggf. führende Nullen) —
Filterwerte müssen im gleichen Format übergeben werden.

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

## Deployment-Schritte (Kurzfassung)

1. **ADT (Eclipse):** Die vier DDL-Sources in der Reihenfolge
   01 → 02 → 03 → 04 anlegen und aktivieren.
2. **OData-Service:** Durch `@OData.publish: true` auf
   `ZC_MatChangeHeader` wird der Service `ZC_MATCHANGEHEADER_CDS`
   generiert; in `/IWFND/MAINT_SERVICE` registrieren und aktivieren.
   (Alternative: RAP Service Binding auf denselben Views.)
3. **Annotationen:** CDS-Annotationen aus den Views verwenden oder
   `05_annotations.xml` als lokale Annotation im Frontend-Projekt
   einbinden — nur **eine** Quelle pflegen.
4. **Fiori-App:** App mit dem List-Report-Floorplan generieren
   (BAS / Web IDE), Routing und EntitySets aus
   `06_manifest-snippet.json` übernehmen, als BSP/UI5-App deployen
   und im Fiori Launchpad (Katalog, Gruppe, Target Mapping) zuweisen.
5. **Test:** Material in `MM02` ändern → im List Report nach
   Materialnummer filtern → Object Page zeigt Kopf + alle geänderten
   Felder mit Alt → Neu.

---

## 中文摘要

这是一个**只读**的物料主数据变更记录查看器，复刻了「一个想法 → 完整代码」
的通用做法，全部为虚构/通用内容，不含任何真实公司信息：

- **后端（CDS）**：`CDHDR`（表头：谁、何时、哪个事务码）与 `CDPOS`
  （明细：哪张表、哪个字段、旧值→新值）之上建两层视图——接口层
  `ZI_*` 只做过滤（对象类 = `MATERIAL`），消费层 `ZC_*` 通过
  `CHANGENR` 把表头和明细以 1:n 关联起来，并用 `@OData.publish`
  直接发布成 OData 服务。
- **TABKEY**：`CDPOS` 把被改记录的主键拼成一个字符串返回
  （如 MARC = 客户端+物料号+工厂）。视图原样交付，是否拆段由
  消费层按表名决定——拆法已在代码注释和上表中列全。
- **前端（Fiori Elements）**：List Report 做筛选与列表
  （物料、用户、日期、事务码），Object Page 上半部分是变更头信息，
  下半部分表格逐行展示「表 / TABKEY / 字段 / 旧值 → 新值」，
  全部靠注解驱动，不写一行前端控制器代码。
- **注意点**：`CDPOS` 是超大表，必须用对象类+物料号+日期收窄查询；
  变更记录属审计数据，真实项目里要再加权限控制（本包仅给通用提示）。
