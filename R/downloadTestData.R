#' Download Test Data Files
#'
#' @param datasetName The data set name. Available sets can be retrieved from
#' `TestGenerator::availableTestData()` 
#' @param pathToData The path where the test data will be stored
#' @param overwrite Control whether the existing archive file will be overwritten should it already exist.
#' @return
#' Invisibly returns the destination if the download was successful.
#'
#' @importFrom utils download.file
#'
#' @examples
#' \dontrun{
#' downloadTestData(pathToData = tempdir())
#' }
#' @export
downloadTestData <- function(
  datasetName = "empty_cdm_54_v20260227",
  pathToData = Sys.getenv("TESTGENERATOR_DIR"),
  overwrite = FALSE
) {
  checkmate::assertChoice(
    datasetName,
    choices = availableTestData()
  )
  zipFileName <- paste(
    datasetName,
    "zip",
    sep = "."
  )
  zipFilePath <- file.path(
    pathToData,
    zipFileName
  )
  if (file.exists(zipFilePath)) {
    if (isFALSE(overwrite)) {
      rlang::inform(
        glue::glue(
          "Dataset already exists ({zipFilePath})\n Specify `overwrite = TRUE` to overwrite existing zip archive"
        )
      )
      return(invisible())
    }
  }
  if (is.null(pathToData) || is.na(pathToData) || pathToData == "") {
    stop("The pathToData argument must be specified. Consider setting the TESTGENERATOR_DIR environment variable, for example in the .Renviron file.")
  }
  if (!dir.exists(pathToData)) {
    dir.create(
      pathToData,
      recursive = TRUE
      )
    }
  if (datasetName == "mimicIV") {
    remoteResource <- "https://physionet.org/static/published-projects/mimic-iv-demo-omop/mimic-iv-demo-data-in-the-omop-common-data-model-0.9.zip"
  } else {
    remoteResource <- glue::glue(
      "https://testgeneratordata.blob.core.windows.net/testgenerator-data/{datasetName}.zip"
    )
  }

  tempZip <- tempfile(tmpdir = pathToData, fileext = ".zip")
  on.exit(unlink(tempZip), add = TRUE)

  status <- withr::with_options(
    list(timeout = 1000000),
    download.file(
      url = remoteResource,
      destfile = tempZip,
      mode = "wb"
    )
  )
  if (status != 0L) {
    cli::cli_abort("Failed to download {datasetName} from {remoteResource}.")
  }

  fs::file_move(tempZip, zipFilePath)
  invisible(zipFilePath)
}

availableTestData <- function() {
  c("empty_cdm_54_v20260227_complete",
    "empty_cdm_54_v20260227_cancermodifier_omopgeneric",
    "empty_cdm_54_v20260227",
    "empty_cdm_53_v20220622",
    "mimicIV"
  )
}
