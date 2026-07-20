#' `updateVocab()` will use an empty cdm and update the vocabulary tables
#'
#' @param vocabPath Name of duckdb vocabulary file
#' @param cdmVersion "5.4" or "5.3" supported in character
#'
#' @details
#' The function performs the following steps:
#' \enumerate{
#'   \item Downloads or searches locally an empty cdm to a temp folder
#'   \item Asserts and loads vocabulary tables from the provided \code{vocabPath} in csv format
#'   \item Replaces vocabulary .parquet files in the unzipped empty cdm
#'   \item Zips empty cdm with empty vocabuylary to the TESTGENERATOR_DIR location
#' 
#' }
#'
#' @return A zip folder with a new vocabulary to the TESTGENERATOR_DIR with the following name: 'empty_cdm_{cdmVersion}_{vocabVersion}.zip"
#' @importFrom arrow
#' @importFrom checkmate assertDirectoryExists assertChoice
#' @importFrom stringr str_remove
#' @importFrom glue glue
#' @importFrom zip zip
#' @importFrom cli cli_alert_success
#' 
#' @export
#'
#' @examples
#' \dontrun{
#' # Ensure your vocabulary files are in the specified folder
#' cdm <- updateVocab(
#'    vocabPath = "~/vocabulary_folder",
#'    cdmVersion = "5.4"
#' )
#' }
updateVocab <- function(
  vocabPath,
  cdmVersion = "5.4"
) {
  testgenerator_dir <- Sys.getenv(
    "TESTGENERATOR_DIR"
  )
  checkmate::assertDirectoryExists(
    vocabPath
  )
  checkmate::assertChoice(
    cdmVersion,
    c("5.3", "5.4")
  )
  assertVocabFiles(
      filePath = vocabPath,
      cdmVersion = cdmVersion
  )
  cdmVersionFileFormat <- stringr::str_remove(
    "5.4",
    "\\."
  )
  emptyCdmName <- glue::glue(
    "empty_cdm_{cdmVersionFileFormat}_{latestVocab(cdmVersion)}"
  )
  pathToData <- file.path(
    tempdir(),
    "empty_cdm"
  )
  downloadTestData(
    datasetName = emptyCdmName,
    pathToData = pathToData,
    overwrite = TRUE
  )
  emptyCdmZipFile <- file.path(
    pathToData,
    paste(
      emptyCdmName,
      "zip",
      sep = "."
    )
  )
  checkmate::assertFileExists(
    emptyCdmZipFile
  )
  emptyCdmDir <- file.path(
    pathToData,
    "empty_cdm_parquet"
  )
  zip::unzip(
    zipfile = emptyCdmZipFile,
    exdir = emptyCdmDir
  )
  replaceVocab(
    emptyCdmDir = emptyCdmDir,
    newVocabDir = vocabPath
  )
  newVocabFiles <- list.files(
    emptyCdmDir
  )
  newVocabVersion <- extractVocabVersion(
    path = vocabPath,
    type = "csv"
  )
  newVocabZipFile <- file.path(
      testgenerator_dir,
      glue::glue(
        "empty_cdm_{cdmVersionFileFormat}_{newVocabVersion}.zip"
    )
  )
  zip::zip(
    zipfile = newVocabZipFile,
    files = newVocabFiles,
    root = emptyCdmDir
  )
  unlink(
    pathToData,
    recursive = TRUE
  )
  cli::cli_alert_success(
    "Vocabulary updated successfully"
  )
  return(newVocabZipFile)
}

assertVocabFiles <- function(
  filePath,
  cdmVersion = "5.4"
) {
  
  # File check
  checkmate::assertDirectoryExists(filePath)
  checkmate::assertChoice(
    cdmVersion,
    c("5.3", "5.4")
  )
  vocab_files <- list.files(
    filePath,
    pattern = "\\.csv$",
    ignore.case = TRUE
  ) |> tolower()
  
  expected_vocab_files <- expectedVocabFiles()
  
  if (!all(expected_vocab_files %in% vocab_files)) {
    missing_vocab_files <- setdiff(
      expected_vocab_files,
      vocab_files
    )
    cli::cli_abort(c(
      "x" = "Missing vocabulary files:",
      "i" = "{missing_vocab_files}"
      ),
      class = "missing_vocabulary_files"
    )
  }

  # Column check
  # fileColumnCheck(
    #   filePath, 
    #   cdmVersion = cdmVersion
    # )
  return(invisible())

}

expectedVocabFiles <- function() {
  c("concept_ancestor.csv", "concept_class.csv",
     "concept_cpt4.csv", "concept_relationship.csv", "concept_synonym.csv",
     "concept.csv", "domain.csv", "drug_strength.csv", "relationship.csv",
     "vocabulary.csv")
}

availableLocalVocabs <- function() {
  testgenerator_dir <- Sys.getenv("TESTGENERATOR_DIR")
  if (testgenerator_dir == "" | !dir.exists(testgenerator_dir)) {
    rlang::abort(
      "Set the `TESTGENERATOR_DIR` environment variable in your .Renviron file."
    )
  }
  list.files(
    testgenerator_dir
  ) |> 
    tools::file_path_sans_ext() 
}

latestVocab <- function(cdmVersion) {
  if (cdmVersion == "5.3") {
    "v20220622"
  } else if (cdmVersion == "5.4") {
    "v20260227"
  }
}

extractVocabVersion <- function(
    path,
    type = "parquet"
  ) {
  checkmate::assertDirectoryExists(
    path
  )
  checkmate::assertChoice(
    type,
    c("parquet", "csv")
  )
  vocabFile <- path |>
    list.files(
      pattern = paste(
        "vocabulary",
        type,
        sep = "."
      ),
      full.names = TRUE,
      ignore.case = TRUE
    ) 
  if (type == "parquet") {
    vocabData <- vocabFile |>
      arrow::read_parquet()
    } else {
    vocabData <- vocabFile |>
      arrow::read_delim_arrow(
        delim = "\t"
      )
  }
  vocabData |> 
    dplyr::filter(
      vocabulary_name == "OMOP Standardized Vocabularies"
    ) |>
    dplyr::pull(
      vocabulary_version
    ) |> 
    stringr::str_extract("\\d{2}-[A-Z]{3}-\\d{2}") |>
    lubridate::dmy() |>
    format("%Y%m%d") |> 
    stringr::str_c("v", string = _)
}

replaceVocab <- function(
    emptyCdmDir,
    newVocabDir
  ) {
  assertDirectoryExists(emptyCdmDir)
  assertDirectoryExists(newVocabDir)
  expected_vocab_files <- expectedVocabFiles()
  for (i in seq_along(expected_vocab_files)) {
    newVocabFile <- newVocabDir |> 
      list.files(
        pattern = paste0(
          "^",
          tools::file_path_sans_ext(
            expected_vocab_files[i]
          ),
          "\\.csv$"
        ),
        full.names = TRUE,
        ignore.case = TRUE
      ) |> 
      normalizePath() |>
      arrow::read_delim_arrow(
        delim = "\t"
      )
    emptyCdmFile <- list.files(
      emptyCdmDir,
      pattern = paste0(
          "^",
          tools::file_path_sans_ext(
            expected_vocab_files[i]
          ),
          "\\.parquet$"
        ),
      full.names = TRUE,
      ignore.case = TRUE
    )
    if (length(emptyCdmFile) == 0) {
      emptyCdmFile <- file.path(
        emptyCdmDir,
        paste(
          tools::file_path_sans_ext(
            expected_vocab_files[i]
          ),
          "parquet",
          sep = "."
      )
    )
    }
    cli_alert_info(
      glue::glue(
        "Updating vocabulary file: {emptyCdmFile}"
      )
    )
    arrow::write_parquet(
      newVocabFile,
      sink = emptyCdmFile,
    )
  }
}


# fileColumnCheck <- function(filePath, cdmVersion) {
#   checkmate::assertDirectoryExists(filePath)
#   checkmate::assertCharacter(cdmVersion)
#   checkmate::assertTRUE(cdmVersion %in% c("5.3", "5.4"))
#   csvFiles <- list.files(filePath, pattern = ".csv", full.names = TRUE)
#   csvFilesNames <- list.files(filePath, pattern = ".csv")
#   checkmate::assertCharacter(csvFiles, any.missing = FALSE, min.len = 1)
#   checkmate::assertCharacter(csvFilesNames, any.missing = FALSE, min.len = 1)
#   currentTables <- spec_cdm() %>%
#     dplyr::pull(cdmTableName) %>%
#     unique()
#   patientTables <- list()
#   report <- list()
#   for (i in 1:length(csvFiles)) {
#     # i <- 7
#     tableName <- tools::file_path_sans_ext(
#       csvFilesNames[i]
#     )
#     if (tableName == "visit_detail") {
#       browser()
#     }
#     if (tableName %in% currentTables) {
#       cdmTable <- readr::read_csv(csvFiles[i], show_col_types = FALSE)
#       if (nrow(cdmTable) != 0) {
#         names(cdmTable) <- tolower(names(cdmTable))
#         currentCoulumns <- names(cdmTable)
#         expectedColumns <- spec_cdm() %>%
#           dplyr::filter(cdmTableName == tableName) %>%
#           dplyr::pull(cdmFieldName)
#         expectedColumns <- gsub("\"", "", expectedColumns)
#         if (all(currentCoulumns %in% expectedColumns)) {
#           patientTables[[tableName]] <- cdmTable
#         } else {
#           cli::cli_alert_danger(glue::glue("'{tableName}' table columns do not match"))
#           stop()
#         }
#       } else {
#         report[["empty"]] <- append(report[["empty"]], glue::glue("{tableName}"))
#       }
#     }
#   }
#   if (!is.null(report[['empty']])) {
#     empty <- paste(report[['empty']], collapse = ", ")
#     cli::cli_alert_warning("Empty Tables Found:")
#     cli::cli_text(empty)
#   }
#   names(patientTables) <- tolower(names(patientTables))
#   return(patientTables)
# }

# formateDates <- function() {

#   fileNames <- list.files("C:/Users/cbarboza/Downloads/vocabulary_download_v5_{beb4d8e7-3c50-4050-a383-55f7643a790d}_1723728556970")
#   tableNames <- list.files(file.path(testthat::test_path(), "ncr_test_cdm_10"))

#   for (name in tableNames) {
#     # name <- "concept.csv"
#     cli::cli_alert(glue::glue("Processing: {name}"))
#     if (name %in% fileNames) {
#       tableName <- file.path(testthat::test_path(), "ncr_test_cdm_10", name)
#       tableData <- readr::read_csv(tableName,
#                                    show_col_types = FALSE)
#       date_cols <- names(tableData)[sapply(tableData, is.double) & grepl("date", names(tableData), ignore.case = TRUE)]
#       tableData <- tableData %>%
#         dplyr::mutate(across(all_of(date_cols), ~ as.Date(as.character(.x), format = "%Y%m%d")))
#       write.csv(tableData, tableName, row.names = FALSE)
#     }

#   }

# }

# construct_db <- function(cdmVersion = "5.4", datasetName = "emptycdm", datasetLocation) {

#   checkmate::assertChoice(cdmVersion, c("5.3", "5.4"))
#   rlang::check_installed("duckdb")
#   datasetAvailable <- file.exists(datasetLocation)
#   archiveLocation <- file.path(Sys.getenv("EUNOMIA_DATA_FOLDER"),
#                                glue::glue("{datasetName}_{cdmVersion}.zip"))
#   archiveAvailable <- file.exists(archiveLocation)
#   rlang::inform(paste("Creating CDM database", archiveLocation))
#   tempFileLocation <- tempfile()
#   utils::unzip(zipfile = archiveLocation, exdir = tempFileLocation)
#   unzipLocation <- file.path(tempFileLocation, glue::glue("{datasetName}"))
#   dataFiles <- sort(list.files(path = unzipLocation, pattern = "*.parquet"))
#   if (isFALSE(length(dataFiles) > 0)) {
#     rlang::abort(glue::glue("Data file does not contain any .parquet files to load into the database!\nTry removing the file {archiveLocation}."))
#   }
#   conn <- DBI::dbConnect(duckdb::duckdb(datasetLocation))
#   on.exit(suppressWarnings(DBI::dbDisconnect(conn, shutdown = TRUE)),
#           add = TRUE)
#   on.exit(unlink(tempFileLocation), add = TRUE)
#   specs <- spec_cdm() %>% dplyr::mutate(cdmDatatype = dplyr::if_else(.data$cdmDatatype ==
#                                                                        "varchar(max)", "varchar(2000)", .data$cdmDatatype)) %>%
#     dplyr::mutate(cdmFieldName = dplyr::if_else(.data$cdmFieldName ==
#                                                   "\"offset\"", "offset", .data$cdmFieldName)) %>%
#     dplyr::mutate(cdmDatatype = dplyr::case_when(CDMConnector::dbms(conn) ==
#                                                    "postgresql" & .data$cdmDatatype == "datetime" ~
#                                                    "timestamp", CDMConnector::dbms(conn) == "redshift" & .data$cdmDatatype ==
#                                                    "datetime" ~ "timestamp", TRUE ~ cdmDatatype)) %>%
#     tidyr::nest(col = -"cdmTableName") %>% dplyr::mutate(col = purrr::map(col,
#                                                                           ~setNames(as.character(.$cdmDatatype), .$cdmFieldName)))
#   files <- tools::file_path_sans_ext(basename(list.files(unzipLocation)))
#   tables <- specs$cdmTableName
#   for (i in cli::cli_progress_along(tables)) {
#     if (isFALSE(tables[i] %in% files))
#       next
#     fields <- specs %>% dplyr::filter(.data$cdmTableName ==
#                                         specs$cdmTableName[i]) %>% dplyr::pull(.data$col) %>%
#       unlist()
#     DBI::dbCreateTable(conn, CDMConnector::inSchema("main", specs$cdmTableName[i],
#                                                     dbms = CDMConnector::dbms(conn)), fields = fields)
#     cols <- paste(glue::glue("\"{names(fields)}\""),
#                   collapse = ", ")
#     table_path <- file.path(unzipLocation, paste0(specs$cdmTableName[i],
#                                                   ".parquet"))
#     sql <- glue::glue("INSERT INTO main.{tables[i]}({cols})\n                         SELECT {cols} FROM '{table_path}'")
#     DBI::dbExecute(conn, sql)
#   }
#   return(conn)
# }

# spec_cdm <- function() {
#   structure(list(cdmTableName = c("person", "person", "person",
#                                   "person", "person", "person", "person", "person", "person", "person",
#                                   "person", "person", "person", "person", "person", "person", "person",
#                                   "person", "observation_period", "observation_period", "observation_period",
#                                   "observation_period", "observation_period", "visit_occurrence",
#                                   "visit_occurrence", "visit_occurrence", "visit_occurrence", "visit_occurrence",
#                                   "visit_occurrence", "visit_occurrence", "visit_occurrence", "visit_occurrence",
#                                   "visit_occurrence", "visit_occurrence", "visit_occurrence", "visit_occurrence",
#                                   "visit_occurrence", "visit_occurrence", "visit_occurrence", "visit_occurrence",
#                                   "visit_detail", "visit_detail", "visit_detail", "visit_detail",
#                                   "visit_detail", "visit_detail", "visit_detail", "visit_detail",
#                                   "visit_detail", "visit_detail", "visit_detail", "visit_detail",
#                                   "visit_detail", "visit_detail", "visit_detail", "visit_detail",
#                                   "visit_detail", "visit_detail", "visit_detail", "condition_occurrence",
#                                   "condition_occurrence", "condition_occurrence", "condition_occurrence",
#                                   "condition_occurrence", "condition_occurrence", "condition_occurrence",
#                                   "condition_occurrence", "condition_occurrence", "condition_occurrence",
#                                   "condition_occurrence", "condition_occurrence", "condition_occurrence",
#                                   "condition_occurrence", "condition_occurrence", "condition_occurrence",
#                                   "drug_exposure", "drug_exposure", "drug_exposure", "drug_exposure",
#                                   "drug_exposure", "drug_exposure", "drug_exposure", "drug_exposure",
#                                   "drug_exposure", "drug_exposure", "drug_exposure", "drug_exposure",
#                                   "drug_exposure", "drug_exposure", "drug_exposure", "drug_exposure",
#                                   "drug_exposure", "drug_exposure", "drug_exposure", "drug_exposure",
#                                   "drug_exposure", "drug_exposure", "drug_exposure", "procedure_occurrence",
#                                   "procedure_occurrence", "procedure_occurrence", "procedure_occurrence",
#                                   "procedure_occurrence", "procedure_occurrence", "procedure_occurrence",
#                                   "procedure_occurrence", "procedure_occurrence", "procedure_occurrence",
#                                   "procedure_occurrence", "procedure_occurrence", "procedure_occurrence",
#                                   "procedure_occurrence", "procedure_occurrence", "procedure_occurrence",
#                                   "device_exposure", "device_exposure", "device_exposure", "device_exposure",
#                                   "device_exposure", "device_exposure", "device_exposure", "device_exposure",
#                                   "device_exposure", "device_exposure", "device_exposure", "device_exposure",
#                                   "device_exposure", "device_exposure", "device_exposure", "device_exposure",
#                                   "device_exposure", "device_exposure", "device_exposure", "measurement",
#                                   "measurement", "measurement", "measurement", "measurement", "measurement",
#                                   "measurement", "measurement", "measurement", "measurement", "measurement",
#                                   "measurement", "measurement", "measurement", "measurement", "measurement",
#                                   "measurement", "measurement", "measurement", "measurement", "measurement",
#                                   "measurement", "measurement", "observation", "observation", "observation",
#                                   "observation", "observation", "observation", "observation", "observation",
#                                   "observation", "observation", "observation", "observation", "observation",
#                                   "observation", "observation", "observation", "observation", "observation",
#                                   "observation", "observation", "observation", "death", "death",
#                                   "death", "death", "death", "death", "death", "note", "note",
#                                   "note", "note", "note", "note", "note", "note", "note", "note",
#                                   "note", "note", "note", "note", "note", "note", "note_nlp", "note_nlp",
#                                   "note_nlp", "note_nlp", "note_nlp", "note_nlp", "note_nlp", "note_nlp",
#                                   "note_nlp", "note_nlp", "note_nlp", "note_nlp", "note_nlp", "note_nlp",
#                                   "specimen", "specimen", "specimen", "specimen", "specimen", "specimen",
#                                   "specimen", "specimen", "specimen", "specimen", "specimen", "specimen",
#                                   "specimen", "specimen", "specimen", "fact_relationship", "fact_relationship",
#                                   "fact_relationship", "fact_relationship", "fact_relationship",
#                                   "location", "location", "location", "location", "location", "location",
#                                   "location", "location", "location", "location", "location", "location",
#                                   "care_site", "care_site", "care_site", "care_site", "care_site",
#                                   "care_site", "provider", "provider", "provider", "provider",
#                                   "provider", "provider", "provider", "provider", "provider", "provider",
#                                   "provider", "provider", "provider", "payer_plan_period", "payer_plan_period",
#                                   "payer_plan_period", "payer_plan_period", "payer_plan_period",
#                                   "payer_plan_period", "payer_plan_period", "payer_plan_period",
#                                   "payer_plan_period", "payer_plan_period", "payer_plan_period",
#                                   "payer_plan_period", "payer_plan_period", "payer_plan_period",
#                                   "payer_plan_period", "payer_plan_period", "payer_plan_period",
#                                   "cost", "cost", "cost", "cost", "cost", "cost", "cost", "cost",
#                                   "cost", "cost", "cost", "cost", "cost", "cost", "cost", "cost",
#                                   "cost", "cost", "cost", "cost", "cost", "cost", "drug_era", "drug_era",
#                                   "drug_era", "drug_era", "drug_era", "drug_era", "drug_era", "dose_era",
#                                   "dose_era", "dose_era", "dose_era", "dose_era", "dose_era", "dose_era",
#                                   "condition_era", "condition_era", "condition_era", "condition_era",
#                                   "condition_era", "condition_era", "episode", "episode", "episode",
#                                   "episode", "episode", "episode", "episode", "episode", "episode",
#                                   "episode", "episode", "episode", "episode", "episode_event",
#                                   "episode_event", "episode_event", "metadata", "metadata", "metadata",
#                                   "metadata", "metadata", "metadata", "metadata", "metadata", "metadata",
#                                   "cdm_source", "cdm_source", "cdm_source", "cdm_source", "cdm_source",
#                                   "cdm_source", "cdm_source", "cdm_source", "cdm_source", "cdm_source",
#                                   "cdm_source", "concept", "concept", "concept", "concept", "concept",
#                                   "concept", "concept", "concept", "concept", "concept", "vocabulary",
#                                   "vocabulary", "vocabulary", "vocabulary", "vocabulary", "domain",
#                                   "domain", "domain", "concept_class", "concept_class", "concept_class",
#                                   "concept_relationship", "concept_relationship", "concept_relationship",
#                                   "concept_relationship", "concept_relationship", "concept_relationship",
#                                   "relationship", "relationship", "relationship", "relationship",
#                                   "relationship", "relationship", "concept_synonym", "concept_synonym",
#                                   "concept_synonym", "concept_ancestor", "concept_ancestor", "concept_ancestor",
#                                   "concept_ancestor", "source_to_concept_map", "source_to_concept_map",
#                                   "source_to_concept_map", "source_to_concept_map", "source_to_concept_map",
#                                   "source_to_concept_map", "source_to_concept_map", "source_to_concept_map",
#                                   "source_to_concept_map", "drug_strength", "drug_strength", "drug_strength",
#                                   "drug_strength", "drug_strength", "drug_strength", "drug_strength",
#                                   "drug_strength", "drug_strength", "drug_strength", "drug_strength",
#                                   "drug_strength", "cohort", "cohort", "cohort", "cohort", "cohort_definition",
#                                   "cohort_definition", "cohort_definition", "cohort_definition",
#                                   "cohort_definition", "cohort_definition", "cohort_definition"
#   ), cdmFieldName = c("person_id", "gender_concept_id", "year_of_birth",
#                       "month_of_birth", "day_of_birth", "birth_datetime", "race_concept_id",
#                       "ethnicity_concept_id", "location_id", "provider_id", "care_site_id",
#                       "person_source_value", "gender_source_value", "gender_source_concept_id",
#                       "race_source_value", "race_source_concept_id", "ethnicity_source_value",
#                       "ethnicity_source_concept_id", "observation_period_id", "person_id",
#                       "observation_period_start_date", "observation_period_end_date",
#                       "period_type_concept_id", "visit_occurrence_id", "person_id",
#                       "visit_concept_id", "visit_start_date", "visit_start_datetime",
#                       "visit_end_date", "visit_end_datetime", "visit_type_concept_id",
#                       "provider_id", "care_site_id", "visit_source_value", "visit_source_concept_id",
#                       "admitted_from_concept_id", "admitted_from_source_value", "discharged_to_concept_id",
#                       "discharged_to_source_value", "preceding_visit_occurrence_id",
#                       "visit_detail_id", "person_id", "visit_detail_concept_id", "visit_detail_start_date",
#                       "visit_detail_start_datetime", "visit_detail_end_date", "visit_detail_end_datetime",
#                       "visit_detail_type_concept_id", "provider_id", "care_site_id",
#                       "visit_detail_source_value", "visit_detail_source_concept_id",
#                       "admitted_from_concept_id", "admitted_from_source_value", "discharged_to_source_value",
#                       "discharged_to_concept_id", "preceding_visit_detail_id", "parent_visit_detail_id",
#                       "visit_occurrence_id", "condition_occurrence_id", "person_id",
#                       "condition_concept_id", "condition_start_date", "condition_start_datetime",
#                       "condition_end_date", "condition_end_datetime", "condition_type_concept_id",
#                       "condition_status_concept_id", "stop_reason", "provider_id",
#                       "visit_occurrence_id", "visit_detail_id", "condition_source_value",
#                       "condition_source_concept_id", "condition_status_source_value",
#                       "drug_exposure_id", "person_id", "drug_concept_id", "drug_exposure_start_date",
#                       "drug_exposure_start_datetime", "drug_exposure_end_date", "drug_exposure_end_datetime",
#                       "verbatim_end_date", "drug_type_concept_id", "stop_reason", "refills",
#                       "quantity", "days_supply", "sig", "route_concept_id", "lot_number",
#                       "provider_id", "visit_occurrence_id", "visit_detail_id", "drug_source_value",
#                       "drug_source_concept_id", "route_source_value", "dose_unit_source_value",
#                       "procedure_occurrence_id", "person_id", "procedure_concept_id",
#                       "procedure_date", "procedure_datetime", "procedure_end_date",
#                       "procedure_end_datetime", "procedure_type_concept_id", "modifier_concept_id",
#                       "quantity", "provider_id", "visit_occurrence_id", "visit_detail_id",
#                       "procedure_source_value", "procedure_source_concept_id", "modifier_source_value",
#                       "device_exposure_id", "person_id", "device_concept_id", "device_exposure_start_date",
#                       "device_exposure_start_datetime", "device_exposure_end_date",
#                       "device_exposure_end_datetime", "device_type_concept_id", "unique_device_id",
#                       "production_id", "quantity", "provider_id", "visit_occurrence_id",
#                       "visit_detail_id", "device_source_value", "device_source_concept_id",
#                       "unit_concept_id", "unit_source_value", "unit_source_concept_id",
#                       "measurement_id", "person_id", "measurement_concept_id", "measurement_date",
#                       "measurement_datetime", "measurement_time", "measurement_type_concept_id",
#                       "operator_concept_id", "value_as_number", "value_as_concept_id",
#                       "unit_concept_id", "range_low", "range_high", "provider_id",
#                       "visit_occurrence_id", "visit_detail_id", "measurement_source_value",
#                       "measurement_source_concept_id", "unit_source_value", "unit_source_concept_id",
#                       "value_source_value", "measurement_event_id", "meas_event_field_concept_id",
#                       "observation_id", "person_id", "observation_concept_id", "observation_date",
#                       "observation_datetime", "observation_type_concept_id", "value_as_number",
#                       "value_as_string", "value_as_concept_id", "qualifier_concept_id",
#                       "unit_concept_id", "provider_id", "visit_occurrence_id", "visit_detail_id",
#                       "observation_source_value", "observation_source_concept_id",
#                       "unit_source_value", "qualifier_source_value", "value_source_value",
#                       "observation_event_id", "obs_event_field_concept_id", "person_id",
#                       "death_date", "death_datetime", "death_type_concept_id", "cause_concept_id",
#                       "cause_source_value", "cause_source_concept_id", "note_id", "person_id",
#                       "note_date", "note_datetime", "note_type_concept_id", "note_class_concept_id",
#                       "note_title", "note_text", "encoding_concept_id", "language_concept_id",
#                       "provider_id", "visit_occurrence_id", "visit_detail_id", "note_source_value",
#                       "note_event_id", "note_event_field_concept_id", "note_nlp_id",
#                       "note_id", "section_concept_id", "snippet", "offset", "lexical_variant",
#                       "note_nlp_concept_id", "note_nlp_source_concept_id", "nlp_system",
#                       "nlp_date", "nlp_datetime", "term_exists", "term_temporal", "term_modifiers",
#                       "specimen_id", "person_id", "specimen_concept_id", "specimen_type_concept_id",
#                       "specimen_date", "specimen_datetime", "quantity", "unit_concept_id",
#                       "anatomic_site_concept_id", "disease_status_concept_id", "specimen_source_id",
#                       "specimen_source_value", "unit_source_value", "anatomic_site_source_value",
#                       "disease_status_source_value", "domain_concept_id_1", "fact_id_1",
#                       "domain_concept_id_2", "fact_id_2", "relationship_concept_id",
#                       "location_id", "address_1", "address_2", "city", "state", "zip",
#                       "county", "location_source_value", "country_concept_id", "country_source_value",
#                       "latitude", "longitude", "care_site_id", "care_site_name", "place_of_service_concept_id",
#                       "location_id", "care_site_source_value", "place_of_service_source_value",
#                       "provider_id", "provider_name", "npi", "dea", "specialty_concept_id",
#                       "care_site_id", "year_of_birth", "gender_concept_id", "provider_source_value",
#                       "specialty_source_value", "specialty_source_concept_id", "gender_source_value",
#                       "gender_source_concept_id", "payer_plan_period_id", "person_id",
#                       "payer_plan_period_start_date", "payer_plan_period_end_date",
#                       "payer_concept_id", "payer_source_value", "payer_source_concept_id",
#                       "plan_concept_id", "plan_source_value", "plan_source_concept_id",
#                       "sponsor_concept_id", "sponsor_source_value", "sponsor_source_concept_id",
#                       "family_source_value", "stop_reason_concept_id", "stop_reason_source_value",
#                       "stop_reason_source_concept_id", "cost_id", "cost_event_id",
#                       "cost_domain_id", "cost_type_concept_id", "currency_concept_id",
#                       "total_charge", "total_cost", "total_paid", "paid_by_payer",
#                       "paid_by_patient", "paid_patient_copay", "paid_patient_coinsurance",
#                       "paid_patient_deductible", "paid_by_primary", "paid_ingredient_cost",
#                       "paid_dispensing_fee", "payer_plan_period_id", "amount_allowed",
#                       "revenue_code_concept_id", "revenue_code_source_value", "drg_concept_id",
#                       "drg_source_value", "drug_era_id", "person_id", "drug_concept_id",
#                       "drug_era_start_date", "drug_era_end_date", "drug_exposure_count",
#                       "gap_days", "dose_era_id", "person_id", "drug_concept_id", "unit_concept_id",
#                       "dose_value", "dose_era_start_date", "dose_era_end_date", "condition_era_id",
#                       "person_id", "condition_concept_id", "condition_era_start_date",
#                       "condition_era_end_date", "condition_occurrence_count", "episode_id",
#                       "person_id", "episode_concept_id", "episode_start_date", "episode_start_datetime",
#                       "episode_end_date", "episode_end_datetime", "episode_parent_id",
#                       "episode_number", "episode_object_concept_id", "episode_type_concept_id",
#                       "episode_source_value", "episode_source_concept_id", "episode_id",
#                       "event_id", "episode_event_field_concept_id", "metadata_id",
#                       "metadata_concept_id", "metadata_type_concept_id", "name", "value_as_string",
#                       "value_as_concept_id", "value_as_number", "metadata_date", "metadata_datetime",
#                       "cdm_source_name", "cdm_source_abbreviation", "cdm_holder", "source_description",
#                       "source_documentation_reference", "cdm_etl_reference", "source_release_date",
#                       "cdm_release_date", "cdm_version", "cdm_version_concept_id",
#                       "vocabulary_version", "concept_id", "concept_name", "domain_id",
#                       "vocabulary_id", "concept_class_id", "standard_concept", "concept_code",
#                       "valid_start_date", "valid_end_date", "invalid_reason", "vocabulary_id",
#                       "vocabulary_name", "vocabulary_reference", "vocabulary_version",
#                       "vocabulary_concept_id", "domain_id", "domain_name", "domain_concept_id",
#                       "concept_class_id", "concept_class_name", "concept_class_concept_id",
#                       "concept_id_1", "concept_id_2", "relationship_id", "valid_start_date",
#                       "valid_end_date", "invalid_reason", "relationship_id", "relationship_name",
#                       "is_hierarchical", "defines_ancestry", "reverse_relationship_id",
#                       "relationship_concept_id", "concept_id", "concept_synonym_name",
#                       "language_concept_id", "ancestor_concept_id", "descendant_concept_id",
#                       "min_levels_of_separation", "max_levels_of_separation", "source_code",
#                       "source_concept_id", "source_vocabulary_id", "source_code_description",
#                       "target_concept_id", "target_vocabulary_id", "valid_start_date",
#                       "valid_end_date", "invalid_reason", "drug_concept_id", "ingredient_concept_id",
#                       "amount_value", "amount_unit_concept_id", "numerator_value",
#                       "numerator_unit_concept_id", "denominator_value", "denominator_unit_concept_id",
#                       "box_size", "valid_start_date", "valid_end_date", "invalid_reason",
#                       "cohort_definition_id", "subject_id", "cohort_start_date", "cohort_end_date",
#                       "cohort_definition_id", "cohort_definition_name", "cohort_definition_description",
#                       "definition_type_concept_id", "cohort_definition_syntax", "subject_concept_id",
#                       "cohort_initiation_date"), isRequired = c(TRUE, TRUE, TRUE, FALSE,
#                                                                 FALSE, FALSE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE,
#                                                                 TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE, TRUE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE,
#                                                                 TRUE, TRUE, FALSE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE,
#                                                                 TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE,
#                                                                 FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE,
#                                                                 TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE,
#                                                                 FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE,
#                                                                 FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, FALSE, TRUE, TRUE, TRUE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, FALSE,
#                                                                 FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE,
#                                                                 FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE,
#                                                                 TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE,
#                                                                 TRUE, TRUE, TRUE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE,
#                                                                 TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE,
#                                                                 TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, FALSE,
#                                                                 FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE,
#                                                                 FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, TRUE,
#                                                                 TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE,
#                                                                 TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, FALSE, FALSE, TRUE, TRUE,
#                                                                 TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE,
#                                                                 TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE,
#                                                                 TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, TRUE, TRUE,
#                                                                 FALSE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE,
#                                                                 FALSE, TRUE, TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE,
#                                                                 FALSE, TRUE, FALSE, TRUE, FALSE), cdmDatatype = c("integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "datetime", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "varchar(50)", "varchar(50)",
#                                                                                                                   "integer", "varchar(50)", "integer", "varchar(50)", "integer",
#                                                                                                                   "integer", "integer", "date", "date", "integer", "integer", "integer",
#                                                                                                                   "integer", "date", "datetime", "date", "datetime", "integer",
#                                                                                                                   "integer", "integer", "varchar(50)", "integer", "integer", "varchar(50)",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "integer", "integer",
#                                                                                                                   "date", "datetime", "date", "datetime", "integer", "integer",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "varchar(50)",
#                                                                                                                   "varchar(50)", "integer", "integer", "integer", "integer", "integer",
#                                                                                                                   "integer", "integer", "date", "datetime", "date", "datetime",
#                                                                                                                   "integer", "integer", "varchar(20)", "integer", "integer", "integer",
#                                                                                                                   "varchar(50)", "integer", "varchar(50)", "integer", "integer",
#                                                                                                                   "integer", "date", "datetime", "date", "datetime", "date", "integer",
#                                                                                                                   "varchar(20)", "integer", "float", "integer", "varchar(max)",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "integer", "varchar(50)",
#                                                                                                                   "integer", "varchar(50)", "varchar(50)", "integer", "integer",
#                                                                                                                   "integer", "date", "datetime", "date", "datetime", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "integer", "varchar(50)",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "integer", "date",
#                                                                                                                   "datetime", "date", "datetime", "integer", "varchar(255)", "varchar(255)",
#                                                                                                                   "integer", "integer", "integer", "integer", "varchar(50)", "integer",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "integer", "integer",
#                                                                                                                   "date", "datetime", "varchar(10)", "integer", "integer", "float",
#                                                                                                                   "integer", "integer", "float", "float", "integer", "integer",
#                                                                                                                   "integer", "varchar(50)", "integer", "varchar(50)", "integer",
#                                                                                                                   "varchar(50)", "integer", "integer", "integer", "integer", "integer",
#                                                                                                                   "date", "datetime", "integer", "float", "varchar(60)", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "integer", "varchar(50)",
#                                                                                                                   "integer", "varchar(50)", "varchar(50)", "varchar(50)", "integer",
#                                                                                                                   "integer", "integer", "date", "datetime", "integer", "integer",
#                                                                                                                   "varchar(50)", "integer", "integer", "integer", "date", "datetime",
#                                                                                                                   "integer", "integer", "varchar(250)", "varchar(max)", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "varchar(50)", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "varchar(250)", "varchar(50)",
#                                                                                                                   "varchar(250)", "integer", "integer", "varchar(250)", "date",
#                                                                                                                   "datetime", "varchar(1)", "varchar(50)", "varchar(2000)", "integer",
#                                                                                                                   "integer", "integer", "integer", "date", "datetime", "float",
#                                                                                                                   "integer", "integer", "integer", "varchar(50)", "varchar(50)",
#                                                                                                                   "varchar(50)", "varchar(50)", "varchar(50)", "integer", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "varchar(50)", "varchar(50)",
#                                                                                                                   "varchar(50)", "varchar(2)", "varchar(9)", "varchar(20)", "varchar(50)",
#                                                                                                                   "integer", "varchar(80)", "float", "float", "integer", "varchar(255)",
#                                                                                                                   "integer", "integer", "varchar(50)", "varchar(50)", "integer",
#                                                                                                                   "varchar(255)", "varchar(20)", "varchar(20)", "integer", "integer",
#                                                                                                                   "integer", "integer", "varchar(50)", "varchar(50)", "integer",
#                                                                                                                   "varchar(50)", "integer", "integer", "integer", "date", "date",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "varchar(50)",
#                                                                                                                   "integer", "integer", "varchar(50)", "integer", "varchar(50)",
#                                                                                                                   "integer", "varchar(50)", "integer", "integer", "integer", "varchar(20)",
#                                                                                                                   "integer", "integer", "float", "float", "float", "float", "float",
#                                                                                                                   "float", "float", "float", "float", "float", "float", "integer",
#                                                                                                                   "float", "integer", "varchar(50)", "integer", "varchar(3)", "integer",
#                                                                                                                   "integer", "integer", "date", "date", "integer", "integer", "integer",
#                                                                                                                   "integer", "integer", "integer", "float", "date", "date", "integer",
#                                                                                                                   "integer", "integer", "date", "date", "integer", "integer", "integer",
#                                                                                                                   "integer", "date", "datetime", "date", "datetime", "integer",
#                                                                                                                   "integer", "integer", "integer", "varchar(50)", "integer", "integer",
#                                                                                                                   "integer", "integer", "integer", "integer", "integer", "varchar(250)",
#                                                                                                                   "varchar(250)", "integer", "float", "date", "datetime", "varchar(255)",
#                                                                                                                   "varchar(25)", "varchar(255)", "varchar(max)", "varchar(255)",
#                                                                                                                   "varchar(255)", "date", "date", "varchar(10)", "integer", "varchar(20)",
#                                                                                                                   "integer", "varchar(255)", "varchar(20)", "varchar(20)", "varchar(20)",
#                                                                                                                   "varchar(1)", "varchar(50)", "date", "date", "varchar(1)", "varchar(20)",
#                                                                                                                   "varchar(255)", "varchar(255)", "varchar(255)", "integer", "varchar(20)",
#                                                                                                                   "varchar(255)", "integer", "varchar(20)", "varchar(255)", "integer",
#                                                                                                                   "integer", "integer", "varchar(20)", "date", "date", "varchar(1)",
#                                                                                                                   "varchar(20)", "varchar(255)", "varchar(1)", "varchar(1)", "varchar(20)",
#                                                                                                                   "integer", "integer", "varchar(1000)", "integer", "integer",
#                                                                                                                   "integer", "integer", "integer", "varchar(50)", "integer", "varchar(20)",
#                                                                                                                   "varchar(255)", "integer", "varchar(20)", "date", "date", "varchar(1)",
#                                                                                                                   "integer", "integer", "float", "integer", "float", "integer",
#                                                                                                                   "float", "integer", "integer", "date", "date", "varchar(1)",
#                                                                                                                   "integer", "integer", "date", "date", "integer", "varchar(255)",
#                                                                                                                   "varchar(max)", "integer", "varchar(max)", "integer", "date")), row.names = c(NA,
#                                                                                                                                                                                                 -432L), class = c("tbl_df", "tbl", "data.frame"))

  # }
  