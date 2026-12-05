# Avaliacao com dcurves, pROC, rms, CalibrationCurves e fairmodels.
suppressPackageStartupMessages({
  library(data.table); library(dcurves); library(pROC); library(rms)
  library(CalibrationCurves); library(fairmodels); library(DALEX)
})
root <- normalizePath("."); tab <- file.path(root,"04_tabelas"); res <- file.path(root,"03_resultados")
p <- fread(file.path(res,"previsoes_30d.csv"))
p[, p_30d := pmin(pmax(p_30d,1e-6),1-1e-6)]
sink(file.path(res,"log_avaliacao_pacotes.txt"), split=TRUE)
cat("=== dcurves ===\n")
d <- dca(obito_30d_hosp ~ p_30d, data=p, thresholds=seq(0.05,0.5,0.05))
print(d$dca)
fwrite(as.data.table(d$dca), file.path(tab,"ml_30d_dca_dcurves.csv"))
cat("\n=== pROC ===\n")
r <- roc(p$obito_30d_hosp, p$p_30d, quiet=TRUE)
print(r); print(ci.auc(r))
fwrite(data.table(auc=as.numeric(auc(r)), lo=as.numeric(ci.auc(r)[1]), hi=as.numeric(ci.auc(r)[3])),
       file.path(tab,"ml_30d_auc_proc.csv"))
cat("\n=== rms::val.prob ===\n")
print(val.prob(p$p_30d, p$obito_30d_hosp))
cat("\n=== CalibrationCurves (amostra 5000) ===\n")
set.seed(20261203)
s <- p[sample(.N, min(5000,.N))]
cc <- tryCatch(val.prob.ci.2(s$p_30d, s$obito_30d_hosp, cl.level=0.95, Logistic.cal=TRUE),
               error=function(e) e)
if (!inherits(cc,"error")) { print(cc$stats); fwrite(as.data.table(as.list(cc$stats)), file.path(tab,"ml_30d_calibration_pkg.csv")) } else print(cc)
cat("\n=== fairmodels (modelo logistico substituto) ===\n")
s[, y:=obito_30d_hosp]
m <- glm(y ~ p_30d, data=s, family=binomial)
ex <- explain(m, data=s[,.(p_30d)], y=s$y, label="lgbm_30d", verbose=FALSE)
for (v in c("sexo","raca_cor")) {
  cat("---",v,"---\n")
  prot <- s[[v]]
  priv <- names(sort(table(prot), decreasing=TRUE))[1]
  fo <- tryCatch(fairness_check(ex, protected=prot, privileged=priv, verbose=FALSE), error=function(e) e)
  if (!inherits(fo,"error")) { print(fo); print(fo$fairness_metrics) } else print(fo)
}
sink()
