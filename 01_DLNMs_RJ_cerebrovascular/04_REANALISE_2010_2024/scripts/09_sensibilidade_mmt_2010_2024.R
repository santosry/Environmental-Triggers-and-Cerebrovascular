#!/usr/bin/env Rscript
# 09_sensibilidade_mmt_2010_2024.R - MMT versus P50 nos achados priorizados.
suppressPackageStartupMessages({library(dplyr);library(readr);library(tibble);library(dlnm);library(splines);library(MASS)})
.script_file <- local({args <- commandArgs(trailingOnly=FALSE); hit <- grep("^--file=",args,value=TRUE); if(length(hit)>0) sub("^--file=","",hit[1]) else NA_character_})
SCRIPT_DIR <- if(!is.na(.script_file)&&nzchar(.script_file)) normalizePath(dirname(.script_file),winslash="/",mustWork=TRUE) else normalizePath(getwd(),winslash="/",mustWork=TRUE)
source(file.path(SCRIPT_DIR,"00_config.R"))
source(file.path(SCRIPT_DIR,"R","dlnm_core.R"))
prio <- readr::read_csv(file.path(OUT_TABLES,"tabela2_priorizados_2010_2024.csv"),show_col_types=FALSE)
dat <- readRDS(DATA_PATH) |> dplyr::filter(data>=DATE_START,data<=DATE_END) |> dplyr::mutate(dow=factor(dow),feriado=as.logical(feriado),pandemia=as.logical(pandemia))
res <- purrr::map_dfr(seq_len(nrow(prio)), function(i){
  r <- prio[i,]; d <- dplyr::filter(dat, macro_regiao==r$macro_regiao)
  fit_mmt <- fit_dlnm_one(d, r$desfecho, r$exposicao, use_mmt=TRUE, nw_hac=FALSE)
  fit_p50 <- fit_dlnm_one(d, r$desfecho, r$exposicao, use_mmt=FALSE, nw_hac=FALSE)
  if(is.null(fit_mmt) || is.null(fit_p50)) return(NULL)
  mmt <- max(fit_mmt$pred$allRRfit, na.rm=TRUE)
  p50 <- max(fit_p50$pred$allRRfit, na.rm=TRUE)
  tibble(modelo_id=r$modelo_id, macro_regiao=r$macro_regiao, desfecho=r$desfecho,
         exposicao=r$exposicao, mmt_pct=fit_mmt$cen_percentil_mmt,
         rr_mmt=mmt, rr_p50=p50, ratio_p50=p50/mmt)
})
readr::write_csv(res, file.path(OUT_TABLES,"sensibilidade_mmt_p50_2010_2024.csv"), na="")
print(as.data.frame(res), row.names=FALSE)
cat("\nMediana ratio P50:",median(res$ratio_p50,na.rm=TRUE),"\n")
