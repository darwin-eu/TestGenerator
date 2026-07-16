#' Create a CDM reference with custom patient and vocabulary data
#'
#' @description
#' This function creates a DuckDB-backed OMOP CDM reference by populating a
#' blank CDM schema with user-defined patient data (from JSON) and vocabulary
#' data (from CSV/files).
#'
#' \bold{Important: Cancer Modifier Vocabulary Requirement}
#'
#' To successfully utilize the \strong{"cancer modifier"} module, the user
#' \strong{must} provide their own vocabulary tables via the \code{filePath}
#' argument. These tables (specifically \code{concept}, \code{concept_relationship},
#' and \code{concept_ancestor}) should contain the necessary Oncology/Cancer
#' Modifier modifiers and hierarchy mappings required for the module to
#' characterize cancer-related events correctly.
#'
#' @param vocabName Name of duckdb vocabulary file
#' @param filePath A character string path to the directory containing the
#' vocabulary files (e.g., CSVs). Defaults to \code{here::here("extras", "ncr_test_cdm_10")}.
#' @param pathJson A character string path to the directory containing JSON
#' unit test definitions. If \code{NULL}, defaults to the "testCases" folder
#' within the package test directory.
#' @param testName The name of the specific JSON test file to load (without extension).
#' Defaults to \code{"objective_2_first_measurement"}.
#' @param cdmVersion The version of the OMOP CDM to use. Supported values are
#' \code{"5.3"} and \code{"5.4"} (default).
#'
#' @details
#' The function performs the following steps:
#' \enumerate{
#'   \item Initializes a blank Eunomia-style DuckDB database.
#'   \item Loads vocabulary tables from the provided \code{filePath}.
#'   \item Reads patient data from a specified JSON file.
#'   \item Validates and filters columns against the CDM specification.
#'   \item Returns a \code{cdm_reference} object via \code{CDMConnector}.
#' }
#'
#' @return A \code{cdm_reference} object (tbl_duckdb_connection) pointing to
#' the newly populated database.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # Ensure your vocabulary files are in the specified folder
#' cdm <- vocabPatientsCDM(
#'   filePath = "path/to/my/cancer_modifier_vocab",
#'   testName = "my_cancer_test_case"
#' )
#' }
vocabPatientsCDM <- function(
  vocabName = "cancer_modifier_cdm",
  filePath = here::here("extras", "ncr_test_cdm_10"),
  # pathJson = NULL,
  # testName = "objective_2_first_measurement",
  cdmVersion = "5.4"
  # ,
  # dbname
) {

  # # Check if there's a test folder to get the test
  # if (is.null(pathJson)) {
  #   outputFolder <- testthat::test_path("testCases")
  #   if (dir.exists(outputFolder)) {
  #     pathJson <- outputFolder
  #   } else {
  #     cli::cli_alert_danger("testCases not found")
  #     stop()
  #   }
  # }

  # checkmate::assertClass(pathJson, "character")
  # checkmate::assertDirectoryExists(pathJson)
  # testFiles <- list.files(pathJson, pattern = ".json")

  # if (identical(list.files(pathJson), character(0))) {
  #   cli::cli_alert_danger("Directory empty. Provide Unit Test Definitions")
  #   stop()
  # }

  # Check if vocabulary file already exists
  # if (!is.null(vocabName)) {
  #   vocabLocation <- file.path(Sys.getenv("EUNOMIA_DATA_FOLDER"),
  #                              glue::glue("{vocabName}_{cdmVersion}.duckdb"))
  # } else {
  #   cli::cli_alert_danger("Please provide a vocabulary name")
  #   stop()
  # }

  # Check filepath to vocabulary contains files
  checkmate::assertDirectoryExists(filePath)
  assertVocabulary(
    filePath = filePath
  )
  checkmate::assertTRUE(cdmVersion %in% c("5.3", "5.4"))

  



  if (!file.exists(vocabLocation)) {


  checkmate::assertCharacter(cdmVersion)
  

  # Check column
  cdmTables <- fileColumnCheck(filePath, cdmVersion)
  duckdbVersion <- substr(utils::packageVersion("duckdb"), 1, 3)

  # Folder to download empty CDM
  datasetName <- "empty_cdm"
  datasetLocation <- file.path(Sys.getenv("EUNOMIA_DATA_FOLDER"),
                               glue::glue("{datasetName}_{cdmVersion}_{duckdbVersion}.duckdb"))

  if (!file.exists(datasetLocation)) {
    conn <- construct_db(cdmVersion = cdmVersion,
                         datasetName = datasetName,
                         datasetLocation)
  } else {
    conn <- DBI::dbConnect(duckdb::duckdb(datasetLocation))
  }

  # DBI::dbExecute(conn, "DETACH empty_cdm_5_vocab;")
  vocabLocation <- file.path(Sys.getenv("EUNOMIA_DATA_FOLDER"), paste0(vocabName, "_", cdmVersion, ".duckdb"))
  DBI::dbExecute(conn, paste0(
    "ATTACH '",vocabLocation, "' AS empty_cdm_5_vocab;"
  ))
  DBI::dbExecute(conn, "COPY FROM DATABASE empty_cdm_5 TO empty_cdm_5_vocab;")
  DBI::dbExecute(conn, "USE empty_cdm_5_vocab;")

  for (tableName in names(cdmTables)) {
    DBI::dbExecute(conn, paste0("DELETE FROM ", tableName))
  }

  cdm <- CDMConnector::cdmFromCon(con = conn,
                                  cdmSchema = "main",
                                  writeSchema = "main",
                                  cdmName = dbname)

  # Check for the expected columns in the CDM
  for (tableName in names(cdmTables)) {
    # tableName <- "procedure_occurrence"
    classTable <- class(cdmTables[[tableName]])
    if ("data.frame" %in% classTable) {
      currentCoulumns <- names(cdmTables[[tableName]])
      expectedColumns <- spec_cdm() %>%
        dplyr::filter(cdmTableName == tableName) %>%
        dplyr::pull(cdmFieldName)
      cdmTables[[tableName]] <- cdmTables[[tableName]] %>%
        dplyr::select(currentCoulumns[currentCoulumns %in% expectedColumns])
    }
  }

  # Convert the JSON data into a data frame and append it to the blank CDM
  vocabTables <- c("concept",
                   "concept_ancestor",
                   # "concept_cpt4",
                   "concept_relationship",
                   "concept_synonym",
                   "domain",
                   "drug_strength",
                   "relationship",
                   "vocabulary")
  for (tableName in vocabTables) {
    # tableName <- "vocabulary"
    if (tableName == "procedure_occurrence") {
      cdmTables[[tableName]] <- cdmTables[[tableName]] %>%
        dplyr::select(-procedure_end_date,
                      -procedure_end_datetime)
    }
    cli::cli_alert(glue::glue("processing {tableName}"))
    patientData <- as.data.frame(cdmTables[[tableName]])
    DBI::dbExecute(conn, paste0("DELETE FROM ", tableName))
    DBI::dbAppendTable(conn, tableName, patientData)
  }

  DBI::dbDisconnect(conn, shutdown = TRUE)
  conn <- DBI::dbConnect(duckdb::duckdb(vocabLocation))
  cdm <- CDMConnector::cdmFromCon(con = conn,
                                  cdmSchema = "main",
                                  writeSchema = "main",
                                  cdmName = dbname)

  } else {

    conn <- DBI::dbConnect(duckdb::duckdb(vocabLocation))
    vocabTables <- c("concept",
                     "concept_ancestor",
                     # "concept_cpt4",
                     "concept_relationship",
                     "concept_synonym",
                     "domain",
                     "drug_strength",
                     "relationship",
                     "vocabulary")
    cdmTables <- c("person", "observation_period", "visit_occurrence", "visit_detail",
                   "condition_occurrence", "drug_exposure", "procedure_occurrence",
                   "device_exposure", "measurement", "observation", "death", "note",
                   "note_nlp", "specimen", "fact_relationship", "location", "care_site",
                   "provider", "payer_plan_period", "cost", "drug_era", "dose_era",
                   "condition_era", "metadata", "cdm_source", "concept", "vocabulary",
                   "domain", "concept_class", "concept_relationship", "relationship",
                   "concept_synonym", "concept_ancestor", "source_to_concept_map",
                   "drug_strength", "cohort_definition")
    drop_tables <- setdiff(cdmTables, vocabTables)
    for (tableName in drop_tables) {
      DBI::dbExecute(conn, paste0("DELETE FROM ", tableName))
    }
    cdm <- CDMConnector::cdmFromCon(con = conn,
                                    cdmSchema = "main",
                                    writeSchema = "main",
                                    cdmName = dbname)



  }

  if (is.null(testName)) {
    testName <- testFiles[1]
  } else {
    checkmate::checkClass(testName, "character")
    testName <- paste0(testName, ".json")
  }
  fileName <- file.path(pathJson, testName)
  checkmate::assertFileExists(fileName)
  # Read the JSON file into R
  jsonData <- jsonlite::fromJSON(fileName)
  # Check for the expected tables in the CDM
  expectedTables <- spec_cdm() %>%
    dplyr::pull(cdmTableName) %>%
    unique()

  currentTables <- names(jsonData)

  nonStandardTables <- setdiff(currentTables, expectedTables)

  if (length(nonStandardTables) > 0) {
    cli::cli_alert_danger(glue::glue("Non-standard table(s) in test data: {glue::glue_collapse(nonStandardTables, sep = ', ', last = ' and ')}"))
  }
  standardTables <- setdiff(currentTables, nonStandardTables)
  cli::cli_alert_success(glue::glue("Standard table(s) in test data: {glue::glue_collapse(standardTables, sep = ', ', last = ' and ')}"))

  # Check for the expected columns in the CDM
  for (tableName in standardTables) {
    # tableName <- "pregnancy"
    classTable <- class(jsonData[[tableName]])
    if (classTable == "data.frame") {
      currentCoulumns <- names(jsonData[[tableName]])
      expectedColumns <- spec_cdm() %>%
        dplyr::filter(cdmTableName == tableName) %>%
        dplyr::pull(cdmFieldName)
      jsonData[[tableName]] <- jsonData[[tableName]] %>%
        select(currentCoulumns[currentCoulumns %in% expectedColumns])
      patientData <- as.data.frame(jsonData[[tableName]])
      DBI::dbAppendTable(conn, tableName, patientData)
    }
  }

  cli::cli_alert_success("Patients pushed to blank CDM successfully")
  return(cdm)
}

assertVocabFiles <- function(
  filePath,
  cdmVersion = "5.4"
) {
  
  # File check
  checkmate::assertDirectoryExists(filePath)
  vocab_files <- list.files(
    filePath,
    pattern = "\\.csv$",
    ignore.case = TRUE
  ) |> tolower()
  
  expected_vocab_files <- c("concept_ancestor.csv", "concept_class.csv",
     "concept_cpt4.csv", "concept_relationship.csv", "concept_synonym.csv",
     "concept.csv", "domain.csv", "drug_strength.csv", "relationship.csv",
     "vocabulary.csv"
)
  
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
  fileColumnCheck(
      filePath, 
      cdmVersion = cdmVersion
    )
  return(invisible())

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
