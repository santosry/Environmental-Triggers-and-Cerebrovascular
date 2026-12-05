# Baixa populacao por idade e sexo do Censo 2022 (SIDRA 9606) para os municipios do RJ.
suppressPackageStartupMessages({library(sidrar); library(dplyr); library(tidyr); library(janitor); library(stringr)})
root <- normalizePath(".")
pop <- read.csv(file.path(root,"09_machine_learning","01_dados",
                          "populacao_sidra_municipio_rj_2010_2025.csv"),
                stringsAsFactors=FALSE)
codes <- sort(unique(pop$ibge7[!is.na(pop$ibge7)]))
fetch_chunks <- function(codes, chunk=25) {
  chunks <- split(codes, ceiling(seq_along(codes)/chunk))
  bind_rows(lapply(chunks, function(ch) {
    get_sidra(9606, geo="City", geo.filter=list("City"=ch), period="2022") |>
      clean_names()
  }))
}
x <- fetch_chunks(codes)
# colunas: municipio_codigo, sexo_codigo, cor_ou_raca_codigo, idade_codigo, idade, valor
x <- x |>
  mutate(across(c(municipio_codigo, sexo_codigo, cor_ou_raca_codigo, idade_codigo), as.character),
         valor = as.numeric(valor))
# total por municipio (sexo total, raca total, idade total)
tot <- x |> filter(sexo_codigo=="6794", cor_ou_raca_codigo=="95251", idade_codigo=="100362") |>
  transmute(ibge7=municipio_codigo, pop_total=valor)
fem <- x |> filter(sexo_codigo=="5", cor_ou_raca_codigo=="95251", idade_codigo=="100362") |>
  transmute(ibge7=municipio_codigo, pop_fem=valor)
masc <- x |> filter(sexo_codigo=="4", cor_ou_raca_codigo=="95251", idade_codigo=="100362") |>
  transmute(ibge7=municipio_codigo, pop_masc=valor)
# idade: sexo total, raca total, todas as idades; extrair idade inicial
idade <- x |> filter(sexo_codigo=="6794", cor_ou_raca_codigo=="95251", idade_codigo!="100362") |>
  mutate(idade_txt = idade,
         grupo5 = grepl("^[0-9]+ a [0-9]+ anos$", idade_txt),
         idade80 = grepl("^(8[0-9]|9[0-9]|100) anos", idade_txt),
         idade_ini = if_else(grupo5 | idade80,
                             as.numeric(str_extract(idade_txt, "^[0-9]+")), NA_real_))
agg <- idade |> filter(!is.na(idade_ini)) |>
  group_by(municipio_codigo) |>
  summarise(pop_0_14 = sum(valor[idade_ini < 15], na.rm=TRUE),
            pop_15_59 = sum(valor[idade_ini >= 15 & idade_ini < 60], na.rm=TRUE),
            pop_60mais = sum(valor[idade_ini >= 60], na.rm=TRUE),
            .groups="drop") |>
  rename(ibge7=municipio_codigo)
out <- tot |> left_join(fem, by="ibge7") |> left_join(masc, by="ibge7") |>
  left_join(agg, by="ibge7") |>
  mutate(pct_60mais = 100*pop_60mais/pop_total,
         pct_0_14 = 100*pop_0_14/pop_total,
         pct_fem = 100*pop_fem/pop_total,
         razao_masc_fem = pop_masc/pop_fem,
         indice_envelhecimento = 100*pop_60mais/pop_0_14,
         ibge6 = substr(ibge7,1,6)) |>
  select(ibge7, ibge6, pop_total, pop_fem, pop_masc, pop_0_14, pop_15_59, pop_60mais,
         pct_60mais, pct_0_14, pct_fem, razao_masc_fem, indice_envelhecimento)
write.csv(out, file.path(root,"01_dados","sidra_populacao_idade_sexo_2022.csv"), row.names=FALSE)
cat("municipios:", nrow(out), "\n")
cat("pop total:", sum(out$pop_total, na.rm=TRUE), "\n")
print(head(out,3))
