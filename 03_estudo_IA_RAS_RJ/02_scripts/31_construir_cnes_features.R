# Constroi features de capacidade hospitalar a partir dos snapshots anuais do CNES.
suppressPackageStartupMessages({library(data.table)})
root <- normalizePath(".")
outdir <- file.path(root, "01_dados", "cnes")
lookup <- fread(file.path(root, "..", "01_DLNMs_RJ_cerebrovascular", "data_processed",
                          "lookup_municipio_macrorregiao.csv"), colClasses="character")
lookup[, ibge6 := sprintf("%06s", ibge6)]
lookup[, macro_regiao := trimws(macro_regiao)]

ICU <- c("61","62","63","74","75","76","77","78","79","80","81","82","83","85","86")
UTI_AD <- c("61","74","75","76","85","86")
UTI_PED <- c("62","63","77","78","79","80","81","82")
INTERM <- c("64","65","92","93","94","95")

st_all <- list(); lt_all <- list()
for (ano in 2014:2024) {
  st <- as.data.table(readRDS(file.path(outdir, sprintf("CNES-ST_%d_12.rds", ano))))
  lt <- as.data.table(readRDS(file.path(outdir, sprintf("CNES-LT_%d_12.rds", ano))))
  st[, ano := ano]; lt[, ano := ano]
  st[, CNES := trimws(as.character(CNES))]
  lt[, CNES := trimws(as.character(CNES))]
  st[, CODUFMUN := sprintf("%06s", as.character(CODUFMUN))]
  lt[, CODUFMUN := sprintf("%06s", as.character(CODUFMUN))]
  # Leitos: usar QT_EXIST e QT_SUS
  for (v in c("QT_EXIST","QT_SUS","QT_CONTR")) lt[, (v) := suppressWarnings(as.numeric(get(v)))]
  lt[, cod := sprintf("%02s", as.character(CODLEITO))]
  lt[, uti_flag := as.integer(cod %in% ICU)]
  lt[, uti_ad_flag := as.integer(cod %in% UTI_AD)]
  lt[, uti_ped_flag := as.integer(cod %in% UTI_PED)]
  lt[, interm_flag := as.integer(cod %in% INTERM)]
  lt[, compl_flag := as.integer(as.character(TP_LEITO) == "3")]
  agg <- lt[, .(
    leitos_total = sum(QT_EXIST, na.rm=TRUE),
    leitos_sus = sum(QT_SUS, na.rm=TRUE),
    leitos_contr = sum(QT_CONTR, na.rm=TRUE),
    uti_total = sum(QT_EXIST[uti_flag==1], na.rm=TRUE),
    uti_sus = sum(QT_SUS[uti_flag==1], na.rm=TRUE),
    uti_adulto = sum(QT_EXIST[uti_ad_flag==1], na.rm=TRUE),
    uti_ped_neo = sum(QT_EXIST[uti_ped_flag==1], na.rm=TRUE),
    leitos_interm = sum(QT_EXIST[interm_flag==1], na.rm=TRUE),
    leitos_compl = sum(QT_EXIST[compl_flag==1], na.rm=TRUE)
  ), by=.(CNES, ano)]
  agg[, uti_flag := as.integer(uti_total > 0)]
  agg[, uti_por_100leitos := fifelse(leitos_total > 0, 100 * uti_total / leitos_total, NA_real_)]
  # Estabelecimento: flags e municipio
  st2 <- unique(st[, .(CNES, ano, CODUFMUN,
                       hospital_nivel = as.integer(as.character(NIVATE_H) == "1"),
                       urgencia = as.integer(as.character(URGEMERG) == "1"),
                       atend_hosp = as.integer(as.character(ATENDHOS) == "1"),
                       tipo_unid = as.character(TP_UNID))])
  x <- merge(st2, agg, by=c("CNES","ano"), all.x=TRUE)
  for (v in c("leitos_total","leitos_sus","leitos_contr","uti_total","uti_sus",
              "uti_adulto","uti_ped_neo","leitos_interm","leitos_compl")) {
    set(x, which(is.na(x[[v]])), v, 0)
  }
  x[is.na(uti_flag), uti_flag := 0L]
  x[is.na(uti_por_100leitos), uti_por_100leitos := 0]
  st_all[[as.character(ano)]] <- x
}
cnes <- rbindlist(st_all, use.names=TRUE)
# municipio e regiao
cnes <- merge(cnes, lookup[, .(ibge6, macro_regiao)], by.x="CODUFMUN", by.y="ibge6", all.x=TRUE)
cnes[, municipio := CODUFMUN]
fwrite(cnes, file.path(outdir, "cnes_features_ano.csv"), na="NA")

# Agregado municipio-ano
mun <- cnes[leitos_total > 0, .(
  n_estab = .N,
  leitos_total = sum(leitos_total, na.rm=TRUE),
  leitos_sus = sum(leitos_sus, na.rm=TRUE),
  uti_total = sum(uti_total, na.rm=TRUE),
  uti_adulto = sum(uti_adulto, na.rm=TRUE),
  uti_ped_neo = sum(uti_ped_neo, na.rm=TRUE),
  leitos_compl = sum(leitos_compl, na.rm=TRUE),
  n_hosp_uti = sum(uti_flag, na.rm=TRUE),
  n_hospital_nivel = sum(hospital_nivel, na.rm=TRUE),
  n_urgencia = sum(urgencia, na.rm=TRUE),
  n_atend_hosp = sum(atend_hosp, na.rm=TRUE)
), by=.(municipio, ano, macro_regiao)]
mun[, pct_hosp_uti := fifelse(n_estab>0, 100*n_hosp_uti/n_estab, NA_real_)]
mun[, leitos_por_estab := fifelse(n_estab>0, leitos_total/n_estab, NA_real_)]
fwrite(mun, file.path(outdir, "cnes_municipio_ano.csv"), na="NA")

# Agregado regiao-ano (soma dos estabelecimentos localizados na regiao)
reg <- mun[, .(
  n_estab = sum(n_estab, na.rm=TRUE),
  leitos_total = sum(leitos_total, na.rm=TRUE),
  leitos_sus = sum(leitos_sus, na.rm=TRUE),
  uti_total = sum(uti_total, na.rm=TRUE),
  uti_adulto = sum(uti_adulto, na.rm=TRUE),
  uti_ped_neo = sum(uti_ped_neo, na.rm=TRUE),
  leitos_compl = sum(leitos_compl, na.rm=TRUE),
  n_hosp_uti = sum(n_hosp_uti, na.rm=TRUE),
  n_hospital_nivel = sum(n_hospital_nivel, na.rm=TRUE),
  n_urgencia = sum(n_urgencia, na.rm=TRUE),
  n_atend_hosp = sum(n_atend_hosp, na.rm=TRUE)
), by=.(macro_regiao, ano)]
reg[, pct_hosp_uti := fifelse(n_estab>0, 100*n_hosp_uti/n_estab, NA_real_)]
fwrite(reg, file.path(outdir, "cnes_regiao_ano.csv"), na="NA")
cat("OK cnes:", nrow(cnes), "| mun:", nrow(mun), "| reg:", nrow(reg), "\n")
print(reg[ano==2024][order(-uti_total)])
