# 1. Planejamento

Projeto: **Solução de Alta Disponibilidade para Segurança Residencial Inteligente**<br>
Objetivo #2: **Ramo de Monitoramento por Vídeo e Banco de Dados (Câmeras e MySQL)** · Experimental<br>
Responsável: João Victor Coelho Trigueiro (Integrante 2)

## Cenário 1 – Captura de evidências por câmeras IP e registro de ocorrências no MySQL

**Cenário.** Terreno de 12 m × 30 m com casa central (afastamento de 1,5 m das divisas) e três árvores (frente, fundos e fundos-esquerda), onde gatos, folhas, galhos e frutos geram movimento que não é invasão. Quatro câmeras IP PoE 2MP (Intelbras VIP 1230 B, IR 30 m, IP67) são fixadas nas paredes da casa a ~3 m de altura, abaixo da copa das árvores: CAM1 portão/frente, CAM2 corredor esquerdo, CAM3 corredor direito e CAM4 fundos. Cada câmera recebe dados e energia por cabo Cat6 outdoor vindo do switch PoE+ na sala técnica, alimentado por nobreak, então a gravação continua em queda de energia ou de internet.

![Planta com as câmeras](../docs/planta_cameras.png)

**Funcionamento.** As câmeras gravam continuamente (H.265, 1080p, 15 fps, 1 Mbps) em HD de CFTV dedicado de 1 TB (WD Purple) montado em `/srv/cftv/AAAA/MM/DD/camX/`, com sobrescrita circular (~21 dias). Quando o Home Assistant (Integrante 1) detecta uma ocorrência, ele publica o evento em MQTT; são gerados snapshot e clipe de 60 s a 2 Mbps, protegidos da sobrescrita por 90 dias. Um serviço em Python (`logger.py`), em container Docker, assina os tópicos `seguranca/ocorrencia/#` (nova, acao, notificacao, evidencia, encerrada) e grava no MySQL 8.4 a data/hora, zona, dispositivo responsável, nível (suspeita/confirmada/invasão), ações executadas (refletor, TTS, sirene), notificações (chamada SIP/URA do Integrante 3, push) e as evidências com caminho, tamanho e hash SHA-256 (cadeia de custódia).

**Armazenamento estimado.** Contínuo 43.200 MB/dia (4 câmeras × 1 Mbps × 24 h); por evento ~900 MB/dia (15 eventos/câmera/dia); snapshots ~20 MB/dia; banco < 1 MB/dia.

**Rede e segurança.** Câmeras na VLAN 30 (192.168.30.11–14, IP fixo) sem acesso à internet; servidor na VLAN 10; MySQL sem porta publicada (só a rede interna do Docker), usuário de aplicação com privilégio mínimo; acesso remoto às imagens apenas por VPN (Integrante 4); cópia externa criptografada das evidências quando houver internet (proposta, não implementada na demo).

**Tecnologias integradas da disciplina.** Containers (Docker) + MQTT (Mosquitto) + MySQL, com integração ao Home Assistant e ao Asterisk.

**Medição.** Simular uma invasão pelo portão e conferir no MySQL (views `v_ocorrencias_resumo` e `v_mb_por_dia`) que a ocorrência tem data, hora, dispositivo, zona, ações, notificações e evidências; recalcular o SHA-256 dos arquivos e comparar com o banco; comparar o MB/dia gravado com o planejado.

**Algoritmos.** Entrada: Python (`demo/app/simular_invasao.py`). Saída: Python / SQL (`demo/app/logger.py` e `demo/sql/01_schema.sql`).

## Variáveis

| Tipo | Nome | Descrição |
|---|---|---|
| Independente | Bitrate de gravação (Mbps) | 1 Mbps contínuo e 2 Mbps nos clipes de evento (H.265, 1080p, 15 fps); define o volume gravado no HD |
| Independente | Eventos por câmera/dia e duração do clipe | 15 eventos por câmera por dia, clipe de 60 s + snapshot; zona e câmera da ocorrência simulada |
| Dependente | Armazenamento diário (MB/dia) e retenção | Medido pela view `v_mb_por_dia`; esperado 43.200 MB/dia contínuo + ~900 MB/dia de eventos; ~21 dias de retenção em 1 TB |
| Dependente | Completude e integridade do registro | % de ocorrências com data/hora, zona, dispositivo, ações, notificações e evidências no MySQL; SHA-256 recalculado igual ao do banco |

## Parâmetros

| Tipo | Nome | Descrição | Link |
|---|---|---|---|
| Hardware | Câmera IP PoE Intelbras VIP 1230 B (×4) | Full HD 2MP, IR 30 m, IP67, PoE; ~R$ 350,00 cada (faixa R$ 260–440) | [KaBuM!](https://www.kabum.com.br/produto/659905/camera-ip-vipc-1230-bullet-g2) |
| Hardware | HD WD Purple 1 TB (WD11PURZ) | HD de CFTV 24/7 para as gravações em `/srv/cftv`; ~R$ 1.000,00 (faixa R$ 730–1.050) | [KaBuM!](https://www.kabum.com.br/produto/506011/hd-wd-purple-surveillance-1tb-3-5-wd11purz) |
| Software | MySQL 8.4 | Banco `seguranca`: zonas, dispositivos, ocorrencias, evidencias, acoes, notificacoes + views | [mysql.com](https://dev.mysql.com/downloads/mysql/) |
| Software | Eclipse Mosquitto (MQTT) | Broker MQTT; tópicos `seguranca/ocorrencia/{nova, acao, notificacao, evidencia, encerrada}` em JSON com `evento_uuid` e `timestamp` | [mosquitto.org](https://mosquitto.org/) |
| Software | Docker / Docker Compose | Containers mosquitto, mysql e logger; MySQL sem porta publicada | [docker.com](https://www.docker.com/products/docker-desktop/) |
| Software | logger.py (Python 3.12 + paho-mqtt + mysql-connector) | Assina os tópicos MQTT e grava cada ocorrência no MySQL, calculando o SHA-256 de cada foto/vídeo | [paho-mqtt](https://pypi.org/project/paho-mqtt/) |

Custo total estimado desta parte: **~R$ 2.400,00** (preços consultados em 03/12/2026).
