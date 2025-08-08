box::use(
  SeqArray[seqClose, seqGetData, seqOpen],
)

#' @export
load_sample_id <- function(path) {
  gds <- seqOpen(path)
  sample_id <- seqGetData(gds, "sample.id")[1]
  seqClose(gds)
  sample_id
}
