# GAM espaco-temporal e painel com efeitos fixos para capacidade e acesso.
suppressPackageStartupMessages({library(data.table); library(mgcv); library(fixest); library(sf); library(geobr)})
root <- normalizePath("."); tab <- file.path(root,"09_machine_learning","04_tabelas")
# ---------- demanda: GAM com suavizacao temporal e efeito aleatorio de regiao ----------
d <- fread(file.path(root,"09_machine_learning","01_dados","ml_internacoes_cnes_sidra.csv"))
d[, ano_mes:=as.Date(ano_mes)]; d[, t:=as.numeric(ano_mes)/365.25]; d[, regiao_saude:=factor(regiao_saude)]
accr0 <- fread(file.path(root,"01_dados","acesso","acesso_uti_regiao_ano.csv")); accr0[, macro_regiao:=trimws(macro_regiao)]
d <- merge(d, accr0[,.(macro_regiao,ano,dist_uti_media)], by.x=c("regiao_saude","ano"), by.y=c("macro_regiao","ano"), all.x=TRUE)
d <- d[order(regiao_saude,ano_mes)]
d[, dist_uti_media_lag1:=shift(dist_uti_media), by=regiao_saude]
d[is.na(dist_uti_media_lag1), dist_uti_media_lag1:=dist_uti_media]
tr <- d[ano>=2015 & ano<=2021]; te <- d[ano>=2022 & ano<=2024]
f <- log_taxa ~ s(t, k=12) + regiao_saude + mes_sin + mes_cos + log_populacao +
  taxa_lag1 + taxa_ma3 + taxa_lag12 + taxa_ma12 + pandemia +
  uti_por_100k_lag1 + dist_uti_media_lag1 + pct_60mais
g <- gam(f, data=tr, method="REML")
p <- expm1(predict(g, newdata=te))
y <- te$taxa_internacao
met <- data.table(modelo="gam_espaco_temporal", n=length(y), mae=mean(abs(y-p)),
                  rmse=sqrt(mean((y-p)^2)), mape=100*mean(abs(y-p)/pmax(y,1e-6)),
                  r2=1-sum((y-p)^2)/sum((y-mean(y))^2), aic=AIC(g))
fwrite(met, file.path(tab,"ml_gam_demanda_metricas.csv"))
cat("GAM demanda:\n"); print(met)
# ---------- mortalidade 30d: GAM municipal com smooth espacial ----------
co <- fread(file.path(root,"01_dados","processados","coorte_30d.csv"),
            select=c("MUNIC_RES6","ano","obito_30d_hosp","obito_hospitalar","regiao_saude"))
co[, ibge6:=sprintf("%06s",as.character(MUNIC_RES6))]
m <- co[, .(internacoes=.N, obitos30=sum(obito_30d_hosp), obitos_hosp=sum(obito_hospitalar)), by=.(ibge6,ano)]
pop <- fread(file.path(root,"09_machine_learning","01_dados","populacao_sidra_municipio_rj_2010_2025.csv"),
             select=c("ibge6","ano","populacao"), colClasses=list(character="ibge6"))
pop[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, pop, by=c("ibge6","ano"), all.x=TRUE)
acc <- fread(file.path(root,"01_dados","acesso","acesso_uti_municipio_ano.csv"), colClasses=list(character="ibge6"))
acc[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, acc[,.(ibge6,ano,dist_uti_km)], by=c("ibge6","ano"), all.x=TRUE)
ind <- fread(file.path(root,"09_machine_learning","01_dados","indicadores_municipais_sidra_2022.csv"), colClasses=list(character="ibge6"))
ind[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, ind[,.(ibge6,alfabetizacao_2022,renda_media_2022,densidade_2022)], by="ibge6", all.x=TRUE)
idade <- fread(file.path(root,"01_dados","sidra_populacao_idade_sexo_2022.csv"), colClasses=list(character="ibge6"))
idade[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, idade[,.(ibge6,pct_60mais)], by="ibge6", all.x=TRUE)
geo <- read_municipality(code_muni="RJ", year=2022, showProgress=FALSE)
geo$ibge7 <- sprintf("%07s",as.character(geo$code_muni)); geo$ibge6 <- substr(geo$ibge7,1,6)
geo <- st_transform(geo,31983); cent <- st_centroid(geo); cent <- cbind(st_drop_geometry(cent)[,c("ibge6")], st_coordinates(cent))
setDT(cent); setnames(cent,c("X","Y"),c("x","y"))
m <- merge(m, cent, by="ibge6", all.x=TRUE)
m <- m[!is.na(populacao) & populacao>0 & !is.na(x) & !is.na(y) & !is.na(pct_60mais) & !is.na(dist_uti_km)]
m[, `:=`(log_renda=log1p(renda_media_2022), log_dens=log1p(densidade_2022))]
# GAM binomial agregado com smooth espacial e temporal
g2 <- gam(cbind(obitos30, internacoes-obitos30) ~ s(x,y,k=20) + s(ano,k=6) +
            pct_60mais + log_renda + log_dens + dist_uti_km,
          family=binomial, data=m, method="REML")
met2 <- data.table(modelo="gam_espacial_municipal", n=nrow(m), aic=AIC(g2),
                   deviance=deviance(g2), pearson=sum(residuals(g2,type="pearson")^2))
fwrite(met2, file.path(tab,"ml_gam_mortalidade_metricas.csv"))
cat("GAM mortalidade:\n"); print(met2); print(summary(g2)$s.table)
# ---------- painel fixest: regiao-ano ----------
reg <- co[, .(internacoes=.N, obitos30=sum(obito_30d_hosp)), by=.(regiao_saude,ano)]
cnes <- fread(file.path(root,"01_dados","cnes","cnes_regiao_ano.csv")); cnes[, macro_regiao:=trimws(macro_regiao)]
reg <- merge(reg, cnes[,.(macro_regiao,ano,uti_por_100k=100*uti_total/pmax(leitos_total,1),uti_total,leitos_total)],
             by.x=c("regiao_saude","ano"), by.y=c("macro_regiao","ano"), all.x=TRUE)
accr <- fread(file.path(root,"01_dados","acesso","acesso_uti_regiao_ano.csv"))
accr[, macro_regiao:=trimws(macro_regiao)]
reg <- merge(reg, accr[,.(macro_regiao,ano,dist_uti_media,pct_pop_50km)], by.x=c("regiao_saude","ano"), by.y=c("macro_regiao","ano"), all.x=TRUE)
reg[, letalidade:=obitos30/internacoes]
f1 <- feols(letalidade ~ uti_por_100k + dist_uti_media + pct_pop_50km | regiao_saude + ano,
            data=reg, weights=~internacoes, cluster=~regiao_saude)
f2 <- feols(log(internacoes) ~ uti_por_100k + dist_uti_media + pct_pop_50km | regiao_saude + ano,
            data=reg[internacoes>0], cluster=~regiao_saude)
saveRDS(list(f1=f1,f2=f2), file.path(tab,"ml_fixest_painel.rds"))
cf <- rbindlist(list(
  as.data.table(summary(f1)$coeftable, keep.rownames="termo")[, modelo:="letalidade_30d"],
  as.data.table(summary(f2)$coeftable, keep.rownames="termo")[, modelo:="log_internacoes"]
), fill=TRUE)
fwrite(cf, file.path(tab,"ml_fixest_painel_coef.csv"))
cat("Fixest:\n"); print(cf)
