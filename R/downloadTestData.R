#' Download Test Data Files
#'
#' @param datasetName The data set name. Available sets can be retrieved from
#' `TestGenerator::availableTestData()` 
#' @param pathToData The path where the test data will be stored
#' @param overwrite Control whether the existing archive file will be overwritten should it already exist.
#' @return
#' Invisibly returns the archive path on success or `NULL` if an existing
#' archive was kept. If the optional MIMIC-IV demo is unavailable or its
#' archive is invalid, reports the problem and invisibly returns `NULL`.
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

  tempZip <- tempfile(tmpdir = pathToData, fileext = ".zip")
  on.exit(unlink(tempZip), add = TRUE)

  if (datasetName == "mimicIV") {
    remoteResource <- "https://physionet.org/static/published-projects/mimic-iv-demo-omop/mimic-iv-demo-data-in-the-omop-common-data-model-0.9.zip"
    withr::local_options(list(timeout = max(300, getOption("timeout"))))

    # PhysioNet can interrupt a transfer even after returning HTTP 200.
    problem <- tryCatch({
      status <- download.file(url = remoteResource, destfile = tempZip, mode = "wb")
      if (status != 0L) {
        stop("Download returned status ", status, ".")
      }
      files <- utils::unzip(tempZip, list = TRUE)
      dataFiles <- basename(dirname(files$Name)) == "1_omop_data_csv" & files$Length > 0
      if (!all(c("person.csv", "measurement.csv") %in% basename(files$Name[dataFiles]))) {
        stop("The archive is missing the expected patient or measurement data.")
      }
      NULL
    }, warning = conditionMessage, error = conditionMessage)
    if (!is.null(problem)) {
      rlang::inform(paste("Could not download mimicIV from PhysioNet:", problem))
      return(invisible(NULL))
    }
  } else {
    remoteResource <- glue::glue(
      "https://testgeneratordata.blob.core.windows.net/testgenerator-data/{datasetName}.zip"
    )
    status <- withr::with_options(
      list(timeout = 1000000),
      download.file(url = remoteResource, destfile = tempZip, mode = "wb")
    )
    if (status != 0L) {
      cli::cli_abort("Failed to download {datasetName} from {remoteResource}.")
    }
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
