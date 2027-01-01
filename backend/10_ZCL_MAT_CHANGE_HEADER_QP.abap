" ---------------------------------------------------------------------
"  ZCL_MAT_CHANGE_HEADER_QP  (reference implementation)
"
"  Query Provider of the header Custom Entity
"  ZI_MatChangeHeaderCE (file 08). It answers ONE question:
"  "Which change events exist - who changed, when, how?"
"
"  It reads CDHDR for object class MATERIAL, honours the filter,
"  sorting and paging the Fiori app sends through the framework,
"  and derives the one field CDHDR does not store: ChangeType
"  (a position with FNAME = 'KEY' and CHNGIND = 'I' marks the
"  creation of a record; every other event is a change).
"
"  Deliberately NOT here: anything about the changed records.
"  No material number, no table/field names, no old/new values -
"  that is the position level (files 09/11). The level split is
"  the architecture, not an omission.
" ---------------------------------------------------------------------
CLASS zcl_mat_change_header_qp DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_rap_query_provider.

ENDCLASS.


CLASS zcl_mat_change_header_qp IMPLEMENTATION.

  METHOD if_rap_query_provider~select.

    DATA lt_result TYPE STANDARD TABLE OF zi_matchangeheaderce.

    TRY.
        " ---------------------------------------------------------
        " 1) Take over the request: filter ranges, paging, and
        "    whether the total number of records is wanted
        "    (Fiori needs it for the list counter / scrollbar).
        " ---------------------------------------------------------
        DATA(lo_filter) = io_request->get_filter( ).
        DATA(lt_ranges) = lo_filter->get_as_ranges( ).

        DATA lr_changenr TYPE RANGE OF cdhdr-changenr.
        DATA lr_username TYPE RANGE OF cdhdr-username.
        DATA lr_udate    TYPE RANGE OF cdhdr-udate.
        DATA lr_tcode    TYPE RANGE OF cdhdr-tcode.

        LOOP AT lt_ranges INTO DATA(ls_range).
          CASE ls_range-name.
            WHEN 'CHANGENUMBER'.
              lr_changenr = CORRESPONDING #( ls_range-range ).
            WHEN 'USERNAME'.
              lr_username = CORRESPONDING #( ls_range-range ).
            WHEN 'CHANGEDATE'.
              lr_udate = CORRESPONDING #( ls_range-range ).
            WHEN 'TRANSACTIONCODE'.
              lr_tcode = CORRESPONDING #( ls_range-range ).
          ENDCASE.
        ENDLOOP.

        DATA(lo_paging) = io_request->get_paging( ).
        DATA(lv_offset) = lo_paging->get_offset( ).
        DATA(lv_page_size) = lo_paging->get_page_size( ).

        " ---------------------------------------------------------
        " 2) Read the headers. OBJECTCLAS is fixed to MATERIAL -
        "    this provider serves exactly one object class.
        "    (CDHDR is huge: in a real project the date range
        "    should be mandatory, see the README performance
        "    section. The paging below already limits the
        "    returned window when the app asks for one.)
        " ---------------------------------------------------------
        SELECT objectclas, objectid, changenr,
               username, udate, utime, tcode
          FROM cdhdr
          WHERE objectclas = 'MATERIAL'
            AND changenr IN @lr_changenr
            AND username IN @lr_username
            AND udate    IN @lr_udate
            AND tcode    IN @lr_tcode
          ORDER BY udate DESCENDING, utime DESCENDING
          INTO TABLE @DATA(lt_cdhdr).

        " ---------------------------------------------------------
        " 3) Derive ChangeType: one extra read on CDPOS finds the
        "    change numbers that created a record (KEY insert).
        " ---------------------------------------------------------
        IF lt_cdhdr IS NOT INITIAL.
          SELECT changenr
            FROM cdpos
            FOR ALL ENTRIES IN @lt_cdhdr
            WHERE objectclas = 'MATERIAL'
              AND objectid   = @lt_cdhdr-objectid
              AND changenr   = @lt_cdhdr-changenr
              AND fname      = 'KEY'
              AND chngind    = 'I'
            INTO TABLE @DATA(lt_creations).
        ENDIF.

        LOOP AT lt_cdhdr INTO DATA(ls_cdhdr).
          DATA(ls_header) = CORRESPONDING zi_matchangeheaderce(
                              ls_cdhdr ).
          IF line_exists( lt_creations[ table_line = ls_cdhdr-changenr ] ).
            ls_header-changetype = 'I'.   " created
          ELSE.
            ls_header-changetype = 'U'.   " changed
          ENDIF.
          APPEND ls_header TO lt_result.
        ENDLOOP.

        " ---------------------------------------------------------
        " 4) Answer: total count if requested, then the page
        "    window the app asked for.
        " ---------------------------------------------------------
        IF io_request->is_total_numb_of_rec_requested( ).
          io_response->set_total_number_of_records( lines( lt_result ) ).
        ENDIF.

        IF io_request->is_data_requested( ).
          IF lv_page_size = if_rap_query_paging=>page_size_unlimited.
            io_response->set_data( lt_result ).
          ELSE.
            DATA lt_page TYPE STANDARD TABLE OF zi_matchangeheaderce.
            LOOP AT lt_result INTO ls_header
                 FROM lv_offset + 1
                 TO   lv_offset + lv_page_size.
              APPEND ls_header TO lt_page.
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
