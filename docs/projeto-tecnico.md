# Documentação técnica – Monitoramento por Vídeo e Banco de Dados

Projeto de Redes Convergentes · Sistema Inteligente de Segurança Residencial<br>
**Integrante 2: João Victor Coelho Trigueiro**

[← Voltar ao README](../README.md)

---

## Sumário

1. [Objetivo e escopo](#1-objetivo-e-escopo)
2. [Planta com a localização das câmeras](#2-planta-com-a-localização-das-câmeras)
3. [Equipamentos, links e valores](#3-equipamentos-links-e-valores)
4. [Armazenamento diário (MB/dia) e local](#4-armazenamento-diário-mbdia-e-local)
5. [Modelo de armazenamento dos eventos (MySQL)](#5-modelo-de-armazenamento-dos-eventos-mysql)
6. [Integração com os outros integrantes](#6-integração-com-os-outros-integrantes)
7. [Registro de uma ocorrência](#7-registro-de-uma-ocorrência)
8. [Segurança deste componente](#8-segurança-deste-componente)
9. [Configuração da rede](#9-configuração-da-rede)
10. [Medição em relação ao objetivo](#10-medição-em-relação-ao-objetivo)
11. [Diferencial: cadeia de custódia](#11-diferencial-cadeia-de-custódia)

---

## 1. Objetivo e escopo

Esta parte do projeto cobre:

- **(a)** o posicionamento das câmeras na planta;
- **(b)** o dimensionamento do armazenamento diário de imagens e vídeos, em MB/dia, e o local de gravação;
- **(c)** o banco de dados MySQL que registra cada ocorrência com data, horário, dispositivo, localização, imagens, ações executadas e notificações realizadas.

O objetivo é **produzir evidências quando a prevenção falhar**, sem depender de internet, e entregar esses registros de forma íntegra ao proprietário.

## 2. Planta com a localização das câmeras

São 4 câmeras IP PoE fixadas nas paredes da casa, a cerca de 3 m de altura, **abaixo da copa das árvores**. Cada câmera recebe dados e energia pelo mesmo cabo Cat6 outdoor, vindo do switch PoE+ instalado na sala técnica, protegida pelo nobreak.

<div align="center">
<img src="planta_cameras.png" alt="Planta do terreno de 12 por 30 metros com a casa ao centro e as quatro câmeras com seus campos de visão" width="520">
</div>

| Câmera | Zona | Posição e função | Alimentação / rede | IP (VLAN 30) |
|---|---|---|---|---|
| CAM 1 | Portão / frente | Canto frontal direito da casa, voltada ao portão e ao jardim da frente; confirma a entrada pelo portão e a presença no jardim | PoE – Cat6 até o switch | 192.168.30.11 |
| CAM 2 | Corredor esquerdo | Canto frontal esquerdo, olhando ao longo do corredor de 1,5 m até os fundos | PoE | 192.168.30.12 |
| CAM 3 | Corredor direito | Canto traseiro direito, olhando o corredor direito em direção à frente | PoE | 192.168.30.13 |
| CAM 4 | Fundos | Parede traseira, cobrindo o quintal e as árvores 2 e 3 (queda de frutos, gatos) | PoE | 192.168.30.14 |

> As câmeras ficam abaixo da copa, o que reduz falsos alertas por folhas. **Quem decide que há invasão é o Home Assistant**, cruzando sensor e imagem; a câmera fornece a prova visual.

## 3. Equipamentos, links e valores

| Item | Qtd | Valor unit. | Onde comprar |
|---|---|---|---|
| Câmera IP PoE 2MP Full HD, IR 30 m, IP67 (Intelbras VIP 1230 B) | 4 | R$ 350,00 (faixa R$ 260–440) | [KaBuM! (unidade)](https://www.kabum.com.br/produto/659905/camera-ip-vipc-1230-bullet-g2) · [KaBuM! (kit com 4)](https://www.kabum.com.br/produto/776345/kit-4-cameras-intelbras-vip-1230-b-g4-black-bullet-full-hd-poe-via-rede-ip-ip67-e-visao-noturna-30m) |
| HD 1 TB para CFTV 24/7 (WD Purple WD11PURZ) | 1 | R$ 1.000,00 (faixa R$ 730–1.050) | [KaBuM!](https://www.kabum.com.br/produto/506011/hd-wd-purple-surveillance-1tb-3-5-wd11purz) · [Pichau](https://www.pichau.com.br/hd-wd-purple-1tb-3-5-5400rpm-sata-iii-6gb-s-cache-64mb-wd11purz) |
| Software: MySQL, Mosquitto, Docker, logger.py | – | R$ 0,00 | Código aberto |

**Total estimado desta parte: R$ 2.400,00** (4 × R$ 350,00 + R$ 1.000,00). Preços consultados em lojas brasileiras em 03/12/2026; variam bastante entre lojas.

## 4. Armazenamento diário (MB/dia) e local

**Local:** HD de CFTV dedicado de 1 TB, montado em `/srv/cftv` no servidor, separado do SSD do sistema. Estrutura: `/srv/cftv/AAAA/MM/DD/camX/` (arquivos `snap_*.jpg` e `clip_*.mp4`). O banco de dados fica no SSD, em volume Docker.

**Fórmula:** MB/dia = (bitrate em Mbps ÷ 8) × segundos gravados × nº de câmeras

| Modo | Cálculo | MB/dia | Retenção em 1 TB* |
|---|---|---|---|
| Gravação contínua 24/7 (H.265, 1080p, 15 fps, 1 Mbps) | 1/8 × 86.400 s × 4 câmeras | 43.200 (43,2 GB) | ≈ 3 semanas |
| Clipes por evento (2 Mbps, 60 s, até 15 eventos/dia por câmera) | 2/8 × 60 s × 15 × 4 | 900 (pior caso) | 90 dias (política abaixo) |
| Snapshots de ocorrência | estimativa | ≈ 20 | 90 dias |
| MySQL (≈ 10 linhas por ocorrência) | estimativa | < 1 | – |

\* 1 TB nominal equivale a cerca de 930 GB utilizáveis. Só a gravação contínua cabe em ~21 dias; com os clipes protegidos ocupando espaço, ficam ~19 a 21 dias.

**Política adotada**

- Gravação contínua a 1 Mbps com **sobrescrita circular** (o mais antigo é apagado), garantindo evidência mesmo se o sensor falhar.
- Clipes e snapshots de ocorrências são registrados no MySQL e **protegidos da sobrescrita por 90 dias**.
- **Proposta (não implementada na demo):** quando houver internet, copiar as evidências de ocorrências (≈ 900 MB/dia no pior caso) para um destino externo criptografado, como proteção contra furto ou sabotagem do servidor. A coluna `copia_externa` da tabela `evidencias` já existe para marcar o que foi copiado.

## 5. Modelo de armazenamento dos eventos (MySQL)

O esquema completo está em [`demo/sql/01_schema.sql`](../demo/sql/01_schema.sql).

| Tabela | Campos principais |
|---|---|
| `zonas` | id, codigo (portao, frente, corredor_esq, corredor_dir, fundos), nome |
| `dispositivos` | id, codigo (cam1…), tipo, modelo, ip, vlan, zona_id |
| `ocorrencias` | id, evento_uuid, inicio, fim, zona_id (localização), dispositivo_id (responsável), nivel (suspeita/confirmada/invasao), status |
| `evidencias` | id, ocorrencia_id, dispositivo_id (câmera), tipo (snapshot/video), caminho, tamanho_bytes, duracao_s, sha256, capturado_em, copia_externa |
| `acoes` | id, ocorrencia_id, data_hora, tipo (refletor, tts, sirene, gravacao, chamada_sip, push), dispositivo_id, detalhe, resultado |
| `notificacoes` | id, ocorrencia_id, data_hora, canal (sip, push…), destino, status (enviada, atendida, nao_atendida…), opcao_ura |

As views **`v_ocorrencias_resumo`** e **`v_mb_por_dia`** entregam o relatório de ocorrências e o total de MB gravados por dia. O campo `sha256` permite provar depois que o arquivo de vídeo não foi alterado.

## 6. Integração com os outros integrantes

O Home Assistant (Integrante 1) e o Asterisk (Integrante 3) publicam os fatos em MQTT; o `logger.py` grava no MySQL. Todos os JSON levam `evento_uuid` e `timestamp` (ISO 8601).

| Tópico | Campos |
|---|---|
| `seguranca/ocorrencia/nova` | evento_uuid, timestamp, zona, dispositivo, nivel, descricao |
| `seguranca/ocorrencia/acao` | evento_uuid, timestamp, tipo, dispositivo, detalhe, resultado |
| `seguranca/ocorrencia/notificacao` | evento_uuid, timestamp, canal, destino, status, opcao_ura |
| `seguranca/ocorrencia/evidencia` | evento_uuid, timestamp, dispositivo, tipo, caminho, duracao_s |
| `seguranca/ocorrencia/encerrada` | evento_uuid, timestamp |

Requisitos para a integração:

- os códigos de zona e de dispositivo usados pelo Home Assistant devem ser os mesmos da tabela `dispositivos`;
- a infraestrutura (Integrante 4) libera as VLANs 20/40 → servidor (MQTT) e a VLAN 30 → servidor (RTSP).

O resumo desta parte em formato de dados, usado para combinar a integração com o grupo, está em [`parte_joao_victor.json`](parte_joao_victor.json).

## 7. Registro de uma ocorrência

Linha do tempo gerada pelo script de simulação (invasão pelo portão):

| Tempo | Tabela | Registro |
|---|---|---|
| +0 s | ocorrencias | Nova ocorrência, zona portao, dispositivo pir_portao, nível suspeita |
| +1 s | evidencias | Snapshot da cam1 com tamanho e SHA-256 |
| +2 s | acoes | Refletor ligado (refletor1) |
| +3 s | acoes | Aviso TTS na corneta1: "imóvel monitorado" |
| +20 s | acoes | Sirene ligada; nível sobe para invasao |
| +21 s | notificacoes | Chamada SIP atendida, opção 2 na URA |
| +22 s | notificacoes | Push enviada pelo Home Assistant |
| +25 s | evidencias | Clipes de 60 s das câmeras cam1 e cam4 |
| +90 s | ocorrencias | Ocorrência encerrada |

Os resultados reais das execuções estão em [`registro-gpsc/2-execucao.md`](../registro-gpsc/2-execucao.md).

## 8. Segurança deste componente

- Câmeras na **VLAN 30 sem acesso à internet**; credenciais fortes em RTSP/ONVIF; senhas padrão trocadas.
- **MySQL sem porta publicada:** só os containers na rede interna do Docker o acessam; o usuário do logger tem privilégio apenas no banco `seguranca`.
- Evidências com **hash SHA-256** registrado no momento da gravação.
- Acesso remoto às imagens **somente por VPN** (Integrante 4); nenhuma porta aberta na internet.
- Servidor, switch e câmeras no **nobreak**: a gravação continua durante queda de energia.

## 9. Configuração da rede

| Item | Descrição |
|---|---|
| Topologia | Estrela física, câmeras ligadas ao switch PoE+ central |
| Nós | 4 câmeras IP PoE, switch gerenciável PoE+, servidor central (gravação + MySQL) |
| Enlaces | Cat6 outdoor com dados e PoE no mesmo cabo |
| Interfaces | RJ45 100 Mbps/1 Gbps nas câmeras; portas Gigabit PoE+ no switch |
| Tecnologias | Ethernet IEEE 802.3, PoE (802.3af/at), VLAN 802.1Q |
| Endereçamento | VLAN 30 – 192.168.30.0/24, IPs estáticos .11 a .14 |
| Roteamento | Inter-VLAN só entre a VLAN 30 e o servidor (VLAN 10); sem saída para a internet |
| Protocolos | RTSP (TCP 554), ONVIF, MQTT, MySQL (TCP 3306 apenas na rede do Docker) |
| Serviços | Streaming RTSP, HD de CFTV, MySQL |

## 10. Medição em relação ao objetivo

- Executar a simulação e conferir no MySQL que a ocorrência tem data, hora, dispositivo, zona, ações e notificações.
- Conferir que cada evidência tem caminho, tamanho e SHA-256, e que recalcular o hash do arquivo dá o mesmo valor.
- Comparar o total de MB da view `v_mb_por_dia` com o valor planejado.
- Demonstrar a integração: Docker (containers) + MQTT (eventos) + MySQL (registro), três tecnologias da disciplina funcionando juntas.

Como fazer cada medição: [TUTORIAL.md](../TUTORIAL.md). Resultados obtidos: [registro-gpsc/3-analise.md](../registro-gpsc/3-analise.md).

## 11. Diferencial: cadeia de custódia

Cada foto e vídeo recebe **hash SHA-256 no instante do registro**, e o hash fica no MySQL. Depois, qualquer pessoa pode recalcular o hash do arquivo e comparar: se for igual, a evidência não foi alterada. Isso responde ao ponto do desafio em que o sistema precisa **produzir evidências quando a prevenção falha**.

Extensões possíveis: cópia externa criptografada das evidências e detecção de pessoa versus animal por análise de vídeo (por exemplo, Frigate em container), para reforçar o filtro de falsos positivos.
