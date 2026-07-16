test_that("empty_cdm_5.4.zip download", {
  pathToData <- file.path(
    tempdir(),
    "empty_cdm"
  ) 
  dir.create(pathToData)
  pathToZipFile <- downloadTestData(
    datasetName = "empty_cdm_5.4",
    cdmVersion = "5.4",
    pathToData = pathToData,
    overwrite = TRUE
  )
  expect_true(
    file.exists(
      pathToZipFile
    )
  )
  unlink(pathToData)
})

test_that("mimicIV download", {
  pathToData <- file.path(
    tempdir(),
    "mimicIV"
  ) 
  dir.create(pathToData)
  pathToZipFile <- downloadTestData(
    datasetName = "mimicIV",
    cdmVersion = "5.3",
    pathToData = pathToData,
    overwrite = TRUE
  )
  expect_true(
    file.exists(
      pathToZipFile
    )
  )
  unlink(pathToData)
})
