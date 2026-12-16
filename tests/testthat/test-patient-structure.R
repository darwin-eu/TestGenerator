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
