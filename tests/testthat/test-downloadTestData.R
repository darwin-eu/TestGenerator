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

test_that("mimicIV download", {
  pathToData <- file.path(
    tempdir(),
    "mimicIV"
  ) 
  dir.create(pathToData)
  pathToZipFile <- downloadTestData(
    datasetName = "mimicIV",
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
