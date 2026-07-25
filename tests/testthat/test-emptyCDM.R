test_that("It connects to the archived empty zip file", {
  unlink(
    file.path(
      Sys.getenv("TESTGENERATOR_DIR"),
      "empty_cdm_54_v20260227.duckdb"
    ),
    recursive = TRUE
  )
  databaseFile <- connectEmptyCdm(
    emptyCdmName = "empty_cdm_54_v20260227",
    cdmVersion = "5.4"
  )
  databaseFile |> 
    file.exists() |> 
    expect_true()
})
