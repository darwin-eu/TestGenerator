#' Download Test Data Files
#'
#' @param datasetName The data set name. Available sets can be retrieved from
#' `TestGenerator::availableTestData()` 
#' @param cdmVersion The OMOP CDM version. This version will appear in the suffix of the data file,
#'  for example: synpuf_5.3.zip. Default: '5.3'
#' @param pathToData The path where the test data will be stored
#' @param overwrite Control whether the existing archive file will be overwritten should it already exist.
#' @return
#' Invisibly returns the destination if the download was successful.
#'
#' @importFrom utils download.file
#'
#' @examples
#' \donttest{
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
  
  if (!is.null(checkRemoteFileAvailable(remoteResource))) {
    pb <- cli::cli_progress_bar(
      format = "[:bar] :percent :elapsed",
      type = "download"
    )
    withr::with_options(
      list(
        timeout = 1000000
      ), {
      utils::download.file(
        url = remoteResource,
        destfile = zipFilePath,
        mode = "wb",
        method = "auto",
        quiet = FALSE,
        extra = list(
          progressfunction = function(
            downloaded,
            total
          ) {
            progress <- min(
              1,
              downloaded/total
            )
            cli::cli_progress_update(
              id = pb,
              set = progress
            )
          }
        )
      )
    })
    cli::cli_progress_done(
      id = pb
    )
    assertFileExists(zipFilePath)
  } 
  return(zipFilePath)
} 
availableTestData <- function() {
  c("empty_cdm_54_v20260227_complete",
    "empty_cdm_54_v20260227_cancermodifier_omopgeneric",
    "empty_cdm_54_v20260227",
    "empty_cdm_53_v20220622",
    "mimicIV"
  )
}
#' Check if a given remote file is available for download
#'
#' @param remoteFile a remote resource
#' @return NULL if the remote resource is not available, other "success"
checkRemoteFileAvailable <- function(remoteFile) {
  try_GET <- function(x, ...) {
    tryCatch(
      httr::GET(url = x, httr::timeout(100), ...),
      error = function(e) conditionMessage(e),
      warning = function(w) conditionMessage(w)
    )
  }
  is_response <- function(x) {
    class(x) == "response"
  }

  # First check internet connection
  if (!curl::has_internet()) {
    message("No internet connection.")
    return(NULL)
  }
  # Then try for timeout problems
  resp <- try_GET(remoteFile)
  if (!is_response(resp)) {
    message(resp)
    return(NULL)
  }
  # Then stop if status > 400
  if (httr::http_error(resp)) {
    httr::message_for_status(resp)
    return(NULL)
  }
  return("success")
}
  