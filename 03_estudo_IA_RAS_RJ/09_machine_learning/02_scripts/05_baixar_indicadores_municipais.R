# Baixa indicadores municipais do Censo 2022 (SIDRA) e densidade (geobr).
suppressPackageStartupMessages({
  library(sidrar); library(dplyr); library(tidyr); library(janitor)
  library(geobr); library(sf)
})
ml <- normalizePath(".")
pop_file <- file.path(ml, "01_dados", "populacao_sidra_municipio_rj_2010_2025.csv")
pop <- read.csv(pop_file, stringsAsFactors = FALSE)
codes <- unique(pop$ibge7)
codes <- codes[!is.na(codes)]

fetch_chunks <- function(table, codes, period = "2022", chunk_size = 30) {
  chunks <- split(codes, ceiling(seq_along(codes) / chunk_size))
  dplyr::bind_rows(lapply(chunks, function(ch) {
    get_sidra(table, geo = "City", geo.filter = list("City" = ch), period = period)
  }))
}

alfa <- fetch_chunks(9543, codes) |>
  clean_names() |>
  filter(sexo_codigo == 6794, cor_ou_raca_codigo == 95251,
         idade_codigo == 100362, variavel_codigo == 2513) |>
  transmute(ibge7 = as.character(municipio_codigo), alfabetizacao_2022 = as.numeric(valor))

renda <- fetch_chunks(10295, codes) |>
  clean_names() |>
  filter(sexo_codigo == 6794, cor_ou_raca_codigo == 95251,
         grupo_de_idade_codigo == 95253,
         variavel_codigo %in% c(13431, 13534)) |>
  mutate(variavel = ifelse(variavel_codigo == 13431, "renda_media_2022", "renda_mediana_2022")) |>
  select(ibge7 = municipio_codigo, variavel, valor) |>
  pivot_wider(names_from = variavel, values_from = valor) |>
  mutate(ibge7 = as.character(ibge7))

geo <- tryCatch(
  read_municipality(code_muni = "RJ", year = 2022),
  error = function(e) NULL
)
if (!is.null(geo)) {
  geo$area_km2 <- as.numeric(sf::st_area(geo)) / 1e6
  geo <- st_drop_geometry(geo) |>
    transmute(ibge7 = as.character(code_muni), area_km2)
} else {
  geo <- data.frame(ibge7 = character(), area_km2 = numeric())
}

pop22 <- pop |>
  filter(ano == 2022) |>
  group_by(ibge7) |>
  summarise(populacao_2022 = sum(populacao, na.rm = TRUE), .groups = "drop") |>
  mutate(ibge7 = as.character(ibge7))

out <- pop22 |>
  left_join(alfa, by = "ibge7") |>
  left_join(renda, by = "ibge7") |>
  left_join(geo, by = "ibge7") |>
  mutate(
    ibge6 = substr(ibge7, 1, 6),
    densidade_2022 = ifelse(!is.na(area_km2) & area_km2 > 0,
                            populacao_2022 / area_km2, NA_real_),
    renda_media_2022 = as.numeric(renda_media_2022),
    renda_mediana_2022 = as.numeric(renda_mediana_2022),
    alfabetizacao_2022 = as.numeric(alfabetizacao_2022)
  ) |>
  select(ibge6, ibge7, populacao_2022, area_km2, densidade_2022,
         alfabetizacao_2022, renda_media_2022, renda_mediana_2022)

write.csv(out, file.path(ml, "01_dados", "indicadores_municipais_sidra_2022.csv"), row.names = FALSE)
cat("Indicadores:", nrow(out), "municípios\n")
print(head(out, 5))
