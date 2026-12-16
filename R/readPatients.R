#' Converts a sample of patients into Unit Testing Definition JSON file.
#'
#' @param filePath Path to an Excel workbook, a CSV file or a directory of CSV files.
#' @param testName A name of the test population in character.
#' @param outputPath Path of the output file, if NULL, a folder will be created in the project folder inst/testCases.
#' @param cdmVersion cdm version, default "5.4".
#' @param extraTable Names of permitted custom tables. FALSE (default) accepts
#'   only OMOP tables. TRUE is shorthand for "pregnancy".
#'
#' @return A JSON file with sample patients inside the project directory.
#'
#' @importFrom jsonlite toJSON
#' @importFrom checkmate assertDirectoryExists assertCharacter assertFileExists assert
#' @importFrom glue glue
#' @import cli
#'
#' @examplesIf requireNamespace("readxl", quietly = TRUE)
#' filePath <- system.file("extdata", "testPatientsRSV.xlsx", package = "TestGenerator")
#' readPatients(filePath = filePath, outputPath = tempdir())
#'
#' @export
readPatients <- function(
  filePath = NULL,
  testName = "test",
  outputPath = NULL,
  cdmVersion = "5.4",
  extraTable = FALSE
) {

  checkmate::assertString(filePath)
  if (!dir.exists(filePath)) {
    checkmate::assertFileExists(filePath)
  }
  fileExtension <- if (dir.exists(filePath)) "csv" else tolower(tools::file_ext(filePath))
  checkmate::assertTRUE(fileExtension %in% c("csv", "xlsx"))

  if (fileExtension == "csv") {
    readPatients.csv(
      filePath = filePath,
      testName = testName,
      outputPath = outputPath,
      cdmVersion = cdmVersion,
      extraTable = extraTable
    )
  } else {
    readPatients.xl(
      filePath = filePath,
      testName = testName,
      outputPath = outputPath,
      cdmVersion = cdmVersion,
      extraTable = extraTable
    )
  }
}

#' Converts a sample of patients in XLSX format into Unit Testing Definition JSON file.
#'
#' @param filePath Path to the test patient data in Excel format. The Excel has sheets that represent tables from the OMOP-CDM, e.g. person, drug_exposure, condition_occurrence, etc.
#' @param testName A name of the test population in character.
#' @param outputPath Path to write the test JSON files. If NULL, the files will be written at the project's testthat folder, i.e. tests/testthat/testCases.
#' @param cdmVersion cdm version, default "5.4".
#' @param extraTable Names of permitted custom tables. FALSE (default) accepts
#'   only OMOP tables. TRUE is shorthand for "pregnancy".
#'
#' @return A directory with the test JSON files with sample patients inside the project directory.
#'
#' @importFrom jsonlite toJSON
#' @importFrom checkmate assertDirectoryExists assertCharacter assertFileExists assert
#' @importFrom testthat test_path
#' @importFrom glue glue
#' @import cli
#'
#' @examplesIf requireNamespace("readxl", quietly = TRUE)
#' filePath <- system.file("extdata", "testPatientsRSV.xlsx", package = "TestGenerator")
#' readPatients.xl(filePath = filePath, outputPath = tempdir())
#'
#' @export
readPatients.xl <- function(filePath = NULL,
                            testName = "test",
                            outputPath = NULL,
                            cdmVersion = "5.4",
                            extraTable = FALSE) {

  checkmate::assertCharacter(filePath)
  checkmate::assertFileExists(filePath)

  cdmTables <- checkTablesColumns(
    cdmVersion,
    filePath,
    extraTable
  )

  writePatientJson(cdmTables, testName, outputPath, cdmVersion, extraTable)
}

#' Converts a sample of patients in CSV format into a Unit Testing Definition JSON file.
#'
#' @param filePath Path to a CSV file or directory of CSV files, one per OMOP table.
#' @param testName Name for the test population file in character.
#' @param outputPath Path of the output file, if NULL, a folder will be created in the project folder inst/testCases.
#' @param cdmVersion cdm version, default "5.4".
#' @param extraTable Names of permitted custom tables. FALSE (default) accepts
#'   only OMOP tables. TRUE is shorthand for "pregnancy".
#' @param reduceLargeIds Reduces the length of very long ids generally in int64 format, such as those found in the MIMIC-IV database.
#'
#' @return A JSON file with sample patients inside the project directory.
#'
#' @importFrom jsonlite toJSON
#' @importFrom checkmate assertDirectoryExists assertCharacter assertFileExists assert
#' @importFrom glue glue
#' @importFrom tools file_path_sans_ext
#' @import cli
#'
#' @examplesIf requireNamespace("readr", quietly = TRUE)
#' filePath <- system.file("extdata", "mimic_sample", package = "TestGenerator")
#' readPatients.csv(
#'   filePath = filePath,
#'   outputPath = tempdir(),
#'   cdmVersion = "5.3"
#'   )
#'
#' @export
readPatients.csv <- function(filePath = NULL,
                             testName = "test",
                             outputPath = NULL,
                             cdmVersion = "5.4",
                             reduceLargeIds = FALSE,
                             extraTable = FALSE) {

  checkmate::assertString(filePath)
  if (!dir.exists(filePath)) {
    checkmate::assertFileExists(filePath)
  }
  checkmate::assertCharacter(cdmVersion)
  checkmate::assertTRUE(cdmVersion %in% c("5.3", "5.4"))

  # Check column
  cdmTables <- fileColumnCheck(
    filePath,
    cdmVersion,
    extraTable
  )

  if (reduceLargeIds) {
    cdmTables <- convertIds(
      cdmTables
    )
  }

  writePatientJson(cdmTables, testName, outputPath, cdmVersion, extraTable)
}

writePatientJson <- function(cdmTables, testName, outputPath, cdmVersion, extraTable) {
  testCaseFile <- jsonlite::toJSON(
    cdmTables, dataframe = "rows", pretty = TRUE, na = "null", digits = NA
  )
  validatePatientJson(testCaseFile, cdmVersion, extraTable)

  testPath <- createOutputFolder(outputPath, testName)
  write(testCaseFile, file = testPath)
  checkmate::assertFileExists(testPath)
  cli::cli_alert_success("Unit Test Definition Created Successfully: '{testName}'")
}

#' Check if the given tables and columns are valid and return the loaded data.
#'
#' @param cdmVersion cdm version
#' @param filePath Path to the test patient data in xlsx format
#' @param extraTable if extra tables are provided or not, default FALSE
#'
#' @return a named list containing the loaded data
checkTablesColumns <- function(cdmVersion, filePath, extraTable = FALSE) {
  checkmate::assertFileExists(filePath)
  requireInstall("readxl")
  patientTables <- readxl::excel_sheets(filePath)
  cdmTables <- lapply(
    patientTables,
    readxl::read_excel,
    path = filePath,
    guess_max = 1048576L, # Maximum number of rows in an Excel worksheet.
    .name_repair = tolower
  )
  names(cdmTables) <- tolower(patientTables)

  checkPatientHeaders(cdmTables, cdmVersion, extraTable)
}

fileColumnCheck <- function(filePath, cdmVersion, extraTable = FALSE) {
  requireInstall("readr")
  csvFiles <- if (dir.exists(filePath)) {
    list.files(filePath, pattern = "\\.csv$", full.names = TRUE, ignore.case = TRUE)
  } else {
    filePath
  }
  if (!length(csvFiles)) {
    cli::cli_abort("No CSV files found.")
  }
  patientTables <- lapply(csvFiles, function(file) {
    # Sparse fields such as MIMIC measurement values can be missing in every
    # sampled row. Infer their type from the whole column.
    table <- readr::read_csv(
      file, show_col_types = FALSE, name_repair = tolower, guess_max = Inf
    )
    problems <- readr::problems(table)
    if (nrow(problems)) {
      cli::cli_abort("Could not parse row {problems$row[1]} in {.file {basename(file)}}.")
    }
    table
  })
  names(patientTables) <- tolower(tools::file_path_sans_ext(basename(csvFiles)))
  empty <- names(patientTables)[vapply(patientTables, nrow, integer(1)) == 0L]
  if (length(empty)) {
    cli::cli_alert_warning("Empty tables: {.val {empty}}.")
  }
  checkPatientHeaders(patientTables, cdmVersion, extraTable)
}

# JSON arrays do not retain the headers of an empty sheet or CSV file.
checkPatientHeaders <- function(tables, cdmVersion, extraTable = FALSE) {
  schema <- patientSchema(cdmVersion, extraTable)$properties
  if (anyDuplicated(names(tables))) {
    cli::cli_abort("Duplicate patient table names.")
  }
  for (name in names(tables)) {
    if (!name %in% names(schema)) {
      cli::cli_abort("Unknown CDM {cdmVersion} table {.val {name}}.")
    }
    columns <- names(tables[[name]])
    if (any(!nzchar(columns))) {
      cli::cli_abort("Unnamed column in {.val {name}}.")
    }
    if (anyDuplicated(columns)) {
      cli::cli_abort("Duplicate columns in {.val {name}}.")
    }
    allowed <- schema[[name]]$items$properties
    if (is.null(allowed)) {
      # Custom tables infer their columns from the supplied data. Blank
      # template columns were omitted before JSON nulls were written.
      populated <- vapply(tables[[name]], function(x) !all(is.na(x)), logical(1))
      if (any(populated)) {
        tables[[name]] <- tables[[name]][populated]
      }
      next
    }
    invalid <- setdiff(columns, names(allowed))
    if (length(invalid)) {
      cli::cli_abort("Unknown CDM {cdmVersion} columns in {.val {name}}: {.val {invalid}}.")
    }
  }
  tables
}

convertIds <- function(cdmTables) {
  report <- list()
  for (tables in names(cdmTables)) {
    # tables <- "vocabulary"
    for (columns in names(cdmTables[[tables]])) {
      # columns <- "vocabulary_concept_id"
      if (columns %in% c("person_id",
                         "care_site_id",
                         "condition_era_id",
                         "condition_occurrence_id",
                         "device_exposure_id",
                         "visit_occurrence_id",
                         "dose_era_id",
                         "drug_era_id",
                         "drug_exposure_id",
                         "fact_id_1",
                         "fact_id_2",
                         "measurement_id",
                         "observation_id",
                         "observation_period_id",
                         "procedure_occurrence_id",
                         "specimen_id",
                         "visit_detail_id",
                         "preceding_visit_detail_id",
                         "preceding_visit_occurrence_id",
                         "vocabulary_concept_id")) {

        uniqueIdValues <- unique(cdmTables[[tables]][[columns]])
        if (all(is.na(uniqueIdValues))) {
          next
        }
        idValues <- cdmTables[[tables]][[columns]] %>%
          abs() %>%
          format(
            scientific = FALSE,
            trim = TRUE
          ) %>%
          substr(1, 9) %>%
          as.numeric()

        if (length(unique(idValues)) != length(unique(uniqueIdValues))) {
          if(!tables %in% c("person_id", "visit_occurrence_id", "condition_occurrence_id")) {
            cdmTables[[tables]][[columns]] <- seq(1, length(uniqueIdValues))
            report[["notUnique"]] <- append(report[["notUnique"]], glue::glue("{tables}"))
          } else {
            cli::cli_alert_danger(glue::glue("'{tables}' table with '{columns}' ids are not unique and couldn't fill with num sequence"))
            stop()
          }
        } else {
          cdmTables[[tables]][[columns]] <- idValues
        }
      }
    }
  }
  if (!is.null(report[['notUnique']])) {
    notUnique <- paste(report[['notUnique']], collapse = ", ")
    cli::cli_alert_warning("Table with non unique ids and filled with num seq:")
    cli::cli_text(notUnique)
  }
  cli::cli_alert_success("IDs successfully reduced")
  # reduced <- paste(report[['reduced']], collapse = ", ")
  # cli::cli_text(reduced)
  return(cdmTables)
}

createOutputFolder <- function(outputPath, testName) {
  if (is.null(outputPath)) {
    testFolder <- testthat::test_path("testCases")
    if (!dir.exists(testFolder)) {
      dir.create(testFolder)
      testPath <- paste0(testFolder, "/", testName, ".json")
    } else {
      testPath <- paste0(testFolder, "/", testName, ".json")
    }
  } else {
    checkmate::assertCharacter(outputPath)
    checkmate::assertDirectoryExists(outputPath)
    testPath <- paste0(outputPath, "/", testName, ".json")
  }
  return(testPath)
}
