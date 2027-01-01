" ---------------------------------------------------------------------
"  ZCL_TABKEY_RESOLVER  (reference implementation)
"
"  The shared engine behind the position Query Provider (file 11):
"  it turns one raw CDPOS row into a readable position in three
"  steps - the imperative twin of the declarative logic in
"  ZI_MatChangePositionResolved (file 03):
"
"    1. DECOMPOSE  TABKEY into its key segments, using the key
"                  layout of the table named in TABNAME.
"    2. RE-READ    the source record with the decomposed key
"                  (MARM is the fully worked path; MARC / MARD
"                  follow the same pattern).
"    3. RESOLVE    the descriptive name for every decomposed
"                  segment via its text table (MAKT, T001W,
"                  T001L, T006A, TVKOT, TVTWT, T005T).
"
"  SIBLING LOOKUP (not a step of the position flow): the
"  USERNAME of the change event sits on the header (CDHDR),
"  not in any TABKEY. resolve_user_name( ) turns it into the
"  real name of the person behind it, in two hops - USR21
"  (user -> person number) and ADRP (person number -> name).
"  The position Query Provider (file 11) calls it once per
"  distinct user and buffers the result.
"
"  TWO FURTHER HELPERS the provider and the viewer rely on:
"    - level_filter_applies( ) / passes_level_filters( ) carry
"      the LEVEL-AWARE filter decision of the viewer: a segment
"      filter (plant, sales org, ...) only eliminates rows
"      whose table level actually carries that segment. The
"      decision is pure configuration (which table carries
"      which segment), so it lives here, next to the CASE that
"      decomposes the same segments - and it is unit-tested
"      (file 16).
"    - format_change_value( ) turns a raw CDPOS value into the
"      display form of the viewer ("1,250 KG" instead of the
"      internal string). It formats quantity, currency and
"      decimal fields of the material tables whose reference
"      unit / currency is reachable from the row itself (the
"      row's own segments or the re-read context); every other
"      value passes through raw, exactly as CDPOS stores it.
"
"  ONE ENGINE, PER-OBJECT CONFIGURATION: the CASE on TABNAME in
"  decompose( ) is the configuration. Supporting another object
"  class or another table means adding CASE branches and text
"  tables here - the providers (files 10/11) and the entities
"  (files 08/09) do not change.
"
"  HONEST LIMIT OF THE RE-READ: the source tables hold TODAY's
"  record, not the record as it was at change time. The
"  historical truth stays in CDPOS-VALUE_OLD / VALUE_NEW; the
"  re-read and the names add context. A record deleted after
"  the change resolves to empty context - correct, not an error.
" ---------------------------------------------------------------------
CLASS zcl_tabkey_resolver DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    " Decomposed TABKEY: one field per possible key segment.
    " A segment is filled only for the tables whose key contains
    " it and stays initial otherwise - that is also what scopes
    " the re-reads and name resolutions below.
    TYPES:
      BEGIN OF ty_key,
        client              TYPE sy-mandt,
        material            TYPE matnr,
        language_key        TYPE spras,
        unit_of_measure     TYPE meins,
        plant               TYPE werks_d,
        storage_location    TYPE lgort_d,
        valuation_area      TYPE bwkey,
        valuation_type      TYPE bwtar,
        sales_org           TYPE vkorg,
        distribution_channel TYPE vtweg,
        departure_country   TYPE land1,
      END OF ty_key,

      " Context fields from the re-read source record.
      " MARM is the worked example (UMREZ/UMREN frame a unit
      " change); MARC / MARD contribute example fields of the
      " same pattern.
      BEGIN OF ty_record_context,
        unit_conv_numerator   TYPE umrez,
        unit_conv_denominator TYPE umren,
        plant_mrp_type        TYPE dismm,
        plant_safety_stock    TYPE eisbe,
        storage_bin           TYPE lgpbe,
        " Reference unit / currency for the value formatting:
        " the MARA base units frame the MARA quantity fields,
        " the MARA base unit of measure (MEINS) frames the
        " MARC quantity fields (MINBE, EISBE, ...), the
        " valuation area's currency (T001K) frames the
        " MBEW currency fields.
        weight_unit           TYPE gewei,
        volume_unit           TYPE voleh,
        base_unit             TYPE meins,
        valuation_currency    TYPE waers,
      END OF ty_record_context,

      " One descriptive field per decomposed segment - not more
      " (no full join of the source table), not less.
      BEGIN OF ty_names,
        material_name             TYPE maktx,
        plant_name                TYPE name1,
        storage_location_name     TYPE lgobe,
        unit_of_measure_text      TYPE msehl,
        valuation_area_name       TYPE name1,
        sales_org_name            TYPE c LENGTH 20,
        distribution_channel_name TYPE c LENGTH 20,
        country_name              TYPE landx,
      END OF ty_names.

    " Step 1: split TABKEY into its key segments.
    CLASS-METHODS decompose
      IMPORTING
        iv_tabname   TYPE tabname
        iv_tabkey    TYPE string
      RETURNING
        VALUE(rs_key) TYPE ty_key.

    " Step 2: re-read the source record behind the key.
    CLASS-METHODS reread_source_record
      IMPORTING
        iv_tabname       TYPE tabname
        is_key           TYPE ty_key
      RETURNING
        VALUE(rs_context) TYPE ty_record_context.

    " Step 3: resolve the name of every filled segment.
    CLASS-METHODS resolve_names
      IMPORTING
        is_key           TYPE ty_key
      RETURNING
        VALUE(rs_names) TYPE ty_names.

    " Sibling lookup: resolve a change document USERNAME
    " (CDHDR) to the real name of the person behind it, as
    " "NAME_LAST, NAME_FIRST". The username is a header field,
    " not a TABKEY segment, so it gets its own entry point
    " instead of a slot in ty_names.
    CLASS-METHODS resolve_user_name
      IMPORTING
        iv_username        TYPE sy-uname
      RETURNING
        VALUE(rv_real_name) TYPE c LENGTH 80.

    " Level decision of the viewer's level-aware filters:
    " does the level (table) named in IV_TABNAME carry the
    " segment named in IV_SEGMENT at all? IV_SEGMENT is one of
    " 'PLANT', 'STORAGELOCATION', 'SALESORG', 'UNITOFMEASURE'.
    " This is the same configuration knowledge as the CASE in
    " decompose( ): MARC / MARD carry the plant, MARD the
    " storage location, MVKE the sales organisation, MARM the
    " unit of measure - and no other level does.
    CLASS-METHODS level_filter_applies
      IMPORTING
        iv_tabname       TYPE tabname
        iv_segment       TYPE string
      RETURNING
        VALUE(rv_applies) TYPE abap_bool.

    " The composed rule the Query Provider (file 11) applies
    " per finished row: a segment filter eliminates the row
    " ONLY when the row's level carries the segment AND the
    " row's segment value falls outside the filter range.
    " Rows of levels without the segment pass every segment
    " filter untouched - that is why a MARA row survives a
    " plant filter of 1000 while a MARC row of plant 2000
    " does not. Empty ranges filter nothing.
    CLASS-METHODS passes_level_filters
      IMPORTING
        iv_tabname           TYPE tabname
        is_key               TYPE ty_key
        ir_plant             TYPE RANGE OF werks_d
        ir_sales_org         TYPE RANGE OF vkorg
        ir_storage_location  TYPE RANGE OF lgort_d
        ir_unit_of_measure   TYPE RANGE OF meins
      RETURNING
        VALUE(rv_passes)     TYPE abap_bool.

    " Display formatting of one raw CDPOS value. Quantity,
    " currency and decimal fields are rendered with the
    " locale number format and the field's decimals (DD03L);
    " a quantity gains its unit and a currency its currency
    " key when the reference is reachable from the row (own
    " segments / re-read context). Everything else - texts,
    " dates, codes, the 'KEY' rows - passes through raw.
    CLASS-METHODS format_change_value
      IMPORTING
        iv_tabname       TYPE tabname
        iv_fieldname     TYPE fieldname
        iv_raw_value     TYPE c LENGTH 254
        is_key           TYPE ty_key
        is_context       TYPE ty_record_context
      RETURNING
        VALUE(rv_formatted) TYPE string.

ENDCLASS.


CLASS zcl_tabkey_resolver IMPLEMENTATION.

  METHOD decompose.
    " TABKEY layout, S/4HANA field lengths - the same offsets as
    " file 03, which counts 1-based (chars 4-43 = MATNR); ABAP
    " string offsets are 0-based, hence offset 3 = char 4:
    "
    "   offset  0, len  3 : MANDT  (every table)
    "   offset  3, len 40 : MATNR  (every table)
    "   offset 43, len .. : table-specific segment(s), see CASE
    "
    " The offsets hardcode the S/4HANA lengths. In an ECC system
    " MATNR has length 18 and every offset after 3 shifts - the
    " generic alternative reads the key structure at runtime
    " from DD03L / DDIF_FIELDINFO_GET (see README).
    DATA lv_len TYPE i.
    lv_len = strlen( iv_tabkey ).

    IF lv_len >= 3.
      rs_key-client = iv_tabkey+0(3).
    ENDIF.
    IF lv_len >= 43.
      rs_key-material = iv_tabkey+3(40).
    ENDIF.

    " Everything below char 44 depends on the table - this CASE
    " is the per-table configuration of the engine.
    CASE iv_tabname.
      WHEN 'MAKT'.                       " + SPRAS (2)
        IF lv_len >= 45.
          rs_key-language_key = iv_tabkey+43(2).
        ENDIF.
      WHEN 'MARM'.                       " + MEINH (3)
        IF lv_len >= 46.
          rs_key-unit_of_measure = iv_tabkey+43(3).
        ENDIF.
      WHEN 'MARC'.                       " + WERKS (4)
        IF lv_len >= 47.
          rs_key-plant = iv_tabkey+43(4).
        ENDIF.
      WHEN 'MARD'.                       " + WERKS (4) + LGORT (4)
        IF lv_len >= 51.
          rs_key-plant            = iv_tabkey+43(4).
          rs_key-storage_location = iv_tabkey+47(4).
        ENDIF.
      WHEN 'MBEW'.                       " + BWKEY (4) + BWTAR (10)
        IF lv_len >= 57.
          rs_key-valuation_area = iv_tabkey+43(4).
          rs_key-valuation_type = iv_tabkey+47(10).
        ENDIF.
      WHEN 'MVKE'.                       " + VKORG (4) + VTWEG (2)
        IF lv_len >= 49.
          rs_key-sales_org            = iv_tabkey+43(4).
          rs_key-distribution_channel = iv_tabkey+47(2).
        ENDIF.
      WHEN 'MLAN'.                       " + ALAND (3)
        IF lv_len >= 46.
          rs_key-departure_country = iv_tabkey+43(3).
        ENDIF.
      WHEN OTHERS.
        " MARA (and any table without a segment beyond MATNR):
        " nothing more to decompose.
    ENDCASE.
  ENDMETHOD.


  METHOD reread_source_record.
    " Read the source record that the decomposed key addresses.
    " Returns TODAY's record (see the class header for the
    " honest limit). If the record no longer exists - deleted
    " after the change, or the change itself is a deletion -
    " the context simply stays empty.
    CASE iv_tabname.

      WHEN 'MARM'.
        " The fully worked path: a UMREZ/UMREN change only
        " becomes readable with the unit record behind it.
        SELECT SINGLE umrez, umren
          FROM marm
          WHERE matnr = @is_key-material
            AND meinh = @is_key-unit_of_measure
          INTO ( @rs_context-unit_conv_numerator,
                 @rs_context-unit_conv_denominator ).

      WHEN 'MARC'.
        " Same pattern, plant record (illustrative fields).
        SELECT SINGLE dismm, eisbe
          FROM marc
          WHERE matnr = @is_key-material
            AND werks = @is_key-plant
          INTO ( @rs_context-plant_mrp_type,
                 @rs_context-plant_safety_stock ).
        " The plant quantity fields (MINBE, EISBE, ...) carry
        " no unit of their own - their reference field is the
        " material's base unit of measure (MARA-MEINS), and
        " the value formatting needs it.
        SELECT SINGLE meins
          FROM mara
          WHERE matnr = @is_key-material
          INTO @rs_context-base_unit.

      WHEN 'MARD'.
        " Same pattern, storage location record.
        SELECT SINGLE lgpbe
          FROM mard
          WHERE matnr = @is_key-material
            AND werks = @is_key-plant
            AND lgort = @is_key-storage_location
          INTO @rs_context-storage_bin.

      WHEN 'MARA'.
        " No context fields of its own - but the base units of
        " the material are the reference units of its quantity
        " fields (BRGEW -> GEWEI, VOLUM -> VOLEH), and the
        " value formatting (format_change_value) needs them.
        SELECT SINGLE gewei, voleh
          FROM mara
          WHERE matnr = @is_key-material
          INTO ( @rs_context-weight_unit,
                 @rs_context-volume_unit ).

      WHEN 'MBEW'.
        " The valuation record carries no currency of its own;
        " the currency of an MBEW amount stands in the
        " valuation area's customizing (T001K-WAERS). The
        " value formatting needs it, so it is read here.
        SELECT SINGLE waers
          FROM t001k
          WHERE bwkey = @is_key-valuation_area
          INTO @rs_context-valuation_currency.

      WHEN OTHERS.
        " Tables without context fields in this package
        " (MAKT, MVKE, MLAN, ...): no re-read.
        " Adding one is a new branch here, nothing else moves.
    ENDCASE.
  ENDMETHOD.


  METHOD resolve_names.
    " Turn every filled key segment into its descriptive name.
    " Each lookup runs only when its segment is filled, so a
    " MARC row never pays for the sales texts and vice versa.
    " Language-dependent texts use the logon language, like
    " $session.system_language in the CDS twin (file 03).

    IF is_key-material IS NOT INITIAL.
      SELECT SINGLE maktx
        FROM makt
        WHERE matnr = @is_key-material
          AND spras = @sy-langu
        INTO @rs_names-material_name.
    ENDIF.

    IF is_key-plant IS NOT INITIAL.
      SELECT SINGLE name1
        FROM t001w
        WHERE werks = @is_key-plant
        INTO @rs_names-plant_name.
    ENDIF.

    IF is_key-plant IS NOT INITIAL
       AND is_key-storage_location IS NOT INITIAL.
      SELECT SINGLE lgobe
        FROM t001l
        WHERE werks = @is_key-plant
          AND lgort = @is_key-storage_location
        INTO @rs_names-storage_location_name.
    ENDIF.

    IF is_key-unit_of_measure IS NOT INITIAL.
      " The unit text stands in the language-dependent text
      " table T006A (MSEHL), read in the logon language - the
      " same source the viewer names for this resolution.
      SELECT SINGLE msehl
        FROM t006a
        WHERE msehi = @is_key-unit_of_measure
          AND spras = @sy-langu
        INTO @rs_names-unit_of_measure_text.
    ENDIF.

    IF is_key-valuation_area IS NOT INITIAL.
      " The valuation area of a material is read against the
      " plant table, as in file 03.
      SELECT SINGLE name1
        FROM t001w
        WHERE werks = @is_key-valuation_area
        INTO @rs_names-valuation_area_name.
    ENDIF.

    IF is_key-sales_org IS NOT INITIAL.
      SELECT SINGLE vtext
        FROM tvkot
        WHERE vkorg = @is_key-sales_org
          AND spras = @sy-langu
        INTO @rs_names-sales_org_name.
    ENDIF.

    IF is_key-distribution_channel IS NOT INITIAL.
      SELECT SINGLE vtext
        FROM tvtwt
        WHERE vtweg = @is_key-distribution_channel
          AND spras = @sy-langu
        INTO @rs_names-distribution_channel_name.
    ENDIF.

    IF is_key-departure_country IS NOT INITIAL.
      SELECT SINGLE landx
        FROM t005t
        WHERE land1 = @is_key-departure_country
          AND spras = @sy-langu
        INTO @rs_names-country_name.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_user_name.
    " USERNAME -> person, in two hops:
    "   USR21 maps the user to a person number (the address
    "   management person behind the user master record);
    "   ADRP holds that person's name (NAME_LAST, NAME_FIRST).
    " ADRP is versioned (validity + language versions); a
    " production read would select the currently valid row -
    " the pattern here keeps the single read, like the text
    " lookups above keep the logon language.
    "
    " Technical users (batch jobs, RFC / ALE users) often
    " have NO person behind them, and deleted users have no
    " USR21 row at all. The result then stays initial - the
    " correct answer, not an error: the viewer shows the
    " bare USERNAME, exactly as CDHDR stores it.
    DATA lv_persnumber TYPE ad_persnum.

    SELECT SINGLE persnumber
      FROM usr21
      WHERE bname = @iv_username
      INTO @lv_persnumber.
    IF sy-subrc <> 0 OR lv_persnumber IS INITIAL.
      RETURN.
    ENDIF.

    SELECT SINGLE name_last, name_first
      FROM adrp
      WHERE persnumber = @lv_persnumber
      INTO ( @DATA(lv_name_last), @DATA(lv_name_first) ).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    IF lv_name_first IS NOT INITIAL.
      rv_real_name = |{ lv_name_last }, { lv_name_first }|.
    ELSE.
      rv_real_name = lv_name_last.
    ENDIF.
  ENDMETHOD.


  METHOD level_filter_applies.
    " The level configuration of the level-aware filters.
    " Keep this CASE in step with decompose( ): a segment
    " filter may only bite on the levels whose TABKEY the
    " CASE above actually fills with that segment.
    CASE iv_segment.
      WHEN 'PLANT'.
        rv_applies = boolc( iv_tabname = 'MARC'
                            OR iv_tabname = 'MARD' ).
      WHEN 'STORAGELOCATION'.
        rv_applies = boolc( iv_tabname = 'MARD' ).
      WHEN 'SALESORG'.
        rv_applies = boolc( iv_tabname = 'MVKE' ).
      WHEN 'UNITOFMEASURE'.
        rv_applies = boolc( iv_tabname = 'MARM' ).
      WHEN OTHERS.
        rv_applies = abap_false.
    ENDCASE.
  ENDMETHOD.


  METHOD passes_level_filters.
    " One check per segment filter, all with the same shape:
    " the filter bites only when (a) a range was given at all,
    " (b) the row's level carries the segment, and (c) the
    " row's segment value lies outside the range. If any
    " biting filter rejects the row, the row is out.
    rv_passes = abap_true.

    IF ir_plant IS NOT INITIAL
       AND level_filter_applies( iv_tabname = iv_tabname
                                 iv_segment = 'PLANT' )
       AND is_key-plant NOT IN ir_plant.
      rv_passes = abap_false.
      RETURN.
    ENDIF.

    IF ir_storage_location IS NOT INITIAL
       AND level_filter_applies( iv_tabname = iv_tabname
                                 iv_segment = 'STORAGELOCATION' )
       AND is_key-storage_location NOT IN ir_storage_location.
      rv_passes = abap_false.
      RETURN.
    ENDIF.

    IF ir_sales_org IS NOT INITIAL
       AND level_filter_applies( iv_tabname = iv_tabname
                                 iv_segment = 'SALESORG' )
       AND is_key-sales_org NOT IN ir_sales_org.
      rv_passes = abap_false.
      RETURN.
    ENDIF.

    IF ir_unit_of_measure IS NOT INITIAL
       AND level_filter_applies( iv_tabname = iv_tabname
                                 iv_segment = 'UNITOFMEASURE' )
       AND is_key-unit_of_measure NOT IN ir_unit_of_measure.
      rv_passes = abap_false.
      RETURN.
    ENDIF.
  ENDMETHOD.


  METHOD format_change_value.
    " Default: the raw CDPOS string, unchanged. Formatting is
    " an addition for the numeric fields named below, never a
    " reinterpretation of texts, dates or codes.
    rv_formatted = iv_raw_value.

    " Initial values stay initial, and the 'KEY' rows of an
    " insert / delete carry the record key as their "value" -
    " that is a key, not a number, and is never formatted.
    IF iv_raw_value IS INITIAL OR iv_fieldname = 'KEY'.
      RETURN.
    ENDIF.

    " DDIC facts of the changed field: its data type, its
    " decimals and its reference field (the field that holds
    " the unit / currency of a QUAN / CURR field).
    DATA lv_datatype TYPE datatype.
    DATA lv_decimals TYPE decimals.
    DATA lv_reffield TYPE reffield.
    SELECT SINGLE datatype, decimals, reffield
      FROM dd03l
      WHERE tabname  = @iv_tabname
        AND fieldname = @iv_fieldname
      INTO ( @lv_datatype, @lv_decimals, @lv_reffield ).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    CASE lv_datatype.
      WHEN 'QUAN' OR 'CURR' OR 'DEC'.
        " CDPOS stores the value in internal format; a value
        " that does not parse as a number is not forced into
        " one - it passes through raw.
        DATA lv_number TYPE decfloat34.
        TRY.
            lv_number = CONV decfloat34( iv_raw_value ).
          CATCH cx_sy_conversion_no_number.
            RETURN.
        ENDTRY.

        " Reference unit / currency, resolved from the row
        " itself - the only places this package can reach
        " without another database read per row:
        "   - a MARM row's own key unit (MEINH),
        "   - the MARA base units from the re-read (GEWEI for
        "     BRGEW / NTGEW, VOLEH for VOLUM),
        "   - the MARA base unit of measure from the re-read
        "     (MEINS) for the MARC quantity fields,
        "   - the valuation area's currency from the re-read
        "     (T001K-WAERS) for the MBEW amount fields.
        DATA lv_unit TYPE string.
        IF lv_datatype = 'QUAN'.
          CASE lv_reffield.
            WHEN 'MEINH'.
              lv_unit = is_key-unit_of_measure.
            WHEN 'GEWEI'.
              lv_unit = is_context-weight_unit.
            WHEN 'VOLEH'.
              lv_unit = is_context-volume_unit.
            WHEN 'MEINS'.
              lv_unit = is_context-base_unit.
          ENDCASE.
        ELSEIF lv_datatype = 'CURR'
               AND iv_tabname = 'MBEW'.
          lv_unit = is_context-valuation_currency.
        ENDIF.

        " A currency formats with ITS decimals (TCURX), not
        " with the field's - most currencies use 2, some 0.
        DATA lv_dec TYPE i.
        lv_dec = lv_decimals.
        IF lv_datatype = 'CURR' AND lv_unit IS NOT INITIAL.
          DATA lv_currdec TYPE currdec.
          SELECT SINGLE currdec
            FROM tcurx
            WHERE currkey = @lv_unit
            INTO @lv_currdec.
          IF sy-subrc = 0.
            lv_dec = lv_currdec.
          ENDIF.
        ENDIF.

        DATA(lv_number_text) =
          |{ lv_number DECIMALS = lv_dec NUMBER = ENVIRONMENT }|.

        IF lv_unit IS NOT INITIAL.
          rv_formatted = |{ lv_number_text } { lv_unit }|.
        ELSE.
          rv_formatted = lv_number_text.
        ENDIF.

      WHEN OTHERS.
        " CHAR, DATS, NUMC, ...: raw passthrough (see header).
        RETURN.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
