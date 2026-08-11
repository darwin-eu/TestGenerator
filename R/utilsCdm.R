convertVocabDates <- function(cdmTable) {
  cdmCols <- colnames(cdmTable)
  for (i in seq_along(cdmCols)) {
    if (stringr::str_detect(cdmCols[i], "valid_(start|end)_date$")) {
      cdmTable[[cdmCols[i]]] <- as.Date(
        as.character(
          cdmTable[[cdmCols[i]]]
        ),
        format = "%Y%m%d"
      )
  }
  }
  return(cdmTable)
}

cdmTableSpecs <- function(
  cdmTableName,
  cdmVersion
) {
  omopgenerics::omopTableFields(cdmVersion) |>
    dplyr::filter(.data$type %in% c("cdm_table", "achilles")) |>
    dplyr::mutate(cdm_datatype = dplyr::if_else(.data$cdm_datatype == "varchar(max)", "varchar(2000)", .data$cdm_datatype)) |>
    dplyr::mutate(cdm_field_name = dplyr::if_else(.data$cdm_field_name == '"offset"', "offset", .data$cdm_field_name)) |>
    tidyr::nest(col = -"cdm_table_name") |>
    dplyr::mutate(col = purrr::map(col, ~stats::setNames(as.character(.$cdm_datatype), .$cdm_field_name))) |> 
    dplyr::filter(
      .data$cdm_table_name == cdmTableName
    ) |> 
    dplyr::pull(col) |> 
    unlist()
}

cdmTableArrowSchema <- function(cdmTableSpec) {
  field_list <- Map(
    f = function(nm, tp) arrow::field(nm, arrowCdmDataTypes(tp)),
    nm = names(cdmTableSpec),
    tp = unname(cdmTableSpec)
  )
  arrow::schema(!!!field_list)
}

arrowCdmDataTypes <- function(x) {
  x <- tolower(x)
  if (x %in% c("integer", "int")) return(arrow::int32())
  if (x %in% c("bigint")) return(arrow::int64())
  if (x %in% c("float", "double")) return(arrow::float64())
  if (x %in% c("date")) return(arrow::date32())
  if (x %in% c("datetime", "timestamp")) return(arrow::timestamp("us"))
  if (stringr::str_detect(x, "^varchar\\(")) return(arrow::string())
  arrow::string()
}

truncateCdmTables <- function(conn, cdm) {

  for (table_name in names(cdm)) {
    if (table_name %in% c("person",
                          "observation_period",
                          "visit_occurrence",
                          "visit_detail",
                          "condition_occurrence",
                          "drug_exposure",
                          "procedure_occurrence",
                          "device_exposure",
                          "measurement",
                          "observation",
                          "death",
                          "note",
                          "note_nlp",
                          "specimen",
                          "fact_relationship",
                          "location",
                          "care_site",
                          "provider",
                          "payer_plan_period",
                          "cost",
                          "drug_era",
                          "dose_era",
                          "condition_era",
                          "metadata",
                          "cdm_source")) {
      DBI::dbExecute(conn, glue::glue("TRUNCATE TABLE {table_name}"))
    }
  }
  return(cdm)
}
  
