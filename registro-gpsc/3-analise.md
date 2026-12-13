# 3. Análise

**Origem dos dados.** Banco MySQL 8.4 `seguranca` (container Docker `demo-mysql-1`) alimentado pelo `logger.py` a partir dos eventos MQTT da simulação (`simular_invasao.py`); mídias simuladas em `C:\projetos\demo\cftv` (= `/srv/cftv` no container).

## Interpretação

A simulação comprovou o objetivo do ramo: uma tentativa de invasão pelo portão foi registrada de ponta a ponta no MySQL, sem intervenção manual, integrando três tecnologias da disciplina (Containers/Docker + MQTT/Mosquitto + MySQL).

1. **Completude do registro.** 1 de 1 ocorrência (100%) ficou com todos os campos exigidos — data e horário, localização (Portao frontal), dispositivo responsável (pir_portao), 3 ações executadas (refletor, TTS, sirene), 2 notificações (chamada SIP atendida com opção 2 na URA e push) e 3 evidências (1 snapshot e 2 clipes). Nenhum evento MQTT publicado foi perdido: 10 mensagens publicadas e 10 processadas (9 linhas inseridas: 1 ocorrência + 3 evidências + 3 ações + 2 notificações; e 1 atualização de encerramento).
2. **Escalonamento.** O nível subiu automaticamente de "suspeita" para "invasao" quando a sirene foi acionada (o invasor ignorou refletor e aviso de voz), e o status terminou como "encerrada" com horário de fim. Quando a dissuasão falhou, o sistema continuou registrando evidências e notificando o proprietário, como pede a questão principal do desafio.
3. **Armazenamento.** A view `v_mb_por_dia` registrou 30,20 MB em 3 arquivos (0,2 MB + 15 MB + 15 MB), o previsto para 1 snapshot e 2 clipes de 60 s a 2 Mbps (2/8 × 60 = 15 MB). Extrapolando para 15 eventos/câmera/dia em 4 câmeras, chega-se aos ~900 MB/dia planejados para evidências de eventos, além dos 43.200 MB/dia da gravação contínua (~21 dias de retenção em 1 TB). O banco em si ocupa poucos KB por ocorrência. Como as mídias da demo são simuladas com esse tamanho, o resultado confirma que o sistema mede e soma corretamente; o volume real das câmeras dependerá da cena e da compressão.
4. **Integridade.** Cada evidência recebeu tamanho e hash SHA-256 no momento do registro (cadeia de custódia). A conferência foi feita na reexecução de 12/12/2026: o Get-FileHash do `clip_0001.mp4` no Windows (`A120A1E4…A274`) é idêntico ao SHA-256 gravado no MySQL (`a120a1e4…a274`), confirmando que a evidência não foi alterada após o registro. A reexecução reproduziu os mesmos totais de 04/12, mostrando que a demo é reproduzível.

## Dados utilizados

Execução de 04/12/2026 (evento `aa021039-479b-4e45-968d-c1d49bf3457a`) e reexecução de 12/12/2026 (evento `501e1e3e-bc9a-44f8-a414-e2cdfde3b559`): views `v_ocorrencias_resumo` e `v_mb_por_dia`, tabelas `acoes`, `notificacoes` e `evidencias`; saída do `simular_invasao.py` com os 10 eventos MQTT; `Get-FileHash` do `clip_0001.mp4`.
