# 4. Finalização (projeto do grupo)

Texto salvo na fase Finalizar do GPSC em 12/12/2026, cobrindo os quatro ramos do grupo. Declaração de integridade aceita.

## Interpretação Final
Os quatro ramos foram executados em ambiente real com containers Docker e, juntos, cobrem o ciclo pedido no desafio: detectar, dissuadir, comunicar e registrar.

1) IoT, Sensoriamento e Automação (Home Assistant): a máquina de estados do painel se comportou de forma determinística. Desarmado, a presença numa zona só atualizou o status, sem disparar a sirene (filtro de falsos positivos); em "Armado Ausente", abertura ou movimento levou o painel a "Acionado", ligando refletores e sirene, notificando com zona e horário e publicando o evento em MQTT; ao desarmar, os atuadores foram desligados automaticamente.

2) Monitoramento por Vídeo e Banco de Dados (Câmeras e MySQL): a invasão simulada pelo portão foi registrada de ponta a ponta no MySQL (data/hora, zona, dispositivo, 3 ações, 2 notificações e 3 evidências), com escalonamento automático de 'suspeita' para 'invasão'. O volume medido (30,20 MB por ocorrência) confere com o planejado (~900 MB/dia de eventos e 43.200 MB/dia contínuos, ~21 dias em 1 TB), e o SHA-256 recalculado no Windows confirmou a integridade das evidências. O resultado se repetiu em duas execuções (04/12 e 12/12).

3) Voz sobre IP e Comunicação Ativa (SIP, Asterisk, URA e TTS): test-voz.sh passou em 18 de 18 testes; o aviso TTS iniciou em ~0,65 s; o proprietário recebeu chamada real no celular (Linphone), escolheu opções na URA e as ações e notificações foram registradas no MySQL.

4) Infraestrutura de Rede, Containers, Segurança e Disponibilidade: 26 de 26 testes aprovados (4 fluxos necessários liberados e 9 indevidos bloqueados, confirmando o Default Deny); após queda de energia simulada, todos os serviços voltaram saudáveis em 27 s sem intervenção; a VPN WireGuard permitiu acesso remoto pelo 5G apenas aos fluxos liberados.

## Dados Utilizados Final
IoT: payloads LWT e telemetria JSON dos nós esp32_node1/esp32_node2 e eventos de alarme no Home Assistant (MQTT Explorer + broker.emqx.io). Monitoramento: execuções de 04/12 e 12/12 do cenário de câmeras (views v_ocorrencias_resumo e v_mb_por_dia, tabelas acoes, notificacoes e evidencias do MySQL 'seguranca' e Get-FileHash). Voz: execução de 11/12 (test-voz.sh 18 PASS, ocorrências #13, #15 e #18 no voz-mysql, tempos de TTS). Infraestrutura: evidencias/resultado-20261209-012456.txt, tempo de recuperação (27 s), tabela infra_status (MySQL), evidencias/monitor.log e saída do wg show; notebook analise-cenario.ipynb.

## Conclusões
Sim. O propósito do projeto foi atingido: o grupo construiu uma solução integrada de segurança residencial que detecta uma possível invasão (sensores e Home Assistant via MQTT), tenta impedir sua continuidade com refletores, sirene e mensagens de voz (Asterisk/TTS), comunica o proprietário por chamada SIP com URA e notificação push, e, quando a dissuasão falha, continua registrando e armazenando as evidências no MySQL com hash SHA-256. A infraestrutura com VLANs, firewall Default Deny, VPN e containers com recuperação automática mantém o sistema seguro e funcionando mesmo após queda de energia. O requisito mínimo foi superado: o projeto demonstrou, em execuções práticas, mais de três tecnologias da disciplina funcionando de forma integrada (IoT, MQTT, Home Assistant, SIP, Asterisk, URA, TTS, MySQL, Containers e VPN).

## Limitações do Estudo
(1) Os ramos foram testados separadamente; a integração ponta a ponta entre eles (Home Assistant disparando Asterisk e o logger de ocorrências no mesmo broker) foi definida pelo contrato MQTT, mas não executada num único ambiente. (2) Hardware simulado em parte: sensores ESP32 por payloads MQTT, mídias de vídeo simuladas (sem câmeras físicas/RTSP), sem cornetas IP reais. (3) Poucas repetições por cenário, sem testes de carga. (4) Não testados: failover Dual-WAN e nobreak físico (uma única placa de rede e nenhum nobreak), TLS/SRTP e QoS na voz, TLS no MQTT da demo de monitoramento, áudio bidirecional e cópia externa criptografada das evidências. (5) O IoT usou broker público (broker.emqx.io) nos testes, o que não seria adequado em produção. (6) A execução do ramo de voz foi registrada no GPSC no cenário de monitoramento por engano, por isso o cenário de voz aparece como não executado/analisado.

## Trabalhos Futuros / Recomendações
Integrar os quatro ramos num único ambiente e broker MQTT privado com TLS, executando a simulação completa (sensor → Home Assistant → Asterisk/TTS → logger/MySQL); usar sensores ESP32, câmeras IP (RTSP) e cornetas IP reais; adicionar detecção de pessoa vs. animal por vídeo (ex.: Frigate) para reduzir falsos alarmes de gatos, folhas e frutos; testar nobreak e failover Dual-WAN; habilitar TLS/SRTP na voz; automatizar a cópia externa criptografada das evidências; repetir os cenários mais vezes para obter médias e desvios.

## Verificação de Objetivos
- **Ramo IoT (Home Assistant) – Atingido.** Análise do cenário de detecção de perímetro: painel Desarmado não disparou sirene (sem falso positivo); em Armado Ausente, OPEN/ON levou a Acionado com refletores, sirene, notificação com zona/horário e evento MQTT; Desarmar desligou os atuadores. Ressalva: sensores ESP32 simulados por payloads MQTT.
- **Ramo de Monitoramento (Câmeras e MySQL) – Atingido.** Execuções de 04/12 e 12/12: ocorrência registrada no MySQL com data/hora, zona, dispositivo, nível invasao, 3 ações, 2 notificações e 3 evidências com SHA-256; 30,20 MB/ocorrência como previsto; Get-FileHash igual ao sha256 do banco. Ressalva: mídias simuladas, sem câmeras físicas.
- **Ramo de Voz (SIP, Asterisk, URA e TTS) – Atingido.** Execução de 11/12 (registrada por engano no cenário de monitoramento): test-voz.sh 18 PASS/0 FAIL; TTS iniciado em ~0,65 s; chamada real ao celular atendida com opção na URA e ações/notificação SIP gravadas no MySQL (ocorrência #18). Ressalva: sem cornetas IP reais, TLS/SRTP e QoS.
- **Ramo de Infraestrutura – Atingido.** Execução de 09/12: 26/26 testes aprovados (4 fluxos liberados, 9 bloqueados – Default Deny); recuperação automática em 27 s após queda de energia simulada; VPN WireGuard com acesso pelo 5G só aos fluxos liberados. Ressalva: Dual-WAN e nobreak físico não testados.
