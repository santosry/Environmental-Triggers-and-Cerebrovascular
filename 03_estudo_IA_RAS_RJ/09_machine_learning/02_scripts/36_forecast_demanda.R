# Baselines de serie temporal para demanda: ETS, ARIMA e ensemble com LightGBM.
suppressPackageStartupMessages({library(data.table); library(forecast)})
root <- normalizePath("."); d <- fread(file.path(root,"01_dados","ml_internacoes_mensais.csv"))
d[, ano_mes:=as.Date(ano_mes)]
pred <- fread(file.path(root,"03_resultados","previsoes_demanda_cnes_sidra.csv"))
pred[, ano_mes:=as.Date(ano_mes)]
regs <- sort(unique(d$regiao_saude))
res <- list(); allpred <- list()
for (r in regs) {
  x <- d[regiao_saude==r][order(ano_mes)]
  tr <- x[ano<=2021]; te <- x[ano>=2022]
  y <- ts(tr$taxa_internacao, start=c(2015,1), frequency=12)
  f_ets <- forecast(ets(y), h=nrow(te))$mean
  f_ar <- forecast(auto.arima(y, seasonal=TRUE, stepwise=FALSE, approximation=FALSE), h=nrow(te))$mean
  # LightGBM ja previsto no arquivo
  pl <- pred[regiao_saude==r][order(ano_mes)]
  f_lgb <- pl$p_atual
  ens <- rowMeans(cbind(f_ets, f_ar, f_lgb), na.rm=TRUE)
  for (nm in c("ets","arima","lgbm","ensemble")) {
    f <- switch(nm, ets=f_ets, arima=f_ar, lgbm=f_lgb, ensemble=ens)
    e <- te$taxa_internacao - f
    res[[length(res)+1]] <- data.table(regiao_saude=r, modelo=nm, n=length(e),
      mae=mean(abs(e)), rmse=sqrt(mean(e^2)), mape=100*mean(abs(e)/pmax(te$taxa_internacao,1e-6)))
    allpred[[length(allpred)+1]] <- data.table(modelo=nm, y=as.numeric(te$taxa_internacao), f=as.numeric(f))
  }
}
out <- rbindlist(res)
ap <- rbindlist(allpred)
agg <- ap[, .(n=.N, mae=mean(abs(y-f)), rmse=sqrt(mean((y-f)^2)),
              mape=100*mean(abs(y-f)/pmax(y,1e-6)),
              r2=1-sum((y-f)^2)/sum((y-mean(y))^2)), by=modelo][order(mae)]
fwrite(ap, file.path(root,"04_tabelas","ml_forecast_demanda_pred.csv"))
fwrite(out, file.path(root,"04_tabelas","ml_forecast_demanda_regiao.csv"))
fwrite(agg, file.path(root,"04_tabelas","ml_forecast_demanda_metricas.csv"))
print(agg)
