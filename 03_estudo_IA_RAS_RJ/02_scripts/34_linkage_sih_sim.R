# Vinculacao SIH-SIM e definicao de desfecho em 30 dias.
#
# Decisao metodologica:
# - Desfecho primario: obito hospitalar dentro de 30 dias da internacao,
#   definido no proprio SIH por MORTE=1 e DIAS_PERM<=30.
# - A vinculacao SIH-SIM e usada para validar os obitos hospitalares e,
#   em sensibilidade, para obitos pos-alta com pareamento conservador.
# - Sem identificador unico, o pareamento pos-alta por municipio/idade/sexo/data
#   gerou excesso de falsos positivos; por isso nao e usado como desfecho primario.
suppressPackageStartupMessages({library(data.table)})
root <- normalizePath(".")
proc <- file.path(root,"01_dados","processados")
simdir <- file.path(root,"01_dados","brutos_sim")
out <- file.path(proc,"coorte_30d.csv")

sih <- fread(file.path(proc,"coorte_glmm_2014_2024.csv"),
             select=c("N_AIH","CNES","DT_INTER_d","DT_SAIDA","MUNIC_RES6","idade_anos",
                      "sexo","cid3","obito_hospitalar","ano","regiao_saude","DIAS_PERM"),
             colClasses=list(character=c("N_AIH","CNES","MUNIC_RES6")))
sih[, `:=`(CNES=sprintf("%07s", as.character(CNES)),
           MUNIC_RES6=sprintf("%06s", as.character(MUNIC_RES6)),
           DT_INTER=as.Date(DT_INTER_d),
           DT_SAIDA=as.Date(as.character(DT_SAIDA), format="%Y%m%d"))]
sih[, idade_sih:=as.integer(round(idade_anos))]
sih[, `:=`(idade_min=idade_sih-1L, idade_max=idade_sih+1L)]
sih[, sexo_sim:=fifelse(sexo=="M",1L,fifelse(sexo=="F",2L,NA_integer_))]
sih[, DT_SAIDA:=fifelse(is.na(DT_SAIDA), DT_INTER+30, DT_SAIDA)]
sih[, DIAS_PERM:=fifelse(is.na(DIAS_PERM), as.numeric(DT_SAIDA-DT_INTER), DIAS_PERM)]
sih[, followup_completo:=DT_INTER <= as.Date("2024-12-01")]
sih[, id:=.I]
# desfecho primario
sih[, obito_30d_hosp:=as.integer(obito_hospitalar==1 & DIAS_PERM<=30)]

sim <- rbindlist(lapply(2014:2024, function(ano) {
  x <- as.data.table(readRDS(file.path(simdir,sprintf("sim_do_rj_%d.rds",ano))))
  x[, ano:=ano]; x
}), use.names=TRUE, fill=TRUE)
sim[, `:=`(DTOBITO=as.Date(as.character(DTOBITO), format="%d%m%Y"),
           DTNASC=as.Date(as.character(DTNASC), format="%d%m%Y"),
           CODMUNRES=sprintf("%06s", as.character(CODMUNRES)),
           CODESTAB=sprintf("%07s", as.character(CODESTAB)))]
sim[, idade_sim:=as.integer(floor(as.numeric(DTOBITO-DTNASC)/365.25))]
sim[is.na(idade_sim), idade_sim:=as.integer(as.numeric(as.character(IDADE)) %/% 10)]
sim[, sexo_sim:=as.integer(as.character(SEXO))]
sim[, causa_circ:=substr(as.character(CAUSABAS),1,1)=="I" | substr(as.character(CAUSABAS),1,3) %in% c("G45","G46")]
sim[, id_sim:=.I]
sim <- sim[!is.na(DTOBITO) & !is.na(idade_sim) & !is.na(sexo_sim)]

# ---------- 1. obitos hospitalares: CNES + sexo + idade +/-1 + data ----------
cand_h <- sim[sih[obito_hospitalar==1],
  on=.(CODESTAB=CNES, sexo_sim=sexo_sim, idade_sim>=idade_min, idade_sim<=idade_max,
       DTOBITO>=DT_INTER, DTOBITO<=DT_SAIDA),
  nomatch=0, allow.cartesian=TRUE,
  .(id, id_sim, CNES, DTOBITO, DT_INTER, DT_SAIDA, idade_sim=idade_sim, idade_sih=i.idade_sih,
    causa_circ, LOCOCOR)]
cand_h[, dist:=abs(as.numeric(DTOBITO-DT_SAIDA))]
cand_h[, amb:=.N>1, by=id]
setorder(cand_h, id, dist, DTOBITO)
link_h <- cand_h[, .SD[1], by=id]
link_h[, tipo_link:="hospitalar"]

# ---------- 2. pos-alta conservador: mesmo municipio, sexo, idade exata, ate 7 dias ----------
sih[, `:=`(DT_POS_MIN=DT_SAIDA+1, DT_POS_MAX=DT_SAIDA+7)]
base_pos <- sih[obito_hospitalar==0 & followup_completo==TRUE & !id %in% link_h$id]
cand_p <- sim[base_pos,
  on=.(CODMUNRES=MUNIC_RES6, sexo_sim=sexo_sim, idade_sim=idade_sih,
       DTOBITO>=DT_POS_MIN, DTOBITO<=DT_POS_MAX),
  nomatch=0, allow.cartesian=TRUE,
  .(id, id_sim, CNES, CODESTAB, DTOBITO, DT_INTER, DT_SAIDA, causa_circ, LOCOCOR)]
cand_p <- cand_p[causa_circ==TRUE & (is.na(CODESTAB) | CODESTAB==CNES)]
cand_p[, dist:=as.numeric(DTOBITO-DT_SAIDA)]
cand_p[, amb:=.N>1, by=id]
setorder(cand_p, id, dist, DTOBITO)
link_p <- cand_p[, .SD[1], by=id]
link_p[, tipo_link:="pos_alta_conservador"]

link <- rbindlist(list(link_h, link_p), use.names=TRUE, fill=TRUE)
link[, dias_ate_obito:=as.numeric(DTOBITO-DT_INTER)]
link[, obito_30d_sim:=as.integer(dias_ate_obito>=0 & dias_ate_obito<=30)]

base <- sih[, .(id,N_AIH,CNES,DT_INTER,DT_SAIDA,MUNIC_RES6,idade_anos,sexo,cid3,
                obito_hospitalar,ano,regiao_saude,followup_completo,DIAS_PERM,
                obito_30d_hosp)]
base <- merge(base, link[, .(id, id_sim, DTOBITO, tipo_link, dias_ate_obito,
                             obito_30d_sim, amb, causa_circ, LOCOCOR)],
              by="id", all.x=TRUE)
base[is.na(obito_30d_sim), obito_30d_sim:=0L]
base[, obito_30d_sim:=pmax(obito_30d_sim, obito_30d_hosp)]
base[, dias_ate_obito:=fifelse(obito_hospitalar==1 & is.na(dias_ate_obito),
                               as.numeric(DIAS_PERM), dias_ate_obito)]
base[is.na(amb), amb:=FALSE]

val <- data.table(
  n=nrow(base),
  obitos_hosp=sum(base$obito_hospitalar),
  obitos_hosp_30d=sum(base$obito_30d_hosp),
  link_hosp=sum(base$tipo_link=="hospitalar",na.rm=TRUE),
  pct_link_hosp=100*sum(base$tipo_link=="hospitalar",na.rm=TRUE)/sum(base$obito_hospitalar),
  pos_alta_cons=sum(base$tipo_link=="pos_alta_conservador",na.rm=TRUE),
  obitos_30d_sim=sum(base$obito_30d_sim),
  ambiguos=sum(base$amb==TRUE,na.rm=TRUE)
)
print(val)
print(table(base$obito_hospitalar, base$obito_30d_hosp, useNA="ifany"))
print(table(base$obito_30d_hosp, base$obito_30d_sim, useNA="ifany"))
print(table(base$tipo_link, useNA="ifany"))
fwrite(base, out, na="NA")
fwrite(val, file.path(root,"09_machine_learning","04_tabelas","ml_linkage_sih_sim_validacao.csv"), na="NA")
cat("Salvo:", out, "linhas", nrow(base), "\n")
