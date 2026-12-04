# Baixa SIH-RD de MG ou SP (2022-2024) e prepara coortes externas.
# Uso: Rscript 07_baixar_externo_estados.R MG
#      Rscript 07_baixar_externo_estados.R SP
suppressPackageStartupMessages({ library(microdatasus); library(data.table) })

args <- commandArgs(trailingOnly = TRUE)
uf <- toupper(args[1])
if (!uf %in% c("MG", "SP")) stop("UF deve ser MG ou SP")
prefixo <- if (uf == "MG") "31" else "35"
ml <- normalizePath(".")
outdir <- file.path(ml, "01_dados", paste0("externo_", tolower(uf)))
dir.create(outdir, showWarnings = FALSE, recursive = TRUE)
VARS <- c("N_AIH","IDENT","DT_INTER","DT_SAIDA","DIAG_PRINC","MUNIC_RES","MUNIC_MOV",
          "SEXO","IDADE","COD_IDADE","CNES","MORTE","CAR_INT","RACA_COR","UTI_MES_TO",
          "MARCA_UTI","DIAS_PERM","VAL_TOT","COMPLEX","NAT_JUR","ANO_CMPT","MES_CMPT")

cod2 <- function(x) sprintf("%02d", suppressWarnings(as.integer(as.character(x))))
partes <- list(); k <- 0L; falhas <- character(0)
for (ano in 2022:2024) for (mes in 1:12) {
  k <- k + 1L
  cat("Baixando", uf, ano, sprintf("%02d", mes), "(", k, "/36)\n")
  d <- tryCatch(fetch_datasus(year_start=ano, month_start=mes, year_end=ano, month_end=mes,
                              uf=uf, information_system="SIH-RD", vars=VARS, quiet=TRUE),
                error=function(e) { cat("  falha:", conditionMessage(e), "\n"); NULL })
  if (is.null(d)) { falhas <- c(falhas, sprintf("%d-%02d", ano, mes)); next }
  d <- as.data.table(d)
  d[, DT_INTER_d := as.Date(as.character(DT_INTER), format="%Y%m%d")]
  d <- d[!is.na(DT_INTER_d) & DT_INTER_d >= as.Date("2022-01-01") & DT_INTER_d <= as.Date("2024-12-31")]
  cid <- toupper(trimws(as.character(d$DIAG_PRINC)))
  cid3 <- substr(cid,1,3)
  d <- d[cid3 %in% c(sprintf("I%02d",60:69),"G45","G46")]
  d[, MUNIC_RES6 := sprintf("%06s", as.character(MUNIC_RES))]
  d <- d[substr(MUNIC_RES6,1,2)==prefixo]
  if (nrow(d)==0) next
  d[, sexo := unname(c("1"="M","3"="F")[as.character(SEXO)])]
  d[is.na(sexo), sexo := "I"]
  d[, idade_anos := suppressWarnings(as.numeric(as.character(IDADE)))]
  cod <- as.character(d$COD_IDADE)
  d[cod=="3", idade_anos := idade_anos/12]
  d[cod=="2", idade_anos := idade_anos/365]
  d[cod=="1", idade_anos := idade_anos/(365*24)]
  CAR_MAP <- c("01"="Eletiva","02"="Urgencia","03"="Acidente trabalho","04"="Acidente trajeto",
               "05"="Outros acidentes","06"="Outras lesoes","07"="Outros")
  RACA_MAP <- c("01"="Branca","02"="Preta","03"="Parda","04"="Amarela","05"="Indigena")
  d[, car_int := unname(CAR_MAP[cod2(CAR_INT)])]
  d[, raca_cor := unname(RACA_MAP[cod2(RACA_COR)])]
  d[, obito_hospitalar := as.integer(as.character(MORTE)=="1")]
  d[, uti := as.integer(!is.na(suppressWarnings(as.numeric(as.character(UTI_MES_TO)))) &
                         suppressWarnings(as.numeric(as.character(UTI_MES_TO))) > 0)]
  d[, complex_lab := unname(c("01"="Alta complexidade","02"="Media complexidade","03"="Basica")[cod2(COMPLEX)])]
  NAT_MAP <- c("1"="Administracao publica","2"="Entidades empresariais",
               "3"="Entidades sem fins lucrativos","4"="Pessoas fisicas","5"="Organizacoes internacionais")
  d[, nat_jur_lab := unname(NAT_MAP[substr(as.character(NAT_JUR),1,1)])]
  d[, MUNIC_MOV6 := sprintf("%06s", as.character(MUNIC_MOV))]
  d[, fluxo_inter := fifelse(is.na(MUNIC_MOV6), NA_integer_, as.integer(MUNIC_RES6 != MUNIC_MOV6))]
  d[, cid4 := toupper(trimws(as.character(DIAG_PRINC)))]
  d[, ano := as.integer(format(DT_INTER_d,"%Y"))]
  d[, pandemia := 0L]
  partes[[length(partes)+1L]] <- d[, .(N_AIH, CNES, DT_INTER_d, ano, obito_hospitalar,
                                       idade_anos, sexo, raca_cor, cid4, car_int,
                                       fluxo_inter, pandemia, nat_jur_lab, complex_lab,
                                       uti, DIAS_PERM, VAL_TOT)]
}
d <- rbindlist(partes, fill=TRUE)
cat("Linhas filtradas", uf, ":", nrow(d), "\n")
vol <- d[ano==2022, .N, by=CNES][, .(CNES, hospital_volume=as.numeric(N))]
med <- median(vol$hospital_volume, na.rm=TRUE)
d <- merge(d, vol, by="CNES", all.x=TRUE)
d[is.na(hospital_volume), hospital_volume := med]
d[, log_hospital_volume := log1p(hospital_volume)]
out <- file.path(outdir, paste0("ml_externo_", tolower(uf), ".csv"))
fwrite(d, out)
cat("Obitos:", sum(d$obito_hospitalar, na.rm=TRUE), "| prevalencia:", mean(d$obito_hospitalar, na.rm=TRUE), "\n")
cat("Falhas:", if(length(falhas)) paste(falhas, collapse=", ") else "nenhuma", "\n")
cat("Salvo em", out, "\n")
