test_that("Convert dates from vocabulary", {
  skip_if_not_installed("arrow")
 file.path(
    testthat::test_path(
      "vocabData",
      "CONCEPT_CPT4.csv"
    )
  ) |> 
   normalizePath() |>
   arrow::read_delim_arrow(
    delim = ","
  ) |> 
   convertVocabDates() |> 
   pull(valid_start_date) |> 
   expect_equal(
    as.Date(
      c("2015-05-11",
        "1970-01-01",
        "2004-03-31",
        "1970-01-01",
        "1970-01-01",
        "2004-03-31", 
        "2004-03-31",
        "2018-05-01",
        "1970-01-01",
        "1970-01-01")
      )
  )
  # To slice a sample from vocab file
  # file.path(
  #   testthat::test_path(
  #     "vocabularies",
  #     "tempNewVocabDir",
  #     "CONCEPT_CPT4.csv"
  #   )
  # ) |> 
  #   normalizePath() |>
  #     arrow::read_delim_arrow(
  #       delim = "\t"
  #     ) |> 
  #   dplyr::slice_head(n = 10) |> 
  #   arrow::write_csv_arrow(
  #     sink = file.path(
  #       testthat::test_path(
  #         "vocabData",
  #         "CONCEPT_CPT4.csv"
  #       )
  #     )
  #   )
})

test_that("CDM emptied", {
  skip("manual test")
  conn <- DBI::dbConnect(duckdb::duckdb(CDMConnector::eunomiaDir("synthea-allergies-10k")))
  cdm <- CDMConnector::cdmFromCon(conn, cdmSchema = "main", writeSchema = "main")
  cdm <- truncateCdmTables(cdm = cdm, con = conn)
  expect_equal(class(cdm), "cdm_reference")
  countPerson <- DBI::dbGetQuery(conn, "SELECT COUNT(*) FROM person")
  expect_equal(countPerson[[1]], 0)
  DBI::dbDisconnect(conn, shutdown = TRUE)
})
