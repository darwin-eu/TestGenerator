#' Pushes test population into a blank CDM.
#'
#' @param pathJson Directory where the sample populations in json are located. 
#' If NULL, gets the default inst/testCases directory.
#' @param testName Name of the sample population JSON file. If NULL it will 
#' push the first sample population in the testCases directory.
#' @param cdmVersion cdm version, default "5.4".
#' @param vocabulary It defaults to the most complete version of the vocabulary 
#' from ATHENA. Other standard vocabularies can be selected such the default 
#' vocabulary from ATHENA "v20260227" or "cancermodifier_omopgenomic". Also it 
#' accepts a path to a folder to a custom vocabulary downloaded from ATHENA 
#' and a local empty cdm with this vocabulary will be added to the TESTGENERATOR_DIR
#' folder.
#' @param trimming If TRUE, the vocabulary will be trimmed if a DBMS different to 
#' duckdb is selected. Trimming keeps the concepts used by the test patients
#' and their ancestors, plus any concepts given in `keepConcepts`.
#' @param keepConcepts Extra concepts to keep when trimming the vocabulary,
#' for example the concepts used in the cohort definitions under test that do
#' not (yet) appear in the test patients. It accepts anything supported by
#' `omopgenerics::validateConceptSetArgument()`: a numeric vector of concept
#' ids, a (named) list of concept ids, a `codelist`, a `codelist_with_details`
#' or a `concept_set_expression` (e.g. from `CodelistGenerator` or
#' `omopgenerics::importConceptSetExpression()`). The concepts are resolved
#' against the full vocabulary before trimming, and their "Maps to" targets
#' and ancestors are also kept. Only used when `trimming = TRUE` and `dbms` is
#' not "duckdb". Default NULL.
#' @param includeDescendants If TRUE (default), the descendants of the concepts
#' in `keepConcepts` are also kept. Ignored for `concept_set_expression`
#' inputs, which use their own `descendants` flags.
#' @param cdmName Name of the cdm, default NULL.
#' @param dbms Database management system to use. One of "duckdb", "databricks",
#'   "sqlserver" or "postgresql". Default is "duckdb" which creates a local
#'   DuckDB CDM. For remote databases the function creates the CDM locally,
#'   trims the vocabulary, uploads to a new schema on the remote database,
#'   and returns the remote CDM reference. Remote databases require
#'   environment variables to be set. Call \code{usethis::edit_r_environ()}
#'   to set them.
#' @param writeSchema Optional schema name to use on the remote database.
#'   If NULL (default), a unique schema is created automatically. Only used
#'   when \code{dbms} is not "duckdb".
#'
#' @param extraTable Names of permitted custom tables. Defaults to "pregnancy"
#'   for existing test definitions. Use FALSE to allow only OMOP tables.
#' @return A CDM reference object with a sample population.
#' @import dplyr cli
#' @importFrom DBI dbConnect dbAppendTable dbDisconnect dbExecute
#' @importFrom duckdb duckdb
#' @importFrom jsonlite fromJSON
#' @importFrom CDMConnector downloadEunomiaData eunomiaDir cdmFromCon
#' @importFrom omopgenerics insertTable
#' @importFrom checkmate assertLogical
#'
#' @examples
#' \dontrun{
#' filePath <- system.file("extdata", "testPatientsRSV.xlsx", package = "TestGenerator")
#' TestGenerator::readPatients(filePath = filePath, outputPath = tempdir())
#' cdm <- TestGenerator::patientsCDM(pathJson = tempdir(), testName = "test")
#' duckdb::duckdb_shutdown(duckdb::duckdb())
#' }
#' @export
patientsCDM <- function(
  pathJson = NULL,
  testName = NULL,
  cdmVersion = "5.4",
  vocabulary = "v20260227_complete",
  trimming = TRUE,
  keepConcepts = NULL,
  includeDescendants = TRUE,
  cdmName = NULL,
  dbms = "duckdb",
  writeSchema = NULL,
  extraTable = "pregnancy"
) {
  checkmate::assertChoice(
    dbms,
    c("duckdb", "databricks",
      "sqlserver", "postgresql"
    )
  )
  checkmate::assertLogical(trimming)
  checkmate::assertLogical(includeDescendants, len = 1, any.missing = FALSE)
  if (!is.null(keepConcepts) && (dbms == "duckdb" || isFALSE(trimming))) {
    cli::cli_alert_info(
      "{.arg keepConcepts} is ignored: the vocabulary is only trimmed for remote databases with {.code trimming = TRUE}."
    )
  }
  if (dbms != "duckdb") {
    .check_remote_env_vars(dbms)
    requireInstall(if (dbms == "postgresql") "RPostgres" else "odbc")
    return(.patientsCDM_remote(
      pathJson = pathJson,
      testName = testName,
      cdmVersion = cdmVersion,
      vocabulary = vocabulary,
      trimming = trimming,
      keepConcepts = keepConcepts,
      includeDescendants = includeDescendants,
      cdmName = cdmName,
      dbms = dbms,
      writeSchema = writeSchema,
      extraTable = extraTable
    ))
  }
  if (is.null(pathJson)) {
    outputFolder <- testthat::test_path(
      "testCases"
    )
    if (dir.exists(outputFolder)) {
      pathJson <- outputFolder
    } else {
      cli::cli_abort(
        message = c(
          "x" = "testCases not found"
        )
      )
    }
  }
  checkmate::assertClass(
    pathJson,
    "character"
  )
  checkmate::assertDirectoryExists(
    pathJson
  )
  if (identical(list.files(pathJson), character(0))) {
    cli::cli_abort(
      message = c(
        "x" = "Directory empty",
        "i" = "Provide unit test definitions"
      )
    )
  }
  testFiles <- list.files(
    pathJson,
    pattern = ".json"
  )
  if (is.null(testName)) {
    testName <- testFiles[1]
  } else {
    checkmate::checkClass(
      testName,
      "character"
    )
    testName <- paste0(
      testName,
      ".json"
    )
  }
  fileName <- file.path(
    pathJson,
    testName
  )
  checkmate::assertFileExists(fileName)
  json <- paste(readLines(fileName, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  validatePatientJson(json, cdmVersion, extraTable, forLoad = TRUE)
  jsonData <- jsonlite::parse_json(json, simplifyVector = TRUE)

  if (!dir.exists(Sys.getenv("TESTGENERATOR_DIR"))) {
    cli::cli_abort(
      "Set the `TESTGENERATOR_DIR` environment variable in your .Renviron file."
    )
  }
  ## Vocabulary selection ------------------------------------------------------
  cdmVersionFileName <- stringr::str_remove(cdmVersion, "\\.")
  emptyCdmName <- glue::glue(
      "empty_cdm_{cdmVersionFileName}_{vocabulary}"
    )
  if (emptyCdmName %in% availableLocalVocabs()) {
    cli::cli_alert_info(
      text = glue::glue(
        "Vocabulary '{vocabulary}' available in cloud storage"
        )
      )
  } else if (emptyCdmName %in% availableOnlineVocabs()) {
    cli::cli_alert_info(
      text = glue::glue(
        "Vocabulary '{vocabulary}' available in cloud storage"
        )
      )
    emptyCdmName <- glue::glue(
      "empty_cdm_{cdmVersionFileName}_{vocabulary}"
    )
    downloadTestData(
      datasetName = emptyCdmName,
      pathToData = Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      overwrite = TRUE
    )
  } else if (dir.exists(vocabulary)) {
    emptyCdmName <- updateVocab(
      vocabPath = vocabulary,
      cdmVersion = cdmVersion
    )
  } else {
    cli::cli_alert(
      text = c(
        "x" = "No vocabulary '{vocabulary}' could be found",
        "i" = "Downloading the latest vocabulary available {latestVocab(cdmVersion)} from cloud storage for cdm v{cdmVersion}"
      )
    )
    emptyCdmName <- glue::glue(
      "empty_cdm_{cdmVersionFileName}_{latestVocab(cdmVersion)}"
    )
    downloadTestData(
      datasetName = emptyCdmName,
      pathToData = Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      overwrite = TRUE
    )
  }
  # Load empty cdm --------------------------------------------------------------
  conn <- DBI::dbConnect(
    duckdb::duckdb(
      connectEmptyCdm(
        emptyCdmName = emptyCdmName,
        cdmVersion = cdmVersion
      )
    )
  )
  cdm <- CDMConnector::cdmFromCon(
    con = conn,
    cdmSchema = "main",
    writeSchema = "main",
    cdmName = cdmName,
    cdmVersion = cdmVersion
  )

  expectedTables <- omopgenerics::omopTables(version = cdmVersion)
  currentTables <- names(jsonData)
  nonStandardTables <- setdiff(
    currentTables,
    expectedTables
  )
  if (length(nonStandardTables) > 0) {
    cli::cli_alert_info(
      glue::glue(
        "Non-standard table(s) in test data: {glue::glue_collapse(nonStandardTables, sep = ', ', last = ' and ')}"
      )
    )
  }
  standardTables <- setdiff(
    currentTables,
    nonStandardTables
  )
  cli::cli_alert_success(
    glue::glue(
      "Standard table(s) in test data: {glue::glue_collapse(standardTables, sep = ', ', last = ' and ')}"
    )
  )

  missing <- setdiff(standardTables, DBI::dbListTables(conn))
  if (length(missing)) {
    CDMConnector::cdmDisconnect(cdm)
    cli::cli_abort("Tables missing from the empty CDM: {.val {missing}}.")
  }
  for (tableName in standardTables) {
    patientData <- jsonData[[tableName]]
    if (length(patientData) == 0L) next
    DBI::dbAppendTable(conn, tableName, patientData)
  }

  for (tableName in nonStandardTables) {
    if (length(jsonData[[tableName]]) == 0L) next
    patientData <- as.data.frame(
      jsonData[[tableName]]
    )
    cdm <- omopgenerics::insertTable(
      cdm,
      tableName,
      patientData,
      overwrite = TRUE,
      temporary = FALSE
    )
  }

  cli::cli_alert_success(
    "Patients pushed to blank CDM successfully"
  )
  return(cdm)
}
