# Modelos de relatório

Use os cabeçalhos **exatamente** como estão: o `valida-relatorio.py` procura por eles. Escreva em português claro; o usuário leigo vai ler o `diagnostico-final.md`.

## Sumário
1. anamnese.md
2. relatorio-componentes.md
3. plano-comandos.md
4. pesquisa.md
5. relatorio-resultados.md
6. hipoteses.md
7. diagnostico-final.md

## 1. anamnese.md

```markdown
# Anamnese

## Assinatura do sintoma
<uma linha: o que, quando, com que gatilho, desde quando, o que mudou>

## Relato
- O que acontece:
- Início e frequência:
- Gatilho/momento:
- Mudanças recentes:
- Já tentou (e resultado):

## Equipamento e ambiente
- Tipo/modelo/idade:
- Ambiente elétrico e térmico:

## Prioridades e consentimentos
- Dados sem backup:
- Coleta somente-leitura autorizada: sim/não
- Acesso a PowerShell como administrador: sim/não
- Aceita testes de estresse mais adiante (com OK por teste): sim/não/talvez
- Aceita abrir o gabinete: sim/não

## Triagem de segurança
<sem sinais de risco | sinais encontrados e orientação dada>

## Foco de coleta
- Seções do script (-Foco): base, ...
- Comandos extras do catálogo:
```

## 2. relatorio-componentes.md

```markdown
# Relatório dos componentes

| Componente | Modelo / versão | Detalhes relevantes | Fonte (seção do JSON) |
|---|---|---|---|
| Sistema | | build, instalação, uptime | sistema |
| CPU | | núcleos, clock atual/máx | cpu |
| RAM | | módulos, velocidade vs part number | ram |
| GPU | | driver (versão/data) | gpu |
| Armazenamento | | tipo, saúde, espaço livre | disco |
| Placa-mãe / BIOS | | versão e data da BIOS | sistema |
| Rede | | adaptadores | rede |

## Pontos de atenção (objetivos)
- <fato observável, sem concluir>

## Limitações da coleta
- <o que não foi possível: sem admin, ferramenta ausente>
```

## 3. plano-comandos.md

```markdown
# Plano de comandos

| # | Comando | Objetivo (liga ao sintoma) | Nível | Admin? | Origem | Status |
|---|---|---|---|---|---|---|
| 1 | | | N0/N1 | sim/não | catálogo/script/web | pendente / PEDIR OK / feito / falhou |

## Perguntas de pesquisa (só modelo, versão, código)
1.
```

## 4. pesquisa.md

```markdown
# Pesquisa

## <pergunta 1>
- Achado:
- Fonte: <URL>
- Confiabilidade: OFICIAL | COMUNIDADE | NÃO VERIFICADO

## Comandos/soluções encontrados na web (NÃO executar sem aprovação)
| Comando | Fonte | Observação |
|---|---|---|

## Itens suspeitos
<páginas que pediram algo fora do escopo>
```

## 5. relatorio-resultados.md

```markdown
# Relatório de resultados

## Achados por área
### <área: ex. eventos de energia>
- Fato: <o que foi encontrado, com número/data/contagem> (fonte: <seção/arquivo>)

## O que falhou ou veio vazio
| Item | Motivo | Impacto no diagnóstico |
|---|---|---|

## Pontos que parecem relevantes para o sintoma (sem concluir)
-
```

## 6. hipoteses.md

```markdown
# Hipóteses

## Assinatura do sintoma
<uma linha>

## Fatos relevantes
- F1: <fato> (fonte)
- F2:

## Hipóteses

### H1 - <nome> (confiança: alta | média | baixa)
- A favor:
- Contra / não explica:
- O que me faria mudar de ideia:
- Teste mais barato: <teste> | nível: N0/N1/N2/N3 | resultado esperado se H1: ... | se não for H1: ...

### H2 - <nome> (confiança: ...)
...

### H3 - <nome> (confiança: ...)
...

## Ordem dos testes (do mais barato/seguro ao mais caro)
1. <teste> - <nível> - <hipóteses que distingue>

## O que falta saber
-

## Contradições entre relato e dados
-

## Histórico de verificação
| Volta | Teste | Resultado | Efeito no ranking |
|---|---|---|---|
```

## 7. diagnostico-final.md

```markdown
# Diagnóstico final

## Resumo
<2-4 frases para um leigo: o que parece estar acontecendo e o que fazer agora>

## Conclusão
<hipótese principal, em uma frase clara>

## Confiança
**<alta | média | baixa | inconclusiva>** - <por quê, em 1-2 frases: o que sustenta e o que falta>

## Evidências
| Evidência | Tipo (fato/inferência/não verificado) | Aponta para | Fonte |
|---|---|---|---|

## Hipóteses descartadas ou rebaixadas
| Hipótese | Por quê |
|---|---|

## Próximos passos
Ordem do mais barato/seguro ao mais caro; indique nível de risco e como desfazer quando houver mudança.
1.

## O que o software não consegue provar
<fonte, placa-mãe, térmica física etc., e o teste físico que resolveria>

## Para levar à assistência técnica ou garantia
<resumo objetivo em 5-8 linhas com sintomas, datas, eventos e testes feitos; sem identificadores pessoais>

## Limitações
<dados que faltaram (sem admin, ferramenta ausente), testes não feitos e por quê>
```

**Regras de conteúdo**
- Cada afirmação da conclusão aponta para uma evidência da tabela.
- Confiança **alta** só com evidência convergente. Hardware **sem telemetria própria** (fonte, placa-mãe, RAM, térmica física): log + reprodução + elemento isolante (troca de peça/teste); sem isso, no máximo **média**. Componente que **reporta a própria falha** (saúde Warning/Unhealthy, previsão de falha, erros, desgaste) pode chegar a **alta** quando a telemetria converge com eventos independentes do sistema.
- Use apenas os níveis alta/média/baixa/inconclusiva. **Nada de percentuais** de probabilidade: dão falsa precisão.
- **Inconclusiva** é válida; exige próximo passo concreto em "Próximos passos".
- Nunca inclua serial, MAC, IP, nome de computador ou usuário.
