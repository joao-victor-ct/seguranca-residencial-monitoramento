# 2. Execução

Duas execuções do cenário de câmeras foram registradas. A saída completa do terminal de cada uma está em [`execucoes/`](execucoes/) (senha do MySQL omitida).

## Execução de 04/12/2026 (18:15–18:20, 1 repetição, risco baixo)

**Ambiente.** Notebook Windows + Docker Desktop (WSL 2), pasta `C:\projetos\demo`. Containers `demo-mysql-1` (mysql:8.4), `demo-mosquitto-1` (eclipse-mosquitto:2, porta 1883) e `demo-logger-1` (python:3.12-slim, paho-mqtt 2.2.0 + mysql-connector-python 26.10.0).

**Entrada.** `py app\simular_invasao.py`, evento `aa021039-479b-4e45-968d-c1d49bf3457a`:

| Horário | Tópico | Conteúdo |
|---|---|---|
| 18:17:00.418 | nova | zona=portao, dispositivo=pir_portao, nivel=suspeita |
| 18:17:01.418 | evidencia | cam1, snapshot `/srv/cftv/2026/12/04/cam1/snap_0001.jpg` |
| 18:17:02.418 | acao | refletor (refletor1) |
| 18:17:03.418 | acao | tts (corneta1) "Aviso: imovel monitorado" |
| 18:17:20.418 | acao | sirene (sirene1) "Invasor ignorou avisos" |
| 18:17:21.418 | notificacao | sip → ramal_proprietario, atendida, opcao_ura=2 |
| 18:17:22.418 | notificacao | push → app_home_assistant, enviada |
| 18:17:25.418 | evidencia | cam1, vídeo 60 s `clip_0001.mp4` |
| 18:17:26.418 | evidencia | cam4, vídeo 60 s `clip_0002.mp4` |
| 18:18:30.418 | encerrada | — |

**Saída (MySQL).**

- `v_ocorrencias_resumo`: id 1 · Portao frontal · pir_portao · nível **invasao** · **encerrada** · 3 evidências · 3 ações · 2 notificações
- `v_mb_por_dia`: 2026-12-04 · 3 arquivos · **30,20 MB**
- `evidencias`: `snap_0001.jpg` 200.000 bytes · `clip_0001.mp4` 15.000.000 bytes · `clip_0002.mp4` 15.000.000 bytes, cada um com SHA-256

**Problemas.** Nenhum erro impediu a execução. Foi preciso habilitar o WSL 2 para o Docker Desktop; avisos do pip e da senha na linha de comando, sem impacto; MQTT sem TLS (só na demo); mídias simuladas; conferência do SHA-256 pendente nesta execução.

## Execução de 12/12/2026 (02:45–02:54, 1 repetição, risco baixo)

**Ambiente.** O mesmo. Os outros containers da máquina foram parados antes da demo e religados depois. Banco limpo com `docker compose down -v`; prontidão confirmada com `mysqladmin ping`.

**Entrada.** `py app\simular_invasao.py`, evento `501e1e3e-bc9a-44f8-a414-e2cdfde3b559`, com a mesma sequência de 10 eventos (02:52:15 a 02:53:45).

**Saída (MySQL).**

- `v_ocorrencias_resumo`: id 1 · Portao frontal · pir_portao · **invasao** · **encerrada** · 3 / 3 / 2
- `v_mb_por_dia`: 2026-12-12 · 3 arquivos · **30,20 MB**
- `evidencias`:

| Arquivo | Bytes | SHA-256 |
|---|---|---|
| `/srv/cftv/2026/12/12/cam1/snap_0001.jpg` | 200000 | `75eeef96504051f768745291b829bc1652a65dd66f00548e8ff66eddf7993b16` |
| `/srv/cftv/2026/12/12/cam1/clip_0001.mp4` | 15000000 | `a120a1e4042fc1086a6133f808660757cea6655ebeddeaa019423c187108a274` |
| `/srv/cftv/2026/12/12/cam4/clip_0002.mp4` | 15000000 | `eceff5ac9dc27417d7088d7f0cfa62cdb771c725af24eeecfffa8c332add808e` |

**Conferência de integridade.** `Get-FileHash cftv\2026\12\12\cam1\clip_0001.mp4 -Algorithm SHA256` → `A120A1E4042FC1086A6133F808660757CEA6655EBEDDEAA019423C187108A274`, idêntico ao SHA-256 gravado no MySQL (só muda maiúscula/minúscula). A evidência não foi alterada após o registro.

**Problemas.** Nenhum erro. O log do logger não mostrava as mensagens porque a saída do Python ficava em buffer no container; corrigido neste repositório com `PYTHONUNBUFFERED=1` no `docker-compose.yml`.

## Conferência posterior (13/12/2026)

O arquivo `cftv/2026/12/04/cam1/clip_0001.mp4`, gravado na execução de 04/12, ainda tem o SHA-256 `d2358c2414e1a7187a8a86b07791ec12bfb7d388e082a6b3553639ff8ec8a73d`, o mesmo registrado no MySQL naquele dia: a evidência continuou íntegra nove dias depois.

Os arquivos da pasta `cftv/2026/12/12/` foram sobrescritos por uma nova simulação no mesmo dia (os nomes se repetem), por isso o hash deles hoje é diferente do registrado às 02:52. Numa instalação real, cada clipe teria nome único.
