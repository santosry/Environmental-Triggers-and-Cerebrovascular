# -*- coding: utf-8 -*-
"""Atualiza o manuscrito da Frente 03 para referências 2023-2026 e RECORD/FAIR.

Uso:
    python atualizar_referencias_record.py
"""
from __future__ import annotations

import re
from pathlib import Path

BASE = Path(__file__).resolve().parent
ROOT = BASE.parent.parent
EVENT_MD = ROOT / "IV_KIC_Saude_Brasil_2027" / "MANUSCRITO_KIC_2027.md"
MD = BASE / "manuscrito.md"


def main() -> None:
    t = MD.read_text(encoding="utf-8")

    old_top = "# Morbimortalidade por doenças cerebrovasculares, heterogeneidade e organização regional da assistência em saúde no Rio de Janeiro\n\n---\n\n## MÉTODOS"
    intro = """# Morbimortalidade por doenças cerebrovasculares, heterogeneidade e organização regional da assistência em saúde no Rio de Janeiro

---

## INTRODUÇÃO

As doenças cerebrovasculares estão entre as principais causas de morte e de perda de anos de vida saudável no Brasil <sup>1</sup>. No Sistema Único de Saúde (SUS), a resposta a essa carga depende da Rede de Atenção à Saúde (RAS), da regionalização e da pactuação interfederativa <sup>2,3</sup>.

A organização regional é particularmente importante para o cuidado cerebrovascular, porque o atendimento envolve urgência, leitos especializados, UTI e reabilitação <sup>4,5</sup>. A distribuição desigual desses recursos pode deslocar pacientes entre municípios e produzir resultados diferentes conforme o território e o estabelecimento de internação <sup>2,3</sup>.

O SIH/SUS, o SIM e o CNES permitem medir internações, óbitos, permanência, custos, fluxos e estabelecimentos <sup>8,9</sup>. Quando analisados com granularidade territorial e com métodos que separem a variação individual da variação entre serviços, esses dados podem revelar vazios assistenciais, concentração de casos e diferenças de letalidade entre hospitais <sup>9</sup>.

O objetivo foi analisar a morbimortalidade por doenças cerebrovasculares e a heterogeneidade da assistência hospitalar no SUS do Rio de Janeiro, entre 2014 e 2024, com ênfase na organização regional da RAS, produzindo indicadores territorializados para a gestão da rede.

## MÉTODOS"""
    assert old_top in t
    t = t.replace(old_top, intro, 1)

    old = "iniciativa STROBE<sup>11</sup> , especificamente sua extensão RECORD<sup>10</sup> para estudos baseados em dados de rotina"
    new = "iniciativa STROBE e a extensão RECORD para estudos baseados em dados de rotina <sup>9</sup>"
    assert old in t
    t = t.replace(old, new, 1)

    old = """obtidos via
microdatasus, com dados acessados em 3 de outubro de 2026."""
    new = """obtidos via
microdatasus <sup>8</sup>, com dados acessados em 3 de outubro de 2026."""
    assert old in t
    t = t.replace(old, new, 1)

    old = "### Software e disponibilidade de dados"
    fair = """### Proveniência, FAIR e auditabilidade

A proveniência foi registrada desde a aquisição até a modelagem: fontes, datas de acesso, versões de pacotes, filtros de CID, chave de deduplicação, especificação dos modelos e versões do ambiente computacional. O dicionário de variáveis, os scripts, o manifesto SHA-256 e os logs de auditoria permitem reconstruir e verificar cada etapa. O conjunto adota práticas alinhadas aos princípios FAIR <sup>10</sup>: metadados e identificador versionado (Findable), dados públicos e código aberto (Accessible), códigos CID-10 e IBGE em formatos abertos (Interoperable) e scripts com manifesto para reuso (Reusable). As lacunas são declaradas: não há DOI persistente nesta versão e a disponibilidade depende do repositório público. O repositório é um compêndio de dados, metadados e código, não um preprint.

### Software e disponibilidade de dados"""
    assert old in t
    t = t.replace(old, fair, 1)

    old = "com inflação acumulada de 79,6%<sup>8</sup>"
    new = "com inflação acumulada de 79,6%<sup>7</sup>"
    assert old in t
    t = t.replace(old, new, 1)

    old = "enquanto a parda não (OR 0,972; IC95% 0,939–1,006)<sup>4</sup>"
    new = "enquanto a parda não (OR 0,972; IC95% 0,939–1,006)"
    assert old in t
    t = t.replace(old, new, 1)

    old = "codificação diagnóstica<sup>5</sup> e é coerente com desigualdades persistentes de oferta, acesso e organização em rede<sup>3,6</sup><sup>1,5</sup>"
    new = "codificação diagnóstica<sup>6</sup> e é coerente com desigualdades persistentes de oferta, acesso e organização em rede<sup>2,3</sup><sup>1,6</sup>"
    assert old in t
    t = t.replace(old, new, 1)

    old = "gradientes de desfecho<sup>2,6,7</sup>"
    new = "gradientes de desfecho<sup>2,4,5</sup>"
    assert old in t
    t = t.replace(old, new, 1)

    old = "pós-AVC<sup>4</sup>"
    new = "pós-AVC<sup>4,7</sup>"
    assert old in t
    t = t.replace(old, new, 1)

    pattern = re.compile(r"No que se refere ao apoio institucional.*?desaconselha\.", re.S)
    new_par = """No que se refere ao apoio institucional e à gestão interfederativa, a associação parcial da letalidade com o hospital tem consequência prática para o apoiador institucional. Como a heterogeneidade não se concentra em poucos serviços atípicos, a resposta de gestão é coletiva e cooperativa, com protocolos únicos para o AVC, centrais de regulação que considerem o tempo porta-agulha, pactuação de referências entre regiões e qualificação continuada das equipes <sup>2,4</sup>. A concentração territorial da assistência, já visível nos fluxos e no funil hospitalar, é o objeto concreto dessa pactuação, e o apoiador atua na costura entre municípios, Estado e serviços, usando os indicadores aqui produzidos como linguagem comum na pactuação intergestores e no planejamento regional integrado <sup>2,4</sup>. Sem esse arranjo, o risco é transformar diferenças estruturais em ranqueamento punitivo de serviços, o que o gráfico de funil explicitamente desaconselha.

Do ponto de vista da gestão da informação e da Reforma Sanitária Digital, os achados sugerem que o uso efetivo dos dados já produzidos pelo SUS é tão importante quanto a criação de novos sistemas <sup>3,8,9</sup>. SIH, SIM e CNES, quando tratados com denominadores adequados, padronização etária, modelos multiníveis e correção para múltiplas comparações, produzem indicadores que podem servir como linguagem comum na pactuação intergestores e no planejamento regional integrado. A proveniência dos dados, o dicionário, os scripts, o manifesto SHA-256 e as 84 verificações de consistência permitem auditoria e reuso <sup>10</sup>."""
    t, n = pattern.subn(new_par, t, count=1)
    assert n == 1

    old = "limitam a mensuração de exposições e desfechos."
    new = "limitam a mensuração de exposições e desfechos <sup>6,8,9</sup>."
    assert old in t
    t = t.replace(old, new, 1)

    old = "sugerindo possível melhora de acesso e sobrevivência, hipótese não confirmável neste\ndelineamento."
    new = "o desenho ecológico não permite atribuir essa estabilidade a mudanças de acesso ou sobrevivência."
    assert old in t
    t = t.replace(old, new, 1)

    old = "Como a heterogeneidade é majoritariamente sistêmica, a resposta de gestão é\ncoletiva, com padronização, regulação e qualificação, e não punitiva."
    new = "Como a heterogeneidade não se concentra em poucos serviços atípicos, a resposta de gestão é coletiva, com padronização, regulação e qualificação, e não punitiva."
    assert old in t
    t = t.replace(old, new, 1)

    event_refs = EVENT_MD.read_text(encoding="utf-8").split("## REFERÊNCIAS", 1)[1].strip()
    idx = t.find("## REFERÊNCIAS")
    assert idx != -1
    t = t[:idx] + "## REFERÊNCIAS\n\n" + event_refs + "\n"

    MD.write_text(t, encoding="utf-8")
    print("Manuscrito atualizado:", MD)


if __name__ == "__main__":
    main()
