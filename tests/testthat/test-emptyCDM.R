test_that("connectEmptyCdm builds a DuckDB database from a local archive", {
  skip_if_not_installed("zip")
  cache <- withr::local_tempdir()
  withr::local_envvar(c(TESTGENERATOR_DIR = cache))

  dataset <- "empty_cdm_54_v20260227"
  fixtureDir <- system.file(
    "cdmTableSpecifications", "emptycdm_5.4",
    package = "TestGenerator", mustWork = TRUE
  )
  zip::zipr(
    zipfile = file.path(cache, paste0(dataset, ".zip")),
    files = "person.parquet",
    root = fixtureDir
  )

  databaseFile <- connectEmptyCdm(emptyCdmName = dataset, cdmVersion = "5.4")
  withr::defer(unlink(databaseFile))

  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = databaseFile, read_only = TRUE)
  withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))

  expect_true(DBI::dbExistsTable(con, "person"))
})
