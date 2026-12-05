# Painel bayesiano: distribuicao das inclinacoes de calibracao por hospital e risco espacial 2024.
suppressPackageStartupMessages({library(data.table); library(ggplot2); library(sf); library(geobr); library(patchwork)})
root <- normalizePath("."); tab <- file.path(root,"09_machine_learning","04_tabelas"); fig <- file.path(root,"09_machine_learning","05_figuras","suplementares")
h <- fread(file.path(tab,"ml_bayes_calibracao_hospital.csv"))
a <- fread(file.path(tab,"ml_bayes_espacial_area.csv"))
# painel A
pA <- ggplot(h, aes(x=slope)) +
  geom_histogram(bins=24, fill="#2166ac", color="white", alpha=0.9) +
  geom_vline(xintercept=0.807, color="#b2182b", linewidth=0.8, linetype="dashed") +
  geom_vline(xintercept=1, color="black", linewidth=0.5) +
  labs(x="Inclinação de calibração por hospital", y="Hospitais",
       title="A. Calibração bayesiana por hospital") +
  theme_bw(base_size=10) + theme(panel.grid.minor=element_blank())
# painel B
geo <- read_municipality(code_muni="RJ", year=2022, showProgress=FALSE)
geo$ibge6 <- substr(sprintf("%07s",as.character(geo$code_muni)),1,6)
g <- merge(geo, a[ano==2024, .(ibge6, mean, p_excede_20)], by="ibge6", all.x=FALSE)
pB <- ggplot(g) + geom_sf(aes(fill=mean), color="white", linewidth=0.12) +
  scale_fill_viridis_c(option="magma", labels=scales::percent, name="Risco") +
  labs(title="B. Risco bayesiano de óbito em 30 dias, 2024") +
  theme_void(base_size=10) + theme(legend.position="right", plot.title=element_text(size=10))
p <- pA + pB + plot_layout(widths=c(1,1.25))
ggsave(file.path(fig,"fig_bayes_painel_calibracao_espacial.png"), p, width=9, height=4.4, dpi=300)
cat("ok\n")
