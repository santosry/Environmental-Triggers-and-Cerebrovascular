# Gera as figuras 2 e 3 do manuscrito RBEPID sem título embutido.
# Figura 2: mapa do RR máximo por macrorregião.
# Figura 3: distribuição dos grupos cerebrovasculares em barras horizontais.
suppressPackageStartupMessages({
  library(dplyr); library(tidyr); library(ggplot2); library(stringr)
  library(sf); library(geobr); library(viridisLite)
})
ROOT <- normalizePath(file.path(getwd()))
if (!dir.exists(file.path(ROOT, "outputs", "tables"))) {
  ROOT <- normalizePath(file.path(getwd(), "..", ".."))
}
TAB <- file.path(ROOT, "outputs", "tables")
FIG <- file.path(ROOT, "outputs", "figures")

# Figura 3
t1 <- read.csv(file.path(TAB, "tabela1_contagens_2010_2024.csv"),
               check.names = FALSE, encoding = "UTF-8")
long <- t1 |>
  select(grupo, internacoes, obitos) |>
  pivot_longer(c(internacoes, obitos), names_to = "fonte", values_to = "n") |>
  mutate(
    fonte = recode(fonte, internacoes = "Internações (SIH)",
                   obitos = "Óbitos (SIM)"),
    grupo = factor(grupo, levels = rev(t1$grupo))
  )
p3 <- ggplot(long, aes(x = n, y = grupo, fill = fonte)) +
  geom_col(width = 0.7, show.legend = FALSE) +
  geom_text(aes(label = scales::comma(n)), hjust = -0.08, size = 3.2) +
  facet_wrap(~ fonte, scales = "free_x") +
  scale_x_continuous(labels = scales::comma,
                     expand = expansion(mult = c(0, 0.14))) +
  scale_y_discrete(labels = function(x) str_wrap(x, width = 24)) +
  scale_fill_manual(values = c("Internações (SIH)" = "#2A788E",
                               "Óbitos (SIM)" = "#7F0000")) +
  labs(x = "Número de eventos", y = NULL) +
  theme_bw(base_size = 10) +
  theme(panel.grid.minor = element_blank(),
        panel.grid.major.y = element_blank(),
        strip.text = element_text(face = "bold"),
        axis.text.y = element_text(size = 9),
        plot.margin = margin(5, 12, 5, 5))
ggsave(file.path(FIG, "figura3_grupos_cid.png"), p3,
       width = 10, height = 4.725, dpi = 300, bg = "white")

# Figura 2
res <- read.csv(file.path(TAB, "tabela_modelos_resumo_2010_2024.csv"),
                check.names = FALSE, encoding = "UTF-8")
mapa_dados <- res |>
  filter(desfecho %in% c("internacoes_i60_i69", "obitos_i60_i69")) |>
  mutate(combinacao = paste0(
    if_else(desfecho == "internacoes_i60_i69", "Internações", "Óbitos"),
    ", ",
    if_else(exposicao == "temp_med", "temperatura", "umidade")
  )) |>
  select(macro_regiao, combinacao, rr_max)
lookup <- read.csv(file.path(ROOT, "..", "data_processed",
                             "lookup_municipio_macrorregiao.csv"),
                   check.names = FALSE, encoding = "UTF-8") |>
  mutate(ibge6 = str_pad(as.character(ibge6), 6, pad = "0"))
malha <- geobr::read_municipality(year = 2022, code_muni = 33, simplified = TRUE) |>
  mutate(ibge6 = substr(as.character(code_muni), 1, 6)) |>
  left_join(lookup |> select(ibge6, macro_regiao), by = "ibge6") |>
  filter(!is.na(macro_regiao))
malha_macro <- malha |>
  group_by(macro_regiao) |>
  summarise(geometry = sf::st_union(geometry), .groups = "drop")
mapa <- malha_macro |>
  inner_join(mapa_dados, by = "macro_regiao", relationship = "many-to-many")
p2 <- ggplot(mapa) +
  geom_sf(aes(fill = pmin(rr_max, 4)), colour = "white", linewidth = 0.3) +
  facet_wrap(~ combinacao, ncol = 2) +
  scale_fill_viridis_c(option = "viridis", limits = c(1, 4),
                       name = "RR máximo\n(>4 truncado)") +
  theme_void(base_size = 10) +
  theme(strip.text = element_text(face = "bold"),
        legend.position = "right",
        plot.margin = margin(5, 5, 5, 5))
ggsave(file.path(FIG, "figura2_mapa_rr.png"), p2,
       width = 10, height = 8, dpi = 300, bg = "white")
cat("Figuras 2 e 3 geradas\n")
