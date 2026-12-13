# Demo: MQTT + MySQL + Docker (parte do Joao Victor)
1. `cp .env.example .env` e troque as senhas
2. `docker compose up -d`
3. `pip install paho-mqtt && python app/simular_invasao.py`
4. `docker compose exec mysql mysql -ulogger -p seguranca -e "SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia;"`
Observacao: demo sem TLS no MQTT. No projeto final: TLS 8883 + usuario/senha.
