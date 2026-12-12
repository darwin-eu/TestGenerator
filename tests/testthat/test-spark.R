test_that("local Spark uploads the pregnancy CDM and builds the expected cohort", {
  skip_on_cran()
  skip_if(Sys.getenv("TESTGENERATOR_SPARK_DSN") == "", "Local Spark DSN is not configured")

  # Use a real local ODBC connection in place of Databricks workspace authentication.
  testthat::local_mocked_bindings(
    .check_remote_env_vars = function(dbms) invisible(NULL),
    .connect_databricks = function() DBI::dbConnect(
      odbc::odbc(), dsn = Sys.getenv("TESTGENERATOR_SPARK_DSN"), bigint = "numeric"
    ),
    .package = "TestGenerator"
  )
  vocabulary <- localPregnancyVocabulary()
  cdm <- TestGenerator::patientsCDM(testName = "pregnancy", vocabulary = vocabulary, dbms = "databricks")
  withr::defer(TestGenerator::cleanupTestCdm(cdm))
  expect_match(unname(attr(cdm, "cdm_schema")), "testgenerator")

  cdm$cohort <- CohortConstructor::conceptCohort(
    cdm, conceptSet = list(a = 44500984L), name = "cohort"
  )
  expect_equal(nrow(dplyr::collect(cdm$cohort)), 2L)
})
