# Bundled `test_sample` fixture

The `test_sample` fixture is a **static, shippable set of anonymized variant data** derived from
real IMPACT samples in `app/data` (not `app/data/deaf`). It demonstrates typical app behavior with
mixed SNV, SV, and CNV data, **including variants stratified by tier and pathogenicity**.

## Fixture contents
All four files are shipped in `app/data`:
- `test_sample_SNV_IMPACT.gds` — 60 SNVs stratified by tier:
  - 2 pathogenic variants (ClinVar pathogenic flag)
  - 5 tier-2 variants
  - 10 tier-3 variants
  - 43+ tier-4 variants
- `test_sample_SNV_IMPACT.gds_variant_states.rds` — empty placeholder for annotations
- `test_sample_SV_IMPACT.tsv` — ~60 structural variant rows from AnnotSV
- `test_sample_CNV_IMPACT.txt` — ~40 copy number segments from SCIP

All sample identifiers are anonymized to `test_sample` or `test_sample_01`, `test_sample_02`, etc.

## Default app behavior
- `config.yml` sets `default_sample_dir: app/data` and `default_sample_id: test_sample`.
- The Sample dropdown auto-selects `test_sample` on load when present; otherwise it remains unselected.

## Regeneration (optional)
The fixture was generated once and is **not intended to be regenerated** as part of normal workflow.
However, if you need to rebuild the fixture from scratch (e.g., after modifying underlying source
data), run:
```bash
Rscript scripts/build_test_sample_fixture.R
```
The script samples unlinked variants from available `app/data` files, anonymizes identifiers, and
overwrites the test_sample outputs. Source files are never modified.

