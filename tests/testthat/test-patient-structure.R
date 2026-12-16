test_that("patientsCDM preserves the note_nlp offset", {
  vocabulary <- localPregnancyVocabulary()
  path <- withr::local_tempdir()
  patients <- list(
    person = data.frame(person_id = 1L),
    note_nlp = data.frame(note_nlp_id = 1L, offset = "12-20")
  )
  jsonlite::write_json(patients, file.path(path, "notes.json"))

  cdm <- patientsCDM(
    pathJson = path, testName = "notes", cdmVersion = "5.4",
    vocabulary = vocabulary, cdmName = "notes"
  )
  withr::defer(CDMConnector::cdmDisconnect(cdm))
  expect_equal(dplyr::collect(cdm$note_nlp)$offset, "12-20")
})

test_that("structural errors are reported before vocabulary lookup", {
  path <- withr::local_tempdir()
  withr::local_envvar(c(TESTGENERATOR_DIR = ""))
  load <- function(json, version = "5.4") {
    writeLines(json, file.path(path, "invalid.json"))
    patientsCDM(pathJson = path, testName = "invalid", cdmVersion = version)
  }
  expect_error(load('{"person":[{"year_of_birt":1980}]}'), "year_of_birt")
  expect_error(load('{"drug_exposur":[]}'), "drug_exposur")
  expect_error(load('{"episode":[]}', "5.3"), "episode")
  expect_error(load('{"episode":{"episode_id":5}}'), "array")
  expect_error(load('{"person":[1]}'), "object")
  expect_error(load('{"person":[{"person_id":2147483648}]}'), "32-bit")
})

test_that("faulty data survive a round trip through DuckDB", {
  vocabulary <- localPregnancyVocabulary()
  path <- withr::local_tempdir()
  writeLines('{
    "person": [{"person_id": 1, "year_of_birth": null}, {"person_id": 1}],
    "observation_period": [{
      "observation_period_id": 1, "person_id": 999,
      "observation_period_start_date": "2021-01-01",
      "observation_period_end_date": "2020-01-01"
    }],
    "episode": []
  }', file.path(path, "faulty.json"))

  cdm <- patientsCDM(
    pathJson = path, testName = "faulty", vocabulary = vocabulary, cdmName = "faulty"
  )
  withr::defer(CDMConnector::cdmDisconnect(cdm))
  people <- dplyr::collect(cdm$person)
  periods <- dplyr::collect(cdm$observation_period)
  expect_equal(people$person_id, c(1L, 1L))
  expect_true(all(is.na(people$year_of_birth)))
  expect_equal(periods$person_id, 999L)
  expect_gt(periods$observation_period_start_date, periods$observation_period_end_date)
  expect_equal(nrow(dplyr::collect(cdm$episode)), 0L)
})

test_that("Excel checks even unused columns before writing JSON", {
  skip_if_not_installed("openxlsx")
  skip_if_not_installed("readxl")
  path <- withr::local_tempdir()
  file <- file.path(path, "test.xlsx")
  openxlsx::write.xlsx(list(person = data.frame(year_of_birt = integer())), file)
  expect_error(readPatients(file, outputPath = path), "year_of_birt")
  expect_false(file.exists(file.path(path, "test.json")))
})

test_that("CSV reports unknown tables, unknown columns and incompatible types", {
  skip_if_not_installed("readr")
  path <- withr::local_tempdir()
  writeLines(c("person_id", "1"), file.path(path, "persn.csv"))
  expect_error(readPatients.csv(path, outputPath = path), "persn")
  file.rename(file.path(path, "persn.csv"), file.path(path, "person.csv"))
  writeLines("year_of_birt", file.path(path, "person.csv"))
  expect_error(readPatients.csv(path, outputPath = path), "year_of_birt")
  writeLines(c("person_id", "abc"), file.path(path, "person.csv"))
  expect_error(readPatients.csv(path, outputPath = path), "person_id")
  expect_false(file.exists(file.path(path, "test.json")))
})

test_that("a single CSV allows nulls and keeps a numeric ID precise enough to check", {
  skip_if_not_installed("readr")
  path <- withr::local_tempdir()
  file <- file.path(path, "PERSON.csv")
  writeLines(c("PERSON_ID", "1.00001"), file)
  expect_error(readPatients(file, outputPath = path), "person_id")
  writeLines(c("PERSON_ID", "1", "NA"), file)
  readPatients(file, outputPath = path)
  patients <- jsonlite::read_json(file.path(path, "test.json"))
  expect_equal(length(patients$person), 2L)
  expect_named(patients$person[[2]], "person_id")
  expect_null(patients$person[[2]]$person_id)
})

test_that("a malformed CSV row cannot overwrite an existing patient definition", {
  skip_if_not_installed("readr")
  path <- withr::local_tempdir()
  file <- file.path(path, "person.csv")
  json <- file.path(path, "test.json")
  writeLines('{"person":[]}', json)
  writeLines(c("person_id,year_of_birth", "1,2000", "2,2000,2020"), file)
  expect_error(suppressWarnings(readPatients(file, outputPath = path)), "person.csv")
  expect_identical(readLines(json), '{"person":[]}')
})

test_that("a sparse numeric CSV field retains values beyond the type sample", {
  skip_if_not_installed("readr")
  path <- withr::local_tempdir()
  file <- file.path(path, "measurement.csv")
  writeLines(c("person_id,operator_concept_id", rep("1,", 2000), "1,4172704", "1,"), file)
  readPatients.csv(path, outputPath = path)
  patients <- jsonlite::read_json(file.path(path, "test.json"), simplifyVector = TRUE)
  expect_equal(patients$measurement$operator_concept_id[2001], 4172704)
})

test_that("a named custom table survives Excel export and CDM injection", {
  skip_if_not_installed("openxlsx")
  skip_if_not_installed("readxl")
  vocabulary <- localPregnancyVocabulary()
  path <- withr::local_tempdir()
  file <- file.path(path, "patients.xlsx")
  openxlsx::write.xlsx(list(
    person = data.frame(person_id = 1L),
    test_group = data.frame(person_id = 1L, label = "case", unused = NA)
  ), file)

  expect_error(readPatients(file, outputPath = path), "test_group")
  readPatients(file, outputPath = path, extraTable = "test_group")
  expect_error(
    patientsCDM(pathJson = path, testName = "test", vocabulary = vocabulary),
    "test_group"
  )
  cdm <- patientsCDM(
    pathJson = path, testName = "test", vocabulary = vocabulary,
    cdmName = "groups", extraTable = "test_group"
  )
  withr::defer(CDMConnector::cdmDisconnect(cdm))
  groups <- dplyr::collect(cdm$test_group)
  expect_named(groups, c("person_id", "label"))
  expect_equal(groups$label, "case")
})
