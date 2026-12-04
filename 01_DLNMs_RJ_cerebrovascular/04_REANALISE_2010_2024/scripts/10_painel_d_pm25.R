#!/usr/bin/env Rscript
suppressPackageStartupMessages({library(dplyr);library(readr);library(ggplot2);library(scales)})
.script_file <- local({args <- commandArgs(trailingOnly=FALSE); hit <- grep("^--file=",args,value=TRUE); if(length(hit)>0) sub("^--file=","",hit[1]) else NA_character_})
SCRIPT_DIR <- if(!is.na(.script_file)&&nzchar(.script_file)) normalizePath(dirname(.script_file),winslash="/",mustWork=TRUE) else normalizePath(getwd(),winslash="/",mustWork=TRUE)
source(file.path(SCRIPT_DIR,"00_config.R"))
p <- readr::read_csv(file.path(OUT_TABLES,"sensibilidade_pm25_2010_2024.csv"),show_col_types=FALSE) |>
  dplyr::mutate(forma = dplyr::recode(forma,
    forma1_dois_poluentes = "Dois poluentes",
    forma2_lag_linear = "Lag linear",
    forma3_lags_fixos = "Lags fixos"))
g <- ggplot(p, aes(x=forma, y=ratio_p99, colour=forma)) +
  geom_hline(yintercept=1, linetype=2, colour="grey40") +
  geom_jitter(width=0.12, size=1.2, alpha=0.65) +
  stat_summary(fun=median, geom="crossbar", width=0.35, linewidth=0.4,
               colour="grey20", fill=NA) +
  scale_y_log10(labels=label_number(accuracy=0.01)) +
  labs(x=NULL, y="Razão do RR no P99 com/sem MP2,5",
       title="MP2,5: razões de RR nos modelos de sensibilidade") +
  theme_bw(base_size=11) +
  theme(panel.grid.minor=element_blank(), legend.position="none",
        plot.title=element_text(face="bold", size=10),
        axis.text.x=element_text(size=9))
ggsave(file.path(OUT_FIGURES,"figura_painel_d.png"), g, width=7, height=5, dpi=300)
cat("ok\n")
