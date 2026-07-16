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

