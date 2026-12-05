# Calibracao bayesiana hierarquica com INLA.
# Modelo binomial agregado por hospital e faixa de risco.
suppressPackageStartupMessages({library(data.table); library(INLA)})
root <- normalizePath("."); tab <- file.path(root,"04_tabelas"); res <- file.path(root,"03_resultados")
p <- fread(file.path(res,"previsoes_30d.csv"))
p[, y:=as.integer(obito_30d_hosp)]
p[, logit_p:=qlogis(pmin(pmax(p_30d,1e-6),1-1e-6))]
p[, CNES:=as.character(CNES)]
p[, bin:=cut(logit_p, breaks=unique(quantile(logit_p, probs=seq(0,1,0.2), na.rm=TRUE)), include.lowest=TRUE, labels=FALSE)]
agg <- p[, .(n=.N, events=sum(y), logit_mean=mean(logit_p), regiao_saude=regiao_saude[1]), by=.(CNES,bin)]
agg <- agg[n>=5 & events>=0 & events<=n]
agg[, `:=`(CNES_i=as.integer(factor(CNES)), REG_i=as.integer(factor(regiao_saude)))]
agg[, CNES_slope:=CNES_i]
cat("linhas:",nrow(agg),"hospitais:",uniqueN(agg$CNES),"\n")
form <- events ~ 1 + logit_mean + f(CNES_i, model="iid") + f(CNES_slope, logit_mean, model="iid") + f(REG_i, model="iid")
fit <- inla(form, data=agg, family="binomial", Ntrials=agg$n,
            control.compute=list(dic=TRUE, waic=TRUE, cpo=TRUE, config=TRUE),
            control.predictor=list(compute=TRUE),
            control.fixed=list(mean=list(Intercept=0, logit_mean=1),
                               prec=list(Intercept=4, logit_mean=4)),
            control.inla=list(int.strategy="eb", strategy="simplified.laplace"))
fx <- as.data.table(fit$summary.fixed, keep.rownames="parametro")
fwrite(fx, file.path(tab,"ml_bayes_calibracao_fixef.csv"))
re_i <- as.data.table(fit$summary.random$CNES_i); setnames(re_i, c("ID","mean","sd","0.025quant","0.5quant","0.975quant","mode","kld"), c("CNES_i","raneff_intercept","sd_i","lo_i","med_i","hi_i","mode_i","kld_i"), skip_absent=TRUE)
re_s <- as.data.table(fit$summary.random$CNES_slope); setnames(re_s, c("ID","mean","sd","0.025quant","0.5quant","0.975quant","mode","kld"), c("CNES_i","raneff_slope","sd_s","lo_s","med_s","hi_s","mode_s","kld_s"), skip_absent=TRUE)
map <- unique(agg[,.(CNES_i,CNES)])
re <- merge(map, re_i[,.(CNES_i,raneff_intercept,sd_i,lo_i,hi_i)], by="CNES_i", all.x=TRUE)
re <- merge(re, re_s[,.(CNES_i,raneff_slope,sd_s,lo_s,hi_s)], by="CNES_i", all.x=TRUE)
re[, intercept:=as.numeric(fx[parametro=="(Intercept)",mean]) + raneff_intercept]
re[, slope:=as.numeric(fx[parametro=="logit_mean",mean]) + raneff_slope]
fwrite(re, file.path(tab,"ml_bayes_calibracao_hospital.csv"))
diag <- data.table(n=sum(agg$n), n_bins=nrow(agg), n_hospitais=uniqueN(agg$CNES),
                   dic=fit$dic$dic, waic=fit$waic$waic, cpo=mean(fit$cpo$cpo,na.rm=TRUE),
                   tempo=as.numeric(fit$cpu.used["Total"]))
fwrite(diag, file.path(tab,"ml_bayes_calibracao_diagnostico.csv"))
sink(file.path(res,"log_bayes_calibracao.txt")); print(summary(fit)); print(fx); print(diag); sink()
cat("OK\n"); print(fx); print(diag)
