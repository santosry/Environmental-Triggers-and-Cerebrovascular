# Acesso territorial: distancia do centroide municipal a municipios com UTI.
suppressPackageStartupMessages({library(data.table); library(sf); library(geobr)})
root <- normalizePath("."); out <- file.path(root,"01_dados","acesso"); dir.create(out, showWarnings=FALSE, recursive=TRUE)
geo <- read_municipality(code_muni="RJ", year=2022, showProgress=FALSE)
geo$ibge7 <- sprintf("%07s", as.character(geo$code_muni)); geo$ibge6 <- substr(geo$ibge7,1,6)
geo <- st_transform(geo, 31983)
cent <- st_centroid(geo); cent <- cbind(st_drop_geometry(cent)[,c("ibge7","ibge6","name_muni")], st_coordinates(cent))
setDT(cent); setnames(cent,c("X","Y"),c("x","y"))
cnes <- fread(file.path(root,"01_dados","cnes","cnes_municipio_ano.csv"), colClasses=list(character="municipio"))
cnes[, ibge6 := sprintf("%06s", as.character(municipio))]
cnes <- cnes[, .(ibge6, ano, uti_total, leitos_total, n_hosp_uti)]
pop <- fread(file.path(root,"09_machine_learning","01_dados","populacao_sidra_municipio_rj_2010_2025.csv"),
             select=c("ibge7","ibge6","macro_regiao","ano","populacao"), colClasses=list(character=c("ibge7","ibge6")))
pop[, `:=`(ibge7=sprintf("%07s",ibge7), ibge6=sprintf("%06s",ibge6))]
pop <- pop[!is.na(populacao) & populacao>0]
# anos 2014-2024
res <- list()
for (ano in 2014:2024) {
  u <- unique(cnes[ano==ano & uti_total>0, ibge6])
  if (!length(u)) next
  cu <- cent[ibge6 %in% u]
  # distancia euclidiana em km, com fator de sinuosidade 1,3
  d <- as.matrix(dist(cbind(cent$x,cent$y)/1000))
  idx <- which(cent$ibge6 %in% u)
  dmin <- apply(d[,idx,drop=FALSE],1,min) * 1.3
  tmp <- data.table(ibge6=cent$ibge6, ibge7=cent$ibge7, ano=ano, dist_uti_km=dmin)
  res[[as.character(ano)]] <- tmp
}
ac <- rbindlist(res)
ac <- merge(ac, pop[,.(ibge6,ano,populacao,macro_regiao)], by=c("ibge6","ano"), all.x=TRUE)
fwrite(ac, file.path(out,"acesso_uti_municipio_ano.csv"))
# regiao: media ponderada por populacao e distancia minima
reg <- ac[, .(dist_uti_media=weighted.mean(dist_uti_km, populacao, na.rm=TRUE),
              dist_uti_min=min(dist_uti_km, na.rm=TRUE),
              pct_pop_50km=100*weighted.mean(dist_uti_km>50, populacao, na.rm=TRUE),
              pct_pop_100km=100*weighted.mean(dist_uti_km>100, populacao, na.rm=TRUE),
              populacao=sum(populacao,na.rm=TRUE)), by=.(macro_regiao,ano)]
fwrite(reg, file.path(out,"acesso_uti_regiao_ano.csv"))
cat("OK acesso\n"); print(head(reg[ano==2024][order(-dist_uti_media)]))
