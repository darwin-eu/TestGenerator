# The CDM defines which fields may be supplied. A fixture can omit fields
# or supply nulls, including for fields marked as required in the CDM.
patientSchema <- function(cdmVersion, extraTable = FALSE, forLoad = FALSE) {
  checkmate::assertChoice(cdmVersion, c("5.3", "5.4"))
  fields <- omopgenerics::omopTableFields(cdmVersion = cdmVersion)
  fields <- fields[fields$type == "cdm_table", ]

  types <- list(
    integer = list(type = c("integer", "null")),
    float = list(type = c("number", "null")),
    # MIMIC uses numeric person_source_value entries.
    varchar = list(type = c("string", "number", "null")),
    date = list(type = c("string", "null"), format = "date"),
    datetime = list(
      type = c("string", "null"),
      anyOf = list(list(format = "date-time"), list(format = "date"))
    )
  )
  # Both packaged DuckDB CDMs store OMOP integers as signed 32-bit values.
  # Raw CSV exports can still contain the original MIMIC identifiers.
  if (forLoad) {
    types$integer$minimum <- -2147483648
    types$integer$maximum <- 2147483647
  }
  fields$cdm_datatype <- sub("\\(.*", "", fields$cdm_datatype)
  unsupported <- setdiff(fields$cdm_datatype, names(types))
  if (length(unsupported)) {
    cli::cli_abort("Unsupported CDM type {.val {unsupported}}.")
  }
  tables <- lapply(split(fields, fields$cdm_table_name), function(table) {
    columns <- types[table$cdm_datatype]
    names(columns) <- table$cdm_field_name
    list(type = "array", items = list(
      type = "object", minProperties = 1L,
      properties = columns, additionalProperties = FALSE
    ))
  })

  if (!isFALSE(extraTable)) {
    if (isTRUE(extraTable)) {
      extraTable <- "pregnancy"
    }
    checkmate::assertCharacter(extraTable, any.missing = FALSE, min.chars = 1L)
    standard <- union(
      omopgenerics::omopTables(version = "5.3"),
      omopgenerics::omopTables(version = "5.4")
    )
    for (name in tolower(extraTable)) {
      if (name %in% standard) {
        cli::cli_abort("{name} is an OMOP table and cannot be a custom table.")
      }
      tables[[name]] <- list(type = "array", items = list(
        type = "object", minProperties = 1L,
        additionalProperties = list(type = c("string", "number", "boolean", "null"))
      ))
    }
  }
  list(type = "object", minProperties = 1L,
       properties = tables, additionalProperties = FALSE)
}

validatePatientJson <- function(json, cdmVersion, extraTable = FALSE, forLoad = FALSE) {
  # JSON parsers can disagree on which value to keep for a repeated key.
  input <- tryCatch(
    jsonlite::parse_json(json, simplifyVector = FALSE),
    error = function(e) cli::cli_abort("Invalid JSON in the patient definition.")
  )
  if (anyDuplicated(names(input))) {
    cli::cli_abort("Duplicate patient table names.")
  }
  for (name in names(input)) {
    duplicate <- vapply(input[[name]], function(row) anyDuplicated(names(row)), integer(1))
    if (any(duplicate > 0L)) {
      cli::cli_abort("Duplicate columns in {.val {name}}.")
    }
  }
  schema <- patientSchema(cdmVersion, extraTable, forLoad)
  valid <- jsonvalidate::json_validate(
    json, jsonlite::toJSON(schema, auto_unbox = TRUE),
    engine = "ajv", verbose = TRUE
  )
  if (!isTRUE(valid)) {
    error <- attr(valid, "errors")[1, ]
    location <- error$instancePath
    if (error$keyword %in% c("minimum", "maximum")) {
      cli::cli_abort(c(
        "The value at {location} exceeds the 32-bit CDM integer range.",
        "i" = "For large CSV identifiers, use readPatients.csv(reduceLargeIds = TRUE)."
      ))
    }
    if (error$keyword == "additionalProperties") {
      unknown <- error$params$additionalProperty
      cli::cli_abort("Unknown CDM {cdmVersion} table or column: {location}/{unknown}.")
    }
    if (!nzchar(location)) location <- "/"
    cli::cli_abort("Invalid CDM {cdmVersion} patient definition at '{location}': {error$message}.")
  }
  invisible(json)
}
