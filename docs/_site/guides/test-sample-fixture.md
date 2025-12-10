# Creating the bundled `test_sample`

Use the helper script to build a small, anonymized fixture from the real (but mixed) IMPACT
samples stored in `app/data`.

## Prerequisites
- R with `SeqArray` and `readr` available (install via `renv::restore()` if needed).
- The repository `app/data` folder present. The script intentionally **ignores** `app/data/deaf`.

## Build steps
1. From the repo root run:
   ```bash
   Rscript scripts/build_test_sample_fixture.R
   ```
2. The script samples a handful of unlinked variants from several GDS/TSV/TXT files, rewrites
   sample identifiers to `test_sample_*`, and writes:
   - `app/data/test_sample_SNV_IMPACT.gds`
   - `app/data/test_sample_SNV_IMPACT.gds_variant_states.rds`
   - `app/data/test_sample_SV_IMPACT.tsv`
   - `app/data/test_sample_CNV_IMPACT.txt`

## Default app behavior
- `config.yml` now points `default_sample_dir` to `app/data` and sets `default_sample_id` to
  `test_sample`.
- The Sample dropdown auto-selects `test_sample` when the above files are present; otherwise the
  dropdown remains unselected.

## Regenerating
- Re-run the script any time you add or update source data in `app/data`.
- Real source files are never modified; only the derived `test_sample_*` outputs are written.
