"""Logger de ocorrencias: MQTT -> MySQL (+ hash SHA-256 das evidencias).
Topicos consumidos (contrato com o Home Assistant / Asterisk):
  seguranca/ocorrencia/nova         {"evento_uuid","timestamp","zona","dispositivo","nivel","descricao"}
  seguranca/ocorrencia/acao         {"evento_uuid","timestamp","tipo","dispositivo","detalhe","resultado"}
  seguranca/ocorrencia/notificacao  {"evento_uuid","timestamp","canal","destino","status","opcao_ura"}
  seguranca/ocorrencia/evidencia    {"evento_uuid","timestamp","dispositivo","tipo","caminho","duracao_s"}
  seguranca/ocorrencia/encerrada    {"evento_uuid","timestamp"}
"""
import hashlib, json, os, time
from datetime import datetime
import mysql.connector
import paho.mqtt.client as mqtt

DB = dict(host=os.getenv("DB_HOST", "mysql"), user=os.getenv("DB_USER", "logger"),
          password=os.getenv("DB_PASSWORD", ""), database=os.getenv("DB_NAME", "seguranca"))

def conectar_db():
    while True:
        try:
            c = mysql.connector.connect(**DB); c.autocommit = True; return c
        except mysql.connector.Error as e:
            print("MySQL indisponivel, tentando de novo...", e); time.sleep(3)

conn = conectar_db()

def q(sql, args=(), one=False):
    global conn
    try:
        if not conn.is_connected(): conn = conectar_db()
        cur = conn.cursor(); cur.execute(sql, args)
        r = cur.fetchone() if one else None
        cur.close(); return r
    except mysql.connector.Error:
        conn = conectar_db(); raise

def ts(s):  # ISO -> datetime
    return datetime.fromisoformat(s.replace("Z", "+00:00")).replace(tzinfo=None)

def oc_id(uuid):
    r = q("SELECT id FROM ocorrencias WHERE evento_uuid=%s", (uuid,), one=True)
    return r[0] if r else None

def sha256_arquivo(caminho):
    h = hashlib.sha256()
    with open(caminho, "rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""): h.update(bloco)
    return h.hexdigest()

def tratar(topico, m):
    t = topico.rsplit("/", 1)[-1]
    if t == "nova":
        q("""INSERT IGNORE INTO ocorrencias (evento_uuid,inicio,zona_id,dispositivo_id,nivel,descricao)
             VALUES (%s,%s,(SELECT id FROM zonas WHERE codigo=%s),
                     (SELECT id FROM dispositivos WHERE codigo=%s),%s,%s)""",
          (m["evento_uuid"], ts(m["timestamp"]), m["zona"], m["dispositivo"],
           m.get("nivel", "suspeita"), m.get("descricao")))
        return
    oid = oc_id(m["evento_uuid"])
    if oid is None: print("evento desconhecido:", m["evento_uuid"]); return
    if t == "acao":
        q("""INSERT INTO acoes (ocorrencia_id,data_hora,tipo,dispositivo_id,detalhe,resultado)
             VALUES (%s,%s,%s,(SELECT id FROM dispositivos WHERE codigo=%s),%s,%s)""",
          (oid, ts(m["timestamp"]), m["tipo"], m.get("dispositivo"), m.get("detalhe"), m.get("resultado", "ok")))
        if m["tipo"] == "sirene":
            q("UPDATE ocorrencias SET nivel='invasao' WHERE id=%s", (oid,))
    elif t == "notificacao":
        q("""INSERT INTO notificacoes (ocorrencia_id,data_hora,canal,destino,status,opcao_ura)
             VALUES (%s,%s,%s,%s,%s,%s)""",
          (oid, ts(m["timestamp"]), m["canal"], m["destino"], m["status"], m.get("opcao_ura")))
    elif t == "evidencia":
        p = m["caminho"]
        tam = os.path.getsize(p); h = sha256_arquivo(p)
        q("""INSERT INTO evidencias (ocorrencia_id,dispositivo_id,tipo,caminho,tamanho_bytes,duracao_s,sha256,capturado_em)
             VALUES (%s,(SELECT id FROM dispositivos WHERE codigo=%s),%s,%s,%s,%s,%s,%s)""",
          (oid, m["dispositivo"], m["tipo"], p, tam, m.get("duracao_s"), h, ts(m["timestamp"])))
    elif t == "encerrada":
        q("UPDATE ocorrencias SET fim=%s,status='encerrada' WHERE id=%s", (ts(m["timestamp"]), oid))
    print("registrado:", t, m.get("evento_uuid"))

def on_connect(c, u, f, rc, props=None):
    c.subscribe("seguranca/ocorrencia/#", qos=1); print("MQTT conectado, aguardando eventos")

def on_message(c, u, msg):
    try: tratar(msg.topic, json.loads(msg.payload))
    except Exception as e: print("ERRO ao tratar", msg.topic, e)

cli = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
cli.on_connect, cli.on_message = on_connect, on_message
cli.connect(os.getenv("MQTT_HOST", "mosquitto"), 1883, 60)
cli.loop_forever()
