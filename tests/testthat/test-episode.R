test_that("patientsCDM exposes CDM 5.4 episodes and their event links", {
  vocabulary <- localPregnancyVocabulary()
  path <- withr::local_tempdir()
  patients <- list(
    person = data.frame(person_id = 1L),
    observation_period = data.frame(
      observation_period_id = 1L, person_id = 1L,
      observation_period_start_date = "2019-01-01",
      observation_period_end_date = "2022-12-31"
    ),
    condition_occurrence = data.frame(
      condition_occurrence_id = 901:902, person_id = 1L,
      condition_start_date = c("2020-03-01", "2020-04-01")
    ),
    episode = data.frame(
      episode_id = 501L, person_id = 1L, episode_start_date = "2020-03-01"
    ),
    episode_event = data.frame(
      episode_id = 501L, event_id = 901:902,
      episode_event_field_concept_id = 1147127L
    )
  )
  jsonlite::write_json(patients, file.path(path, "episodes.json"))

  cdm <- patientsCDM(
    pathJson = path, testName = "episodes",
    cdmVersion = "5.4", vocabulary = vocabulary, cdmName = "episodes"
  )
  withr::defer(CDMConnector::cdmDisconnect(cdm))

  episodes <- dplyr::collect(cdm$episode)
  events <- dplyr::collect(cdm$episode_event)
  expect_equal(episodes$person_id, 1L)
  expect_equal(episodes$episode_id, 501L)
  expect_equal(events$episode_id, c(501L, 501L))
  expect_equal(sort(events$event_id), 901:902)
  expect_equal(events$episode_event_field_concept_id, rep(1147127L, 2))
})
