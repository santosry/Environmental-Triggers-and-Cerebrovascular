# Baixa snapshots anuais do CNES (dezembro) para RJ: estabelecimentos e leitos.
suppressPackageStartupMessages({library(microdatasus); library(data.table)})
root <- normalizePath(".")
outdir <- file.path(root, "01_dados", "cnes")
dir.create(outdir, showWarnings = FALSE, recursive = TRUE)
logcon <- file(file.path(root, "03_analises", "log_cnes_anual.txt"), open="wt", encoding="UTF-8")
say <- function(...) { m <- paste0(...); cat(m,"\n"); writeLines(m, logcon); flush(logcon) }
say("CNES anual RJ | inicio ", format(Sys.time()))
for (ano in 2014:2024) {
  for (sys in c("CNES-ST","CNES-LT")) {
    dest <- file.path(outdir, sprintf("%s_%d_12.rds", sys, ano))
    if (file.exists(dest)) { say("pulado ", basename(dest)); next }
    x <- tryCatch(fetch_datasus(year_start=ano, month_start=12, year_end=ano, month_end=12,
                                uf="RJ", information_system=sys, quiet=TRUE),
                  error=function(e) e)
    if (inherits(x,"error")) { say("FALHA ", sys, " ", ano, ": ", conditionMessage(x)); next }
    saveRDS(x, dest)
    say(sprintf("%s %d: %d linhas, %d colunas", sys, ano, nrow(x), ncol(x)))
  }
}
say("fim ", format(Sys.time())); close(logcon)
