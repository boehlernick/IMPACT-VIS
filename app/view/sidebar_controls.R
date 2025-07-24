# Load required modules from packages using Rhino's box::use syntax
box::use(
  shiny[
    actionButton, checkboxInput, checkboxGroupInput, column, downloadButton, fluidRow,
    moduleServer, NS, numericInput, selectInput, sidebarPanel,
    sliderInput, tags, uiOutput, verbatimTextOutput
  ],
  shinyBS[bsCollapse, bsCollapsePanel],
  shinyFiles[shinyDirButton],
)

#' @export
ui <- function(id) {
  ns <- NS(id)  # Create a namespace function using the module ID
  
  sidebarPanel(
    # Directory selection button
    shinyDirButton(ns("dir"), "Choose Directory", "Select a folder"),
    
    # Display the selected directory path
    verbatimTextOutput(ns("selected_dir")),
    
    # Dropdown to select a sample file
    selectInput(ns("gdsfile"), "Select Sample", choices = "Unselected"),
    
    # Dropdown to select a chromosome (1-22 or All)
    selectInput(ns("chromosome"), "Select Chromosome", choices = c("All", as.character(1:22)), selected = "All"),
    
    # Slider to choose number of top variants to display based on IMPACT score
    sliderInput(ns("numVariants"), "Number of Top IMPACT Score SNV/Indels to Show", min = 0, max = 2000, value = 1000),
    
    # Checkbox to override the maximum number of variants plotted
    checkboxInput(ns("overrideMax"), "Override maximum number of plotted SNV/Indels", value = FALSE),
    
    # Checkbox to enable dynamic Y-axis scaling
    checkboxInput(ns("dynamic_y_axis"), "Dynamic Y-axis Scaling", value = TRUE),
    
    # Slider to control jitter height for plot visualization
    sliderInput(ns("jitter_height"), "Jitter Height", min = 0, max = 5, value = 0.5, step = 0.5),
    
    # Section header for quick filters
    tags$h4("Quick Filters", style = "font-weight: bold;"),
    
    # ClinVar/ACMG filter buttons
    fluidRow(
      column(12, tags$div(style = "font-weight: bold; text-align: center;", "ClinVar/ACMG Settings:"))
    ),
    fluidRow(
      column(6, style = "padding: 5px;", actionButton(ns("exclude_benign"), "Exclude Benign", class = "btn btn-primary inactive", style = "width: 100%;")),
      column(6, style = "padding: 5px;", actionButton(ns("pathogenic_only"), "Pathogenic Only", class = "btn btn-primary inactive", style = "width: 100%;"))
    ),
    
    # Genotype filter buttons
    fluidRow(
      column(12, tags$div(style = "font-weight: bold; text-align: center;", "Genotype Settings:"))
    ),
    fluidRow(
      column(6, style = "padding: 5px;", actionButton(ns("heterozygous_only"), "Heterozygous Only", class = "btn btn-primary inactive", style = "width: 100%;")),
      column(6, style = "padding: 5px;", actionButton(ns("homozygous_only"), "Homozygous Only", class = "btn btn-primary inactive", style = "width: 100%;"))
    ),
    
    # Bravo Allele Frequency filter slider
    fluidRow(
      column(12, tags$div(style = "font-weight: bold; text-align: center;", "Bravo Allele Frequency Settings:"))
    ),
    fluidRow(
      column(12, style = "padding: 5px;", sliderInput(ns("bravo_af_slider"), "Bravo AF:", min = 0.001, max = 1, value = 0.05, step = 0.001, ticks = FALSE))
    ),
    
    # Collapsible panels for advanced filtering and tooltip settings
    bsCollapse(
      id = ns("collapseExample"),
      
      # Panel for filtering parameters
      bsCollapsePanel(
        "Filtering Parameters",
        
        # Dropdown to select filter category
        selectInput(ns("filter_category"), "Select Filter Category:", choices = c("Tier", "VarInfo", "Genes", "ClinVar", "Genotype", "Bravo AF", "ACMG Class", "Gene-Disease Association")),
        
        # Dynamic UI for filter options
        uiOutput(ns("filterUI")),
        
        # Buttons to submit or clear filters
        actionButton(ns("submit_filter"), "Submit Filter"),
        actionButton(ns("clear_filter"), "Clear Filters"),
        
        # Display active filters
        tags$h4("Active Filters:"),
        uiOutput(ns("active_filters")),
        
        # Checkboxes for additional filtering options
        checkboxInput(ns("show_failed_qc"), "Show variants failing QC", value = FALSE),
        checkboxInput(ns("show_user_selected"), "Show only user-selected candidate variants", value = FALSE),
        
        style = "info"
      ),
      
      # Panel for selecting tooltip variables
      bsCollapsePanel(
        "Tooltip Variables",
        
        # Checkbox group to select which variables appear in tooltips
        checkboxGroupInput(ns("tooltip_vars"), "Select variables for tooltip:",
                           choices = c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score", "IMPACT Calculation", "ClinVar", "Genotype", "Bravo AF", "ALoFT Prediction", "ALoFT Score"),
                           selected = c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score", "IMPACT Calculation", "ClinVar", "Genotype", "Bravo AF", "ALoFT Prediction", "ALoFT Score")
        ),
        
        style = "info"
      )
    ),
    
    # File export options
    selectInput(ns("file_type"), "Select file type:", choices = c("png", "jpeg", "svg", "pdf")),
    numericInput(ns("dpi"), "DPI (Resolution):", value = 300, min = 72, max = 600, step = 50),
    
    # Download buttons for plot and data table
    downloadButton(ns("download_plot"), "Download Plot"),
    downloadButton(ns("downloadData"), "Download Table"),
    
    width = 3  # Width of the sidebar panel
  )
}

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Placeholder for future server-side logic
  })
}
