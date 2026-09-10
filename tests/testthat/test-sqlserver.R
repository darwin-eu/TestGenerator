test_that("Patients to CDM SQLSERVER and check cdm reference has attributes", {
  skip_on_cran()
  skip_if(Sys.getenv("SQLSERVER_SERVER") == "")
  skip_if(Sys.getenv("SQLSERVER_DBNAME") == "")
  skip_if(Sys.getenv("SQLSERVER_USER") == "")
  skip_if(Sys.getenv("SQLSERVER_PASSWORD") == "")
  skip_if(Sys.getenv("SQLSERVER_PORT") == "")
  cdm <- NULL
  on.exit({
    if (!is.null(cdm)) {
      TestGenerator::cleanupTestCdm(cdm)
    }
  }, add = TRUE)
  cdmVersion <- "5.4"
  filePath <- testthat::test_path(
    "test_cdm_data_pregnancy.xlsx"
    )
  TestGenerator::readPatients(
    filePath = filePath,
    testName = "pregnancy",
    outputPath = NULL,
    extraTable = TRUE
  )
  # Test no error in connection
  expect_no_error(
    cdm <- TestGenerator::patientsCDM(
      pathJson = NULL,
      testName = "pregnancy",
      cdmVersion = cdmVersion,
      vocabulary = "v20260227_complete",
      trimming = TRUE,
      dbms = "sqlserver",
      cdmName = "cdm"
    )
  )

  attr(cdm, "cdm_schema") |>
    stringr::str_detect(
      "testgenerator"
      ) |>
    expect_true()

  expect_no_error({
    cdm$cohort <- CohortConstructor::conceptCohort(
      cdm = cdm,
      conceptSet = list(a = 44500984L),
      name = "cohort")
  })

  cdm$cohort |>
    dplyr::collect() |>
    nrow() |>
    expect_equal(2)

})

test_that("Patients to CDM SQLSERVER trimming FALSE complete vocab to db", {
  skip_on_cran()
  skip_if(Sys.getenv("SQLSERVER_SERVER") == "")
  skip_if(Sys.getenv("SQLSERVER_DBNAME") == "")
  skip_if(Sys.getenv("SQLSERVER_USER") == "")
  skip_if(Sys.getenv("SQLSERVER_PASSWORD") == "")
  skip_if(Sys.getenv("SQLSERVER_PORT") == "")
  cdm <- NULL
  on.exit({
    if (!is.null(cdm)) {
      TestGenerator::cleanupTestCdm(cdm)
    }
  }, add = TRUE)
  cdmVersion <- "5.4"
  filePath <- testthat::test_path(
    "test_cdm_data_pregnancy.xlsx"
    )
  TestGenerator::readPatients(
    filePath = filePath,
    testName = "pregnancy",
    outputPath = NULL,
    extraTable = TRUE
  )
  # Test no error in connection
  expect_no_error(
    cdm <- TestGenerator::patientsCDM(
      pathJson = NULL,
      testName = "pregnancy",
      cdmVersion = cdmVersion,
      vocabulary = "v20260227_complete",
      trimming = FALSE,
      dbms = "sqlserver",
      cdmName = "cdm"
    )
  )

  attr(cdm, "cdm_schema") |>
    stringr::str_detect(
      "testgenerator"
      ) |>
    expect_true()

  expect_no_error({
    cdm$cohort <- CohortConstructor::conceptCohort(
      cdm = cdm,
      conceptSet = list(a = 44500984L),
      name = "cohort")
  })

  cdm$cohort |>
    dplyr::collect() |>
    nrow() |>
    expect_equal(2)

})
