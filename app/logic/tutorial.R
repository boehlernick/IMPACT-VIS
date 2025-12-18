# Tutorial step definitions and Cicerone guide builder for IMPACT-VIS

box::use(
  cicerone[Cicerone],
)

#' Build the IMPACT-VIS tutorial guide
#'
#' Creates a Cicerone guide with all tutorial steps that walk the user
#' through the main features of the IMPACT-VIS application.
#'
#' @param ns_prefix The namespace prefix for module IDs (e.g., "app-")
#' @return Cicerone guide object
#' @export
build_tutorial <- function(ns_prefix = "app-") {
  guide <- Cicerone$new(
    id = "impact-vis-tutorial",
    opacity = 0.5,
    animate = TRUE,
    allow_close = TRUE,
    close_btn_text = "Skip Tutorial",
    prev_btn_text = "Previous",
    next_btn_text = "Next",
    done_btn_text = "Finish"
  )


  # Step 1: Welcome
  guide$step(
    el = paste0(ns_prefix, "header_panel-logo_area"),
    title = "Welcome to IMPACT-VIS",
    description = paste0(
      "IMPACT-VIS is an interactive visualization tool for exploring ",
      "genomic variants from the IMPACT pipeline.",
      "<br><br>",
      "This tutorial will guide you through the main features. ",
      "Click <strong>Next</strong> to continue or <strong>Skip Tutorial</strong> to exit."
    ),
    position = "bottom"
  )

  # Step 2: Sample selection
  guide$step(
    el = paste0(ns_prefix, "sample_input-sample_dropdown"),
    title = "Select a Sample",
    description = paste0(
      "Choose which sample to analyze from the <strong>Current Sample</strong> dropdown.",
      "<br><br>",
      "Samples are automatically populated from the data directory.",
      "<br>",
      "Each sample requires at least:",
      "<ul>",
      "<li>SNV (.gds)</li>",
      "</ul>",
      "Optional files:",
      "<ul>",
      "<li>SV (.tsv)</li>",
      "<li>CNV (.txt)</li>",
      "</ul>"
    ),
    position = "right"
  )

  # Step 3: Variant counts
  guide$step(
    el = paste0(ns_prefix, "header_panel-header_counts"),
    title = "Variant Counts",
    description = paste0(
      "This area displays the total number of SNVs, SVs, and CNVs ",
      "loaded for the currently selected sample.",
      "<br><br>",
      "Counts update automatically when you switch samples."
    ),
    position = "bottom"
  )

  # Step 4: Main Plot
  guide$step(
    el = paste0(ns_prefix, "main_panel-combinedPlot"),
    title = "Interactive Plot",
    description = paste0(
      "The main visualization displays three stacked plots:",
      "<ul>",
      "<li><strong>Top</strong>: Structural Variants (SV type vs. position)</li>",
      "<li><strong>Middle</strong>: Copy Number Variants (CNV segments)</li>",
      "<li><strong>Bottom</strong>: SNV/Indel variants (IMPACT score vs. position)</li>",
      "</ul>",
      "<strong>Interactions:</strong>",
      "<ul>",
      "<li>Hover to see variant details</li>",
      "<li>Click a point to open the variant modal for classification</li>",
      "<li>Drag to zoom, double-click to reset view</li>",
      "</ul>"
    ),
    position = "left"
  )

  # Step 5: Plot Display section
  guide$step(
    el = paste0(ns_prefix, "plot_settings-", ns_prefix, "plot_settings"),
    title = "Plot Display Settings",
    description = paste0(
      "Customize the visualization:",
      "<ul>",
      "<li><strong>Select Chromosome</strong>: View all or focus on one</li>",
      "<li><strong>Top IMPACT Score SNV/Indels</strong>: Limit variants shown ",
      "(default: 1000; max: 2000 for performance)</li>",
      "<li><strong>Override maximum</strong>: Enable to show more variants ",
      "(may slow rendering)</li>",
      "<li><strong>Dynamic Y-axis</strong>: Auto-scale Y-axis to fit data</li>",
      "<li><strong>Jitter Height</strong>: Separate overlapping points with similar ",
      "IMPACT scores</li>",
      "</ul>"
    ),
    position = "right"
  )

  # Step 6: Variant Filtering
  guide$step(
    el = paste0(ns_prefix, "filters-", ns_prefix, "filters"),
    title = "Variant Filtering",
    description = paste0(
      "Filter variants to focus on candidates of interest.",
      "<br><br>",
      "<strong>Quick Filters Tab</strong> provides four preset workflows:",
      "<ul>",
      "<li><strong>1. ClinVar Pathogenic</strong></li>",
      "<li><strong>2. Homozygous Rare Variants</strong></li>",
      "<li><strong>3. Heterozygous Rare Variants</strong></li>",
      "<li><strong>4. Ultra Rare Variants</strong></li>",
      "</ul>",
      "Mouse over each button for full details.",
      "<br><br>",
      "<strong>Advanced Filters Tab:</strong> Additional options for ClinVar, Genotype, Tier, ",
      "Genes, ACMG Class, and QC filters."
    ),
    position = "right"
  )

  # Step 7: Tooltip Variables
  guide$step(
    el = paste0(ns_prefix, "tooltip-", ns_prefix, "tooltip"),
    title = "Customize Tooltips",
    description = paste0(
      "Control which fields appear when you hover over variants.",
      "<br><br>",
      "Expand this section to check/uncheck tooltip fields. ",
      "Fewer fields = faster hover performance.",
      "<br><br>",
      "Changes apply immediately to the plot."
    ),
    position = "right"
  )

  # Step 8: Export
  guide$step(
    el = paste0(ns_prefix, "export-download_annotations_btn"),
    title = "Export Results",
    description = paste0(
      "Download your variant classifications and notes as CSV.",
      "<br><br>",
      "Only variants you have <strong>classified</strong> (Pathogenic, VUS, Benign, etc.) ",
      "will be included in the export.",
      "<br><br>",
      "Annotations are saved per-sample in RDS files and persist between sessions."
    ),
    position = "right"
  )

  # Step 9: Finish
  guide$step(
    el = paste0(ns_prefix, "header_panel-logo_area"),
    title = "You're Ready!",
    description = paste0(
      "You've completed the IMPACT-VIS tutorial!",
      "<br><br>",
      "<strong>Quick tips:</strong>",
      "<ul>",
      "<li>Use the GitHub icon (top-right) to access the source code</li>",
      "<li>Use the documentation icon for detailed guides</li>",
      "</ul>",
      "For more details, visit the ",
      "<a href='https://boehlernick.github.io/IMPACT-VIS/' target='_blank'>",
      "online documentation</a>.",
      "<br><br>",
      "Click <strong>Finish</strong> to start exploring your data."
    ),
    position = "bottom"
  )

  guide
}
