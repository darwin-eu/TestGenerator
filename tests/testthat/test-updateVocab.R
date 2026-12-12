test_that("updateVocab by path complete", {
  skip_on_ci()
  skip_on_cran()
  skip_if_not_installed("CodelistGenerator")
  skip_if_not_installed("arrow")
  skip_if_not_installed("lubridate")
  skip_if_not_installed("zip")
  skip_if_not_installed("CohortConstructor")
  testgenerator_dir <- Sys.getenv(
    "TESTGENERATOR_DIR"
  )
  ## FROM ATHENA ----------
  newVocabZip <- testthat::test_path(
    "vocabularies",
    "v20260227_complete.zip"
  )
  tempNewVocabDir <- testthat::test_path(
    "vocabularies",
    "v20260227_complete"
  )
  zip::unzip(
    zipfile = newVocabZip,
    exdir = tempNewVocabDir,
    overwrite = TRUE
  )
  list.files(
    tempNewVocabDir,
    pattern = "CONCEPT.csv",
    full.names = TRUE
  ) |> 
    arrow::read_delim_arrow(
      delim = "\t"
      # delim = ","
    ) |> 
    pull(concept_id) |> 
    expect_contains(
        c(
          1635160L,
          1635187L,
          1633469L,
          1634637L
        )
    )
  latestVocabFile <- file.path(
      Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      "empty_cdm_54_v20260227_complete.zip"
    )
  ## Delete local versions to perform test ---------
  unlink(latestVocabFile)
  ## EXECUTION -----------
  testthat::with_mocked_bindings(
    getVocabLabel = function() "complete",
    {
      newVocabZipFile <- updateVocab(
        vocabPath = tempNewVocabDir,
        cdmVersion = "5.4"
      )
    },
    .package = "TestGenerator"
  )

  ## TEST ----------------
  expect_true(
    file.exists(
      latestVocabFile
    )
  )
  expect_true(
    file.exists(
      newVocabZipFile
    )
  )
  testName <- "cancer_modifier_stages"
  # patientGenerator <- PatientGenerator::patientChat$new(
  #   model = "gpt-5.4"
  # )  
  # patientGenerator$prompt(
  #   "Population (PERSON table):
  #     - 4 persons of various ages born between 1960 and 2000
  #     - 2 female, use gender_concept_id = 8532
  #     - 2 male, use gender_concept_id = 8507
  #   OBSERVATION_PERIOD:
  #     - Start date between date of birth each person and end of observation 2025-12-31
  #     - All persons have a period_type_concept_id with id: 32828
  #   CONDITION_OCCURRENCE:
  #     - The 4 patients from the PERSON table have bladder cancer with condition_concept_id: 196360
  #       - But only 2 of those patients had colorectal cancer with condition_concept_id: 40481902 before the index date of the first cancer
  #   MEASUREMENT:
  #     Cancer stage events will be recorded in a -90 day and 90 day around index date of cancer diagnosis
  #     Person 1
  #       - tnms_7th_edition_base (concept ID: 1635160) on 2012-01-01
  #     Person 2
  #       - tnms_7th_edition_base (concept ID: 1635187) on 2012-01-01
  #     -Person 3
  #       - tnms_7th_edition_base (concept ID: 1633469) on 2012-01-01
  #     -Person 4
  #       - tnms_7th_edition_base (concept ID: 1634637) on 2012-01-01       
  #       "
  # )
  # patientGenerator$save(
  #   name = testName
  # )
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    vocabulary = "v20260227_complete",
  )
  withr::defer(CDMConnector::cdmDisconnect(cdm))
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
  CDMConnector::cdmDisconnect(cdm)
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    vocabulary = "v20260227"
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
    expect_length(0)
  ## CLOSE --------------
  tempNewVocabDir |> 
    unlink(
      recursive = TRUE
    )
})

test_that("updateVocab by path", {
  skip_on_ci()
  skip_on_cran()
  skip_if_not_installed("CodelistGenerator")
  skip_if_not_installed("arrow")
  skip_if_not_installed("lubridate")
  skip_if_not_installed("zip")
  skip_if_not_installed("CohortConstructor")
  testgenerator_dir <- Sys.getenv(
    "TESTGENERATOR_DIR"
  )
  ## FROM ATHENA ----------
  newVocabZip <- testthat::test_path(
    "vocabularies",
    "v20260227_cancermodifier_omopgeneric.zip"
  )
  tempNewVocabDir <- testthat::test_path(
    "vocabularies",
    "v20260227_cancermodifier_omopgeneric"
  )
  zip::unzip(
    zipfile = newVocabZip,
    exdir = tempNewVocabDir,
    overwrite = TRUE
  )
  list.files(
    tempNewVocabDir,
    pattern = "CONCEPT.csv",
    full.names = TRUE
  ) |> 
    arrow::read_delim_arrow(
      delim = "\t"
      # delim = ","
    ) |> 
    pull(concept_id) |> 
    expect_contains(
        c(
          1635160L,
          1635187L,
          1633469L,
          1634637L
        )
    )
  latestVocabFile <- file.path(
      Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      "empty_cdm_54_v20260227_cancermodifier_omopgenomic.zip"
    )
  ## Delete local versions to perform test ---------
  unlink(latestVocabFile)
  ## EXECUTION -----------
  testthat::with_mocked_bindings(
    getVocabLabel = function() "cancermodifier_omopgenomic",
    {
      newVocabZipFile <- updateVocab(
        vocabPath = tempNewVocabDir,
        cdmVersion = "5.4"
      )
    },
    .package = "TestGenerator"
  )

  ## TEST ----------------
  expect_true(
    file.exists(
      latestVocabFile
    )
  )
  expect_true(
    file.exists(
      newVocabZipFile
    )
  )
  testName <- "cancer_modifier_stages"
  # patientGenerator <- PatientGenerator::patientChat$new(
  #   model = "gpt-5.4"
  # )  
  # patientGenerator$prompt(
  #   "Population (PERSON table):
  #     - 4 persons of various ages born between 1960 and 2000
  #     - 2 female, use gender_concept_id = 8532
  #     - 2 male, use gender_concept_id = 8507
  #   OBSERVATION_PERIOD:
  #     - Start date between date of birth each person and end of observation 2025-12-31
  #     - All persons have a period_type_concept_id with id: 32828
  #   CONDITION_OCCURRENCE:
  #     - The 4 patients from the PERSON table have bladder cancer with condition_concept_id: 196360
  #       - But only 2 of those patients had colorectal cancer with condition_concept_id: 40481902 before the index date of the first cancer
  #   MEASUREMENT:
  #     Cancer stage events will be recorded in a -90 day and 90 day around index date of cancer diagnosis
  #     Person 1
  #       - tnms_7th_edition_base (concept ID: 1635160) on 2012-01-01
  #     Person 2
  #       - tnms_7th_edition_base (concept ID: 1635187) on 2012-01-01
  #     -Person 3
  #       - tnms_7th_edition_base (concept ID: 1633469) on 2012-01-01
  #     -Person 4
  #       - tnms_7th_edition_base (concept ID: 1634637) on 2012-01-01       
  #       "
  # )
  # patientGenerator$save(
  #   name = testName
  # )
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    vocabulary = "v20260227_cancermodifier_omopgenomic",
  )
  withr::defer(CDMConnector::cdmDisconnect(cdm))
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
  CDMConnector::cdmDisconnect(cdm)
  cdm <- TestGenerator::patientsCDM(
    testName = testName,
    vocabulary = "v20260227"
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
    expect_length(0)
  ## CLOSE --------------
  tempNewVocabDir |> 
    unlink(
      recursive = TRUE
    )
})

test_that("updateVocab replaces correct files and output zip in the right location", {
  skip_on_ci()
  skip_on_cran()
  skip_if_not_installed("arrow")
  skip_if_not_installed("lubridate")
  skip_if_not_installed("zip")
  testgenerator_dir <- Sys.getenv(
    "TESTGENERATOR_DIR"
  )
  ## FROM ATHENA ----------
  newVocabZip <- testthat::test_path(
    "vocabularies",
    "v20260227.zip"
  )
  tempNewVocabDir <- testthat::test_path(
    "vocabularies",
    "tempNewVocabDir"
  )
  zip::unzip(
    zipfile = newVocabZip,
    exdir = tempNewVocabDir,
    overwrite = TRUE
  )
  latestVocabFile <- file.path(
      Sys.getenv(
        "TESTGENERATOR_DIR"
      ),
      "empty_cdm_54_v20260227_.zip"
    )
  ## Delete local versions to perform test ---------
  unlink(latestVocabFile)
  ## EXECUTION -----------
  testthat::with_mocked_bindings(
    getVocabLabel = function() "",
    {
      newVocabZipFile <- updateVocab(
        vocabPath = tempNewVocabDir,
        cdmVersion = "5.4"
      )
    },
    .package = "TestGenerator"
  )
  ## TEST ----------------
  expect_true(
    file.exists(
      latestVocabFile
    )
  )
  expect_true(
    file.exists(
      newVocabZipFile
    )
  )
  ## CLOSE --------------
  tempNewVocabDir |> 
    unlink(
      recursive = TRUE
    )
})


test_that("Replace .parquet files in empty_cdm", {
  skip_on_ci()
  skip_on_cran()
  skip_if_not_installed("arrow")
  skip_if_not_installed("lubridate")
  skip_if_not_installed("zip")
  testgenerator_dir <- Sys.getenv("TESTGENERATOR_DIR")

  ## FROM LOCAL --------------
  emptyCdmNameZip <- "empty_cdm_5.4.zip"
  emptyCdmZipFile <- file.path(
    testgenerator_dir,
    emptyCdmNameZip
  )
  zip::unzip(
    zipfile = emptyCdmZipFile,
    exdir = testgenerator_dir
  )
  emptyCdmDir <- file.path(
    testgenerator_dir,
    "empty_cdm"
  )
  extractVocabVersion(
    path = emptyCdmDir
  ) |> 
    expect_equal(
      "v20220622"
    )  

  ## FROM ATHENA ----------
  newVocabZip <- testthat::test_path(
    "vocabularies",
    "v20260227.zip"
  )
  tempNewVocabDir <- testthat::test_path(
    "vocabularies",
    "tempNewVocabDir"
  )
  zip::unzip(
    zipfile = newVocabZip,
    exdir = tempNewVocabDir
  )
  extractVocabVersion(
    path = tempNewVocabDir,
    type = "csv"
  ) |> 
    expect_equal(
      "v20260227"
    )  
  
  ## EXECUTION -----------
  replaceVocab(
    emptyCdmDir,
    tempNewVocabDir
  ) 

  ## TEST ----------------
  extractVocabVersion(
    path = emptyCdmDir
  ) |> 
    expect_equal(
     "v20260227"
    )  
  
  ## CLOSE --------------
  emptyCdmDir |> 
    unlink(
      recursive = TRUE
    )
  tempNewVocabDir |> 
    unlink(
      recursive = TRUE
    )
})

test_that("Assert vocabulary file names", {
  
  vocab_dir <- file.path(
    tempdir(),
    "vocab_dir"
  ) 
  dir.create(vocab_dir)

  # Some file names have .CSV in caps
  vocab_files <- c("CONCEPT_ANCESTOR.CSV", "CONCEPT_CLASS.CSV", "CONCEPT_CPT4.csv", 
     "CONCEPT_RELATIONSHIP.csv", "CONCEPT_SYNONYM.csv", "CONCEPT.csv", 
     "DOMAIN.csv", "DRUG_STRENGTH.csv", "RELATIONSHIP.csv", "VOCABULARY.csv"
    )
  
  for (i in seq_along(vocab_files)) {
    file.create(
      file.path(
        vocab_dir,
        vocab_files[i]
      )
    )
  }

  expect_no_error({
    assertVocabFiles(
      filePath = vocab_dir
    )
  })

  unlink(vocab_dir, recursive = TRUE)
  
})

test_that("Error when asserting vocab names", {
  
  vocab_dir <- file.path(
    tempdir(),
    "vocab_dir"
  ) 
  dir.create(vocab_dir)

  vocab_files <- c("CONCEPT_ANCESTOR.csv", "CONCEPT_CLASS.csv", "CONCEPT_CPT4.csv", 
     "CONCEPT_RELATIONSHIP.csv", "CONCEPT_SYNONYM.csv"
    )
  
  for (i in seq_along(vocab_files)) {
    file.create(
      file.path(
        vocab_dir,
        vocab_files[i]
      )
    )
  }

  expect_error(
    assertVocabFiles(
      filePath = vocab_dir
    ),
    class = "missing_vocabulary_files"
  )

  unlink(
    vocab_dir,
    recursive = TRUE
  )
  
})

test_that("Enforce cdm datatypes to arrow", {
  skip_on_ci()
  skip_on_cran() 
  skip_if_not_installed("arrow")
  skip_if_not_installed("zip")

  ## FROM ATHENA ----------
  newVocabZip <- testthat::test_path(
    "vocabularies",
    "v20260227.zip"
  )
  tempNewVocabDir <- testthat::test_path(
    "vocabularies",
    "tempNewVocabDir"
  )
  zip::unzip(
    zipfile = newVocabZip,
    exdir = tempNewVocabDir
  )
  tableNames <- list.files(
    tempNewVocabDir,
     pattern = "*.csv"
  ) |> 
    tools::file_path_sans_ext()
  for (i in seq_along(tableNames)) {
    print(tableNames[i])
    if (tableNames[i] == "CONCEPT_CPT4") {
      next
    }
    expect_no_error({
      tableSpec <- cdmTableSpecs(
        cdmTableName = tableNames[i],
        cdmVersion = "5.4"
      )
    })
    expect_no_error({
      arrowSchema <- cdmTableArrowSchema(
        cdmTableSpec = tableSpec
      )
    })
    vocabFilePath <- file.path(
      tempNewVocabDir,
      paste(
        tableNames[i],
        "csv",
        sep = "."
      )
    )
    cdmTableData <- vocabFilePath |>  
      normalizePath() |>
      arrow::read_delim_arrow(
        delim = "\t"
      ) |> 
      convertVocabDates() 
  }
  
})
