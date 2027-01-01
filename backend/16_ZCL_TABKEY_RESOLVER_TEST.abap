" ---------------------------------------------------------------------
"  ZCL_TABKEY_RESOLVER_TEST  (reference implementation)
"
"  Local ABAP Unit test class for the decomposition step of
"  ZCL_TABKEY_RESOLVER (file 12). In ADT, keep this class in the
"  test-classes include of the resolver (or in its own class
"  pool) and run it with "Run As > ABAP Unit Test".
"
"  WHAT THIS TEST PROVES - AND WHAT IT DOES NOT:
"  decompose( ) is pure string logic, so these tests need NO
"  customizing and NO MM data and run green on ANY ABAP system.
"  Green tests prove the TABKEY decomposition (offsets and
"  segments). They do NOT prove the database re-read or the
"  name resolution (files 12, steps 2 and 3) - those need a
"  system that actually carries material data.
"
"  The second group of tests covers the LEVEL-AWARE filter
"  decision (level_filter_applies / passes_level_filters,
"  file 12): which table level a segment filter may bite on.
"  That decision is pure configuration too - no data needed -
"  and it is the rule that keeps the viewer's plant filter
"  from hiding every MARA row. Green tests here prove the
"  decision table, not the provider's wiring of it (file 11).
"
"  All keys below are built from the package's fictional demo
"  material DEMO1001 in client 100. TABKEY layout (S/4HANA):
"  chars 1-3 MANDT, chars 4-43 MATNR (40), then the segment(s)
"  of the table named in TABNAME.
" ---------------------------------------------------------------------
CLASS ltc_tabkey_resolver DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.

    METHODS:
      " One test method per worked example of the package.
      marm_unit_segment            FOR TESTING,
      marc_plant_segment           FOR TESTING,
      mard_plant_storage_location  FOR TESTING,
      mvke_sales_segments          FOR TESTING,
      mbew_valuation_segments      FOR TESTING,
      short_tabkey_stays_initial   FOR TESTING,
      " The level-aware filter decision (file 12).
      level_filter_matrix          FOR TESTING,
      mara_row_survives_plant_filter FOR TESTING,
      marc_row_plant_decides       FOR TESTING,
      mard_row_storage_loc_decides FOR TESTING,
      mvke_row_sales_org_decides   FOR TESTING,
      unit_filter_bites_only_on_marm FOR TESTING.

    " The 40-char MATNR segment of every TABKEY below:
    " 'DEMO1001' in its internal form (left-aligned, padded
    " with trailing blanks to the S/4HANA MATNR length 40).
    METHODS matnr_segment
      RETURNING
        VALUE(rv_segment) TYPE string.

ENDCLASS.


CLASS ltc_tabkey_resolver IMPLEMENTATION.

  METHOD matnr_segment.
    rv_segment = |{ 'DEMO1001' WIDTH = 40 PAD = ' ' }|.
  ENDMETHOD.


  METHOD marm_unit_segment.
    " TABKEY: [100][DEMO1001........40][KAR]
    "          MANDT  MATNR             MEINH (chars 44-46)
    DATA(lv_tabkey) = '100' && matnr_segment( ) && 'KAR'.

    DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                     iv_tabname = 'MARM'
                     iv_tabkey  = lv_tabkey ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_key-client
      exp = '100'
      msg = 'MARM: client segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-material
      exp = 'DEMO1001'
      msg = 'MARM: material segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-unit_of_measure
      exp = 'KAR'
      msg = 'MARM: unit of measure segment wrong' ).
  ENDMETHOD.


  METHOD marc_plant_segment.
    " TABKEY: [100][DEMO1001........40][1000]
    "          MANDT  MATNR             WERKS (chars 44-47)
    DATA(lv_tabkey) = '100' && matnr_segment( ) && '1000'.

    DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                     iv_tabname = 'MARC'
                     iv_tabkey  = lv_tabkey ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_key-material
      exp = 'DEMO1001'
      msg = 'MARC: material segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-plant
      exp = '1000'
      msg = 'MARC: plant segment wrong' ).
  ENDMETHOD.


  METHOD mard_plant_storage_location.
    " TABKEY: [100][DEMO1001........40][1000][0001]
    "          MANDT  MATNR             WERKS  LGORT (chars 48-51)
    DATA(lv_tabkey) = '100' && matnr_segment( ) && '1000' && '0001'.

    DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                     iv_tabname = 'MARD'
                     iv_tabkey  = lv_tabkey ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_key-material
      exp = 'DEMO1001'
      msg = 'MARD: material segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-plant
      exp = '1000'
      msg = 'MARD: plant segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-storage_location
      exp = '0001'
      msg = 'MARD: storage location segment wrong' ).
  ENDMETHOD.


  METHOD mvke_sales_segments.
    " TABKEY: [100][DEMO1001........40][CH01][01]
    "          MANDT  MATNR             VKORG  VTWEG (chars 48-49)
    " The workbench page shows this key in shortened display
    " form as '100DEMO1001CH0101' (MATNR unpadded); the real
    " TABKEY carries the full 40-char MATNR, as built here.
    DATA(lv_tabkey) = '100' && matnr_segment( ) && 'CH01' && '01'.

    DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                     iv_tabname = 'MVKE'
                     iv_tabkey  = lv_tabkey ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_key-material
      exp = 'DEMO1001'
      msg = 'MVKE: material segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-sales_org
      exp = 'CH01'
      msg = 'MVKE: sales org segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-distribution_channel
      exp = '01'
      msg = 'MVKE: distribution channel segment wrong' ).
  ENDMETHOD.


  METHOD mbew_valuation_segments.
    " TABKEY: [100][DEMO1001........40][1000][STD.......10]
    "          MANDT  MATNR             BWKEY  BWTAR (chars 48-57,
    "          here 'STD' padded with trailing blanks to 10)
    DATA(lv_tabkey) = '100' && matnr_segment( ) && '1000'
                      && |{ 'STD' WIDTH = 10 PAD = ' ' }|.

    DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                     iv_tabname = 'MBEW'
                     iv_tabkey  = lv_tabkey ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_key-material
      exp = 'DEMO1001'
      msg = 'MBEW: material segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-valuation_area
      exp = '1000'
      msg = 'MBEW: valuation area segment wrong' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_key-valuation_type
      exp = 'STD'
      msg = 'MBEW: valuation type segment wrong' ).
  ENDMETHOD.


  METHOD short_tabkey_stays_initial.
    " Robustness: this key stops after MATNR (43 chars), but a
    " MARD key needs 51 (WERKS + LGORT). decompose( ) guards
    " every segment by length, so the missing segments stay
    " initial and NO exception is raised - the test passing at
    " all proves the second half of that sentence.
    DATA(lv_tabkey) = '100' && matnr_segment( ).

    DATA(ls_key) = zcl_tabkey_resolver=>decompose(
                     iv_tabname = 'MARD'
                     iv_tabkey  = lv_tabkey ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_key-material
      exp = 'DEMO1001'
      msg = 'Short key: material segment wrong' ).
    cl_abap_unit_assert=>assert_initial(
      act = ls_key-plant
      msg = 'Short key: plant must stay initial' ).
    cl_abap_unit_assert=>assert_initial(
      act = ls_key-storage_location
      msg = 'Short key: storage location must stay initial' ).
  ENDMETHOD.


  METHOD level_filter_matrix.
    " The decision table itself: which level carries which
    " segment. One assert per cell that matters - the levels
    " of the package against the four segment filters.
    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARC' iv_segment = 'PLANT' )
      msg = 'MARC must carry the plant segment' ).
    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARD' iv_segment = 'PLANT' )
      msg = 'MARD must carry the plant segment' ).
    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARA' iv_segment = 'PLANT' )
      msg = 'MARA must NOT carry the plant segment' ).
    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MVKE' iv_segment = 'PLANT' )
      msg = 'MVKE must NOT carry the plant segment' ).
    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARD' iv_segment = 'STORAGELOCATION' )
      msg = 'MARD must carry the storage location segment' ).
    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARC' iv_segment = 'STORAGELOCATION' )
      msg = 'MARC must NOT carry the storage location segment' ).
    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MVKE' iv_segment = 'SALESORG' )
      msg = 'MVKE must carry the sales org segment' ).
    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARC' iv_segment = 'SALESORG' )
      msg = 'MARC must NOT carry the sales org segment' ).
    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARM' iv_segment = 'UNITOFMEASURE' )
      msg = 'MARM must carry the unit segment' ).
    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>level_filter_applies(
              iv_tabname = 'MARC' iv_segment = 'UNITOFMEASURE' )
      msg = 'MARC must NOT carry the unit segment' ).
  ENDMETHOD.


  METHOD mara_row_survives_plant_filter.
    " The signature case of the level-aware rule: the filter
    " bar says plant 1000, and a MARA row - whose level has
    " no plant at all - must SURVIVE. A flat filter would
    " compare the row's empty plant against 1000 and hide
    " the row; the level-aware rule never applies the filter
    " to this level in the first place.
    DATA lr_plant TYPE RANGE OF werks_d.
    lr_plant = VALUE #( ( sign = 'I' option = 'EQ' low = '1000' ) ).

    DATA(ls_key) = VALUE zcl_tabkey_resolver=>ty_key(
                     material = 'DEMO1001' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARA'
              is_key              = ls_key
              ir_plant            = lr_plant
              ir_sales_org        = VALUE #( )
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MARA row must survive a plant filter' ).
  ENDMETHOD.


  METHOD marc_row_plant_decides.
    " Same filter, MARC level: now the plant segment exists,
    " so the value decides - plant 2000 falls to filter 1000,
    " plant 1000 passes it.
    DATA lr_plant TYPE RANGE OF werks_d.
    lr_plant = VALUE #( ( sign = 'I' option = 'EQ' low = '1000' ) ).

    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARC'
              is_key              = VALUE #(
                                      material = 'DEMO1001'
                                      plant    = '2000' )
              ir_plant            = lr_plant
              ir_sales_org        = VALUE #( )
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MARC row of plant 2000 must fail filter 1000' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARC'
              is_key              = VALUE #(
                                      material = 'DEMO1001'
                                      plant    = '1000' )
              ir_plant            = lr_plant
              ir_sales_org        = VALUE #( )
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MARC row of plant 1000 must pass filter 1000' ).
  ENDMETHOD.


  METHOD mard_row_storage_loc_decides.
    " MARD carries plant AND storage location: the plant of
    " the row passes, its storage location does not - the
    " row is out. And the MARC level, which has no storage
    " location, is untouched by the same filter.
    DATA lr_lgort TYPE RANGE OF lgort_d.
    lr_lgort = VALUE #( ( sign = 'I' option = 'EQ' low = '0001' ) ).

    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARD'
              is_key              = VALUE #(
                                      material        = 'DEMO1001'
                                      plant           = '1000'
                                      storage_location = '0002' )
              ir_plant            = VALUE #( )
              ir_sales_org        = VALUE #( )
              ir_storage_location = lr_lgort
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MARD row of LgOrt 0002 must fail filter 0001' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARC'
              is_key              = VALUE #(
                                      material = 'DEMO1001'
                                      plant    = '1000' )
              ir_plant            = VALUE #( )
              ir_sales_org        = VALUE #( )
              ir_storage_location = lr_lgort
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MARC row must survive a storage location filter' ).
  ENDMETHOD.


  METHOD mvke_row_sales_org_decides.
    " The sales-organisation filter bites only on MVKE: an
    " MVKE row of VKORG 2000 falls to filter 1000, and a
    " MARC row - no sales segment - survives the same filter.
    DATA lr_salesorg TYPE RANGE OF vkorg.
    lr_salesorg = VALUE #( ( sign = 'I' option = 'EQ' low = '1000' ) ).

    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MVKE'
              is_key              = VALUE #(
                                      material  = 'DEMO1001'
                                      sales_org = '2000' )
              ir_plant            = VALUE #( )
              ir_sales_org        = lr_salesorg
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MVKE row of VKORG 2000 must fail filter 1000' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARC'
              is_key              = VALUE #(
                                      material = 'DEMO1001'
                                      plant    = '1000' )
              ir_plant            = VALUE #( )
              ir_sales_org        = lr_salesorg
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = VALUE #( ) )
      msg = 'MARC row must survive a sales org filter' ).
  ENDMETHOD.


  METHOD unit_filter_bites_only_on_marm.
    " The unit filter follows the same rule: a MARM row of
    " unit ST falls to a KAR filter; a MARC row has no unit
    " segment and survives.
    DATA lr_meinh TYPE RANGE OF meins.
    lr_meinh = VALUE #( ( sign = 'I' option = 'EQ' low = 'KAR' ) ).

    cl_abap_unit_assert=>assert_false(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARM'
              is_key              = VALUE #(
                                      material        = 'DEMO1001'
                                      unit_of_measure = 'ST' )
              ir_plant            = VALUE #( )
              ir_sales_org        = VALUE #( )
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = lr_meinh )
      msg = 'MARM row of unit ST must fail filter KAR' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_tabkey_resolver=>passes_level_filters(
              iv_tabname          = 'MARC'
              is_key              = VALUE #(
                                      material = 'DEMO1001'
                                      plant    = '1000' )
              ir_plant            = VALUE #( )
              ir_sales_org        = VALUE #( )
              ir_storage_location = VALUE #( )
              ir_unit_of_measure  = lr_meinh )
      msg = 'MARC row must survive a unit filter' ).
  ENDMETHOD.

ENDCLASS.
