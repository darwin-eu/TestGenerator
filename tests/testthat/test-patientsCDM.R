test_that("download complete vocab successful", {
  skip_on_cran()
  skip_if_not_installed("CodelistGenerator")
  testgenerator_dir <- Sys.getenv(
    "TESTGENERATOR_DIR"
  )
  ## FROM ATHENA ----------
  latestVocabFile <- file.path(
      Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      "empty_cdm_54_v20260227_complete.zip"
    )
  ## Delete local versions to perform test ---------
  unlink(latestVocabFile)
  latestVocabFileDuckdb <- file.path(
      Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      "empty_cdm_54_v20260227_complete.duckdb"
    )
  ## Delete local versions to perform test ---------
  unlink(latestVocabFileDuckdb)
  ## EXECUTION -----------
  testName <- "cancer_modifier_stages"
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    vocabulary = "v20260227_complete",
  )
  CodelistGenerator::vocabularyVersion(cdm) |> 
    expect_equal("v5.0 27-FEB-26")
  cdm$vocabulary |> 
    pull(vocabulary_name) |> 
    expect_contains(
      c("Diagnostic Modifiers of Cancer (OMOP)",
        "OMOP Genomic vocabulary of known variants involved in disease")
    )
  cdm$stages <- CohortConstructor::conceptCohort(
    cdm,
    conceptSet = list(
      cancer_stage = c(
        1635160L,
        1635187L,
        1633469L,
        1634637L
    )
    ),
    name = "stages"
  )
  cdm$stages |> 
    collect() |> 
    pull(subject_id) |> 
    unique() |>  
    expect_length(4)

  # If changing the vocabulary, no counts in stages cohorts
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    vocabulary = "v20260227_complete"
  )
  cdm$stages <- CohortConstructor::conceptCohort(
    cdm,
    conceptSet = list(
      cancer_stage = c(
        1635160L,
        1635187L,
        1633469L,
        1634637L
    )
    ),
    name = "stages"
  )
  cdm$stages |> 
    collect() |> 
    pull(subject_id) |> 
    unique() |>  
    expect_length(4)
})

test_that("checkTablesColumns function works csv with test data", {
  filePath <- testthat::test_path("test_cdm_data.xlsx")
  checkmate::assertCharacter(filePath)
  checkmate::assertFileExists(filePath)
  cdmVersion <- "5.4"
  listPatientTables <- checkTablesColumns(cdmVersion, filePath, extraTable = FALSE)

  expect_in(names(listPatientTables), c("person", "observation_period", "condition_occurrence", "pregnancy",
                                        "measurement", "drug_exposure", "visit_detail", "visit_occurrence",
                                        "procedure_occurrence", "device_exposure", "observation", "note",
                                        "death", "note_nlp", "specimen", "fact_relationship"))
})

test_that("checkTablesColumns function works csv with test data - some tables and columns in uppercase", {
  filePath <- testthat::test_path("test_cdm_data_uppercase.xlsx")
  checkmate::assertCharacter(filePath)
  checkmate::assertFileExists(filePath)
  cdmVersion <- "5.4"
  listPatientTables <- checkTablesColumns(cdmVersion, filePath, extraTable = FALSE)

  expect_in(names(listPatientTables), c("person", "observation_period", "condition_occurrence", "drug_exposure"))

  lapply(names(listPatientTables), FUN = function(tableName) {
    expect_true(identical(colnames(listPatientTables[[tableName]]), tolower(colnames(listPatientTables[[tableName]]))))
  })
})

test_that("checkTablesColumns function works csv with table 'pregnancy'", {
  filePath <- testthat::test_path("test_cdm_data_pregnancy.xlsx")
  checkmate::assertCharacter(filePath)
  checkmate::assertFileExists(filePath)
  cdmVersion <- "5.4"
  listPatientTables <- checkTablesColumns(cdmVersion, filePath, extraTable = TRUE)

  expect_in(names(listPatientTables), c("person", "observation_period", "condition_occurrence", "pregnancy",
                                        "measurement", "drug_exposure", "visit_detail", "visit_occurrence",
                                        "procedure_occurrence", "device_exposure", "observation", "note",
                                        "death", "note_nlp", "specimen", "fact_relationship"))
})

test_that("checkTablesColumns function works csv with table 'pregnancy'", {
  filePath <- testthat::test_path("test_cdm_data_pregnancy.xlsx")
  checkmate::assertCharacter(filePath)
  checkmate::assertFileExists(filePath)
  cdmVersion <- "5.4"

  expect_error(checkTablesColumns(cdmVersion, filePath, extraTable = FALSE))
})

test_that("checkTablesColumns function works csv", {
  filePath <- testthat::test_path("test_cdm_data_pregnancy.xlsx")
  checkmate::assertCharacter(filePath)
  checkmate::assertFileExists(filePath)
  cdmVersion <- "5.4"
  expect_error(checkTablesColumns(cdmVersion, filePath, extraTable = "pregnancys"))
})

test_that("fileColumnCheck function works", {
  filePath <- testthat::test_path("mimic_sample")
  cdmVersion <- "5.3"
  listPatientTables <- fileColumnCheck(
    filePath,
    cdmVersion
  )
  expect_equal(
    names(listPatientTables),
    c("condition_occurrence",
      "drug_exposure",
      "measurement",
      "observation_period",
      "person",
      "visit_detail",
      "visit_occurrence")
  )
})

test_that("Reading patients XLSX and JSON creation for pregnancy", {
  filePath <- testthat::test_path("testPatientsRSV.xlsx")
  # outputPath <- file.path(tempdir(), "test1")
  # dir.create(outputPath)

  # outputPath explicitly NULL to create the testCases in the testthat folder
  readPatients.xl(filePath = filePath, outputPath = NULL, extraTable = FALSE)
  expect_true(file.exists(file.path(testthat::test_path("testCases"), "test.json")))
})

test_that("Reading patients XLSX and JSON creation", {
  filePath <- testthat::test_path("test_cdm_data_pregnancy.xlsx")
  # outputPath <- file.path(tempdir(), "test1")
  # dir.create(outputPath)

  # outputPath explicitly NULL to create the testCases in the testthat folder
  readPatients.xl(filePath = filePath, testName = "pregnancy", outputPath = NULL, extraTable = TRUE)
  expect_true(file.exists(file.path(testthat::test_path("testCases"), "pregnancy.json")))
})

test_that("Patients to CDM xlsx function", {
  skip_on_cran()
  filePath <- testthat::test_path("testPatientsRSV.xlsx")
  TestGenerator::readPatients.xl(
    filePath = filePath,
    outputPath = NULL
  )
  cdm <- TestGenerator::patientsCDM(
    pathJson = NULL,
    testName = "pregnancy"
  )
  expect_equal(
    class(cdm),
    "cdm_reference"
  )
  number_persons <- cdm[["person"]] %>% dplyr::pull(person_id)
  expect_equal(length(number_persons), 18)
  duckdb::duckdb_shutdown(duckdb::duckdb())
})

test_that("Patients to CDM xlsx function pregnancy extra table", {
  skip_on_cran()
  filePath <- testthat::test_path("test_cdm_data_pregnancy.xlsx")
  TestGenerator::readPatients.xl(filePath = filePath, testName = "pregnancy", outputPath = NULL, extraTable = TRUE)
  cdm <- TestGenerator::patientsCDM(pathJson = NULL, testName = "pregnancy")
  expect_equal(class(cdm), "cdm_reference")
  expect_equal(cdm$pregnancy %>% colnames(), c("pregnancy_occurrence_id", "person_id", "pregnancy_concept_id", "pregnancy_start_date"))
  number_persons <- cdm[["person"]] %>% dplyr::pull(person_id)
  expect_equal(length(number_persons), 18)
  duckdb::duckdb_shutdown(duckdb::duckdb())
})

test_that("Read patients empty tables xl", {
  skip_on_cran()
  filePath <- testthat::test_path("test_cdm_data.xlsx")
  TestGenerator::readPatients.xl(filePath = filePath, outputPath = NULL)
  cdm <- TestGenerator::patientsCDM(pathJson = NULL, testName = "test")
  expect_equal(class(cdm), "cdm_reference")
  number_persons <- cdm[["person"]] %>% dplyr::pull(person_id)
  expect_equal(length(number_persons), 18)
  duckdb::duckdb_shutdown(duckdb::duckdb())
})

test_that("Read patients empty xl", {
  skip_on_cran()
  filePath <- testthat::test_path("test_cdm_data.xlsx")
  TestGenerator::readPatients.xl(filePath = filePath, outputPath = NULL)
  cdm <- TestGenerator::patientsCDM(pathJson = NULL, testName = "test")
  expect_equal(class(cdm), "cdm_reference")
  number_persons <- cdm[["person"]] %>% dplyr::pull(person_id)
  expect_equal(length(number_persons), 18)
  duckdb::duckdb_shutdown(duckdb::duckdb())
})

test_that("Reading sample MIMIC patients CSV files and JSON creation", {
  filePath <- testthat::test_path("mimic_sample")
  outputPath <- testthat::test_path("testCases")
  # outputPath <- file.path(tempdir(), "test1")
  # dir.create(outputPath)
  readPatients.csv(
    filePath = filePath,
    testName = "mimic_sample",
    outputPath = NULL,
    cdmVersion = "5.3"
    )
  expect_true(file.exists(file.path(outputPath, "mimic_sample.json")))
  # unlink(outputPath, recursive = TRUE)
})

test_that("Reading MIMIC patients CSV files and JSON creation", {
  skip_on_cran()
  pathToData <- tempdir()
  pathToZipFile <- downloadTestData(
    datasetName = "mimicIV",
    pathToData = pathToData,
    overwrite = TRUE
  )
  if (!is.null(pathToZipFile)) {
    unzip(
      pathToZipFile,
      exdir = pathToData
    )
    filePath <- file.path(
      pathToData,
      "mimic-iv-demo-data-in-the-omop-common-data-model-0.9",
      "1_omop_data_csv"
    )
    outputPath <- file.path(
      tempdir(),
      "test1"
    )
    dir.create(outputPath)
    testName <- "test"
    cdmVersion <- "5.3"
    readPatients.csv(
      filePath = filePath,
      testName = testName,
      outputPath = outputPath,
      cdmVersion = cdmVersion
    )
    expect_true(
      file.exists(
        file.path(
          outputPath,
          "test.json"
        )
      )
    )
    unlink(outputPath, recursive = TRUE)
  }
})

test_that("Mimic data Patients to CDM function", {
  skip_on_cran()
  pathToData <- tempdir()
  cdmVersion <- "5.3"
  pathToZipFile <- downloadTestData(
    datasetName = "mimicIV",
    pathToData = pathToData,
    overwrite = TRUE
  )
  if (file.exists(pathToZipFile)) {
    unzip(
      pathToZipFile,
      exdir = pathToData
    )
    filePath <- file.path(
      pathToData,
      "mimic-iv-demo-data-in-the-omop-common-data-model-0.9",
      "1_omop_data_csv"
    )
    outputPath <- file.path(
      tempdir(),
      "test1"
    )
    dir.create(outputPath)
    testName <- "test"
    readPatients.csv(
      filePath = filePath,
      testName = testName,
      outputPath = outputPath,
      cdmVersion = cdmVersion,
      reduceLargeIds = TRUE
    )
    cdmName <- "myCDM"
    cdm <- TestGenerator::patientsCDM(
      pathJson = outputPath,
      testName = "test",
      cdmName = cdmName,
      cdmVersion = "5.3"
    )
    expect_equal(
      class(cdm),
      "cdm_reference"
    )
    number_persons <- cdm[["person"]] %>%
      dplyr::pull(person_id) %>%
      length()
    expect_equal(
      number_persons,
      100
    )
    expect_equal(
      CDMConnector::cdmName(cdm),
      cdmName
    )
    unlink(
      outputPath,
      recursive = TRUE
    )
    duckdb::duckdb_shutdown(
      duckdb::duckdb()
    )
  }
})

test_that("convert ids function", {
  pathToData <- tempdir()
  cdmVersion <- "5.3"
  pathToZipFile <- downloadTestData(
    datasetName = "mimicIV",
    pathToData = pathToData,
    overwrite = TRUE
  )
  if (!is.null(pathToZipFile)) {
    unzip(
      pathToZipFile,
      exdir = pathToData
    )
    filePath <- file.path(
      pathToData,
      "mimic-iv-demo-data-in-the-omop-common-data-model-0.9",
      "1_omop_data_csv"
    )
    cdmTables <- fileColumnCheck(
      filePath,
      cdmVersion
    )
    cdmTables <- convertIds(
      cdmTables
    )
    measurement_ids <- cdmTables$measurement %>%
      pull(measurement_id)
    expect_equal(
      measurement_ids,
      seq(1, length(measurement_ids))
    )
    unlink(
      pathToData,
      recursive = TRUE
    )
    unlink(
      filePath,
      recursive = TRUE
    )
    duckdb::duckdb_shutdown(duckdb::duckdb())
  }
})

test_that("rsv patients", {
  testName <- "general_population"
  # ----------------------------------------------------
  patientGenerator <- PatientGenerator::patientChat$new(
    model = "gpt-5.6-luna",
    PET = TRUE
  )
  patientGenerator$prompt(
    '## RSV vaccine use in general population (Objective 1)
      Person 1:
        - Observation period: 2023-06-01 – 2025-12-31 ["a classic numerator"]
        - Age: 58 years old in 2023
        - Gender: female
        - RSV vaccine, Arexvy: 2024-06-01 (drug_concept_id: 1201561) as drug_exposure
      Person 2:
        - Observation period: 2022-06-01 – 2024-07-31 ["a classic NON numerator"]
        - Age: 65 years old in 2023
        - Gender: male
        - No RSV vaccine
      Person 3:
        - Observation period: 2023-12-01 – 2024-05-31 [test "present at 1 day in the dataset"]
        - Age: 30 years old in 2023
        - Gender: female
        - RSV vaccine, Abrysvo: 2023-11-01 (drug_concept_id: 747756) as drug_exposure
      Person 4:
        - Observation period: 2023-06-01 – 2025-10-31 [test age inclusion criteria]
        - Age: 16 years old in 2023
        - Gender: male
        - RSV vaccine, mResvia: 2024-06-01 (drug_concept_id: 1735775) as drug_exposure
      Person 5:
        - Observation period: 2023-08-01 – 2025-07-31 [test age group for stratification]
        - Age: 29 years old in 2023
        - Gender: male
        - RSV vaccine, Arexvy: 2024-07-01 (drug_concept_id: 1201561) as drug_exposure
      Person 6:
        - Observation period: 2023-08-01 – 2025-12-31 [test individuals with >1 vaccination]
        - Age: 63 years old in 2023
        - Gender: male
        - RSV vaccine, Arexvy: 2024-07-01 (drug_concept_id: 1201561) as drug_exposure
        - RSV vaccine, Arexvy: 2025-10-01 (drug_concept_id: 1201561) as drug_exposure'
  )
  patientGenerator$save(
    name = testName
  )
  # -----------------------------------------------------
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    cdmVersion = "5.4"
  )

})
