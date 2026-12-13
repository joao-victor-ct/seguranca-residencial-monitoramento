# Roteiro de execução – Ramo de Monitoramento por Vídeo e Banco de Dados (Câmeras e MySQL)

Projeto: Solução de Alta Disponibilidade para Segurança Residencial Inteligente · João Victor Coelho Trigueiro (Integrante 2)

**Escolha o seu sistema:**

- 🐧 **[Passo a passo no Linux](#-passo-a-passo-no-linux)** (Ubuntu, Debian, Mint e afins)
- 🪟 **[Passo a passo no Windows (PowerShell)](#-passo-a-passo-no-windows-powershell)**

Depois: [resultado esperado](#-resultado-esperado) · [problemas comuns](#-problemas-comuns) · [limitações](#-limitações-da-demonstração) · [contrato de integração](#-contrato-de-integração-para-os-outros-ramos)

---

## O que este roteiro faz

Reproduz a demonstração do ramo de monitoramento: uma tentativa de invasão pelo portão é simulada, os eventos são publicados em MQTT e um serviço em Python grava tudo no MySQL. Ao final, você confere no banco a ocorrência com data, horário, zona, dispositivo, ações, notificações e evidências (com hash SHA-256), e o total de MB gravados no dia.

Três tecnologias da disciplina rodam integradas: **Containers (Docker Compose)**, **MQTT (Eclipse Mosquitto)** e **MySQL 8.4**.

Tempo estimado: 10 a 15 minutos (a primeira subida baixa as imagens do Docker, ~700 MB).

| Arquivo (pasta `demo/`) | Função |
|---|---|
| `docker-compose.yml` | Define os containers `mosquitto`, `mysql` e `logger` |
| `sql/01_schema.sql` | Cria o banco `seguranca` (tabelas e views); roda sozinho na primeira subida |
| `app/logger.py` | Assina os tópicos `seguranca/ocorrencia/#` e grava no MySQL, calculando o SHA-256 de cada evidência |
| `app/simular_invasao.py` | Simula a invasão pelo portão e publica os eventos no MQTT |
| `mosquitto/mosquitto.conf` | Configuração do broker (sem TLS, só para a demo) |
| `.env.example` | Modelo das senhas do MySQL |

---

## 🐧 Passo a passo no Linux

Os comandos abaixo são para Ubuntu/Debian e derivados. Em outras distribuições, só a instalação (passo L1) muda.

### L1. Instalar os requisitos (uma vez só)

Verifique o que já existe:

```bash
docker --version
docker compose version      # precisa ser o Compose v2 ("docker compose", com espaço)
python3 --version           # 3.10 ou mais novo
git --version
```

Se faltar algo, no Ubuntu/Debian:

```bash
sudo apt update
sudo apt install -y docker.io docker-compose-v2 python3 python3-venv git
sudo systemctl enable --now docker
```

> Em outras distribuições, ou se o pacote `docker-compose-v2` não existir, instale o Docker Engine pelo guia oficial: https://docs.docker.com/engine/install/

**Permissão do Docker.** Se `docker ps` responder *permission denied*, há duas opções:

- usar `sudo` na frente de todos os comandos `docker` deste roteiro; **ou**
- adicionar seu usuário ao grupo `docker` (vale a partir do próximo login):

  ```bash
  sudo usermod -aG docker $USER
  newgrp docker     # aplica no terminal atual
  ```

### L2. Baixar o projeto

```bash
cd ~
git clone https://github.com/joao-victor-ct/seguranca-residencial-monitoramento.git
cd seguranca-residencial-monitoramento/demo
ls -a
```

Você deve ver: `docker-compose.yml`, `app/`, `sql/`, `mosquitto/`, `README.md` e `.env.example`.

### L3. Criar o arquivo de senhas e a pasta das gravações

```bash
cp .env.example .env
mkdir -p cftv
```

- O `.env` guarda as senhas que o Docker lê sozinho (padrão do usuário `logger`: `troque_esta_senha_tb`). Para trocar, edite **agora**, antes da primeira subida (`nano .env`).
- **Crie a pasta `cftv` antes de subir os containers.** Se o Docker a criar, ela fica com dono `root` e a simulação não consegue gravar nela.

### L4. Verificar a porta 1883

O Mosquitto da demo usa a porta 1883. Confira se ela está livre:

```bash
sudo ss -ltnp | grep 1883 || echo "porta 1883 livre"
docker ps --format "table {{.Names}}\t{{.Ports}}"
```

- Se outro **container** usar a 1883: `docker stop NOME` (religue depois com `docker start NOME`).
- Se for um **Mosquitto instalado no sistema**: `sudo systemctl stop mosquitto` (religue depois com `sudo systemctl start mosquitto`).

### L5. Subir os containers

```bash
docker compose up -d
docker compose ps
```

Os três serviços (`demo-mysql-1`, `demo-mosquitto-1`, `demo-logger-1`) devem aparecer como **Up**.

### L6. Esperar o logger ficar pronto

```bash
docker compose logs -f logger
```

Espere de 30 a 90 segundos até aparecer **`MQTT conectado, aguardando eventos`** e saia com **Ctrl+C** (os containers continuam rodando). Mensagens "MySQL indisponivel, tentando de novo..." e avisos do pip são normais nesse intervalo.

### L7. Rodar a simulação de invasão

Use um ambiente virtual do Python (o Ubuntu/Debian recentes bloqueiam `pip install` fora dele):

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install paho-mqtt
python app/simular_invasao.py
```

O script cria uma foto (0,2 MB) e dois clipes (15 MB cada) de teste em `cftv/` e publica os 10 eventos da invasão. Em execuções seguintes, basta `source .venv/bin/activate` e `python app/simular_invasao.py`.

> **Sem Python na máquina?** Rode o simulador dentro de um container (usa a rede do host):
>
> ```bash
> docker run --rm --network host -v "$PWD":/demo -w /demo -u "$(id -u):$(id -g)" -e HOME=/tmp \
>   python:3.12-slim sh -c "pip install -q --user paho-mqtt && python app/simular_invasao.py"
> ```

### L8. Consultar o resultado no MySQL

```bash
docker compose exec mysql mysql -ulogger -p seguranca -t -e "SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia; SELECT tipo, detalhe, data_hora FROM acoes; SELECT canal, status, opcao_ura FROM notificacoes; SELECT caminho, tamanho_bytes, sha256 FROM evidencias;"
```

Digite a senha do `.env` quando pedir (nada aparece ao digitar). Compare com o [resultado esperado](#-resultado-esperado).

### L9. Conferir a integridade das evidências (SHA-256)

```bash
find cftv -type f
sha256sum cftv/$(date +%Y/%m/%d)/cam1/clip_0001.mp4
```

Compare com a coluna `sha256` do `clip_0001.mp4` na consulta do passo L8. Se forem iguais, o arquivo não foi alterado desde o registro.

### L10. Repetir ou encerrar

| Objetivo | Comando |
|---|---|
| Recomeçar do zero (apaga o banco) | `docker compose down -v` e depois `docker compose up -d` (volte ao L6) |
| Encerrar mantendo os dados | `docker compose down` |
| Sair do ambiente virtual | `deactivate` |
| Apagar as gravações de teste | `rm -rf cftv/*` |

---

## 🪟 Passo a passo no Windows (PowerShell)

Use um **PowerShell comum** (não precisa ser administrador).

### W1. Instalar os requisitos (uma vez só)

| Item | Observação |
|---|---|
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) | Precisa do **WSL 2** ativo e da virtualização ligada na BIOS. Abra-o e espere "Engine running". |
| [Python 3.10+](https://www.python.org/downloads/) | Na instalação, marque **"Add Python to PATH"**. |

Teste:

```powershell
docker --version
docker compose version
py --version          # se "py" não existir, use "python"
```

### W2. Baixar o projeto

No GitHub, clique em **Code → Download ZIP** e extraia **fora do OneDrive** (evita travamentos com os arquivos de teste):

```powershell
New-Item -ItemType Directory -Path C:\projetos -Force
Expand-Archive -Path "$HOME\Downloads\seguranca-residencial-monitoramento-main.zip" -DestinationPath C:\projetos
cd C:\projetos\seguranca-residencial-monitoramento-main\demo
Get-ChildItem -Force
```

(Ou, com Git instalado: `git clone https://github.com/joao-victor-ct/seguranca-residencial-monitoramento.git`.)

### W3. Criar o arquivo de senhas

```powershell
Copy-Item .env.example .env
```

Para trocar as senhas, edite **agora** com `notepad .env`, antes da primeira subida. Padrão do usuário `logger`: `troque_esta_senha_tb`.

### W4. Verificar a porta 1883

```powershell
docker ps --format "table {{.Names}}\t{{.Ports}}"
Get-NetTCPConnection -LocalPort 1883 -State Listen -ErrorAction SilentlyContinue
```

Se algum container usar a 1883, pare-o com `docker stop NOME` e religue depois com `docker start NOME`. Se aparecer um processo fora do Docker, é um Mosquitto instalado no Windows: pare-o num PowerShell **como administrador** com `Stop-Service mosquitto`.

### W5. Subir os containers

```powershell
docker compose up -d
docker compose ps
```

Os três serviços devem aparecer como **Up**.

### W6. Esperar o logger ficar pronto

```powershell
docker compose logs -f logger
```

Espere até aparecer **`MQTT conectado, aguardando eventos`** e saia com **Ctrl+C**.

### W7. Rodar a simulação de invasão

```powershell
py -m pip install paho-mqtt
py app\simular_invasao.py
```

### W8. Consultar o resultado no MySQL

```powershell
docker compose exec mysql mysql -ulogger -p seguranca -t -e "SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia; SELECT tipo, detalhe, data_hora FROM acoes; SELECT canal, status, opcao_ura FROM notificacoes; SELECT caminho, tamanho_bytes, sha256 FROM evidencias;"
```

### W9. Conferir a integridade das evidências (SHA-256)

```powershell
Get-ChildItem -Recurse cftv -File
Get-FileHash "cftv\$(Get-Date -Format 'yyyy\\MM\\dd')\cam1\clip_0001.mp4" -Algorithm SHA256
```

O PowerShell mostra o hash em maiúsculas e o MySQL em minúsculas; se os caracteres forem os mesmos, o arquivo não foi alterado.

### W10. Repetir ou encerrar

| Objetivo | Comando |
|---|---|
| Recomeçar do zero (apaga o banco) | `docker compose down -v` e depois `docker compose up -d` (volte ao W6) |
| Encerrar mantendo os dados | `docker compose down` |

---

## ✅ Resultado esperado

Os horários e os hashes mudam a cada execução; o resto deve bater:

| Consulta | Resultado |
|---|---|
| `v_ocorrencias_resumo` | 1 ocorrência · zona **Portao frontal** · dispositivo **pir_portao** · nível **invasao** · status **encerrada** · 3 evidências · 3 ações · 2 notificações |
| `v_mb_por_dia` | **3 arquivos, 30,20 MB** no dia |
| `acoes` | refletor, tts e sirene |
| `notificacoes` | sip (atendida, opção 2) e push (enviada) |
| `evidencias` | `snap_0001.jpg` (200000 bytes), `clip_0001.mp4` e `clip_0002.mp4` (15000000 bytes cada), cada um com seu SHA-256 |

A simulação publica estes eventos (horários relativos ao início):

| Tempo | Tópico | O que representa |
|---|---|---|
| +0 s | nova | Sensor PIR do portão detecta movimento (nível *suspeita*) |
| +1 s | evidencia | Foto da CAM1 |
| +2 s | acao | Refletor da frente ligado |
| +3 s | acao | Aviso por voz (TTS) na corneta |
| +20 s | acao | Sirene: invasor ignorou os avisos (nível vira *invasao*) |
| +21 s | notificacao | Chamada SIP ao proprietário, atendida, opção 2 na URA |
| +22 s | notificacao | Push do Home Assistant |
| +25/+26 s | evidencia | Clipes de 60 s da CAM1 e da CAM4 |
| +90 s | encerrada | Fim da ocorrência |

> Rodar a simulação de novo **sem** `down -v` cria uma segunda ocorrência: a view passa a mostrar 6 arquivos e 60,40 MB, e os arquivos de mídia do dia são sobrescritos (os nomes se repetem).

---

## 🛠️ Problemas comuns

| Sintoma | Sistema | Solução |
|---|---|---|
| `permission denied` ao usar `docker` | Linux | Use `sudo docker ...` ou entre no grupo `docker` (passo L1) |
| `PermissionError: [Errno 13]` em `cftv/...` na simulação | Linux | A pasta `cftv` foi criada pelo Docker como root: `docker compose down`, `sudo rm -rf cftv`, `mkdir cftv` e suba de novo |
| `externally-managed-environment` no `pip install` | Linux | Use o ambiente virtual do passo L7 |
| `docker: 'compose' is not a docker command` | Linux | Instale o Compose v2 (`sudo apt install docker-compose-v2` ou o guia oficial) |
| `docker` não é reconhecido | Windows | Abra o Docker Desktop e um PowerShell **novo** |
| "WSL2 não pode ser iniciado / virtualização não habilitada" | Windows | Como administrador: `wsl.exe --install --no-distribution`, reinicie; confira "Virtualização: Habilitado" no Gerenciador de Tarefas (Desempenho → CPU) |
| "Cannot connect to the Docker daemon" | Ambos | Linux: `sudo systemctl start docker`. Windows: abra o Docker Desktop e espere "Engine running" |
| `port is already allocated` (1883) | Ambos | Outro programa usa a porta: veja o passo L4 / W4 |
| `Access denied` no MySQL ou no logger | Ambos | A senha do `.env` mudou depois da primeira subida: `docker compose down -v` e suba de novo |
| Consultas vazias | Ambos | O logger não estava pronto na hora da simulação: espere a linha do passo L6/W6 e simule de novo |

---

## ⚠️ Limitações da demonstração

- As mídias são **simuladas** (bytes aleatórios com o tamanho real esperado), não vídeos de câmeras. No sistema real, as 4 câmeras IP gravam via RTSP no HD de CFTV, no mesmo padrão de pastas `/srv/cftv/AAAA/MM/DD/camX/`.
- Os eventos vêm do script de simulação. Na integração final, quem publica é o Home Assistant (Integrante 1) e o Asterisk (Integrante 3), usando os mesmos tópicos e campos JSON.
- O MQTT da demo roda sem TLS e com acesso anônimo. No projeto final: TLS na porta 8883 com usuário e senha.

---

## 🔗 Contrato de integração (para os outros ramos)

Todos os JSON levam `evento_uuid` e `timestamp` (ISO 8601).

| Tópico | Campos |
|---|---|
| `seguranca/ocorrencia/nova` | evento_uuid, timestamp, zona, dispositivo, nivel, descricao |
| `seguranca/ocorrencia/acao` | evento_uuid, timestamp, tipo, dispositivo, detalhe, resultado |
| `seguranca/ocorrencia/notificacao` | evento_uuid, timestamp, canal, destino, status, opcao_ura |
| `seguranca/ocorrencia/evidencia` | evento_uuid, timestamp, dispositivo, tipo, caminho, duracao_s |
| `seguranca/ocorrencia/encerrada` | evento_uuid, timestamp |

Códigos de zona aceitos: `portao`, `frente`, `corredor_esq`, `corredor_dir`, `fundos`. Códigos de dispositivo: `cam1`–`cam4`, `pir_portao`, `sirene1`, `corneta1`, `refletor1`, `servidor`.
