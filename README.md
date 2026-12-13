<div align="center">

# 🏠 Segurança Residencial Inteligente
## Ramo de Monitoramento por Vídeo e Banco de Dados

**Câmeras IP · Armazenamento das gravações · Registro das ocorrências em MySQL · Prova de integridade com SHA-256**

![Docker](https://img.shields.io/badge/Docker_Compose-2496ED?logo=docker&logoColor=white)
![MQTT](https://img.shields.io/badge/MQTT-Mosquitto-660066?logo=eclipsemosquitto&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8.4-4479A1?logo=mysql&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)

*Disciplina de Redes Convergentes · Projeto do grupo: Solução de Alta Disponibilidade para Segurança Residencial Inteligente*<br>
*João Victor Coelho Trigueiro · Integrante 2*

</div>

---

## 📌 Sumário

- [O problema](#-o-problema)
- [Vídeo de demonstração](#-vídeo-de-demonstração)
- [Visão geral da solução](#-visão-geral-da-solução)
- [Arquitetura](#-arquitetura)
- [Câmeras na planta](#-câmeras-na-planta)
- [Equipamentos e custos](#-equipamentos-e-custos)
- [Armazenamento: quanto se grava por dia](#-armazenamento-quanto-se-grava-por-dia)
- [Banco de dados](#-banco-de-dados)
- [Como executar](#-como-executar)
- [Resultados](#-resultados)
- [Cadeia de custódia (SHA-256)](#-cadeia-de-custódia-sha-256)
- [Segurança](#-segurança)
- [Limitações e próximos passos](#-limitações-e-próximos-passos)
- [Estrutura do repositório](#-estrutura-do-repositório)
- [O grupo](#-o-grupo)

---

## 🎯 O problema

O desafio pede um sistema que detecte uma invasão e tente impedi-la com alertas sonoros, iluminação e voz. **Se essas medidas não forem suficientes, o sistema precisa continuar monitorando, registrando e armazenando todas as evidências, e comunicar o proprietário.**

Esse é o papel deste ramo: garantir que **toda ocorrência fique registrada e que as gravações sirvam como prova**, com a garantia de que não foram alteradas depois.

## 🎬 Vídeo de demonstração

<div align="center">

[![Vídeo de demonstração no YouTube](https://img.youtube.com/vi/RAKiVk6XFHs/hqdefault.jpg)](https://www.youtube.com/watch?v=RAKiVk6XFHs)

▶️ **[Assistir no YouTube](https://www.youtube.com/watch?v=RAKiVk6XFHs)**

</div>

## 🧭 Visão geral da solução

| O que o enunciado pede | Como este ramo atende |
|---|---|
| Registrar imagens, vídeos e eventos; quantos MB por dia e o local | 4 câmeras gravam em HD dedicado (`/srv/cftv`); a view `v_mb_por_dia` soma os MB gravados por dia |
| Armazenar o histórico das ocorrências em banco de dados | MySQL com 6 tabelas: ocorrências, evidências, ações, notificações, zonas e dispositivos |
| Registrar data, horário, dispositivo, localização, imagens, ações e notificações | Cada campo tem uma coluna própria, ligada à ocorrência por chave estrangeira |
| Continuar funcionando sem internet ou energia | Tudo roda localmente; câmeras, switch e servidor no nobreak |
| Pelo menos três tecnologias da disciplina integradas | **Docker + MQTT + MySQL**, demonstrados juntos |

> 📄 Detalhes de rede, endereçamento, política de armazenamento e integração: **[documentação técnica completa](docs/projeto-tecnico.md)**.

## 🧱 Arquitetura

```mermaid
flowchart LR
    HA["Home Assistant<br/>(sensores)"] -- MQTT --> MQ["Mosquitto<br/>broker :1883"]
    AST["Asterisk<br/>(voz e URA)"] -- MQTT --> MQ
    MQ --> LOG["logger.py<br/>Python"]
    LOG --> DB[("MySQL 8.4<br/>banco seguranca")]
    CAM["4 câmeras IP<br/>VLAN 30"] --> HD[("HD 1 TB<br/>/srv/cftv")]
    HD -. "lê o arquivo e<br/>calcula o SHA-256" .-> LOG
    subgraph Docker Compose
        MQ
        LOG
        DB
    end
```

1. Um sensor detecta movimento e o **Home Assistant** decide se é invasão. Ele e o **Asterisk** publicam cada fato num tópico MQTT `seguranca/ocorrencia/...`.
2. O **Mosquitto** entrega as mensagens a quem assina os tópicos.
3. O **`logger.py`** recebe cada mensagem e grava no **MySQL**. Para cada foto ou vídeo, ele mede o tamanho e calcula o **SHA-256** do arquivo no HD.
4. O banco guarda só o **caminho**, o tamanho e o hash; os vídeos ficam no HD.

| Tópico MQTT | Campos do JSON |
|---|---|
| `seguranca/ocorrencia/nova` | evento_uuid, timestamp, zona, dispositivo, nivel, descricao |
| `seguranca/ocorrencia/acao` | evento_uuid, timestamp, tipo, dispositivo, detalhe, resultado |
| `seguranca/ocorrencia/notificacao` | evento_uuid, timestamp, canal, destino, status, opcao_ura |
| `seguranca/ocorrencia/evidencia` | evento_uuid, timestamp, dispositivo, tipo, caminho, duracao_s |
| `seguranca/ocorrencia/encerrada` | evento_uuid, timestamp |

Esse é o **contrato de integração** combinado com os outros ramos do grupo (ver [`docs/parte_joao_victor.json`](docs/parte_joao_victor.json)).

## 📍 Câmeras na planta

<div align="center">
<img src="docs/planta_cameras.png" alt="Planta do terreno de 12 por 30 metros com a casa ao centro e as quatro câmeras com seus campos de visão" width="520">
</div>

| Câmera | Posição | Função |
|---|---|---|
| CAM 1 | Canto frontal direito | Portão e jardim da frente, a entrada principal |
| CAM 2 | Canto frontal esquerdo | Corredor esquerdo (1,5 m) |
| CAM 3 | Canto traseiro direito | Corredor direito |
| CAM 4 | Parede dos fundos | Quintal e árvores frutíferas |

As câmeras ficam nas paredes da casa, a ~3 m de altura e **abaixo da copa das árvores**, o que reduz alarmes falsos com folhas e galhos. Um único cabo Cat6 **PoE** leva dados e energia até o switch na sala técnica, que fica no nobreak.

## 💰 Equipamentos e custos

| Item | Qtd | Valor | Link |
|---|---|---|---|
| Câmera IP PoE Intelbras VIP 1230 B (Full HD, IR 30 m, IP67) | 4 | ~R$ 350,00 cada | [KaBuM!](https://www.kabum.com.br/produto/659905/camera-ip-vipc-1230-bullet-g2) |
| HD WD Purple 1 TB (WD11PURZ), próprio para CFTV 24/7 | 1 | ~R$ 1.000,00 | [KaBuM!](https://www.kabum.com.br/produto/506011/hd-wd-purple-surveillance-1tb-3-5-wd11purz) |
| MySQL, Mosquitto, Docker, Python | — | R$ 0,00 | Código aberto |
| **Total** | | **~R$ 2.400,00** | Preços de 03/12/2026 |

## 💾 Armazenamento: quanto se grava por dia

> **MB/dia = (Mbps ÷ 8) × segundos gravados × nº de câmeras**
> (divide por 8 porque 1 byte = 8 bits)

| Modo | Cálculo | MB/dia |
|---|---|---|
| Gravação contínua (H.265, 1080p, 15 fps, 1 Mbps) | 1 ÷ 8 × 86.400 s × 4 câmeras | **43.200** (~43,2 GB) |
| Clipes de ocorrência (60 s a 2 Mbps = 15 MB; 15 por câmera/dia) | 15 MB × 15 × 4 | **900** (pior caso) |
| Banco de dados | só texto, caminho e hash | < 1 |

- **Local:** HD dedicado, em `/srv/cftv/ANO/MÊS/DIA/câmera/` (ex.: `/srv/cftv/2026/12/12/cam1/clip_0001.mp4`).
- **Retenção:** ~930 GB úteis em 1 TB ÷ ~44 GB/dia ≈ **3 semanas** de gravação contínua, com sobrescrita do mais antigo. Os clipes de ocorrência ficam protegidos por 90 dias.

## 📦 Banco de dados

```mermaid
erDiagram
    zonas ||--o{ dispositivos : "fica em"
    zonas ||--o{ ocorrencias : "onde"
    dispositivos ||--o{ ocorrencias : "detectou"
    ocorrencias ||--o{ evidencias : "tem"
    ocorrencias ||--o{ acoes : "tem"
    ocorrencias ||--o{ notificacoes : "tem"
    ocorrencias {
        bigint id PK
        char evento_uuid UK
        datetime inicio
        datetime fim
        enum nivel "suspeita, confirmada, invasao"
        enum status "aberta, encerrada"
    }
    evidencias {
        varchar caminho
        bigint tamanho_bytes
        char sha256
        datetime capturado_em
    }
    acoes {
        enum tipo "refletor, tts, sirene, ..."
        datetime data_hora
    }
    notificacoes {
        enum canal "sip, push, ..."
        enum status "atendida, enviada, ..."
        char opcao_ura
    }
```

- **`v_ocorrencias_resumo`:** cada ocorrência com zona, dispositivo, nível e as contagens de evidências, ações e notificações.
- **`v_mb_por_dia`:** quantos arquivos e quantos MB foram gravados em cada dia.
- O nível passa sozinho de `suspeita` para `invasao` quando a sirene é acionada.

O esquema completo está em [`demo/sql/01_schema.sql`](demo/sql/01_schema.sql).

## 🚀 Como executar

**Requisitos:** Docker com Compose v2 e Python 3.10+. O passo a passo completo, com instalação e solução de problemas, está no **[TUTORIAL.md](TUTORIAL.md)**, separado para **[Linux](TUTORIAL.md#-passo-a-passo-no-linux)** e **[Windows](TUTORIAL.md#-passo-a-passo-no-windows-powershell)**.

### 🐧 Linux (bash)

```bash
git clone https://github.com/joao-victor-ct/seguranca-residencial-monitoramento.git
cd seguranca-residencial-monitoramento/demo
cp .env.example .env
mkdir -p cftv                          # crie ANTES de subir, para não ficar com dono root
docker compose up -d                   # use "sudo docker ..." se der "permission denied"
docker compose logs -f logger          # espere "MQTT conectado, aguardando eventos" e saia com Ctrl+C
python3 -m venv .venv && source .venv/bin/activate
pip install paho-mqtt
python app/simular_invasao.py
docker compose exec mysql mysql -ulogger -p seguranca -t -e "SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia;"
sha256sum cftv/$(date +%Y/%m/%d)/cam1/clip_0001.mp4
```

### 🪟 Windows (PowerShell)

```powershell
cd C:\projetos\seguranca-residencial-monitoramento-main\demo   # pasta extraída do "Download ZIP"
Copy-Item .env.example .env
docker compose up -d                   # com o Docker Desktop aberto ("Engine running")
docker compose logs -f logger          # espere "MQTT conectado, aguardando eventos" e saia com Ctrl+C
py -m pip install paho-mqtt
py app\simular_invasao.py
docker compose exec mysql mysql -ulogger -p seguranca -t -e "SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia;"
Get-FileHash "cftv\$(Get-Date -Format 'yyyy\\MM\\dd')\cam1\clip_0001.mp4" -Algorithm SHA256
```

A senha pedida pelo MySQL é o `MYSQL_PASSWORD` do `.env` (padrão: `troque_esta_senha_tb`). Para recomeçar do zero: `docker compose down -v` e `docker compose up -d`. Se a porta 1883 estiver ocupada por outro programa, veja o passo L4/W4 do tutorial.

### A simulação

O script [`simular_invasao.py`](demo/app/simular_invasao.py) faz o papel do Home Assistant e do Asterisk e encena uma invasão pelo portão:

| Tempo | Evento |
|---|---|
| 0 s | Sensor PIR do portão detecta movimento (nível **suspeita**) |
| 1 s | CAM 1 tira uma foto |
| 2 s | Refletor da frente acende |
| 3 s | Corneta avisa: "imóvel monitorado" |
| 20 s | Invasor ignora os avisos: sirene dispara (nível **invasão**) |
| 21–22 s | Proprietário atende a ligação SIP (opção 2 na URA) e recebe um push |
| 25–26 s | CAM 1 e CAM 4 gravam clipes de 60 s |
| 90 s | Ocorrência encerrada |

## 📊 Resultados

| Execução | Ocorrência | Evidências | Ações | Notificações | Gravado no dia | SHA-256 conferido |
|---|---|---|---|---|---|---|
| 04/12/2026 | `invasao`, `encerrada` | 3 | 3 | 2 | 30,20 MB | Sim, em 13/12 |
| 12/12/2026 | `invasao`, `encerrada` | 3 | 3 | 2 | 30,20 MB | Sim, no mesmo dia |

- **100%** das ocorrências com todos os campos pedidos (data, horário, zona, dispositivo, ações, notificações e evidências).
- **10 de 10** mensagens MQTT processadas, sem perda.
- **30,20 MB** = 0,2 MB (foto) + 15 MB + 15 MB (clipes), a soma medida pelo banco.

Registro completo: [`registro-gpsc/2-execucao.md`](registro-gpsc/2-execucao.md) e a [saída do terminal](registro-gpsc/execucoes/) de cada execução.

## 🔐 Cadeia de custódia (SHA-256)

O SHA-256 é uma impressão digital de 64 caracteres calculada a partir do conteúdo do arquivo. **Se um único byte mudar, o código muda inteiro.** O `logger.py` calcula o hash no momento do registro e guarda no banco; depois, qualquer pessoa pode recalcular e comparar.

| Origem | SHA-256 do `clip_0001.mp4` (12/12) |
|---|---|
| Gravado no MySQL | `a120a1e4042fc1086a6133f808660757cea6655ebeddeaa019423c187108a274` |
| `Get-FileHash` no Windows | `A120A1E4042FC1086A6133F808660757CEA6655EBEDDEAA019423C187108A274` |

✅ **Iguais:** o vídeo não foi alterado depois do registro. O clipe de 04/12 também continuava com o hash original (`d2358c…a73d`) nove dias depois.

```bash
sha256sum cftv/AAAA/MM/DD/cam1/clip_0001.mp4                          # Linux
```
```powershell
Get-FileHash cftv\AAAA\MM\DD\cam1\clip_0001.mp4 -Algorithm SHA256   # Windows
```

## 🔒 Segurança

| Medida | Como |
|---|---|
| Câmeras isoladas | VLAN 30 (192.168.30.11–14), sem acesso à internet |
| Banco fechado | MySQL sem porta publicada; só os containers acessam |
| Privilégio mínimo | O usuário `logger` só enxerga o banco `seguranca` |
| SQL Injection | Todas as consultas usam parâmetros (`%s`), nunca texto colado |
| Acesso remoto | Somente por VPN (ramo de infraestrutura); nenhuma porta aberta na internet |
| Energia | Câmeras, switch e servidor no nobreak |
| Senhas fora do código | No arquivo `.env`, que não vai para o repositório |

## 🚧 Limitações e próximos passos

**Limitações da demonstração**
- As mídias são **simuladas**: arquivos com o tamanho esperado, mas sem imagem. No sistema real, as câmeras gravariam por RTSP no mesmo padrão de pastas.
- Os eventos vêm de um script, não do Home Assistant e do Asterisk reais (o formato das mensagens já está combinado).
- MQTT sem TLS e com acesso anônimo apenas na demo.
- A **cópia externa criptografada** das evidências é uma proposta, ainda não implementada.

**Próximos passos**
- Integrar os quatro ramos do grupo no mesmo broker MQTT, com TLS na porta 8883.
- Gravar vídeo real das câmeras por RTSP e medir o MB/dia efetivo.
- Detectar pessoa ou animal no vídeo (ex.: Frigate) para reduzir alarmes falsos com gatos e frutos.
- Automatizar a cópia externa das evidências quando houver internet.

## 📁 Estrutura do repositório

| Caminho | O que tem |
|---|---|
| [`README.md`](README.md) | Esta página: visão geral, como executar e resultados |
| [`TUTORIAL.md`](TUTORIAL.md) | Passo a passo completo para **Linux** e **Windows**, com solução de problemas |
| [`docs/projeto-tecnico.md`](docs/projeto-tecnico.md) | **Documentação técnica da parte:** planta, equipamentos, armazenamento, banco, rede, integração e segurança |
| [`docs/planta_cameras.png`](docs/planta_cameras.png) | Planta do terreno com as 4 câmeras |
| [`docs/parte_joao_victor.json`](docs/parte_joao_victor.json) | Resumo da parte em JSON, usado para combinar a integração com o grupo |
| [`demo/`](demo/) | Código da demonstração (detalhado abaixo) |
| [`registro-gpsc/`](registro-gpsc/) | Registro do projeto na plataforma GPSC: [planejamento](registro-gpsc/1-planejamento.md), [execução](registro-gpsc/2-execucao.md), [análise](registro-gpsc/3-analise.md), [finalização](registro-gpsc/4-finalizacao.md) e a [saída do terminal](registro-gpsc/execucoes/) de cada execução |

**Código da demonstração (`demo/`)**

| Arquivo | Função |
|---|---|
| [`docker-compose.yml`](demo/docker-compose.yml) | Sobe os 3 containers (Mosquitto, MySQL e logger) e liga um ao outro |
| [`.env.example`](demo/.env.example) | Modelo das senhas; copie para `.env` antes de subir |
| [`app/logger.py`](demo/app/logger.py) | Escuta os eventos no MQTT e grava no MySQL, calculando o SHA-256 de cada evidência |
| [`app/simular_invasao.py`](demo/app/simular_invasao.py) | Encena a invasão, publicando os eventos que o Home Assistant e o Asterisk enviariam |
| [`app/requirements.txt`](demo/app/requirements.txt) | Bibliotecas Python do logger |
| [`mosquitto/mosquitto.conf`](demo/mosquitto/mosquitto.conf) | Configuração do broker MQTT |
| [`sql/01_schema.sql`](demo/sql/01_schema.sql) | Cria as tabelas, os dados iniciais e as views; roda sozinho na primeira subida |

## 👥 O grupo

| Integrante | Ramo |
|---|---|
| Hugo Antônio Fernandes dos Santos | IoT, Sensoriamento e Automação (Home Assistant) |
| **João Victor Coelho Trigueiro** | **Monitoramento por Vídeo e Banco de Dados (Câmeras e MySQL)** |
| Miqueas Gabriel Nascimento Da Silva | Voz sobre IP e Comunicação Ativa (SIP, Asterisk, URA e TTS) |
| Luis Henrike Marinho | Infraestrutura de Rede, Containers, Segurança e Disponibilidade |

Orientação: Profª Luciana · Redes Convergentes
