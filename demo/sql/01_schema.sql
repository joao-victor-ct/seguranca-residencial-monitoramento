-- Banco de ocorrencias - Seguranca Residencial (Integrante 2: Joao Victor)
-- MySQL 8.x | charset utf8mb4
CREATE DATABASE IF NOT EXISTS seguranca CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE seguranca;

CREATE TABLE IF NOT EXISTS zonas (
  id TINYINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  codigo VARCHAR(20) NOT NULL UNIQUE,         -- portao, frente, corredor_esq, corredor_dir, fundos
  nome VARCHAR(60) NOT NULL,
  descricao VARCHAR(200)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS dispositivos (
  id SMALLINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  codigo VARCHAR(30) NOT NULL UNIQUE,         -- cam1, pir_frente, sirene1, corneta1...
  tipo ENUM('camera','sensor','rele','sirene','corneta','servidor') NOT NULL,
  modelo VARCHAR(80),
  ip VARCHAR(15),
  vlan SMALLINT UNSIGNED,
  zona_id TINYINT UNSIGNED,
  FOREIGN KEY (zona_id) REFERENCES zonas(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS ocorrencias (
  id BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  evento_uuid CHAR(36) NOT NULL UNIQUE,       -- id gerado pelo Home Assistant (idempotencia)
  inicio DATETIME(3) NOT NULL,                -- data e horario
  fim DATETIME(3) NULL,
  zona_id TINYINT UNSIGNED NOT NULL,          -- localizacao
  dispositivo_id SMALLINT UNSIGNED NOT NULL,  -- dispositivo responsavel pela deteccao
  nivel ENUM('suspeita','confirmada','invasao') NOT NULL DEFAULT 'suspeita',
  status ENUM('aberta','encerrada') NOT NULL DEFAULT 'aberta',
  descricao VARCHAR(255),
  criado_em TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_inicio (inicio),
  INDEX idx_zona (zona_id, inicio),
  FOREIGN KEY (zona_id) REFERENCES zonas(id),
  FOREIGN KEY (dispositivo_id) REFERENCES dispositivos(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS evidencias (
  id BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  ocorrencia_id BIGINT UNSIGNED NOT NULL,
  dispositivo_id SMALLINT UNSIGNED NOT NULL,  -- camera que gerou a midia
  tipo ENUM('snapshot','video') NOT NULL,
  caminho VARCHAR(255) NOT NULL,              -- /srv/cftv/AAAA/MM/DD/camX/...
  tamanho_bytes BIGINT UNSIGNED NOT NULL,
  duracao_s SMALLINT UNSIGNED NULL,
  sha256 CHAR(64) NOT NULL,                   -- integridade da evidencia
  capturado_em DATETIME(3) NOT NULL,
  copia_externa TINYINT(1) NOT NULL DEFAULT 0,
  INDEX idx_oc (ocorrencia_id),
  INDEX idx_data (capturado_em),
  FOREIGN KEY (ocorrencia_id) REFERENCES ocorrencias(id) ON DELETE CASCADE,
  FOREIGN KEY (dispositivo_id) REFERENCES dispositivos(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS acoes (
  id BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  ocorrencia_id BIGINT UNSIGNED NOT NULL,
  data_hora DATETIME(3) NOT NULL,
  tipo ENUM('refletor','tts','sirene','gravacao','chamada_sip','push','outro') NOT NULL,
  dispositivo_id SMALLINT UNSIGNED NULL,
  detalhe VARCHAR(255),
  resultado ENUM('ok','falha') NOT NULL DEFAULT 'ok',
  INDEX idx_oc (ocorrencia_id),
  FOREIGN KEY (ocorrencia_id) REFERENCES ocorrencias(id) ON DELETE CASCADE,
  FOREIGN KEY (dispositivo_id) REFERENCES dispositivos(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS notificacoes (
  id BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  ocorrencia_id BIGINT UNSIGNED NOT NULL,
  data_hora DATETIME(3) NOT NULL,
  canal ENUM('sip','push','sms','email') NOT NULL,
  destino VARCHAR(80) NOT NULL,
  status ENUM('enviada','atendida','nao_atendida','ocupada','falha') NOT NULL,
  opcao_ura CHAR(1) NULL,                     -- digito DTMF escolhido pelo proprietario
  INDEX idx_oc (ocorrencia_id),
  FOREIGN KEY (ocorrencia_id) REFERENCES ocorrencias(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Dados fixos
INSERT IGNORE INTO zonas (codigo,nome,descricao) VALUES
 ('portao','Portao frontal','Entrada de pedestres/veiculos'),
 ('frente','Jardim frontal','Area frontal com arvore e poste'),
 ('corredor_esq','Corredor esquerdo','Faixa lateral de 1,5 m'),
 ('corredor_dir','Corredor direito','Faixa lateral de 1,5 m'),
 ('fundos','Quintal dos fundos','Arvores frutiferas (2 e 3)');

INSERT IGNORE INTO dispositivos (codigo,tipo,modelo,ip,vlan,zona_id) VALUES
 ('cam1','camera','Intelbras VIP 1230 B','192.168.30.11',30,(SELECT id FROM zonas WHERE codigo='portao')),
 ('cam2','camera','Intelbras VIP 1230 B','192.168.30.12',30,(SELECT id FROM zonas WHERE codigo='corredor_esq')),
 ('cam3','camera','Intelbras VIP 1230 B','192.168.30.13',30,(SELECT id FROM zonas WHERE codigo='corredor_dir')),
 ('cam4','camera','Intelbras VIP 1230 B','192.168.30.14',30,(SELECT id FROM zonas WHERE codigo='fundos')),
 ('pir_portao','sensor','Intelbras IVP 3000 OD',NULL,20,(SELECT id FROM zonas WHERE codigo='portao')),
 ('sirene1','sirene','Sirene 12V 120 dB',NULL,20,(SELECT id FROM zonas WHERE codigo='frente')),
 ('corneta1','corneta','Corneta IP SIP PoE','192.168.40.11',40,(SELECT id FROM zonas WHERE codigo='frente')),
 ('refletor1','rele','Shelly 1 + refletor 50W',NULL,20,(SELECT id FROM zonas WHERE codigo='frente')),
 ('servidor','servidor','Mini PC (HA + MySQL + Asterisk)','192.168.10.10',10,NULL);

-- Consultas uteis
CREATE OR REPLACE VIEW v_ocorrencias_resumo AS
SELECT o.id, o.inicio, z.nome AS zona, d.codigo AS dispositivo, o.nivel, o.status,
       (SELECT COUNT(*) FROM evidencias e WHERE e.ocorrencia_id=o.id) AS qtd_evidencias,
       (SELECT COUNT(*) FROM acoes a WHERE a.ocorrencia_id=o.id) AS qtd_acoes,
       (SELECT COUNT(*) FROM notificacoes n WHERE n.ocorrencia_id=o.id) AS qtd_notificacoes
FROM ocorrencias o JOIN zonas z ON z.id=o.zona_id JOIN dispositivos d ON d.id=o.dispositivo_id;

CREATE OR REPLACE VIEW v_mb_por_dia AS
SELECT DATE(capturado_em) AS dia, COUNT(*) AS arquivos,
       ROUND(SUM(tamanho_bytes)/1000000,2) AS mb_gravados
FROM evidencias GROUP BY DATE(capturado_em);
