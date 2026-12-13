"""Simula uma tentativa de invasao pelo portao e publica os eventos no MQTT.
Uso (na pasta do projeto):  pip install paho-mqtt && python app/simular_invasao.py
As midias de teste sao gravadas em ./cftv (mesma pasta montada em /srv/cftv no container)."""
import json, os, sys, time, uuid
from datetime import datetime, timedelta
import paho.mqtt.client as mqtt

HOST = os.getenv("MQTT_HOST", "localhost")
BASE = "seguranca/ocorrencia"
LOCAL = os.path.join(os.path.dirname(__file__), "..", "cftv")   # visto pelo host
CONT = "/srv/cftv"                                              # visto pelo container
cli = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2); cli.connect(HOST, 1883, 60); cli.loop_start()

ev = str(uuid.uuid4()); t0 = datetime.now()
def agora(seg): return (t0 + timedelta(seconds=seg)).isoformat(timespec="milliseconds")
def pub(t, seg, **d):
    d.update(evento_uuid=ev, timestamp=agora(seg)); cli.publish(f"{BASE}/{t}", json.dumps(d), qos=1)
    print(f"[+{seg:>3}s] {t}: {d}"); time.sleep(0.4)

def midia(nome, tamanho_mb, camera):
    dia = t0.strftime("%Y/%m/%d")
    pasta = os.path.join(LOCAL, dia, camera); os.makedirs(pasta, exist_ok=True)
    with open(os.path.join(pasta, nome), "wb") as f: f.write(os.urandom(int(tamanho_mb * 1_000_000)))
    return f"{CONT}/{dia}/{camera}/{nome}"

print("== Simulacao: pessoa entra pelo portao ==")
pub("nova", 0, zona="portao", dispositivo="pir_portao", nivel="suspeita", descricao="PIR + abertura do portao")
pub("evidencia", 1, dispositivo="cam1", tipo="snapshot", caminho=midia("snap_0001.jpg", 0.2, "cam1"))
pub("acao", 2, tipo="refletor", dispositivo="refletor1", detalhe="Refletor da frente ligado")
pub("acao", 3, tipo="tts", dispositivo="corneta1", detalhe="Aviso: imovel monitorado")
pub("acao", 20, tipo="sirene", dispositivo="sirene1", detalhe="Invasor ignorou avisos")
pub("evidencia", 25, dispositivo="cam1", tipo="video", duracao_s=60, caminho=midia("clip_0001.mp4", 15, "cam1"))
pub("evidencia", 26, dispositivo="cam4", tipo="video", duracao_s=60, caminho=midia("clip_0002.mp4", 15, "cam4"))
pub("notificacao", 21, canal="sip", destino="ramal_proprietario", status="atendida", opcao_ura="2")
pub("notificacao", 22, canal="push", destino="app_home_assistant", status="enviada")
pub("encerrada", 90)
time.sleep(1); cli.loop_stop()
print("\nConfira no MySQL:\n docker compose exec mysql mysql -ulogger -p seguranca -e 'SELECT * FROM v_ocorrencias_resumo; SELECT * FROM v_mb_por_dia;'")
