test_that("a failed download can be retried without losing a cached archive", {
  pathToData <- withr::local_tempdir()
  dataset <- "empty_cdm_54_v20260227_complete"
  archive <- file.path(pathToData, paste0(dataset, ".zip"))
  failDownload <- TRUE
  downloads <- 0L

  local_mocked_bindings(
    download.file = function(url, destfile, mode) {
      downloads <<- downloads + 1L
      writeBin(if (failDownload) charToRaw("partial") else charToRaw("complete"), destfile)
      if (failDownload) 1L else 0L
    }
  )

  expect_error(downloadTestData(dataset, pathToData), "Failed to download")
  expect_length(list.files(pathToData), 0L)

  failDownload <- FALSE
  expect_equal(downloadTestData(dataset, pathToData), archive)
  expect_identical(readBin(archive, "raw", 20L), charToRaw("complete"))
  expect_equal(downloads, 2L)

  failDownload <- TRUE
  expect_error(downloadTestData(dataset, pathToData, overwrite = TRUE), "Failed to download")
  expect_equal(list.files(pathToData), basename(archive))
  expect_identical(readBin(archive, "raw", 20L), charToRaw("complete"))
})
