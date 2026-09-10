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
#' @importFrom arrow read_delim_arrow read_parquet write_parquet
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
  vocabLabel <- getVocabLabel()
  newVocabZipFile <- file.path(
      testgenerator_dir,
      glue::glue(
        "empty_cdm_{cdmVersionFileFormat}_{newVocabVersion}_{vocabLabel}.zip"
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

getVocabLabel <- function() {
  label <- readline(
    prompt = "Enter a label to identify the new vocabulary: "
  )
  if (label != "") {
    underscore_label <- paste0(
      "_",
      label
    ) 
  } else {
    underscore_label <- ""
  }
  return(underscore_label)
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

availableOnlineVocabs <- function() {
  c("empty_cdm_54_v20260227_complete",
    "empty_cdm_54_v20260227_cancermodifier_omopgenomic",
    "empty_cdm_54_v20260227")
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
      .data$vocabulary_name == "OMOP Standardized Vocabularies"
    ) |>
    dplyr::pull(
      .data$vocabulary_version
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
        # delim = ","
        delim = "\t"
      ) |> 
      convertVocabDates() 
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
