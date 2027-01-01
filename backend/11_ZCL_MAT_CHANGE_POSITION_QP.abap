" ---------------------------------------------------------------------
"  ZCL_MAT_CHANGE_POSITION_QP  (reference implementation)
"
"  Query Provider of the position Custom Entity
"  ZI_MatChangePositionCE (file 09). This is where a raw CDPOS
"  row becomes a readable position, in the same three steps as
"  the declarative twin ZI_MatChangePositionResolved (file 03) -
"  here imperatively, because a Custom Entity has no SQL view
"  behind it:
"
"    (a) DECOMPOSE  TABKEY per TABNAME into its key segments
"                   (ZCL_TABKEY_RESOLVER, file 12 - the S/4HANA
"                   field lengths live there, not here).
"    (b) RE-READ    the source record with the decomposed key
"                   (MARM fully worked; MARC / MARD same pattern;
"                   MARA / MBEW contribute the reference unit /
"                   currency for the formatting step).
"    (c) RESOLVE    the descriptive name of every segment
"                   (MAKT, T001W, T001L, T006A, TVKOT, TVTWT,
"                   T005T).
"    (d) WHO / WHEN the header's USERNAME, change date and
"                   time (CDHDR, step 2b), the user resolved
"                   to the person's real name (USR21 · ADRP).
"    (e) FORMAT     the display values (resolver,
"                   format_change_value): quantities and
"                   amounts gain unit / currency and the
"                   locale number format; the raw pair
"                   VALUE_OLD / VALUE_NEW stays untouched.
"
"  FILTER HANDLING - the viewer is a single-layer protocol
"  over this entity, and its filter bar has four kinds of
"  fields; each kind lands at a different step here:
"
"    1. CDPOS filters go into the SELECT - they shrink the
"       read set: change number, table, field, the row's own
"       change indicator (CHNGIND), and the material as a
"       range when the range is a real range (BT or several
"       entries).
"    2. MATERIAL AS TEXT: a single EQ or CP entry on
"       MATERIALNUMBER is the viewer's MATERIAL / ARTIKEL
"       field, and the viewer matches it as a SUBSTRING of
"       the material number (demo behaviour). It is therefore
"       applied after the read, on the finished rows - not
"       in the SELECT. (Power users who need the exact range
"       semantics send BT; see README.)
"    3. Header-sourced filters can only be applied once the
"       header is read (step 2b): USERNAME and the change
"       date range (on the row's ChangeDate).
"    4. SEGMENT FILTERS ARE LEVEL-AWARE - the signature
"       behaviour of the viewer. Plant, storage location,
"       sales organisation and unit do not exist as columns
"       anywhere; they are computed in step (a). A segment
"       filter eliminates a row ONLY when the row's table
"       level carries that segment: a plant filter bites on
"       MARC / MARD rows and leaves MARA, MAKT, MARM, MBEW,
"       MVKE and MLAN rows untouched, however the filter is
"       set; a sales-organisation filter bites only on MVKE.
"       The decision itself is configuration and lives in
"       the resolver (level_filter_applies /
"       passes_level_filters, file 12), unit-tested in
"       file 16. Without this rule the flat position table
"       would hide every row whose level has no plant the
"       moment a plant is entered - the viewer would lie.
"
"  SEARCH: the filter-only element FullTextSearch (file 09)
"  carries the viewer's SUCHE text as a single EQ value. It
"  is matched here as a substring across change number,
"  table, field, material number, the raw TABKEY, user name
"  and resolved real name - the same fields the viewer
"  searches.
"
"  Sorting and paging run on the finished rows - a Custom
"  Entity computes first and pages last. (For very large
"  result sets a production version would buffer the re-reads
"  and the text lookups of file 12 instead of reading per row,
"  and would push an entry condition - material or change
"  number - before the CDPOS read; the per-row form is kept
"  here because it shows the flow.)
"
"  HONEST LIMIT OF THE RE-READ: step (b) returns TODAY's
"  source record. The historical truth stays in VALUE_OLD /
"  VALUE_NEW; steps (b), (c) and (e) add context, names and
"  display form, never history.
" ---------------------------------------------------------------------
CLASS zcl_mat_change_position_qp DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_rap_query_provider.

ENDCLASS.


CLASS zcl_mat_change_position_qp IMPLEMENTATION.

  METHOD if_rap_query_provider~select.

    DATA lt_result TYPE STANDARD TABLE OF zi_matchangepositionce.

    TRY.
        " ---------------------------------------------------------
        " 1) Take over the request and sort its filter ranges
        "    into the four kinds of the header comment.
        " ---------------------------------------------------------
        DATA(lo_filter) = io_request->get_filter( ).
        DATA(lt_ranges) = lo_filter->get_as_ranges( ).

        " Kind 1: CDPOS filters (into the SELECT)
        DATA lr_changenr TYPE RANGE OF cdpos-changenr.
        DATA lr_tabname  TYPE RANGE OF cdpos-tabname.
        DATA lr_fname    TYPE RANGE OF cdpos-fname.
        DATA lr_chngind  TYPE RANGE OF cdpos-chngind.
        DATA lr_objectid TYPE RANGE OF cdpos-objectid.

        " Kind 2: material as text (substring, after the read)
        DATA lv_material_text TYPE string.

        " Kind 3: header-sourced filters (after step 2b)
        DATA lr_username   TYPE RANGE OF cdhdr-username.
        DATA lr_changedate TYPE RANGE OF cdhdr-udate.

        " Kind 4: segment filters (level-aware, after step (a))
        DATA lr_plant    TYPE RANGE OF werks_d.
        DATA lr_lgort    TYPE RANGE OF lgort_d.
        DATA lr_salesorg TYPE RANGE OF vkorg.
        DATA lr_meinh    TYPE RANGE OF meins.

        " Search text (filter-only element FullTextSearch)
        DATA lv_search TYPE string.

        LOOP AT lt_ranges INTO DATA(ls_range).
          CASE ls_range-name.
            WHEN 'MATERIALNUMBER'.
              " One EQ / CP entry = the viewer's material
              " text field: substring semantics, applied
              " after the read (kind 2). Anything else is a
              " real range and goes into the SELECT (kind 1).
              IF lines( ls_range-range ) = 1.
                DATA(ls_mat_entry) = ls_range-range[ 1 ].
                IF ls_mat_entry-option = 'EQ'
                   OR ls_mat_entry-option = 'CP'.
                  lv_material_text = ls_mat_entry-low.
                  " A CP pattern carries its asterisks with
                  " it; the substring itself is what matches.
                  REPLACE ALL OCCURRENCES OF '*' IN lv_material_text
                    WITH ''.
                ELSE.
                  lr_objectid = CORRESPONDING #( ls_range-range ).
                ENDIF.
              ELSE.
                lr_objectid = CORRESPONDING #( ls_range-range ).
              ENDIF.
            WHEN 'CHANGENUMBER'.
              lr_changenr = CORRESPONDING #( ls_range-range ).
            WHEN 'TABLENAME'.
              lr_tabname = CORRESPONDING #( ls_range-range ).
            WHEN 'FIELDNAME'.
              lr_fname = CORRESPONDING #( ls_range-range ).
            WHEN 'CHANGEINDICATOR'.
              lr_chngind = CORRESPONDING #( ls_range-range ).
            WHEN 'USERNAME'.
              lr_username = CORRESPONDING #( ls_range-range ).
            WHEN 'CHANGEDATE'.
              lr_changedate = CORRESPONDING #( ls_range-range ).
            WHEN 'PLANT'.
              lr_plant = CORRESPONDING #( ls_range-range ).
            WHEN 'STORAGELOCATION'.
              lr_lgort = CORRESPONDING #( ls_range-range ).
            WHEN 'SALESORG'.
              lr_salesorg = CORRESPONDING #( ls_range-range ).
            WHEN 'UNITOFMEASURE'.
              lr_meinh = CORRESPONDING #( ls_range-range ).
            WHEN 'FULLTEXTSEARCH'.
              IF lines( ls_range-range ) = 1.
                lv_search = ls_range-range[ 1 ]-low.
              ENDIF.
          ENDCASE.
        ENDLOOP.

        DATA(lo_paging) = io_request->get_paging( ).
        DATA(lv_offset) = lo_paging->get_offset( ).
        DATA(lv_page_size) = lo_paging->get_page_size( ).

        " ---------------------------------------------------------
        " 2) Read the raw positions. OBJECTCLAS is fixed to
        "    MATERIAL; OBJECTID carries the material number.
        "    CDPOS is one of the largest tables in the system -
        "    never call this provider without at least material
        "    or change number in a productive setting (see
        "    README, performance section).
        " ---------------------------------------------------------
        SELECT objectclas, objectid, changenr,
               tabname, tabkey, fname,
               chngind, value_old, value_new
          FROM cdpos
          WHERE objectclas = 'MATERIAL'
            AND objectid IN @lr_objectid
            AND changenr IN @lr_changenr
            AND tabname  IN @lr_tabname
            AND fname    IN @lr_fname
            AND chngind  IN @lr_chngind
          INTO TABLE @DATA(lt_cdpos).

        " ---------------------------------------------------------
        " 2b) Who made the changes, and when: read the header's
        "     USERNAME, UDATE and UTIME once per change number
        "     (CDHDR), then resolve each distinct user to the
        "     person's real name via USR21 · ADRP (file 12).
        "     Both lookups are buffered - step 3 only reads
        "     from these two tables.
        " ---------------------------------------------------------
        TYPES:
          BEGIN OF ty_user,
            changenr   TYPE cdhdr-changenr,
            username   TYPE cdhdr-username,
            change_date TYPE cdhdr-udate,
            change_time TYPE cdhdr-utime,
          END OF ty_user,
          BEGIN OF ty_real_name,
            username  TYPE cdhdr-username,
            real_name TYPE c LENGTH 80,
          END OF ty_real_name.

        DATA lt_users TYPE STANDARD TABLE OF ty_user WITH EMPTY KEY.
        IF lt_cdpos IS NOT INITIAL.
          SELECT changenr, username, udate, utime
            FROM cdhdr
            FOR ALL ENTRIES IN @lt_cdpos
            WHERE objectclas = 'MATERIAL'
              AND objectid   = @lt_cdpos-objectid
              AND changenr   = @lt_cdpos-changenr
            INTO TABLE @lt_users.
        ENDIF.

        DATA lt_real_names TYPE HASHED TABLE OF ty_real_name
             WITH UNIQUE KEY username.
        LOOP AT lt_users INTO DATA(ls_user_seed).
          IF NOT line_exists( lt_real_names[ username = ls_user_seed-username ] ).
            INSERT VALUE #(
              username  = ls_user_seed-username
              real_name = zcl_tabkey_resolver=>resolve_user_name(
                            ls_user_seed-username ) )
              INTO TABLE lt_real_names.
          ENDIF.
        ENDLOOP.

        " ---------------------------------------------------------
        " 3) Per row: decompose -> re-read -> resolve names ->
        "    who / when -> format, then apply the filters that
        "    only exist on the finished row (kinds 2, 3 and 4
        "    plus the search).
        " ---------------------------------------------------------
        LOOP AT lt_cdpos INTO DATA(ls_cdpos).

          " (a) Decompose TABKEY by the row's own table layout
          DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                           iv_tabname = ls_cdpos-tabname
                           iv_tabkey  = CONV string( ls_cdpos-tabkey ) ).

          " (b) Re-read the source record (today's state)
          DATA(ls_context) = zcl_tabkey_resolver=>reread_source_record(
                               iv_tabname = ls_cdpos-tabname
                               is_key     = ls_key ).

          " (c) Resolve the name of every decomposed segment
          DATA(ls_names) = zcl_tabkey_resolver=>resolve_names(
                             is_key = ls_key ).

          " (d) Who / when: header values + real name (step 2b)
          DATA(ls_user_row) = VALUE #( lt_users[
                                  changenr = ls_cdpos-changenr ] OPTIONAL ).
          DATA(ls_name_row) = VALUE #( lt_real_names[
                                  username = ls_user_row-username ] OPTIONAL ).

          DATA(ls_position) = VALUE zi_matchangepositionce(
            objectclass            = ls_cdpos-objectclas
            changenumber           = ls_cdpos-changenr
            tablename              = ls_cdpos-tabname
            tablekey               = ls_cdpos-tabkey
            fieldname              = ls_cdpos-fname
            materialnumber         = ls_cdpos-objectid
            materialname           = ls_names-material_name
            languagekey            = ls_key-language_key
            unitofmeasure          = ls_key-unit_of_measure
            plant                  = ls_key-plant
            storagelocation        = ls_key-storage_location
            valuationarea          = ls_key-valuation_area
            valuationtype          = ls_key-valuation_type
            salesorg               = ls_key-sales_org
            distributionchannel    = ls_key-distribution_channel
            departurecountry       = ls_key-departure_country
            plantname              = ls_names-plant_name
            storagelocationname    = ls_names-storage_location_name
            unitofmeasuretext      = ls_names-unit_of_measure_text
            valuationareaname      = ls_names-valuation_area_name
            salesorgname           = ls_names-sales_org_name
            distributionchannelname = ls_names-distribution_channel_name
            countryname            = ls_names-country_name
            username               = ls_user_row-username
            userrealname           = ls_name_row-real_name
            changedate             = ls_user_row-change_date
            changetime             = ls_user_row-change_time
            unitconvnumerator      = ls_context-unit_conv_numerator
            unitconvdenominator    = ls_context-unit_conv_denominator
            plantmrptype           = ls_context-plant_mrp_type
            plantsafetystock       = ls_context-plant_safety_stock
            storagebin             = ls_context-storage_bin
            changeindicator        = ls_cdpos-chngind
            valueold               = ls_cdpos-value_old
            valuenew               = ls_cdpos-value_new ).

          " (e) Display values: quantities and amounts gain
          "     their unit / currency (resolver, file 12);
          "     everything else stays the raw string.
          ls_position-valueoldformatted =
            zcl_tabkey_resolver=>format_change_value(
              iv_tabname   = ls_cdpos-tabname
              iv_fieldname = ls_cdpos-fname
              iv_raw_value = ls_cdpos-value_old
              is_key       = ls_key
              is_context   = ls_context ).
          ls_position-valuenewformatted =
            zcl_tabkey_resolver=>format_change_value(
              iv_tabname   = ls_cdpos-tabname
              iv_fieldname = ls_cdpos-fname
              iv_raw_value = ls_cdpos-value_new
              is_key       = ls_key
              is_context   = ls_context ).

          " --- Filters on the finished row ---

          " Kind 4: the level-aware segment filters. The
          " decision which level a filter may bite on is the
          " resolver's (file 12) - not a CASE here.
          IF NOT zcl_tabkey_resolver=>passes_level_filters(
                   iv_tabname          = ls_cdpos-tabname
                   is_key              = ls_key
                   ir_plant            = lr_plant
                   ir_sales_org        = lr_salesorg
                   ir_storage_location = lr_lgort
                   ir_unit_of_measure  = lr_meinh ).
            CONTINUE.
          ENDIF.

          " Kind 3: header-sourced filters (user, date range).
          " An empty range filters nothing (IN is true).
          IF ls_position-username   NOT IN lr_username
             OR ls_position-changedate NOT IN lr_changedate.
            CONTINUE.
          ENDIF.

          " Kind 2: material as text - substring of the
          " material number, case-insensitive (CS). OBJECTID
          " carries the ALPHA form (leading zeros); a text
          " like '1001' matches inside it either way.
          IF lv_material_text IS NOT INITIAL
             AND NOT ( ls_position-materialnumber CS lv_material_text ).
            CONTINUE.
          ENDIF.

          " Search: substring across the fields the viewer
          " searches (CS is case-insensitive).
          IF lv_search IS NOT INITIAL
             AND NOT (    ls_position-changenumber   CS lv_search
                       OR ls_position-tablename     CS lv_search
                       OR ls_position-fieldname     CS lv_search
                       OR ls_position-materialnumber CS lv_search
                       OR ls_position-tablekey      CS lv_search
                       OR ls_position-username      CS lv_search
                       OR ls_position-userrealname  CS lv_search ).
            CONTINUE.
          ENDIF.

          APPEND ls_position TO lt_result.
        ENDLOOP.

        " ---------------------------------------------------------
        " 4) Sorting on the finished rows (the app sorts by the
        "    entity's elements; a dynamic component sort keeps
        "    this provider free of per-field CASE code).
        " ---------------------------------------------------------
        DATA(lt_sorting) = io_request->get_sorting( ).
        LOOP AT lt_sorting INTO DATA(ls_sorting).
          DATA(lv_element) = to_upper( ls_sorting-element_name ).
          IF ls_sorting-descending = abap_true.
            SORT lt_result BY (lv_element) DESCENDING.
          ELSE.
            SORT lt_result BY (lv_element) ASCENDING.
          ENDIF.
        ENDLOOP.
        IF lt_sorting IS INITIAL.
          SORT lt_result BY changenumber tablename fieldname.
        ENDIF.

        " ---------------------------------------------------------
        " 5) Answer: total count if requested, then the page
        "    window the app asked for.
        " ---------------------------------------------------------
        IF io_request->is_total_numb_of_rec_requested( ).
          io_response->set_total_number_of_records( lines( lt_result ) ).
        ENDIF.

        IF io_request->is_data_requested( ).
          IF lv_page_size = if_rap_query_paging=>page_size_unlimited.
            io_response->set_data( lt_result ).
          ELSE.
            DATA lt_page TYPE STANDARD TABLE OF zi_matchangepositionce.
            LOOP AT lt_result INTO ls_position
                 FROM lv_offset + 1
                 TO   lv_offset + lv_page_size.
              APPEND ls_position TO lt_page.
            ENDLOOP.
            io_response->set_data( lt_page ).
          ENDIF.
        ENDIF.

      CATCH cx_rap_query_filter_no_range INTO DATA(lx_filter).
        RAISE EXCEPTION TYPE cx_rap_query_provider_failed
          EXPORTING
            previous = lx_filter.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
