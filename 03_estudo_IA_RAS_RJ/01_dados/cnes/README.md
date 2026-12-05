# CNES — snapshots anuais e features

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `CNES-ST_AAAA_12.rds` | Snapshot de dezembro do CNES-ST (estabelecimentos, serviços, habilitações). |
| `CNES-LT_AAAA_12.rds` | Snapshot de dezembro do CNES-LT (leitos por tipo). |
| `cnes_features_ano.csv` | Features por CNES-ano: leitos, UTI, leitos complementares, flags. |
| `cnes_municipio_ano.csv` | Agregado municipal-ano. |
| `cnes_regiao_ano.csv` | Agregado por macrorregião de saúde-ano. |

## Regeneração

Executar na raiz da Frente 03:

```powershell
& $R "02_scripts\30_baixar_cnes_anual.R"
& $R "02_scripts\31_construir_cnes_features.R"
```

## Observações

- Os `.rds` são grandes e não versionados.
- Leitos de UTI: códigos de leito 61, 62, 63, 74–83, 85 e 86.
- UTI adulto: 61, 74, 75, 76, 85 e 86.
- UTI pediátrica/neonatal: 62, 63, 77–82.
- As features são usadas apenas em análises de sensibilidade; não entram no modelo principal.
