# Validacao automatizada dos principais arquivos com pointblank.
suppressPackageStartupMessages({library(data.table); library(pointblank)})
root <- normalizePath("."); res <- file.path(root,"03_resultados")
x <- fread(file.path(root,"01_dados","ml_mortalidade_30d.csv.gz"), select=c("idade_anos","obito_30d_hosp","CNES","ano","sexo"))
agent <- create_agent(x, tbl_name="ml_mortalidade_30d", label="Validacao da base de 30 dias") |>
  col_vals_between(idade_anos, 0, 120) |>
  col_vals_in_set(obito_30d_hosp, c(0,1)) |>
  col_vals_not_null(CNES) |>
  col_vals_between(ano, 2014, 2024) |>
  col_vals_in_set(sexo, c("M","F","I")) |>
  interrogate()
report <- get_agent_report(agent, display_table=FALSE)
sink(file.path(res,"log_validacao_pointblank.txt"))
print(report)
sink()
cat("Validacao pointblank salva\n")
