test_that("patient definitions use the selected CDM version", {
  episodes <- '{"episode":[{"episode_id":1}],"episode_event":[]}'
  expect_no_error(validatePatientJson(episodes, "5.4"))
  expect_error(validatePatientJson(episodes, "5.3"), "episode")
  expect_error(validatePatientJson('{"drug_exposur":[]}', "5.4"), "drug_exposur")
  expect_error(
    validatePatientJson('{"person":[{"year_of_birt":1980}]}', "5.4"),
    "/person/0/year_of_birt"
  )
})

test_that("JSON tables are arrays of rows with unique field names", {
  expect_error(validatePatientJson('{"person":', "5.4"), "Invalid JSON")
  expect_error(validatePatientJson('[]', "5.4"), "object")
  expect_error(validatePatientJson('{"person":{}}', "5.4"), "array")
  expect_error(validatePatientJson('{"person":[1]}', "5.4"), "object")
  expect_error(validatePatientJson('{"person":[],"person":[]}', "5.4"), "Duplicate")
  expect_error(
    validatePatientJson('{"person":[{"person_id":1,"person_id":2}]}', "5.4"),
    "Duplicate"
  )
})

test_that("partial rows may contain nulls but must use CDM types", {
  expect_no_error(validatePatientJson('{"person":[{"person_id":null}]}', "5.4"))
  expect_error(validatePatientJson('{"person":[{"person_id":1.5}]}', "5.4"), "person_id")
  expect_error(validatePatientJson('{"person":[{"person_id":"abc"}]}', "5.4"), "person_id")
  expect_error(validatePatientJson('{"death":[{"death_date":"2022-02-31"}]}', "5.4"), "death_date")
  for (id in c("2147483648", "-2147483649")) {
    json <- sprintf('{"person":[{"person_id":%s}]}', id)
    expect_no_error(validatePatientJson(json, "5.4"))
    expect_error(validatePatientJson(json, "5.4", forLoad = TRUE), "32-bit")
  }
})

test_that("custom tables cannot override standard OMOP tables", {
  expect_no_error(validatePatientJson('{"pregnancy":[]}', "5.4", TRUE))
  expect_no_error(validatePatientJson('{"custom":[{"id":1}]}', "5.4", "custom"))
  expect_error(validatePatientJson('{"custom":[]}', "5.4"), "custom")
  expect_error(validatePatientJson('{"episode":[]}', "5.3", "episode"), "episode")
  expect_error(validatePatientJson('{"person":[{"typo":1}]}', "5.4", TRUE), "typo")
})

test_that("the supplied JSON fixtures follow their respective CDM versions", {
  fixtures <- c("cancer_modifier_stages", "general_population", "mimic_sample", "pregnancy", "test")
  for (name in fixtures) {
    version <- if (name == "mimic_sample") "5.3" else "5.4"
    file <- test_path("testCases", paste0(name, ".json"))
    json <- paste(readLines(file, warn = FALSE), collapse = "\n")
    expect_no_error(validatePatientJson(json, version, "pregnancy"))
  }
})
