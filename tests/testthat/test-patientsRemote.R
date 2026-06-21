test_that("Patients to CDM version 5.4", {
  skip_on_cran()
  cdmVersion <- "5.4"
  filePath <- testthat::test_path("test_cdm_data_pregnancy.xlsx")
  TestGenerator::readPatients(filePath = filePath, testName = "pregnancy", outputPath = NULL, extraTable = TRUE)
  cdm <- TestGenerator::patientsCDM(pathJson = NULL, testName = "pregnancy", cdmVersion = cdmVersion)
  expect_equal(class(cdm), "cdm_reference")
  expect_equal(CDMConnector::snapshot(cdm) %>% dplyr::pull("cdm_version"), cdmVersion)
  duckdb::duckdb_shutdown(duckdb::duckdb())
})

test_that("remote database environment variables are checked by platform", {
  withr::local_envvar(c(
    SQLSERVER_SERVER = NA_character_,
    SQLSERVER_DBNAME = "database",
    SQLSERVER_PORT = "1433",
    SQLSERVER_USER = "user",
    SQLSERVER_PASSWORD = "password"
  ))

  expect_error(
    TestGenerator:::.check_remote_env_vars("sqlserver"),
    "SQLSERVER_SERVER"
  )
})

test_that("Databricks can be configured with only HTTP path", {
  withr::local_envvar(c(
    DATABRICKS_HOST = NA_character_,
    DATABRICKS_TOKEN = NA_character_,
    DATABRICKS_HTTPPATH = "sql/protocolv1/o/123/456",
    DATABRICKS_USER = NA_character_
  ))

  expect_no_error(TestGenerator:::.check_remote_env_vars("databricks"))
  expect_false(TestGenerator:::.databricks_use_odbc())
})

test_that("Databricks uses ODBC connection when all ODBC variables are set", {
  withr::local_envvar(c(
    DATABRICKS_HOST = "https://example.databricks.com",
    DATABRICKS_TOKEN = "token",
    DATABRICKS_HTTPPATH = "sql/protocolv1/o/123/456",
    DATABRICKS_USER = "user"
  ))

  expect_no_error(TestGenerator:::.check_remote_env_vars("databricks"))
  expect_true(TestGenerator:::.databricks_use_odbc())
})

test_that("Databricks accepts alternate HTTP path spelling", {
  withr::local_envvar(c(
    DATABRICKS_HOST = NA_character_,
    DATABRICKS_TOKEN = NA_character_,
    DATABRICKS_HTTPPATH = NA_character_,
    DATABRICS_HTTPPATH = "sql/protocolv1/o/123/456",
    DATABRICKS_USER = NA_character_
  ))

  expect_no_error(TestGenerator:::.check_remote_env_vars("databricks"))
  expect_identical(
    TestGenerator:::.databricks_http_path(),
    "sql/protocolv1/o/123/456"
  )
})

test_that("Databricks falls back only for SQLGetPrivateProfileString errors", {
  withr::local_envvar(c(
    DATABRICKS_HOST = "https://example.databricks.com",
    DATABRICKS_TOKEN = "token",
    DATABRICKS_HTTPPATH = "sql/protocolv1/o/123/456",
    DATABRICKS_USER = "user"
  ))

  testthat::local_mocked_bindings(
    odbc = function() "odbc-driver",
    databricks = function() "databricks-driver",
    .package = "odbc"
  )

  calls <- 0L
  testthat::local_mocked_bindings(
    dbConnect = function(...) {
      calls <<- calls + 1L
      if (calls == 1L) {
        stop("SQLGetPrivateProfileString failed", call. = FALSE)
      }
      list(drv = list(...)$drv)
    },
    .package = "DBI"
  )

  expect_identical(
    TestGenerator:::.connect_databricks()$drv,
    "databricks-driver"
  )
  expect_identical(calls, 2L)
})

test_that("Databricks does not fall back for other ODBC errors", {
  withr::local_envvar(c(
    DATABRICKS_HOST = "https://example.databricks.com",
    DATABRICKS_TOKEN = "token",
    DATABRICKS_HTTPPATH = "sql/protocolv1/o/123/456",
    DATABRICKS_USER = "user"
  ))

  testthat::local_mocked_bindings(
    odbc = function() "odbc-driver",
    .package = "odbc"
  )

  calls <- 0L
  testthat::local_mocked_bindings(
    dbConnect = function(...) {
      calls <<- calls + 1L
      stop("authentication failed", call. = FALSE)
    },
    .package = "DBI"
  )

  expect_error(
    TestGenerator:::.connect_databricks(),
    "authentication failed"
  )
  expect_identical(calls, 1L)
})
