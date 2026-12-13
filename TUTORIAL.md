# Roteiro de execução – Ramo de Monitoramento por Vídeo e Banco de Dados (Câmeras e MySQL)

Projeto: Solução de Alta Disponibilidade para Segurança Residencial Inteligente · João Victor Coelho Trigueiro (Integrante 2)

# 1. O que este roteiro faz

Este roteiro reproduz a demonstração do ramo de monitoramento: uma tentativa de invasão pelo portão é simulada, os eventos são publicados em MQTT e um serviço em Python grava tudo no MySQL. Ao final, você confere no banco a ocorrência com data, horário, zona, dispositivo, ações, notificações e evidências (com hash SHA-256), além do total de MB gravados no dia.

Três tecnologias da disciplina rodam integradas:

- **Containers (Docker Compose):** sobe os três serviços com um único comando.
- **MQTT (Eclipse Mosquitto):** transporta os eventos da ocorrência.
- **MySQL 8.4:** armazena o histórico das ocorrências.

Tempo estimado: 10 a 15 minutos (a primeira subida baixa as imagens do Docker).

# 2. Requisitos

| Item | Observação |
|---|---|
| Docker Desktop (Windows/Mac) ou Docker Engine + Compose (Linux) | No Windows, precisa do **WSL 2** ativo e da virtualização ligada na BIOS. |
| Python 3.10 ou mais novo | No Windows, marque **"Add Python to PATH"** na instalação. |
| Internet na primeira execução | Para baixar as imagens `mysql:8.4`, `eclipse-mosquitto:2` e `python:3.12-slim`. |
| Porta 1883 livre | Usada pelo Mosquitto. Se outros containers usarem essa porta, pare-os antes com `docker stop <nome>` e religue depois com `docker start <nome>`. |

Teste a instalação no terminal (PowerShell no Windows):

```
docker --version
docker compose version
py --version        (Linux/Mac: python3 --version)
```

# 3. Obter os arquivos

Baixe este repositório (botão **Code → Download ZIP** no GitHub, ou `git clone`) e extraia **fora do OneDrive** (evita travamentos com os arquivos de teste). No PowerShell:

```
New-Item -ItemType Directory -Path C:\projetos -Force
Expand-Archive -Path "$HOME\Downloads\<nome-do-repositorio>-main.zip" -DestinationPath C:\projetos
cd C:\projetos\<nome-do-repositorio>-main\demo
Get-ChildItem -Force
```

Linux/Mac: `git clone <url-do-repositorio> && cd <nome-do-repositorio>/demo && ls -a`

Você deve ver: `docker-compose.yml`, `app/`, `sql/`, `mosquitto/`, `README.md` e `.env.example`.

**Conteúdo da pasta:**

| Arquivo | Função |
|---|---|
| `docker-compose.yml` | Define os containers `mosquitto`, `mysql` e `logger`. |
| `sql/01_schema.sql` | Cria o banco `seguranca` (tabelas zonas, dispositivos, ocorrencias, evidencias, acoes, notificacoes e as views). Roda sozinho na primeira subida. |
| `app/logger.py` | Assina os tópicos `seguranca/ocorrencia/#` e grava no MySQL, calculando o SHA-256 de cada evidência. |
| `app/simular_invasao.py` | Simula a invasão pelo portão e publica os eventos no MQTT. |
| `mosquitto/mosquitto.conf` | Configuração do broker (sem TLS, só para a demo). |
| `.env.example` | Modelo das senhas do MySQL. |

# 4. Passo a passo

## Passo 1 – Criar o arquivo de senhas

```
Copy-Item .env.example .env        (Linux/Mac: cp .env.example .env)
```

Se quiser trocar as senhas, edite o `.env` **agora** (`notepad .env`), antes da primeira subida. A senha do usuário `logger` é o valor de `MYSQL_PASSWORD` (padrão: `troque_esta_senha_tb`).

## Passo 2 – Subir os containers

Com o Docker Desktop aberto ("Engine running"):

```
docker compose up -d
docker compose ps
```

Os três serviços (`demo-mysql-1`, `demo-mosquitto-1`, `demo-logger-1`) devem aparecer como **Up**.

## Passo 3 – Esperar o logger ficar pronto

```
docker compose logs -f logger
```

Espere de 30 a 90 segundos, até aparecer **`MQTT conectado, aguardando eventos`** (alternativa: `docker compose exec mysql mysqladmin ping -ulogger -p` deve responder `mysqld is alive`; espere mais ~10 s e siga). Mensagens "MySQL indisponivel, tentando de novo..." e avisos do pip são normais nesse intervalo. Saia com **Ctrl+C** (os containers continuam rodando).

## Passo 4 – Rodar a simulação de invasão

```
py -m pip install paho-mqtt        (Linux/Mac: python3 -m pip install paho-mqtt)
py app\simular_invasao.py          (Linux/Mac: python3 app/simular_invasao.py)
```

O script cria um snapshot (0,2 MB) e dois clipes (15 MB cada) de teste na pasta `cftv` e publica 10 eventos:

| Tempo | Tópico | O que representa |
|---|---|---|
| +0 s | nova | Sensor PIR do portão detecta movimento (nível *suspeita*) |
| +1 s | evidencia | Snapshot da CAM1 |
| +2 s | acao | Refletor da frente ligado |
| +3 s | acao | Aviso por voz (TTS) na corneta |
| +20 s | acao | Sirene: invasor ignorou os avisos (nível vira *invasao*) |
| +21 s | notificacao | Chamada SIP ao proprietário, atendida, opção 2 na URA |
| +22 s | notificacao | Push do Home Assistant |
| +25/+26 s | evidencia | Clipes de 60 s da CAM1 e da CAM4 |
| +90 s | encerrada | Fim da ocorrência |

## Passo 5 – Consultar o resultado no MySQL

```
docker compose exec mysql mysql -ulogger -p seguranca -t -e "SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia; SELECT tipo, detalhe, data_hora FROM acoes; SELECT canal, status, opcao_ura FROM notificacoes; SELECT caminho, tamanho_bytes, sha256 FROM evidencias;"
```

Digite a senha do `.env` quando pedir (nada aparece na tela ao digitar).

**Resultado esperado** (os horários e hashes mudam a cada execução):

- `v_ocorrencias_resumo`: 1 ocorrência, zona **Portao frontal**, dispositivo **pir_portao**, nível **invasao**, status **encerrada**, 3 evidências, 3 ações, 2 notificações.
- `v_mb_por_dia`: **3 arquivos, 30,20 MB** no dia.
- `acoes`: refletor, tts e sirene.
- `notificacoes`: sip (atendida, opção 2) e push (enviada).
- `evidencias`: `snap_0001.jpg` (200000 bytes) e `clip_0001.mp4` / `clip_0002.mp4` (15000000 bytes cada), cada um com seu SHA-256.

## Passo 6 – Conferir a integridade das evidências (SHA-256)

Liste os arquivos e calcule o hash de um deles (ajuste a data no caminho):

```
Get-ChildItem -Recurse cftv -File
Get-FileHash cftv\AAAA\MM\DD\cam1\clip_0001.mp4 -Algorithm SHA256
```

Linux/Mac: `sha256sum cftv/AAAA/MM/DD/cam1/clip_0001.mp4`

Compare com a coluna `sha256` da tabela `evidencias`. O PowerShell mostra em maiúsculas e o MySQL em minúsculas; se os caracteres forem os mesmos, o arquivo não foi alterado desde o registro (cadeia de custódia).

## Passo 7 – Repetir ou encerrar

| Objetivo | Comando |
|---|---|
| Recomeçar do zero (apaga o banco) | `docker compose down -v` e depois `docker compose up -d` (volte ao Passo 3) |
| Encerrar mantendo os dados | `docker compose down` |

# 5. Problemas comuns

| Sintoma | Solução |
|---|---|
| `docker` não é reconhecido | Abra o Docker Desktop e um PowerShell **novo**. |
| "Cannot connect to the Docker daemon" | O Docker Desktop não está aberto ou ainda está iniciando. |
| "WSL2 não pode ser iniciado / virtualização não habilitada" | Como administrador: `wsl.exe --install --no-distribution`, reinicie; confira "Virtualização: Habilitado" no Gerenciador de Tarefas (aba Desempenho → CPU). |
| "port is already allocated" (1883) | Outro programa usa a porta 1883; feche-o ou mude a porta no `docker-compose.yml`. |
| "Access denied" no MySQL ou no logger | A senha do `.env` mudou depois da primeira subida: `docker compose down -v` e suba de novo. |
| Consultas vazias | O logger não estava pronto na hora da simulação: `down -v`, `up -d`, espere o Passo 3 e simule de novo. |
| `python`/`py` não reconhecido | Reinstale o Python marcando "Add Python to PATH" ou use `python` no lugar de `py`. |

# 6. Limitações da demonstração

- As mídias são **simuladas** (bytes aleatórios com o tamanho real esperado), não vídeos de câmeras. No sistema real, as 4 câmeras IP gravam via RTSP no HD de CFTV, no mesmo padrão de pastas `/srv/cftv/AAAA/MM/DD/camX/`.
- Os eventos vêm do script de simulação. Na integração final, quem publica é o Home Assistant (Integrante 1) e o Asterisk (Integrante 3), usando os mesmos tópicos e campos JSON.
- O MQTT da demo roda sem TLS e com acesso anônimo. No projeto final: TLS na porta 8883 com usuário e senha.

# 7. Contrato de integração (para os outros ramos)

Todos os JSON levam `evento_uuid` e `timestamp` (ISO 8601).

| Tópico | Campos |
|---|---|
| `seguranca/ocorrencia/nova` | evento_uuid, timestamp, zona, dispositivo, nivel, descricao |
| `seguranca/ocorrencia/acao` | evento_uuid, timestamp, tipo, dispositivo, detalhe, resultado |
| `seguranca/ocorrencia/notificacao` | evento_uuid, timestamp, canal, destino, status, opcao_ura |
| `seguranca/ocorrencia/evidencia` | evento_uuid, timestamp, dispositivo, tipo, caminho, duracao_s |
| `seguranca/ocorrencia/encerrada` | evento_uuid, timestamp |

Códigos de zona aceitos: `portao`, `frente`, `corredor_esq`, `corredor_dir`, `fundos`. Códigos de dispositivo: `cam1`–`cam4`, `pir_portao`, `sirene1`, `corneta1`, `refletor1`, `servidor`.
