test_that("empty_cdm_5.4.zip download", {
  skip_on_cran()
  pathToData <- file.path(
    tempdir(),
    "empty_cdm"
  ) 
  dir.create(pathToData)
  pathToZipFile <- downloadTestData(
    datasetName = "empty_cdm_54_v20260227",
    pathToData = pathToData,
    overwrite = TRUE
  )
  expect_true(
    file.exists(
      pathToZipFile
    )
  )
  unlink(pathToData, recursive = TRUE)
})

test_that("a failed PhysioNet transfer leaves the cached MIMIC-IV archive intact", {
  path <- withr::local_tempdir()
  archive <- file.path(path, "mimicIV.zip")
  writeLines("cached", archive)
  local_mocked_bindings(
    download.file = function(url, destfile, mode) {
      writeLines("partial", destfile)
      switch(outcome,
        interrupted = {
          warning("downloaded length != reported length")
          stop("download failed")
        },
        offline = stop("connection failed"),
        nonzero = 1L,
        invalidZip = 0L
      )
    }
  )

  for (outcome in c("interrupted", "offline", "nonzero", "invalidZip")) {
    expect_no_warning(
      expect_message(
        result <- downloadTestData("mimicIV", path, overwrite = TRUE),
        "mimicIV from PhysioNet"
      )
    )
    expect_null(result)
    expect_equal(list.files(path), "mimicIV.zip")
    expect_equal(readLines(archive), "cached")
  }
})

test_that("a changed MIMIC-IV archive is rejected and a valid retry succeeds", {
  skip_if_not_installed("zip")
  path <- withr::local_tempdir()
  root <- withr::local_tempdir()
  csv <- file.path(root, "1_omop_data_csv")
  dir.create(csv)
  writeLines(c("person_id", "1"), file.path(csv, "person.csv"))
  local_mocked_bindings(
    download.file = function(url, destfile, mode) {
      expect_match(url, "physionet.org", fixed = TRUE)
      zip::zipr(destfile, files = "1_omop_data_csv", root = root)
      0L
    }
  )

  expect_message(result <- downloadTestData("mimicIV", path), "missing")
  expect_null(result)
  expect_length(list.files(path), 0L)

  writeLines(c("measurement_id", "1"), file.path(csv, "measurement.csv"))
  archive <- downloadTestData("mimicIV", path)
  expect_equal(archive, file.path(path, "mimicIV.zip"))
  expect_true(file.exists(archive))
})
