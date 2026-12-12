# A private CDM cache for the pregnancy cohort test, including an unused drug.
localPregnancyVocabulary <- function() {
  cache <- withr::local_tempdir(.local_envir = parent.frame())
  withr::local_envvar(c(TESTGENERATOR_DIR = cache), .local_envir = parent.frame())
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = file.path(cache, "empty_cdm_54_pregnancy.duckdb"))
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))

  specs <- system.file("cdmTableSpecifications", "emptycdm_5.4", package = "TestGenerator", mustWork = TRUE)
  for (file in list.files(specs, pattern = "\\.parquet$", full.names = TRUE)) {
    table <- tools::file_path_sans_ext(basename(file))
    DBI::dbExecute(con, paste("CREATE TABLE", DBI::dbQuoteIdentifier(con, table),
                              "AS SELECT * FROM", DBI::dbQuoteString(con, file)))
  }
  DBI::dbExecute(con, "
    INSERT INTO concept (concept_id, concept_name, domain_id, vocabulary_id, concept_class_id,
                         standard_concept, concept_code, valid_start_date, valid_end_date)
    VALUES (44500984, 'Test condition', 'Condition', 'Test', 'Clinical Finding', 'S', 'A', DATE '1970-01-01', DATE '2099-12-31'),
           (1503297, 'Unused test drug', 'Drug', 'Test', 'Ingredient', 'S', 'B', DATE '1970-01-01', DATE '2099-12-31')")
  "pregnancy"
}
