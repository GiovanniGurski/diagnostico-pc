# Linux e macOS (menos testado)

A skill tem script validado só para Windows. Para Linux/macOS use o **mesmo fluxo** (anamnese → coleta → análise → verificação → conclusão), com os comandos de **leitura** abaixo, e **anuncie ao usuário que esta parte é menos testada**. As mesmas regras valem: somente-leitura por padrão, N2/N3 com consentimento, mascarar identificadores (hostname, usuário, MAC, IP, serial) antes de gravar ou pesquisar.

Itens marcados **[verificar]** vêm de conhecimento geral, sem confirmação em fonte oficial nesta pesquisa.

## Linux (N0/N1)

| Objetivo | Comando |
|---|---|
| Sistema e hardware | `uname -a`, `lscpu`, `lspci`, `lsusb`, `free -h`, `lsblk`, `sudo dmidecode -t memory` (módulos de RAM; admin) |
| Erros do kernel/sistema desde o boot | `journalctl -p err -b`, `dmesg -T --level=err,warn` |
| Boots anteriores (crashes/reinícios) | `journalctl --list-boots`, `journalctl -b -1 -p err` |
| Temperaturas e ventoinhas | `sensors` (pacote lm-sensors; `sensors-detect` altera configuração: N3) |
| Saúde de disco | `sudo smartctl -a /dev/sdX`, `sudo nvme smart-log /dev/nvme0` |
| Erros de memória/CPU (ECC/MCE) | `rasdaemon`/`ras-mc-ctl --errors`, `mcelog` **[verificar disponibilidade]** |
| Uso e processos | `top -bn1 \| head -20`, `ps aux --sort=-%cpu \| head` |
| Rede | `ip -s link`, `ping -c 20 <gateway>` (o gateway: `ip route`), `ethtool <if>` |

N2 (com consentimento): `memtester`, **MemTest86+** (fora do SO), `stress-ng` (CPU/RAM/IO). Referência: Arch Wiki "Stress testing".

## macOS (N0/N1)

| Objetivo | Comando |
|---|---|
| Hardware/armazenamento/energia | `system_profiler SPHardwareDataType SPStorageDataType SPPowerDataType` |
| Saúde SMART do disco | `diskutil info disk0` (campo SMART Status) |
| Panics/kernel | `log show --last 1h --predicate 'eventMessage contains "panic"'`; relatórios em `~/Library/Logs/DiagnosticReports` e `/Library/Logs/DiagnosticReports` |
| Diagnóstico da Apple | Apple Silicon: ligar segurando o botão de energia e escolher Opções, depois Diagnóstico (D). Intel: segurar `D` ao ligar **[verificar teclas por modelo]** |
| Bateria | `system_profiler SPPowerDataType` (ciclos, condição) |

Mac tem pouca margem para troca de peças pelo usuário: a conclusão costuma ser "Diagnóstico da Apple + Apple Store/assistência autorizada".
