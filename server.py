"""Servidor API do aplicativo Santini fligths.

Coleta preços de voos (Google Voos) e hotéis (Google Hotéis) via SerpApi,
consulta shows via Ticketmaster (opcional), armazena histórico em SQLite,
detecta quedas de preço / preço-alvo e serve uma PWA complementar em `/`.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import logging
import os
import re
import secrets
import sqlite3
from contextlib import asynccontextmanager, closing
from pathlib import Path
from typing import Optional
from urllib.parse import quote_plus
from zoneinfo import ZoneInfo

import requests
from apscheduler.schedulers.background import BackgroundScheduler
from fastapi import BackgroundTasks, Depends, FastAPI, Header, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from pydantic import BaseModel, Field, field_validator, model_validator

from aeroportos import buscar_aeroportos

APP_NAME = "Santini fligths"
APP_VERSION = "1.0.1"
BASE_DIR = Path(__file__).resolve().parent
WEB_DIR = BASE_DIR / "web"

logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("santini_fligths")

IATA_RE = re.compile(r"^[A-Z]{3}$")
COUNTRY_RE = re.compile(r"^[A-Z]{2}$")
SEMANA = ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"]
COMPANHIAS_DEMO = ["LATAM", "GOL", "Azul", "TAP", "Avianca"]


def _env_bool(name: str, default: bool = False) -> bool:
    raw = os.getenv(name)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "sim", "on"}


def get_fuso() -> ZoneInfo:
    tz_name = os.getenv("FUSO", "America/Campo_Grande")
    try:
        return ZoneInfo(tz_name)
    except Exception:
        logger.warning("Fuso horário inválido '%s', usando America/Campo_Grande", tz_name)
        return ZoneInfo("America/Campo_Grande")


def get_db_path() -> str:
    return os.getenv("DB_PATH", str(BASE_DIR / "precos.db"))


def is_demo_mode() -> bool:
    return _env_bool("DEMO_MODE", False)


def now_local() -> dt.datetime:
    return dt.datetime.now(get_fuso())


def today_local() -> dt.date:
    return now_local().date()


def db() -> sqlite3.Connection:
    path = get_db_path()
    parent = Path(path).parent
    if str(parent) not in {"", "."}:
        parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(path, timeout=30.0)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    conn.execute("PRAGMA journal_mode = WAL")
    return conn


def init_db() -> None:
    with closing(db()) as conn, conn:
        conn.execute(
            """CREATE TABLE IF NOT EXISTS rotas(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                dados TEXT NOT NULL,
                criada_em TEXT,
                ultima_coleta TEXT,
                ultimo_erro TEXT,
                coletando INTEGER NOT NULL DEFAULT 0
            )"""
        )
        # Migração segura caso o banco venha da versão anterior
        cols = {row["name"] for row in conn.execute("PRAGMA table_info(rotas)").fetchall()}
        for col, ddl in [
            ("criada_em", "TEXT"),
            ("ultima_coleta", "TEXT"),
            ("ultimo_erro", "TEXT"),
            ("coletando", "INTEGER NOT NULL DEFAULT 0"),
        ]:
            if col not in cols:
                conn.execute(f"ALTER TABLE rotas ADD COLUMN {col} {ddl}")

        conn.execute(
            """CREATE TABLE IF NOT EXISTS precos(
                rota INTEGER NOT NULL,
                tipo TEXT NOT NULL,
                data TEXT NOT NULL,
                coleta TEXT NOT NULL,
                preco REAL NOT NULL,
                detalhe TEXT NOT NULL,
                FOREIGN KEY(rota) REFERENCES rotas(id) ON DELETE CASCADE
            )"""
        )
        conn.execute(
            """CREATE INDEX IF NOT EXISTS idx_precos_rota_tipo_data
               ON precos(rota, tipo, data, preco)"""
        )
        conn.execute(
            """CREATE TABLE IF NOT EXISTS alertas(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                rota INTEGER NOT NULL,
                tipo TEXT NOT NULL,
                data TEXT NOT NULL,
                preco REAL NOT NULL,
                preco_anterior REAL,
                detalhe TEXT NOT NULL,
                criado_em TEXT NOT NULL,
                lido INTEGER NOT NULL DEFAULT 0,
                FOREIGN KEY(rota) REFERENCES rotas(id) ON DELETE CASCADE
            )"""
        )
        conn.execute(
            """CREATE INDEX IF NOT EXISTS idx_alertas_rota_lido
               ON alertas(rota, lido, id DESC)"""
        )


def _validar_data_iso(valor: str) -> str:
    s = valor.strip()
    try:
        dt.date.fromisoformat(s)
    except ValueError as exc:
        raise ValueError(f"Data inválida '{valor}'. Use AAAA-MM-DD.") from exc
    return s


class Rota(BaseModel):
    origem: str = Field(..., description="Código IATA de origem, ex.: CGR")
    destino: str = Field(..., description="Código IATA de destino, ex.: GRU")
    datas: list[str] = Field(..., min_length=1, description="Datas de ida no formato AAAA-MM-DD")
    data_volta: Optional[str] = Field(default=None, description="Data de volta opcional (AAAA-MM-DD)")
    cidade: str = Field(default="", max_length=120, description="Cidade para consulta de hospedagem")
    noites_hotel: int = Field(default=1, ge=1, le=30, description="Número de diárias para hospedagem")
    artista: str = Field(default="", max_length=120, description="Artista ou evento (Ticketmaster)")
    pais: str = Field(default="BR", description="Código ISO de 2 letras do país para shows")
    preco_alvo: Optional[float] = Field(default=None, gt=0, description="Alerta quando o voo ficar <= este valor (BRL)")
    notas: str = Field(default="", max_length=500, description="Observações livres")

    @field_validator("origem", "destino")
    @classmethod
    def validar_iata(cls, v: str) -> str:
        code = v.strip().upper()
        if not IATA_RE.match(code):
            raise ValueError("Código IATA deve conter exatamente 3 letras (ex.: CGR, GRU).")
        return code

    @field_validator("pais")
    @classmethod
    def validar_pais(cls, v: str) -> str:
        code = (v or "BR").strip().upper()
        if not COUNTRY_RE.match(code):
            raise ValueError("Código do país deve conter 2 letras (ex.: BR, US, PT).")
        return code

    @field_validator("cidade", "artista", "notas")
    @classmethod
    def limpar_texto(cls, v: str) -> str:
        return (v or "").strip()

    @field_validator("datas")
    @classmethod
    def validar_datas(cls, v: list[str]) -> list[str]:
        if not v:
            raise ValueError("Informe ao menos uma data de ida.")
        normalizadas = sorted({_validar_data_iso(d) for d in v})
        if len(normalizadas) > 15:
            raise ValueError("Máximo de 15 datas por rota para preservar a cota de buscas.")
        return normalizadas

    @field_validator("data_volta")
    @classmethod
    def validar_data_volta(cls, v: Optional[str]) -> Optional[str]:
        if v is None or not v.strip():
            return None
        return _validar_data_iso(v)

    @model_validator(mode="after")
    def validar_consistencia(self) -> "Rota":
        if self.origem == self.destino:
            raise ValueError("Origem e destino devem ser diferentes.")
        if self.data_volta is not None:
            for d in self.datas:
                if self.data_volta < d:
                    raise ValueError(
                        f"Data de volta ({self.data_volta}) não pode ser anterior à data de ida ({d})."
                    )
        return self


# Códigos de cidade: a SerpApi espera códigos de aeroportos separados por vírgula.
AEROPORTOS_DA_CIDADE = {
    "SAO": "GRU,CGH,VCP",
    "RIO": "GIG,SDU",
    "BHZ": "CNF,PLU",
    "BUE": "EZE,AEP",
    "NYC": "JFK,LGA,EWR",
    "CHI": "ORD,MDW",
    "WAS": "IAD,DCA,BWI",
    "YTO": "YYZ,YTZ",
    "PAR": "CDG,ORY,BVA",
    "LON": "LHR,LGW,STN,LTN,LCY",
    "ROM": "FCO,CIA",
    "MIL": "MXP,LIN,BGY",
    "TYO": "HND,NRT",
    "SEL": "ICN,GMP",
}


def google_voos_url(r: Rota) -> str:
    if r.data_volta:
        query = f"Flights from {r.origem} to {r.destino} on {r.datas[0]} returning {r.data_volta}"
    else:
        query = f"One-way flights from {r.origem} to {r.destino} on {r.datas[0]}"
    return f"https://www.google.com/travel/flights?q={quote_plus(query)}&curr=BRL&hl=pt-BR"


def _serp_get(**params) -> dict:
    api_key = os.getenv("SERPAPI_KEY", "").strip()
    if not api_key:
        raise RuntimeError("SERPAPI_KEY não configurada no servidor.")
    resp = requests.get(
        "https://serpapi.com/search.json",
        timeout=90,
        params={**params, "currency": "BRL", "hl": "pt-br", "gl": "br", "api_key": api_key},
    )
    resp.raise_for_status()
    return resp.json()


def _demo_preco_voo(r: Rota, data_iso: str, agora_iso: str) -> tuple[float, str]:
    seed = hashlib.sha256(f"{r.origem}:{r.destino}:{data_iso}:{agora_iso[:13]}".encode()).digest()
    base = 420.0 + (seed[0] / 255.0) * 680.0
    if r.data_volta:
        base *= 1.65
    variacao = ((seed[1] % 25) - 12) * 14.0
    preco = round(max(189.0, base + variacao), 2)
    cia = COMPANHIAS_DEMO[seed[2] % len(COMPANHIAS_DEMO)]
    return preco, f"{cia} (demo)"


def _demo_preco_hotel(cidade: str, data_iso: str, agora_iso: str) -> tuple[float, str]:
    seed = hashlib.sha256(f"hotel:{cidade}:{data_iso}:{agora_iso[:10]}".encode()).digest()
    preco = round(210.0 + (seed[0] / 255.0) * 440.0, 2)
    opcoes = 8 + (seed[1] % 15)
    return preco, f"média de {opcoes} opções (demo)"


def _avaliar_alerta(
    conn: sqlite3.Connection,
    rid: int,
    rota: Rota,
    data_iso: str,
    novo_preco: float,
    detalhe: str,
    agora_iso: str,
) -> None:
    row_min = conn.execute(
        "SELECT MIN(preco) AS menor FROM precos WHERE rota=? AND tipo='voo' AND data=?",
        (rid, data_iso),
    ).fetchone()
    prev_min = row_min["menor"] if row_min else None

    row_last = conn.execute(
        """SELECT preco FROM precos WHERE rota=? AND tipo='voo' AND data=?
           ORDER BY coleta DESC, rowid DESC LIMIT 1""",
        (rid, data_iso),
    ).fetchone()
    prev_last = row_last["preco"] if row_last else None

    ultimo_alerta = conn.execute(
        """SELECT tipo, preco FROM alertas WHERE rota=? AND data=?
           ORDER BY id DESC LIMIT 1""",
        (rid, data_iso),
    ).fetchone()

    tipo_alerta = None
    preco_ref = prev_min if prev_min is not None else prev_last

    if rota.preco_alvo is not None and novo_preco <= rota.preco_alvo:
        if not (ultimo_alerta and ultimo_alerta["tipo"] == "alvo" and ultimo_alerta["preco"] <= novo_preco):
            tipo_alerta = "alvo"
            preco_ref = rota.preco_alvo
    elif prev_min is not None and novo_preco < prev_min * 0.98:
        tipo_alerta = "recorde"
        preco_ref = prev_min
    elif prev_last is not None and novo_preco <= prev_last * 0.90:
        tipo_alerta = "queda"
        preco_ref = prev_last

    if tipo_alerta:
        conn.execute(
            """INSERT INTO alertas(rota, tipo, data, preco, preco_anterior, detalhe, criado_em, lido)
               VALUES(?,?,?,?,?,?,?,0)""",
            (rid, tipo_alerta, data_iso, novo_preco, preco_ref, detalhe, agora_iso),
        )


def coletar_rota(rid: int, r: Rota, hotel: bool = True) -> dict:
    agora_iso = now_local().isoformat(timespec="minutes")
    hoje_iso = today_local().isoformat()
    datas = [d for d in r.datas if d >= hoje_iso]

    with closing(db()) as conn, conn:
        exists = conn.execute("SELECT 1 FROM rotas WHERE id=?", (rid,)).fetchone()
        if not exists:
            return {"coletados": 0, "erros": ["Rota removida antes da coleta."]}
        conn.execute("UPDATE rotas SET coletando=1 WHERE id=?", (rid,))

    novas_linhas: list[tuple] = []
    erros: list[str] = []
    demo = is_demo_mode()

    for d in datas:
        try:
            if demo:
                preco, cia = _demo_preco_voo(r, d, agora_iso)
                novas_linhas.append((rid, "voo", d, agora_iso, preco, cia))
            else:
                params = {
                    "engine": "google_flights",
                    "departure_id": AEROPORTOS_DA_CIDADE.get(r.origem, r.origem),
                    "arrival_id": AEROPORTOS_DA_CIDADE.get(r.destino, r.destino),
                    "outbound_date": d,
                    "type": 1 if r.data_volta else 2,
                }
                if r.data_volta:
                    params["return_date"] = r.data_volta
                j = _serp_get(**params)
                ofertas = [
                    o
                    for o in j.get("best_flights", []) + j.get("other_flights", [])
                    if isinstance(o.get("price"), (int, float))
                ]
                if ofertas:
                    melhor = min(ofertas, key=lambda o: o["price"])
                    voos = melhor.get("flights") or []
                    cia = voos[0].get("airline", "Companhia não informada") if voos else "Companhia não informada"
                    novas_linhas.append((rid, "voo", d, agora_iso, float(melhor["price"]), cia))
                else:
                    erros.append(f"Sem ofertas de voo para {d}.")
        except Exception as exc:
            logger.exception("Falha ao coletar voo rota=%s data=%s", rid, d)
            erros.append(f"Voo {d}: {type(exc).__name__}")

    if hotel and r.cidade and datas:
        try:
            checkin = datas[0]
            if r.data_volta and r.data_volta > checkin:
                checkout = r.data_volta
            else:
                checkout = (dt.date.fromisoformat(checkin) + dt.timedelta(days=r.noites_hotel)).isoformat()

            if demo:
                preco_h, det_h = _demo_preco_hotel(r.cidade, checkin, agora_iso)
                novas_linhas.append((rid, "hotel", checkin, agora_iso, preco_h, det_h))
            else:
                j = _serp_get(
                    engine="google_hotels",
                    q=f"hotéis em {r.cidade}",
                    check_in_date=checkin,
                    check_out_date=checkout,
                )
                valores = [
                    p["rate_per_night"]["extracted_lowest"]
                    for p in j.get("properties", [])
                    if isinstance(p.get("rate_per_night", {}).get("extracted_lowest"), (int, float))
                ]
                if valores:
                    media = round(sum(valores) / len(valores), 2)
                    novas_linhas.append((rid, "hotel", checkin, agora_iso, media, f"média de {len(valores)} opções"))
        except Exception as exc:
            logger.exception("Falha ao coletar hotel rota=%s", rid)
            erros.append(f"Hotel: {type(exc).__name__}")

    with closing(db()) as conn, conn:
        for row in novas_linhas:
            if row[1] == "voo":
                _avaliar_alerta(conn, rid, r, row[2], row[4], row[5], agora_iso)
        if novas_linhas:
            conn.executemany(
                "INSERT INTO precos(rota, tipo, data, coleta, preco, detalhe) VALUES(?,?,?,?,?,?)",
                novas_linhas,
            )
        erro_texto = "; ".join(erros[:3]) if erros else None
        conn.execute(
            "UPDATE rotas SET coletando=0, ultima_coleta=?, ultimo_erro=? WHERE id=?",
            (agora_iso, erro_texto, rid),
        )

    return {"coletados": len(novas_linhas), "erros": erros, "coleta": agora_iso}


def coletar_todas(hotel: bool = True) -> None:
    with closing(db()) as conn:
        rows = conn.execute("SELECT id, dados FROM rotas ORDER BY id").fetchall()
    for row in rows:
        try:
            coletar_rota(row["id"], Rota(**json.loads(row["dados"])), hotel=hotel)
        except Exception:
            logger.exception("Erro inesperado ao coletar rota id=%s", row["id"])


def auth(x_token: str = Header(default="")) -> None:
    expected = os.getenv("APP_TOKEN", "")
    if not expected:
        raise HTTPException(status_code=503, detail="APP_TOKEN não configurado no servidor.")
    if not x_token or not secrets.compare_digest(x_token, expected):
        raise HTTPException(status_code=401, detail="Token inválido ou ausente.")


def _enriquecer_rota(conn: sqlite3.Connection, row: sqlite3.Row) -> dict:
    dados = json.loads(row["dados"])
    rid = row["id"]
    menor = conn.execute(
        """SELECT data, preco, detalhe FROM precos
           WHERE rota=? AND tipo='voo'
           ORDER BY preco ASC, coleta DESC LIMIT 1""",
        (rid,),
    ).fetchone()
    nao_lidos = conn.execute(
        "SELECT COUNT(*) AS total FROM alertas WHERE rota=? AND lido=0",
        (rid,),
    ).fetchone()["total"]
    return {
        "id": rid,
        **dados,
        "criada_em": row["criada_em"],
        "ultima_coleta": row["ultima_coleta"],
        "ultimo_erro": row["ultimo_erro"],
        "coletando": bool(row["coletando"]),
        "menor_preco": menor["preco"] if menor else None,
        "menor_data": menor["data"] if menor else None,
        "menor_companhia": menor["detalhe"] if menor else None,
        "alertas_nao_lidos": nao_lidos,
    }


def _carregar_rota_ou_404(conn: sqlite3.Connection, rid: int) -> tuple[sqlite3.Row, Rota]:
    row = conn.execute("SELECT * FROM rotas WHERE id=?", (rid,)).fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="Rota não encontrada.")
    return row, Rota(**json.loads(row["dados"]))


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    scheduler: Optional[BackgroundScheduler] = None
    if _env_bool("ENABLE_SCHEDULER", True):
        scheduler = BackgroundScheduler(timezone=get_fuso())
        scheduler.add_job(coletar_todas, "cron", hour=8, args=[True], id="coleta_manha", replace_existing=True)
        scheduler.add_job(coletar_todas, "cron", hour=20, args=[False], id="coleta_noite", replace_existing=True)
        scheduler.start()
        logger.info("Agendador iniciado (%s) às 08:00 e 20:00", get_fuso())
    if not os.getenv("APP_TOKEN"):
        logger.warning("APP_TOKEN não está definido! Defina APP_TOKEN para autenticar o app.")
    if not os.getenv("SERPAPI_KEY") and not is_demo_mode():
        logger.warning("SERPAPI_KEY não está definida! Ative DEMO_MODE=true para testes sem cota.")
    try:
        yield
    finally:
        if scheduler is not None:
            scheduler.shutdown(wait=False)


app = FastAPI(title=APP_NAME, version=APP_VERSION, lifespan=lifespan)

cors_origins = [o.strip() for o in os.getenv("CORS_ORIGINS", "*").split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health():
    return {
        "status": "ok",
        "app": APP_NAME,
        "versao": APP_VERSION,
        "fuso": str(get_fuso()),
        "demo": is_demo_mode(),
        "serpapi_configurada": bool(os.getenv("SERPAPI_KEY", "").strip()),
        "ticketmaster_configurada": bool(os.getenv("TICKETMASTER_KEY", "").strip()),
    }


@app.get("/aeroportos")
def listar_aeroportos(q: str = Query(default="", max_length=80), limite: int = Query(default=25, ge=1, le=60)):
    return buscar_aeroportos(q, limite=limite)


@app.post("/rotas", dependencies=[Depends(auth)])
def criar_rota(r: Rota, background_tasks: BackgroundTasks):
    agora_iso = now_local().isoformat(timespec="minutes")
    with closing(db()) as conn, conn:
        rid = conn.execute(
            "INSERT INTO rotas(dados, criada_em, coletando) VALUES(?,?,1)",
            (r.model_dump_json(), agora_iso),
        ).lastrowid
    background_tasks.add_task(coletar_rota, rid, r, True)
    return {"id": rid, "status": "agendada"}


@app.get("/rotas", dependencies=[Depends(auth)])
def listar_rotas():
    with closing(db()) as conn:
        rows = conn.execute("SELECT * FROM rotas ORDER BY id DESC").fetchall()
        return [_enriquecer_rota(conn, row) for row in rows]


@app.get("/rotas/{rid}", dependencies=[Depends(auth)])
def obter_rota(rid: int):
    with closing(db()) as conn:
        row, _ = _carregar_rota_ou_404(conn, rid)
        return _enriquecer_rota(conn, row)


@app.put("/rotas/{rid}", dependencies=[Depends(auth)])
def atualizar_rota(
    rid: int,
    r: Rota,
    background_tasks: BackgroundTasks,
    recoletar: bool = Query(default=True),
):
    with closing(db()) as conn, conn:
        _carregar_rota_ou_404(conn, rid)
        conn.execute(
            "UPDATE rotas SET dados=?, coletando=? WHERE id=?",
            (r.model_dump_json(), 1 if recoletar else 0, rid),
        )
    if recoletar:
        background_tasks.add_task(coletar_rota, rid, r, True)
    return {"id": rid, "status": "atualizada"}


@app.post("/rotas/{rid}/coletar", dependencies=[Depends(auth)])
def disparar_coleta(
    rid: int,
    background_tasks: BackgroundTasks,
    sincrono: bool = Query(default=False),
    hotel: bool = Query(default=True),
):
    with closing(db()) as conn, conn:
        _, rota = _carregar_rota_ou_404(conn, rid)
        if not sincrono:
            conn.execute("UPDATE rotas SET coletando=1 WHERE id=?", (rid,))
    if sincrono:
        resultado = coletar_rota(rid, rota, hotel=hotel)
        return {"id": rid, "status": "concluida", **resultado}
    background_tasks.add_task(coletar_rota, rid, rota, hotel)
    return {"id": rid, "status": "agendada"}


@app.delete("/rotas/{rid}", dependencies=[Depends(auth)])
def apagar_rota(rid: int):
    with closing(db()) as conn, conn:
        cur = conn.execute("DELETE FROM rotas WHERE id=?", (rid,))
        if cur.rowcount == 0:
            raise HTTPException(status_code=404, detail="Rota não encontrada.")
        # Garantia extra caso o banco já tivesse dados sem FK ativa
        conn.execute("DELETE FROM precos WHERE rota=?", (rid,))
        conn.execute("DELETE FROM alertas WHERE rota=?", (rid,))
    return {"ok": True}


@app.get("/relatorio/{rid}", dependencies=[Depends(auth)])
def relatorio(rid: int):
    with closing(db()) as conn:
        row, rota = _carregar_rota_ou_404(conn, rid)

        datas_rows = conn.execute(
            """SELECT data, preco, detalhe, coleta
               FROM (
                   SELECT data, preco, detalhe, coleta,
                          ROW_NUMBER() OVER (PARTITION BY data ORDER BY preco ASC, coleta DESC) AS rn
                   FROM precos
                   WHERE rota=? AND tipo='voo'
               )
               WHERE rn = 1
               ORDER BY preco ASC, data ASC""",
            (rid,),
        ).fetchall()

        compra_rows = conn.execute(
            """SELECT CAST(strftime('%w', coleta) AS INTEGER) AS wd,
                      AVG(preco) AS media,
                      COUNT(*) AS total
               FROM precos
               WHERE rota=? AND tipo='voo' AND strftime('%w', coleta) IS NOT NULL
               GROUP BY wd
               ORDER BY media ASC""",
            (rid,),
        ).fetchall()

        hotel_rows = conn.execute(
            """SELECT data, preco, detalhe, coleta
               FROM precos
               WHERE rota=? AND tipo='hotel'
               ORDER BY coleta DESC, rowid DESC
               LIMIT 5""",
            (rid,),
        ).fetchall()

        historico_rows = conn.execute(
            """SELECT data, coleta, preco, detalhe
               FROM precos
               WHERE rota=? AND tipo='voo'
               ORDER BY coleta ASC, data ASC
               LIMIT 360""",
            (rid,),
        ).fetchall()

        stats_row = conn.execute(
            """SELECT MIN(preco) AS menor, MAX(preco) AS maior,
                      AVG(preco) AS media, COUNT(*) AS total
               FROM precos
               WHERE rota=? AND tipo='voo'""",
            (rid,),
        ).fetchone()

        alertas_rows = conn.execute(
            """SELECT id, rota, tipo, data, preco, preco_anterior, detalhe, criado_em, lido
               FROM alertas
               WHERE rota=?
               ORDER BY id DESC
               LIMIT 20""",
            (rid,),
        ).fetchall()

    variacao_pct = None
    if len(historico_rows) >= 2:
        primeiro = historico_rows[0]["preco"]
        ultimo = historico_rows[-1]["preco"]
        if primeiro > 0:
            variacao_pct = round(((ultimo - primeiro) / primeiro) * 100.0, 1)

    return {
        "datas": [
            {"nome": r["data"], "preco": round(r["preco"], 2), "detalhe": r["detalhe"], "coleta": r["coleta"]}
            for r in datas_rows
        ],
        "compra": [
            {"nome": SEMANA[int(r["wd"])], "preco": round(r["media"], 2), "detalhe": f"{r['total']} coletas"}
            for r in compra_rows
        ],
        "hotel": [
            {"nome": r["data"], "preco": round(r["preco"], 2), "detalhe": r["detalhe"], "coleta": r["coleta"]}
            for r in hotel_rows
        ],
        "historico": [
            {"data": r["data"], "coleta": r["coleta"], "preco": round(r["preco"], 2), "detalhe": r["detalhe"]}
            for r in historico_rows
        ],
        "alertas": [dict(r) for r in alertas_rows],
        "estatisticas": {
            "menor_preco": round(stats_row["menor"], 2) if stats_row and stats_row["menor"] is not None else None,
            "maior_preco": round(stats_row["maior"], 2) if stats_row and stats_row["maior"] is not None else None,
            "preco_medio": round(stats_row["media"], 2) if stats_row and stats_row["media"] is not None else None,
            "total_coletas": stats_row["total"] if stats_row else 0,
            "variacao_percentual": variacao_pct,
            "ultima_coleta": row["ultima_coleta"],
            "ultimo_erro": row["ultimo_erro"],
            "coletando": bool(row["coletando"]),
        },
        "google_voos_url": google_voos_url(rota),
    }


@app.get("/alertas", dependencies=[Depends(auth)])
def listar_alertas(apenas_nao_lidos: bool = Query(default=False)):
    sql = """SELECT a.id, a.rota, a.tipo, a.data, a.preco, a.preco_anterior,
                    a.detalhe, a.criado_em, a.lido, r.dados
             FROM alertas a
             JOIN rotas r ON r.id = a.rota"""
    if apenas_nao_lidos:
        sql += " WHERE a.lido = 0"
    sql += " ORDER BY a.id DESC LIMIT 100"

    with closing(db()) as conn:
        rows = conn.execute(sql).fetchall()

    saida = []
    for row in rows:
        dados = json.loads(row["dados"])
        saida.append(
            {
                "id": row["id"],
                "rota": row["rota"],
                "origem": dados.get("origem", ""),
                "destino": dados.get("destino", ""),
                "tipo": row["tipo"],
                "data": row["data"],
                "preco": round(row["preco"], 2),
                "preco_anterior": round(row["preco_anterior"], 2) if row["preco_anterior"] is not None else None,
                "detalhe": row["detalhe"],
                "criado_em": row["criado_em"],
                "lido": bool(row["lido"]),
            }
        )
    return saida


@app.post("/alertas/{aid}/lido", dependencies=[Depends(auth)])
def marcar_alerta_lido(aid: int):
    with closing(db()) as conn, conn:
        cur = conn.execute("UPDATE alertas SET lido=1 WHERE id=?", (aid,))
        if cur.rowcount == 0:
            raise HTTPException(status_code=404, detail="Alerta não encontrado.")
    return {"ok": True}


@app.post("/alertas/marcar-lidos", dependencies=[Depends(auth)])
def marcar_todos_lidos():
    with closing(db()) as conn, conn:
        conn.execute("UPDATE alertas SET lido=1 WHERE lido=0")
    return {"ok": True}


@app.get("/shows", dependencies=[Depends(auth)])
def shows(artista: str = Query(..., min_length=1, max_length=120), pais: str = Query(default="BR")):
    pais_code = pais.strip().upper()
    if not COUNTRY_RE.match(pais_code):
        raise HTTPException(status_code=422, detail="Código de país inválido (use 2 letras, ex.: BR).")

    tm_key = os.getenv("TICKETMASTER_KEY", "").strip()
    if not tm_key:
        return JSONResponse(content=[], headers={"X-Ticketmaster-Configured": "false"})

    try:
        resp = requests.get(
            "https://app.ticketmaster.com/discovery/v2/events.json",
            timeout=30,
            params={"apikey": tm_key, "keyword": artista.strip(), "countryCode": pais_code, "size": 15},
        )
        resp.raise_for_status()
        payload = resp.json()
    except requests.RequestException as exc:
        logger.warning("Falha na consulta Ticketmaster: %s", exc)
        raise HTTPException(status_code=502, detail="Erro ao consultar a Ticketmaster.") from exc
    except ValueError as exc:
        raise HTTPException(status_code=502, detail="Resposta inválida da Ticketmaster.") from exc

    events = (payload.get("_embedded") or {}).get("events") or []
    resultado = []
    for e in events:
        dates_start = (e.get("dates") or {}).get("start") or {}
        price_ranges = e.get("priceRanges") or []
        min_price = price_ranges[0].get("min") if price_ranges and isinstance(price_ranges[0], dict) else None
        venues = ((e.get("_embedded") or {}).get("venues")) or []
        local = venues[0].get("city", {}).get("name", "") if venues and isinstance(venues[0], dict) else ""
        resultado.append(
            {
                "nome": e.get("name", "Evento"),
                "data": dates_start.get("localDate", ""),
                "url": e.get("url", ""),
                "preco": float(min_price) if isinstance(min_price, (int, float)) else None,
                "local": local,
            }
        )
    return resultado


# Arquivos estáticos da PWA complementar (Santini fligths Web)
@app.get("/", include_in_schema=False)
def web_index():
    index_file = WEB_DIR / "index.html"
    if not index_file.exists():
        return {"app": APP_NAME, "versao": APP_VERSION, "docs": "/docs"}
    return FileResponse(index_file)


@app.get("/styles.css", include_in_schema=False)
def web_styles():
    return FileResponse(WEB_DIR / "styles.css", media_type="text/css")


@app.get("/app.js", include_in_schema=False)
def web_js():
    return FileResponse(WEB_DIR / "app.js", media_type="application/javascript")


@app.get("/manifest.json", include_in_schema=False)
def web_manifest():
    return FileResponse(WEB_DIR / "manifest.json", media_type="application/manifest+json")


@app.get("/sw.js", include_in_schema=False)
def web_sw():
    return FileResponse(WEB_DIR / "sw.js", media_type="application/javascript")


@app.get("/icon-{size}.png", include_in_schema=False)
def web_icon(size: str):
    if size not in {"180", "192", "512"}:
        raise HTTPException(status_code=404)
    path = WEB_DIR / f"icon-{size}.png"
    if not path.exists():
        raise HTTPException(status_code=404)
    return FileResponse(path, media_type="image/png")
