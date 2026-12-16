test_that("the example workbooks use CDM 5.4 columns", {
  skip_if_not_installed("readxl")
  examples <- system.file("extdata", package = "TestGenerator", mustWork = TRUE)
  files <- c(
    list.files(examples, pattern = "\\.xlsx$", full.names = TRUE),
    list.files(test_path(), pattern = "\\.xlsx$", full.names = TRUE)
  )
  for (file in files) {
    tables <- checkTablesColumns("5.4", file, extraTable = TRUE)
    for (name in setdiff(names(tables), "pregnancy")) {
      expected <- omopgenerics::omopColumns(table = name, version = "5.4")
      expect_true(all(names(tables[[name]]) %in% expected), info = paste(file, name))
    }
  }
})

test_that("the ICU workbook preserves admission, discharge and parent visit fields", {
  skip_if_not_installed("readxl")
  path <- withr::local_tempdir()
  readPatients(test_path("icu_sample_population.xlsx"), "icu", path)
  patients <- jsonlite::read_json(file.path(path, "icu.json"), simplifyVector = TRUE)
  expect_equal(nrow(patients$person), 8L)
  expect_setequal(patients$visit_occurrence$admitted_from_concept_id, c(8870, 8717))
  expect_setequal(patients$visit_occurrence$discharged_to_concept_id, c(581476, 4216643))
  expect_equal(patients$visit_detail$parent_visit_detail_id, rep(0, 15))
})
