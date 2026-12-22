# Hipóteses por sintoma e por componente

Base de conhecimento do analista. Cada bloco: **sintomas → hipóteses ranqueadas → evidência que as distingue → quando concluir**. A ordem das hipóteses é um ponto de partida: a evidência do caso concreto reordena.

Itens marcados **[verificar]** vieram de pesquisa sem fonte oficial confirmada ou de conhecimento geral; trate como heurística e confirme antes de afirmar como fato ao usuário.

## Sumário
1. Princípios de raciocínio
2. Tabela rápida: sintoma → componentes suspeitos
3. Leitura dos sinais mais importantes (Event ID, bugcheck)
4. Por componente: CPU, RAM, GPU, armazenamento, fonte, placa-mãe/BIOS, térmica, rede, periféricos, SO/drivers
5. Roteiro "sem boot / sem vídeo"
6. Critérios gerais para concluir

## 1. Princípios de raciocínio

- **Isolar variáveis** muda uma coisa por vez; **evidência convergente** (log + reprodução + peça trocada/teste isolante) sustenta confiança alta.
- **Sempre inclua uma hipótese de software/configuração** (driver, update, XMP/overclock, BIOS). É a causa mais comum e a mais barata de testar.
- **Hardware sem leitura por software** (fonte, placa-mãe, pasta térmica, cooler mal assentado) só se conclui por eliminação ou troca por peça conhecida boa. Diga isso.
- **Padrão vs. ruído**: um evento isolado raramente decide; recorrência, horário e carga sim.
- **Não ancore.** Para cada hipótese pergunte: o que a contradiria? Há dado que ela não explica?
- **Peça não "sempre sobra"**: sintomas idênticos têm causas diferentes (ex.: reinício sem log pode ser fonte, térmica, RAM ou placa).

## 2. Tabela rápida

| Sintoma | Suspeitos, do mais para o menos provável (ponto de partida) |
|---|---|
| Desliga/reinicia sem tela azul e sem dump | Fonte (carga, degradação), térmica (proteção térmica), configuração de energia/BIOS, RAM/placa, tomada/estabilizador |
| BSOD com códigos variados | RAM/XMP, armazenamento, driver, hardware instável (CPU/placa) |
| BSOD sempre o mesmo código/driver | Driver ou software específico |
| Travamento só em jogo/GPU, artefatos | Driver de vídeo, térmica da GPU, fonte, OC/undervolt, VRAM |
| Lentidão geral progressiva | Disco cheio/lento, térmica com throttling, falta de RAM (commit alto), software em segundo plano, malware, SSD em fim de vida |
| Lentidão com ventoinha no máximo | Térmica (poeira/pasta), processo consumindo CPU, plano de energia |
| Arquivos corrompidos, unidade some | Cabo/porta (SATA), disco, controlador, fonte |
| Rede cai | Cabo/porta, driver do adaptador, roteador/ISP, gerenciamento de energia do adaptador |
| Periférico USB desconecta | Porta/hub/cabo, suspensão seletiva de USB, driver, fonte instável |
| Não dá vídeo | Ver seção 5 |

## 3. Leitura dos sinais mais importantes

**Kernel-Power 41 (provider `Microsoft-Windows-Kernel-Power`)**: "o sistema reiniciou sem desligar corretamente".
- `BugcheckCode` **diferente de 0** → houve tela azul; analise o código e o dump.
- `BugcheckCode` **0** → sem bugcheck: queda de energia, reset brusco, travamento total, proteção térmica/da fonte. Suspeite de fonte, térmica, RAM, placa, ou botão de energia segurado (`PowerButtonTimestamp` ≠ 0 indica botão pressionado).
- O script entrega `bugcheck_hex` por ocorrência (o Windows grava em decimal). Recorrência e horário contam mais que um caso isolado.
- Também há `6008` (desligamento inesperado) e `1001` (provider `WER-SystemErrorReporting`, com o bugcheck e parâmetros; o 1º código é o bugcheck).

**WHEA-Logger** (hardware): leia a mensagem/parâmetros (fonte do erro: Machine Check/CPU, PCI Express, memória). Corrigido isolado, sem sintomas, costuma ser benigno; fatais/recorrentes, não. O significado exato de alguns IDs (ex.: 19, 20) **[verificar]**; use o texto do evento e o contexto, não só o número. Evento 18 é erro fatal de hardware.

**Armazenamento** (providers `disk`, `Ntfs`, `stornvme`, `storahci`, `storport`, `volmgr`): `disk 7` (bloco ruim), `11` (erro do controlador), `51`/`55` (erro de paginação/NTFS corrompido), `129` (reset do storport, timeout do dispositivo), `153` (retry de I/O), `157` (disco removido "de surpresa"). Muitos 129/153 em **vários** drives apontam para controlador, cabo ou fonte, não para um drive. `volmgr 162` indica geração de dump (consequência de crash, não causa).

**Vídeo** (providers `Display`, `nvlddmkm`, `amdkmdag`, `amdwddmg`): `Display 4101` é um TDR recuperado (driver parou e voltou). `nvlddmkm` com "Graphics Exception" e `LiveKernelEvent` 117/141 (pasta `LiveKernelReports\WATCHDOG`) sugerem travamento/timeout da GPU: driver, térmica, energia ou VRAM. Bugchecks `0x116`, `0x117`, `0x119`, `0x10E` são família de vídeo/GPU **[verificar mapeamentos exatos conforme o caso]**.

**Falhas de app** (Application Error 1000): módulo e exceção agrupados por executável. `c0000005` = violação de acesso, `c0000409` = estouro/falha de segurança em runtime. Muitos crashes de **vários** apps diferentes sugerem instabilidade de sistema (RAM, driver); crash repetido do **mesmo** app sugere o app.

**Bugchecks comuns** (heurística para direcionar, não conclusão):
| Código | Nome | Direção |
|---|---|---|
| 0x124 | WHEA_UNCORRECTABLE_ERROR | Hardware (CPU, placa, RAM, térmica, fonte, OC) |
| 0x1A | MEMORY_MANAGEMENT | RAM/XMP, driver, disco |
| 0x50 | PAGE_FAULT_IN_NONPAGED_AREA | RAM, driver |
| 0xC2 / 0x4E | BAD_POOL_CALLER / PFN_LIST_CORRUPT | Driver, RAM |
| 0x7A / 0xF4 / 0x154 | Erro de I/O de página / processo crítico morto / exceção do store | Armazenamento, cabo |
| 0x116 / 0x117 / 0x119 | Falha/timeout de vídeo | GPU, driver, térmica, energia |
| 0x133 | DPC_WATCHDOG_VIOLATION | Driver (storage/rede), firmware SSD |
| 0x9F | DRIVER_POWER_STATE_FAILURE | Driver, gerenciamento de energia, USB |
| 0x3B / 0xA / 0xD1 / 0x1E / 0x7E | Exceções do kernel / IRQL | Driver (o nome do módulo no dump é a pista) |
| 0xEF / 0x139 | Processo crítico morto / falha de segurança do kernel | Sistema corrompido, driver, RAM |

Variedade de códigos (0x1A, 0x50, 0x3B...) em ocasiões diferentes tende a hardware/RAM; **o mesmo** código com **o mesmo** módulo tende a driver.

## 4. Por componente

### CPU
- **Sintomas:** reinícios, WHEA, throttling, BSOD 0x124, travamento sob carga.
- **Hipóteses:** (1) térmica/pasta; (2) overclock/undervolt/PBO/BIOS agressiva; (3) VRM/fonte; (4) CPU defeituosa; (5) microcódigo/BIOS desatualizado.
- **Evidência:** `clock_atual` vs `clock_max` e `desempenho_relativo_pct` sob carga (queda indica limite térmico/energia); eventos WHEA; `Kernel-Processor-Power` (a contagem e IDs de limitação; **[verificar]** significado de cada ID); temperaturas (HWiNFO, não confie em WMI).
- **Concluir:** erro de cálculo ou WHEA em configuração padrão (sem OC), com temperatura normal → CPU/VRM/fonte. Sumir ao restaurar a BIOS ao padrão → causa era configuração.

### RAM
- **Sintomas:** BSODs variados (0x1A, 0x50, 0xC2, 0x4E), corrupção de arquivos, falha no boot, apps travando.
- **Hipóteses:** (1) XMP/EXPO instável; (2) módulo defeituoso; (3) slot/placa; (4) controlador de memória da CPU.
- **Evidência:** `modulos` (capacidade, slot, velocidade vs configurada, part number: compare o part number do kit com a velocidade configurada, pois muitos PCs rodam abaixo do rated por XMP desligado ou, ao contrário, em perfil agressivo); `commit_usado_pct` alto indica **falta** de memória, não defeito; resultado do `mdsched` nos eventos (`MemoryDiagnostics-Results`).
- **Concluir:** qualquer erro no MemTest86 com XMP desligado → módulo defeituoso. Erro só com XMP → instabilidade de perfil (reduzir clock/ajustar tensão). Teste os módulos um a um e em outros slots para separar módulo de slot.

> Instabilidade de memória pode corromper arquivos sem aviso: oriente a **não sobrescrever backups antigos** e lembrar que backup em nuvem pode sincronizar a versão corrompida.

### GPU
- **Sintomas:** artefatos, reset do driver, tela preta, 0x116/0x117, queda de FPS.
- **Hipóteses:** (1) driver (instalação limpa com DDU, N3); (2) térmica da GPU/VRAM; (3) fonte insuficiente ou conectores de energia mal encaixados; (4) overclock; (5) VRAM defeituosa; (6) RAM/slot PCIe.
- **Evidência:** `nvidia-smi` (temperatura, potência, clock vs max, pstate) quando existir; eventos de vídeo (agrupados); `LiveKernelReports`; data/versão do driver vs início do problema (**relacione com a anamnese**); fonte x GPU (consumo da GPU vs potência da fonte informada).
- **Concluir:** artefatos sob carga com temperatura normal → VRAM/GPU. Some em outra GPU/outra máquina → confirmado. Some ao reverter o driver → software.

### Armazenamento (SSD/HDD/NVMe)
- **Sintomas:** travadas, corrupção, 0x7A/0xF4/0x154, unidade que some, lentidão.
- **Hipóteses:** (1) cabo/porta SATA; (2) drive em fim de vida; (3) driver/firmware; (4) superaquecimento do NVMe; (5) fonte/controlador.
- **Evidência:** `saude`/`operacional`; confiabilidade (precisa admin): `desgaste_pct`, `temperatura_c`, `erros_*`; `smartctl` (NVMe: Percentage Used, Available Spare, Media Errors, Unsafe Shutdowns; SATA: Reallocated/Pending sectors, CRC errors → cabo); eventos do grupo armazenamento; espaço livre (`livre_pct`).
- **Concluir:** setores realocados/pendentes **crescendo**, Media Errors > 0, ou saúde Warning/Unhealthy → trocar, com **backup primeiro**. Ao orientar a troca, avise que **clonar um disco com corrupção copia a corrupção**: prefira reinstalação limpa e restaurar só os dados conferidos (se o backup falhar, pare e considere imagem com ddrescue ou recuperação profissional). 129/153 em vários drives → controlador/cabo/fonte. CRC errors SATA → cabo.
- **Cuidado:** não rodar estresse/superfície em drive suspeito.

### Fonte (PSU)
- **Sintomas:** desligamentos súbitos (Kernel-Power 41 com bugcheck 0), reinício sob carga de GPU, sem log útil.
- **Hipóteses:** (1) potência insuficiente ou degradada (idade, GPU nova); (2) proteção OCP/OPP disparando; (3) cabos/conectores; (4) tomada/estabilizador.
- **Evidência:** **sem leitura direta pelo SO.** Indícios: padrão 41/bugcheck 0 sob carga, ausência de dump, relação com carga, idade/potência/marca da fonte, GPU/CPU vs capacidade.
- **Concluir:** só por **troca por fonte de qualidade comprovada** (ou teste com fonte emprestada). Não há comando que prove a falha; se o problema some com a troca, confirmado. Evite estresse combinado em fonte suspeita com dados valiosos sem backup.

### Placa-mãe e BIOS
- **Sintomas:** sem POST, LEDs de debug travados, dispositivos PCIe que somem, USB instável, BIOS perdendo hora/configurações (pilha CR2032).
- **Hipóteses:** (1) BIOS desatualizada ou mal configurada; (2) pilha CMOS; (3) slot/VRM; (4) pino torto no soquete; (5) curto no gabinete.
- **Evidência:** modelo/versão/data da BIOS; WHEA com "PCI Express"; hora/data errada ao ligar.
- **Ação:** reset do CMOS, boot mínimo, inspeção visual (soquete, capacitores estufados). **Atualizar BIOS só com necessidade comprovada** (N3, risco de brickar, nunca com a máquina instável ou sem energia estável).
- **Concluir:** por eliminação, depois de testar CPU, RAM, GPU e fonte conhecidas boas.

### Refrigeração e térmica
- **Sintomas:** ventoinhas no máximo, throttling, desligamento por proteção térmica, perda de desempenho.
- **Hipóteses:** (1) poeira; (2) pasta térmica seca; (3) cooler mal assentado/bomba da AIO parada; (4) fluxo de ar ruim; (5) ventoinha parada.
- **Evidência:** temperaturas sob carga (HWiNFO), `clock` caindo com carga, histórico de limpeza/pasta (anamnese). WMI/ACPI é pouco confiável.
- **Concluir:** temperatura que sobe rápido até o limite de throttle e melhora com limpeza/repasta.

### Rede
- **Sintomas:** quedas, latência alta, perda de pacotes, DNS falhando.
- **Hipóteses:** (1) cabo/porta; (2) driver do adaptador; (3) roteador/ISP; (4) interferência Wi-Fi; (5) gerenciamento de energia do adaptador.
- **Evidência:** `adaptadores` (velocidade negociada abaixo do esperado, descartes/erros), `ping_gateway` (-TesteRede), eventos de rede.
- **Concluir:** compare cabo vs Wi-Fi, outro dispositivo na mesma rede, e gateway vs destino externo. Gateway perde pacote → problema local (cabo/adaptador/roteador). Só o externo falha → ISP/rota.

### Periféricos (USB, áudio, entrada)
- **Evidência:** `dispositivos_com_erro` (código do Gerenciador de Dispositivos), eventos de PnP/USB, teste em outra porta (traseira, direto na placa), sem hub, suspensão seletiva de USB desligada.
- **Concluir:** problema acompanha o periférico, a porta ou o driver.

### SO e drivers
- **Sintomas:** lentidão, crash de apps, falhas pós-update, travamentos.
- **Hipóteses:** (1) driver recente/incompatível; (2) arquivos de sistema corrompidos; (3) malware; (4) disco cheio; (5) atualização defeituosa; (6) software de terceiros (RGB/tuning/antivírus/anti-cheat).
- **Evidência:** `atualizacoes_ultimos_60d` e datas de drivers vs início do sintoma; `apps_de_interesse`; `DISM /CheckHealth`, `sfc /verifyonly` (N1); `inicializacao_run`; Defender.
- **Concluir:** sumiu em modo seguro/boot limpo, ou ao reverter a mudança → software.

## 5. Roteiro "sem boot / sem vídeo"

O software não mede nada aqui. Guie o usuário, **uma mudança por vez**, e registre cada resultado:

1. **Observar**: luzes, ventoinhas, beeps, LEDs de debug (CPU → DRAM → VGA → BOOT; o LED que fica aceso é o ponto mais distante alcançado). Os códigos variam por placa: consulte o manual da placa. Se o POST completa e a tela fica preta, o problema é "no boot", não "no POST".
2. **Básico**: cabo da tomada e interruptor da fonte, cabos de energia da placa (24 pinos, CPU 4/8 pinos) e da GPU bem encaixados; monitor/cabo/entrada corretos; testar o vídeo na saída da placa-mãe (se houver) e na da GPU.
3. **Reset do CMOS** (tirar a pilha ou jumper, com a fonte desligada).
4. **Boot mínimo**: CPU, **um** módulo de RAM, vídeo, sem armazenamento extra nem periféricos. Alternar o módulo de RAM e o slot.
5. **Peça conhecida boa**: trocar uma peça por vez (RAM, GPU, fonte). Para a fonte, uma emprestada ou testador.
6. **Se nada resolver** ou o usuário não se sentir seguro de abrir o gabinete: assistência técnica.

## 6. Critérios gerais para concluir

- **Hardware**: o sintoma reproduz sob estresse e some com a troca da peça, ou continua com a peça em outra máquina.
- **Software**: some em modo seguro, boot limpo, reinstalação, ou ao reverter a mudança.
- **Inconclusivo**: nada reproduz; mantenha logging, deixe o PC em uso normal, registre a próxima ocorrência (data, hora, o que estava fazendo) antes de trocar peças.
- A confiança sobe com: recorrência + reprodução controlada + elemento isolante (troca/teste). Cai com: evento único, dados faltando (sem admin), hipótese que não explica algum dado.
