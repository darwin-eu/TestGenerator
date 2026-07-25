test_that("updateVocab by path", {
  skip_on_cran()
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
  cdm <- TestGenerator::patientsCDM(
    testName = "test",
    vocabulary = "v20260227_cancermodifier_omopgenomic",
  )
  CodelistGenerator::vocabularyVersion(cdm) |> 
    expect_equal("v5.0 27-FEB-26")
  cdm$vocabulary |> 
    pull(vocabulary_name) |> 
    expect_contains(
      c("Diagnostic Modifiers of Cancer (OMOP)",
        "OMOP Genomic vocabulary of known variants involved in disease")
    )
  ## CLOSE --------------
  tempNewVocabDir |> 
    unlink(
      recursive = TRUE
    )
})

test_that("updateVocab replaces correct files and output zip in the right location", {
  skip_on_cran()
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
      "empty_cdm_54_v20260227.zip"
    )
  ## Delete local versions to perform test ---------
  unlink(latestVocabFile)
  ## EXECUTION -----------
  newVocabZipFile <- updateVocab(
    vocabPath = tempNewVocabDir,
    cdmVersion = "5.4"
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
  cdm <- TestGenerator::patientsCDM(
    testName = "test"
  )
  CodelistGenerator::vocabularyVersion(cdm) |> 
    expect_equal("v5.0 27-FEB-26")
  ## CLOSE --------------
  tempNewVocabDir |> 
    unlink(
      recursive = TRUE
    )
})


test_that("Replace .parquet files in empty_cdm", {
  skip_on_cran()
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
  skip_on_cran() 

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
    tempNewVocabDir
  ) |> 
    tolower() |> 
    tools::file_path_sans_ext()
  for (i in seq_along(tableNames)) {
    browser()
    print(tableNames[i])
    if (tableNames[i] == "concept_cpt4") {
      next
    }
    # i <- 3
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
