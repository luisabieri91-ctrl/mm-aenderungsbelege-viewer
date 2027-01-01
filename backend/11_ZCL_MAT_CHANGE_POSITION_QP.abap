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
"                   (MARM fully worked; MARC / MARD same pattern).
"    (c) RESOLVE    the descriptive name of every segment
"                   (MAKT, T001W, T001L, T006, TVKOT, TVTWT,
"                   T005T).
"
"  WHO: the USERNAME is not on the position - it sits on the
"  header (CDHDR). Step 2b below reads it once per change
"  number and resolves each distinct user to the person's
"  real name (USR21 · ADRP, file 12), buffered in a hashed
"  table - the per-row loop only looks both values up.
"
"  FILTER HANDLING - two kinds of filters exist at this level:
"    - CDPOS filters (material, change number, table, field) go
"      into the SELECT, they shrink the read set.
"    - Segment filters (plant, storage location, unit, ...)
"      cannot go into the SELECT: the segments do not exist as
"      columns anywhere, they are computed in step (a). They are
"      applied AFTER decomposition, on the finished rows.
"  Sorting and paging likewise run on the finished rows - a
"  Custom Entity computes first and pages last. (For very large
"  result sets a production version would buffer the re-reads
"  and the text lookups of file 12 instead of reading per row;
"  the per-row form is kept here because it shows the flow.)
"
"  HONEST LIMIT OF THE RE-READ: step (b) returns TODAY's source
"  record. The historical truth stays in VALUE_OLD / VALUE_NEW;
"  steps (b) and (c) add context and names, never history.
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
        " 1) Take over the request: filter ranges (CDPOS filters
        "    and segment filters are separated below), sorting,
        "    paging, total-count flag.
        " ---------------------------------------------------------
        DATA(lo_filter) = io_request->get_filter( ).
        DATA(lt_ranges) = lo_filter->get_as_ranges( ).

        " Filters that exist as CDPOS columns
        DATA lr_objectid TYPE RANGE OF cdpos-objectid.
        DATA lr_changenr TYPE RANGE OF cdpos-changenr.
        DATA lr_tabname  TYPE RANGE OF cdpos-tabname.
        DATA lr_fname    TYPE RANGE OF cdpos-fname.

        " Filters on computed segments (applied after step (a))
        DATA lr_plant TYPE RANGE OF werks_d.
        DATA lr_lgort TYPE RANGE OF lgort_d.
        DATA lr_meinh TYPE RANGE OF meins.

        LOOP AT lt_ranges INTO DATA(ls_range).
          CASE ls_range-name.
            WHEN 'MATERIALNUMBER'.
              lr_objectid = CORRESPONDING #( ls_range-range ).
            WHEN 'CHANGENUMBER'.
              lr_changenr = CORRESPONDING #( ls_range-range ).
            WHEN 'TABLENAME'.
              lr_tabname = CORRESPONDING #( ls_range-range ).
            WHEN 'FIELDNAME'.
              lr_fname = CORRESPONDING #( ls_range-range ).
            WHEN 'PLANT'.
              lr_plant = CORRESPONDING #( ls_range-range ).
            WHEN 'STORAGELOCATION'.
              lr_lgort = CORRESPONDING #( ls_range-range ).
            WHEN 'UNITOFMEASURE'.
              lr_meinh = CORRESPONDING #( ls_range-range ).
          ENDCASE.
        ENDLOOP.

        DATA(lo_paging) = io_request->get_paging( ).
        DATA(lv_offset) = lo_paging->get_offset( ).
        DATA(lv_page_size) = lo_paging->get_page_size( ).

        " ---------------------------------------------------------
        " 2) Read the raw positions. OBJECTCLAS is fixed to
        "    MATERIAL; OBJECTID carries the material number, so
        "    the material filter of the app lands here directly.
        "    CDPOS is one of the largest tables in the system -
        "    never call this provider without at least material
        "    or change number (see README, performance section).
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
          INTO TABLE @DATA(lt_cdpos).

        " ---------------------------------------------------------
        " 2b) Who made the changes: read the header's USERNAME
        "     once per change number (CDHDR), then resolve each
        "     distinct user to the person's real name via
        "     USR21 · ADRP (file 12). Both lookups are buffered -
        "     step 3 only reads from these two tables.
        " ---------------------------------------------------------
        TYPES:
          BEGIN OF ty_user,
            changenr TYPE cdhdr-changenr,
            username TYPE cdhdr-username,
          END OF ty_user,
          BEGIN OF ty_real_name,
            username  TYPE cdhdr-username,
            real_name TYPE c LENGTH 80,
          END OF ty_real_name.

        DATA lt_users TYPE STANDARD TABLE OF ty_user WITH EMPTY KEY.
        IF lt_cdpos IS NOT INITIAL.
          SELECT changenr, username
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
        " 3) Per row: decompose -> re-read -> resolve names,
        "    then apply the segment filters that only exist on
        "    the finished row.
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

          " (d) Who: header user + resolved real name (step 2b)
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
            unitconvnumerator      = ls_context-unit_conv_numerator
            unitconvdenominator    = ls_context-unit_conv_denominator
            changeindicator        = ls_cdpos-chngind
            valueold               = ls_cdpos-value_old
            valuenew               = ls_cdpos-value_new ).

          " Segment filters: only now do Plant & Co. exist
          IF ls_position-plant           IN lr_plant
             AND ls_position-storagelocation IN lr_lgort
             AND ls_position-unitofmeasure   IN lr_meinh.
            APPEND ls_position TO lt_result.
          ENDIF.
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
