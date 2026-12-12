test_that("Patients to CDM POSTGRESQL and check cdm reference has attributes", {
  skip_on_cran()
  skip_if(Sys.getenv("POSTGRESQL_SERVER") == "")
  skip_if(Sys.getenv("POSTGRESQL_DBNAME") == "")
  skip_if(Sys.getenv("POSTGRESQL_USER") == "")
  skip_if(Sys.getenv("POSTGRESQL_PASSWORD") == "")
  skip_if(Sys.getenv("POSTGRESQL_PORT") == "")
  skip_if_not_installed("RPostgres")
  skip_if_not_installed("CohortConstructor")
  cdm <- NULL
  on.exit({
    if (!is.null(cdm)) {
      TestGenerator::cleanupTestCdm(cdm)
    }
  }, add = TRUE) 
  cdmVersion <- "5.4"
  # Test no error in connection
  expect_no_error(
    cdm <- TestGenerator::patientsCDM(
      pathJson = NULL,
      testName = "pregnancy",
      cdmVersion = cdmVersion,
      vocabulary = "v20260227_complete",
      trimming = TRUE,
      dbms = "postgresql"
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

test_that("PostgreSQL uploads the entire fixture vocabulary with trimming disabled", {
  skip_on_cran()
  skip_if(Sys.getenv("POSTGRESQL_SERVER") == "")
  skip_if(Sys.getenv("POSTGRESQL_DBNAME") == "")
  skip_if(Sys.getenv("POSTGRESQL_USER") == "")
  skip_if(Sys.getenv("POSTGRESQL_PASSWORD") == "")
  skip_if(Sys.getenv("POSTGRESQL_PORT") == "")
  skip_if_not_installed("RPostgres")
  skip_if_not_installed("CohortConstructor")
  cdm <- NULL
  on.exit({
    if (!is.null(cdm)) {
      TestGenerator::cleanupTestCdm(cdm)
    }
  }, add = TRUE) 
  cdmVersion <- "5.4"
  vocabulary <- localPregnancyVocabulary()
  expect_no_error(
    cdm <- TestGenerator::patientsCDM(
      pathJson = NULL,
      testName = "pregnancy",
      cdmVersion = cdmVersion,
      vocabulary = vocabulary,
      trimming = FALSE,
      dbms = "postgresql"
    )
  )

  expect_setequal(dplyr::pull(cdm$concept, "concept_id"), c(44500984L, 1503297L))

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
