Sample data fixtures for IMPACT-VIS

This folder contains very small example files intended for tests and demos only.

Files:
- `sample_sv.tsv` — minimal AnnotSV-like TSV with required columns: `SV_ID`, `SV_type`, `SV_start`, `SV_end`, `Gene_name`, `ACMG_class`, `READ_SUPPORT_FILTERING`.
- `sample_cnv.txt` — minimal IMPACT-CNV headerless TXT with 6 columns: `cnv_identifier`, `sample_interval`, `interpretation`, `user_note`, `date_and_time`, `username`.
- `sample_snvs_annotations.rds` — small placeholder file representing cached annotations. This is a placeholder text file; for real usage generate an RDS in R and place it here.

Notes & Usage
- These fixtures are intentionally tiny and suitable for CI and quick demos.
- Do NOT include full-sized GDS, BAM, CRAM, or VCF files in the repository. Place full data files in external storage or track them with Git LFS if necessary.
- To use real GDS files locally, download them per the instructions in the project `README.md` and place them in `app/data/` (not committed).

Where to put full data
- Full IMPACT outputs should be stored outside the repository (institutional storage, Zenodo, S3, etc.) or attached to releases.
- If you must track large files, enable Git LFS and follow `.gitattributes`.
