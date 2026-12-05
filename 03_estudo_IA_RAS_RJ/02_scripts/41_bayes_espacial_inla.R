# Modelo espaco-temporal bayesiano (BYM2) para obito em 30 dias por municipio.
suppressPackageStartupMessages({library(data.table); library(INLA); library(sf); library(geobr); library(spdep)})
root <- normalizePath("."); tab <- file.path(root,"09_machine_learning","04_tabelas"); fig <- file.path(root,"09_machine_learning","05_figuras","suplementares")
# coorte 30d
co <- fread(file.path(root,"01_dados","processados","coorte_30d.csv"), select=c("MUNIC_RES6","ano","obito_30d_hosp"))
co[, ibge6:=sprintf("%06s",as.character(MUNIC_RES6))]
m <- co[, .(internacoes=.N, obitos=sum(obito_30d_hosp)), by=.(ibge6,ano)]
m <- m[internacoes>0 & obitos<=internacoes]
pop <- fread(file.path(root,"09_machine_learning","01_dados","populacao_sidra_municipio_rj_2010_2025.csv"), select=c("ibge6","ano","populacao"), colClasses=list(character="ibge6"))
pop[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, pop, by=c("ibge6","ano"), all.x=TRUE)
ind <- fread(file.path(root,"09_machine_learning","01_dados","indicadores_municipais_sidra_2022.csv"), colClasses=list(character="ibge6"))
ind[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, ind[,.(ibge6,renda_media_2022,densidade_2022)], by="ibge6", all.x=TRUE)
idade <- fread(file.path(root,"01_dados","sidra_populacao_idade_sexo_2022.csv"), colClasses=list(character="ibge6"))
idade[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, idade[,.(ibge6,pct_60mais)], by="ibge6", all.x=TRUE)
acc <- fread(file.path(root,"01_dados","acesso","acesso_uti_municipio_ano.csv"), colClasses=list(character="ibge6"))
acc[, ibge6:=sprintf("%06s",ibge6)]
m <- merge(m, acc[,.(ibge6,ano,dist_uti_km)], by=c("ibge6","ano"), all.x=TRUE)
# geometria
geo <- read_municipality(code_muni="RJ", year=2022, showProgress=FALSE)
geo$ibge7 <- sprintf("%07s",as.character(geo$code_muni)); geo$ibge6 <- substr(geo$ibge7,1,6)
g <- merge(geo, m, by="ibge6", all.x=FALSE)
g <- g[!is.na(g$populacao) & g$populacao>0 & !is.na(g$pct_60mais) & !is.na(g$dist_uti_km) & !is.na(g$renda_media_2022),]
g <- g[order(g$ibge6, g$ano),]
g$id_area <- match(g$ibge6, sort(unique(g$ibge6)))
# grafo
gs <- st_as_sf(g[!duplicated(g$ibge6),])
gs <- st_transform(gs, 31983)
nb <- poly2nb(gs, queen=TRUE)
cat("municipios:",nrow(gs),"sem vizinhos:",sum(card(nb)==0),"\n")
if (any(card(nb)==0)) {
  # conecta ilhas ao vizinho mais proximo pelo centroide
  cent <- st_coordinates(st_centroid(gs))
  for (i in which(card(nb)==0)) {
    d <- sqrt((cent[,1]-cent[i,1])^2 + (cent[,2]-cent[i,2])^2)
    j <- which.min(ifelse(seq_along(d)==i, Inf, d))
    nb[[i]] <- as.integer(j); nb[[j]] <- sort(unique(c(nb[[j]], i)))
  }
}
nb2INLA(file.path(root,"01_dados","municipios_rj.graph"), nb)
ginla <- inla.read.graph(file.path(root,"01_dados","municipios_rj.graph"))
g$log_renda <- log1p(g$renda_media_2022)
g$log_dens <- log1p(g$densidade_2022)
# modelo
form <- obitos ~ 1 + pct_60mais + log_renda + log_dens + dist_uti_km +
  f(ano, model="rw1") + f(id_area, model="bym2", graph=ginla, scale.model=TRUE)
fit <- inla(form, data=as.data.frame(g), family="binomial", Ntrials=g$internacoes,
            control.compute=list(dic=TRUE,waic=TRUE,cpo=TRUE,config=TRUE),
            control.predictor=list(compute=TRUE))
saveRDS(fit, file.path(root,"09_machine_learning","03_resultados","modelo_bayes_espacial.rds"))
cat("INLA ok
"); print(summary(fit)$fixed)
fx <- as.data.table(fit$summary.fixed, keep.rownames="parametro")
fwrite(fx, file.path(tab,"ml_bayes_espacial_fixef.csv"))
# risco posterior por municipio-ano
post <- as.data.table(fit$summary.fitted.values)
post[, `:=`(ibge6=g$ibge6, ano=g$ano, municipio=g$name_muni, internacoes=g$internacoes, obitos=g$obitos)]
# probabilidade de exceder o risco medio global
glob <- mean(g$obitos)/mean(g$internacoes)
post[, p_excede_20:=1-pnorm(0.20, mean, sd)]
fwrite(post, file.path(tab,"ml_bayes_espacial_area.csv"))
diag <- data.table(n=nrow(g), municipios=uniqueN(g$ibge6), dic=fit$dic$dic, waic=fit$waic$waic,
                   cpo=mean(fit$cpo$cpo,na.rm=TRUE), tempo=as.numeric(fit$cpu.used["Total"]))
fwrite(diag, file.path(tab,"ml_bayes_espacial_diagnostico.csv"))
sink(file.path(root,"03_analises","log_bayes_espacial.txt")); print(summary(fit)); print(fx); print(diag); sink()
cat("OK\n"); print(fx); print(diag)
# mapa 2024
g24 <- g[g$ano==2024,]
g24$risco <- post[ano==2024]$mean[match(g24$ibge6, post[ano==2024]$ibge6)]
p <- ggplot2::ggplot(g24) + ggplot2::geom_sf(ggplot2::aes(fill=risco), color="white", linewidth=0.15) +
  ggplot2::scale_fill_viridis_c(option="magma", labels=scales::percent) +
  ggplot2::labs(fill="Risco", title="Risco bayesiano de óbito em 30 dias", subtitle="Municípios do Rio de Janeiro, 2024") +
  ggplot2::theme_void(base_size=11) + ggplot2::theme(legend.position="bottom", plot.title=ggplot2::element_text(face="bold"))
ggplot2::ggsave(file.path(fig,"fig_bayes_risco_30d_2024.png"), p, width=7, height=6, dpi=300)
