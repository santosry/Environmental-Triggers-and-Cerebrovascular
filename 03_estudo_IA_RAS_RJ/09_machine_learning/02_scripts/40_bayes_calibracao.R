# Calibracao bayesiana hierarquica do modelo de obito em 30 dias.
suppressPackageStartupMessages({library(data.table); library(brms); library(rstan)})
root <- normalizePath("."); tab <- file.path(root,"04_tabelas"); res <- file.path(root,"03_resultados")
p <- fread(file.path(res,"previsoes_30d.csv"))
p[, y:=as.integer(obito_30d_hosp)]
p[, logit_p:=qlogis(pmin(pmax(p_30d,1e-6),1-1e-6))]
p[, CNES:=as.character(CNES)]
# 5 faixas de risco dentro de cada hospital
p[, bin:=cut(logit_p, breaks=unique(quantile(logit_p, probs=seq(0,1,0.2), na.rm=TRUE)), include.lowest=TRUE, labels=FALSE)]
agg <- p[, .(n=.N, events=sum(y), logit_mean=mean(logit_p),
             regiao_saude=regiao_saude[1]), by=.(CNES,bin)]
agg <- agg[n>=5 & events>=0 & events<=n]
cat("linhas agregadas:", nrow(agg), "hospitais:", uniqueN(agg$CNES), "\n")
pri <- c(prior(normal(0,0.5), class="Intercept"),
         prior(normal(1,0.5), class="b", coef="logit_mean"),
         prior(normal(0,0.5), class="sd"),
         prior(lkj(2), class="cor"))
fit <- brm(events | trials(n) ~ 1 + logit_mean + (1 + logit_mean | CNES) + (1 | regiao_saude),
           data=agg, family=binomial(), prior=pri,
           chains=2, iter=1200, warmup=600, cores=2, seed=20261203,
           control=list(adapt_delta=0.95, max_treedepth=12),
           file=file.path(res,"modelo_bayes_calibracao"),
           file_refit="on_change", silent=2)
print(summary(fit))
fx <- as.data.table(fixef(fit), keep.rownames="parametro")
fwrite(fx, file.path(tab,"ml_bayes_calibracao_fixef.csv"))
re <- as.data.table(ranef(fit)$CNES, keep.rownames="CNES")
# nomes: Intercept, logit_mean
setnames(re, c("CNES","Intercept","logit_mean"), c("CNES","raneff_intercept","raneff_slope"), skip_absent=TRUE)
re[, intercept:=as.numeric(fx[parametro=="Intercept", Estimate]) + raneff_intercept]
re[, slope:=as.numeric(fx[parametro=="logit_mean", Estimate]) + raneff_slope]
fwrite(re, file.path(tab,"ml_bayes_calibracao_hospital.csv"))
# diagnosticos
rhat_vals <- rhat(fit); neff_vals <- neff_ratio(fit)
np <- nuts_params(fit)
div <- sum(np$Value[np$Parameter=="divergent__"])
diag <- data.table(max_rhat=max(rhat_vals,na.rm=TRUE), min_neff=min(neff_vals,na.rm=TRUE),
                   divergentes=div, n_bins=nrow(agg), n_hospitais=uniqueN(agg$CNES))
fwrite(diag, file.path(tab,"ml_bayes_calibracao_diagnostico.csv"))
# LOO
loo1 <- tryCatch(loo(fit), error=function(e) e)
sink(file.path(res,"log_bayes_calibracao.txt")); print(summary(fit)); print(diag); if(!inherits(loo1,"error")) print(loo1); sink()
cat("OK\n"); print(diag)
