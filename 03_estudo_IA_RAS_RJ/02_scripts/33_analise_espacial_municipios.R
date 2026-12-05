# Analise espacial municipal: Moran global, LISA e modelo espacial.
suppressPackageStartupMessages({
  library(data.table); library(sf); library(geobr); library(spdep); library(spatialreg)
  library(ggplot2); library(viridisLite)
})
root <- normalizePath(".")
mlroot <- file.path(root,"09_machine_learning")
out <- file.path(mlroot,"04_tabelas"); fig <- file.path(mlroot,"05_figuras","suplementares")
dir.create(fig, showWarnings=FALSE, recursive=TRUE)
lookup <- fread(file.path(root,"..","01_DLNMs_RJ_cerebrovascular","data_processed","lookup_municipio_macrorregiao.csv"), colClasses="character")
lookup[, ibge6 := sprintf("%06s", ibge6)]
# coorte
co <- fread(file.path(root,"01_dados","processados","coorte_glmm_2014_2024.csv"),
            select=c("MUNIC_RES6","ano","obito_hospitalar","CNES"))
co[, ibge6 := sprintf("%06s", as.character(MUNIC_RES6))]
co <- merge(co, lookup[,.(ibge6,ibge7,mun_nome,macro_regiao)], by="ibge6", all.x=TRUE)
# populacao
pop <- fread(file.path(root,"09_machine_learning","01_dados","populacao_sidra_municipio_rj_2010_2025.csv"),
             select=c("ibge7","ano","populacao"))
pop[, ibge7 := sprintf("%07s", as.character(ibge7))]
# agregado municipio
m <- co[, .(internacoes=.N, obitos=sum(obito_hospitalar,na.rm=TRUE)), by=.(ibge7, ano)]
m <- merge(m, pop, by=c("ibge7","ano"), all=TRUE)
m[is.na(internacoes), internacoes := 0]; m[is.na(obitos), obitos := 0]
m <- m[!is.na(populacao) & populacao>0]
mun <- m[, .(internacoes=sum(internacoes), obitos=sum(obitos), populacao=sum(populacao)), by=ibge7]
mun[, taxa_internacao := 1e5*internacoes/populacao]
mun[, taxa_mortalidade := 1e5*obitos/populacao]
mun[, letalidade := 100*obitos/pmax(internacoes,1)]
# SIDRA indicadores
ind <- fread(file.path(root,"09_machine_learning","01_dados","indicadores_municipais_sidra_2022.csv"), colClasses=list(character=c("ibge6","ibge7")))
ind[, ibge7 := sprintf("%07s", as.character(ibge7))]
mun <- merge(mun, ind[,.(ibge7,alfabetizacao_2022,renda_media_2022,densidade_2022)], by="ibge7", all.x=TRUE)
idade <- fread(file.path(root,"01_dados","sidra_populacao_idade_sexo_2022.csv"), colClasses=list(character=c("ibge6","ibge7")))
idade[, ibge7 := sprintf("%07s", as.character(ibge7))]
mun <- merge(mun, idade[,.(ibge7,pct_60mais,pct_0_14,indice_envelhecimento)], by="ibge7", all.x=TRUE)
# CNES: media 2014-2024 por municipio
cnes <- fread(file.path(root,"01_dados","cnes","cnes_municipio_ano.csv"), colClasses=list(character="municipio"))
cnes[, ibge6 := sprintf("%06s", as.character(municipio))]
cnes <- merge(cnes, pop[,.(ibge7,ano,populacao)], by.x=c("ibge6","ano"), by.y=c("ibge7","ano"), all.x=TRUE, suffixes=c("",".pop"))
# corrigir: pop usa ibge7; criar ibge6 na pop
pop[, ibge6 := substr(ibge7,1,6)]
cnes <- fread(file.path(root,"01_dados","cnes","cnes_municipio_ano.csv"), colClasses=list(character="municipio"))
cnes[, ibge6 := sprintf("%06s", as.character(municipio))]
cnes <- merge(cnes, pop[,.(ibge6,ano,populacao)], by=c("ibge6","ano"), all.x=TRUE)
cnes[, leitos_100k := 1e5*leitos_total/populacao]
cnes[, uti_100k := 1e5*uti_total/populacao]
cnes[, uti_por_100leitos := fifelse(leitos_total>0, 100*uti_total/leitos_total, 0)]
cm <- cnes[, .(leitos_100k=mean(leitos_100k,na.rm=TRUE), uti_100k=mean(uti_100k,na.rm=TRUE),
               uti_por_100leitos=mean(uti_por_100leitos,na.rm=TRUE), n_hosp_uti=mean(n_hosp_uti,na.rm=TRUE)),
           by=.(ibge6)]
cm <- merge(cm, lookup[,.(ibge6,ibge7)], by="ibge6", all.x=TRUE)
cm <- cm[!is.na(ibge7), .(ibge7, leitos_100k, uti_100k, uti_por_100leitos, n_hosp_uti)]
mun <- merge(mun, cm, by="ibge7", all.x=TRUE)
mun[, log_renda := log1p(renda_media_2022)]
mun[, log_dens := log1p(densidade_2022)]
mun[, log_internacao := log1p(taxa_internacao)]
mun[, log_mortalidade := log1p(taxa_mortalidade)]
# geometria
geo <- read_municipality(code_muni="RJ", year=2022, showProgress=FALSE)
geo$ibge7 <- sprintf("%07s", as.character(geo$code_muni))
g <- merge(geo, mun, by="ibge7", all.x=FALSE)
g <- st_transform(g, 31983) # SIRGAS 2000 / UTM 23S
vars_req <- c("taxa_internacao","taxa_mortalidade","letalidade","uti_100k","leitos_100k","pct_60mais","log_renda","log_dens")
g <- g[complete.cases(as.data.frame(g)[, vars_req]), ]
cat("Municipios completos:", nrow(g), "de", nrow(geo), "
")
nb <- poly2nb(g, queen=TRUE)
lw <- nb2listw(nb, style="W", zero.policy=TRUE)
# Moran global
mor <- function(v, nome) {
  mt <- moran.test(g[[v]], lw, zero.policy=TRUE)
  data.table(variavel=nome, moran_i=as.numeric(mt$estimate[1]), esperado=as.numeric(mt$estimate[2]),
             sd=as.numeric(mt$estimate[3]), p=mt$p.value)
}
mtab <- rbindlist(list(
  mor("taxa_internacao","Taxa de internação"),
  mor("taxa_mortalidade","Taxa de mortalidade"),
  mor("letalidade","Letalidade hospitalar"),
  mor("uti_100k","Leitos de UTI por 100 mil"),
  mor("leitos_100k","Leitos totais por 100 mil")
))
fwrite(mtab, file.path(out,"ml_espacial_moran.csv"))
# LISA
lm <- localmoran(g$taxa_mortalidade, lw, zero.policy=TRUE)
g$lisa_i <- lm[,1]; g$lisa_p <- lm[,5]
g$cluster <- "Não significativo"
g$cluster[g$lisa_p < 0.05 & g$lisa_i > 0] <- "Alto-Alto"
g$cluster[g$lisa_p < 0.05 & g$lisa_i < 0] <- "Baixo-Baixo"
fwrite(as.data.frame(g)[,c("ibge7","name_muni","taxa_internacao","taxa_mortalidade","letalidade","lisa_i","lisa_p","cluster")],
       file.path(out,"ml_espacial_lisa.csv"))
# modelos espaciais
mods <- list()
for (y in c("log_mortalidade","log_internacao")) {
  f <- as.formula(paste(y, "~ log_renda + log_dens + pct_60mais + uti_100k + leitos_100k"))
  d <- as.data.frame(g)
  fit_lm <- lm(f, data=d)
  fit_lag <- lagsarlm(f, data=d, listw=lw, zero.policy=TRUE)
  fit_err <- errorsarlm(f, data=d, listw=lw, zero.policy=TRUE)
  mods[[paste0(y,"_lm")]] <- data.table(modelo=paste0(y,"_lm"), AIC=AIC(fit_lm), rho=NA_real_, lambda=NA_real_)
  mods[[paste0(y,"_lag")]] <- data.table(modelo=paste0(y,"_lag"), AIC=AIC(fit_lag), rho=as.numeric(fit_lag$rho), lambda=NA_real_)
  mods[[paste0(y,"_err")]] <- data.table(modelo=paste0(y,"_err"), AIC=AIC(fit_err), rho=NA_real_, lambda=as.numeric(fit_err$lambda))
  # coeficientes do lag
  cf <- summary(fit_lag)$Coef
  cf <- data.table(variavel=rownames(cf), estimativa=cf[,1], ep=cf[,2], z=cf[,3], p=cf[,4], modelo=paste0(y,"_lag"))
  fwrite(cf, file.path(out,paste0("ml_espacial_coef_",y,".csv")))
}
fwrite(rbindlist(mods), file.path(out,"ml_espacial_modelos.csv"))
# figura LISA
g$cluster <- factor(g$cluster, levels=c("Alto-Alto","Baixo-Baixo","Não significativo"))
p <- ggplot(g) + geom_sf(aes(fill=cluster), color="white", linewidth=0.15) +
  scale_fill_manual(values=c("Alto-Alto"="#b2182b","Baixo-Baixo"="#2166ac","Não significativo"="#e0e0e0")) +
  labs(fill="LISA", title="Mortalidade hospitalar por AVC: clusters espaciais",
       subtitle="Municípios do Rio de Janeiro, 2014-2024") +
  theme_void(base_size=11) + theme(legend.position="bottom", plot.title=element_text(face="bold"))
ggsave(file.path(fig,"fig_ml_lisa_mortalidade.png"), p, width=7, height=6, dpi=300)
cat("Moran:\n"); print(mtab)
cat("Modelos:\n"); print(rbindlist(mods))
