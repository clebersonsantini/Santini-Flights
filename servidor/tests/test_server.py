import datetime as dt
import json
import os
import sqlite3
import sys
from pathlib import Path
from unittest.mock import MagicMock, patch

import pytest
import requests
from fastapi.testclient import TestClient

SERVER_DIR = Path(__file__).resolve().parent.parent
if str(SERVER_DIR) not in sys.path:
    sys.path.insert(0, str(SERVER_DIR))

import server  # noqa: E402

TOKEN = "segredo-teste-123"
HEADERS = {"x-token": TOKEN}


@pytest.fixture()
def client(tmp_path, monkeypatch):
    db_file = tmp_path / "test_precos.db"
    monkeypatch.setenv("DB_PATH", str(db_file))
    monkeypatch.setenv("APP_TOKEN", TOKEN)
    monkeypatch.setenv("SERPAPI_KEY", "serp-test-key")
    monkeypatch.setenv("TICKETMASTER_KEY", "tm-test-key")
    monkeypatch.setenv("DEMO_MODE", "false")
    monkeypatch.setenv("ENABLE_SCHEDULER", "false")
    monkeypatch.setenv("FUSO", "America/Campo_Grande")
    server.init_db()
    with TestClient(server.app) as test_client:
        yield test_client


def _future_date(days: int) -> str:
    return (server.today_local() + dt.timedelta(days=days)).isoformat()


def _mock_serp_flights(price: float, airline: str = "LATAM"):
    return {
        "best_flights": [
            {"price": price, "flights": [{"airline": airline}]},
            {"price": price + 200, "flights": [{"airline": "Outra"}]},
        ],
        "other_flights": [
            {"price": price + 50, "flights": [{"airline": "GOL"}]},
        ],
    }


def _mock_serp_hotels(prices: list[float]):
    return {
        "properties": [
            {"rate_per_night": {"extracted_lowest": p}} for p in prices
        ]
    }


def test_health_is_public(client):
    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["app"] == "Santini fligths"
    assert body["serpapi_configurada"] is True
    assert body["ticketmaster_configurada"] is True


def test_auth_required_and_rejects_bad_token(client):
    assert client.get("/rotas").status_code == 401
    assert client.get("/rotas", headers={"x-token": "errado"}).status_code == 401
    assert client.get("/rotas", headers=HEADERS).status_code == 200


def test_auth_returns_503_if_token_missing(client, monkeypatch):
    monkeypatch.delenv("APP_TOKEN", raising=False)
    resp = client.get("/rotas", headers=HEADERS)
    assert resp.status_code == 503


def test_route_validation_errors(client):
    d1 = _future_date(10)
    d2 = _future_date(5)

    # Origem e destino iguais
    r = client.post("/rotas", headers=HEADERS, json={"origem": "CGR", "destino": "cgr", "datas": [d1]})
    assert r.status_code == 422

    # IATA inválido
    r = client.post("/rotas", headers=HEADERS, json={"origem": "CG", "destino": "GRU", "datas": [d1]})
    assert r.status_code == 422

    # Data inválida
    r = client.post("/rotas", headers=HEADERS, json={"origem": "CGR", "destino": "GRU", "datas": ["2026-13-40"]})
    assert r.status_code == 422

    # Volta anterior à ida
    r = client.post(
        "/rotas",
        headers=HEADERS,
        json={"origem": "CGR", "destino": "GRU", "datas": [d1], "data_volta": d2},
    )
    assert r.status_code == 422

    # Preço-alvo negativo
    r = client.post(
        "/rotas",
        headers=HEADERS,
        json={"origem": "CGR", "destino": "GRU", "datas": [d1], "preco_alvo": -50},
    )
    assert r.status_code == 422


def test_crud_and_cascade_delete(client):
    d1 = _future_date(20)
    d2 = _future_date(10)

    with patch.object(server, "_serp_get") as mock_serp:
        mock_serp.side_effect = [
            _mock_serp_flights(510.0, "Azul"),
            _mock_serp_flights(430.0, "GOL"),
            _mock_serp_hotels([300.0, 500.0]),
        ]
        create = client.post(
            "/rotas",
            headers=HEADERS,
            json={
                "origem": " cgr ",
                "destino": " gru ",
                "datas": [d1, d2, d1],  # duplicada e fora de ordem
                "cidade": "São Paulo",
                "artista": "Coldplay",
                "pais": "br",
            },
        )
    assert create.status_code == 200
    rid = create.json()["id"]

    rotas = client.get("/rotas", headers=HEADERS).json()
    assert len(rotas) == 1
    assert rotas[0]["origem"] == "CGR"
    assert rotas[0]["destino"] == "GRU"
    assert rotas[0]["datas"] == [d2, d1]  # deduplicada e ordenada
    assert rotas[0]["menor_preco"] == 430.0
    assert rotas[0]["menor_companhia"] == "GOL"

    # Atualizar rota
    upd = client.put(
        f"/rotas/{rid}?recoletar=false",
        headers=HEADERS,
        json={"origem": "CGR", "destino": "GIG", "datas": [d2], "cidade": "Rio de Janeiro"},
    )
    assert upd.status_code == 200
    assert client.get(f"/rotas/{rid}", headers=HEADERS).json()["destino"] == "GIG"

    # Apagar e verificar cascata
    assert client.delete(f"/rotas/{rid}", headers=HEADERS).status_code == 200
    assert client.delete(f"/rotas/{rid}", headers=HEADERS).status_code == 404
    assert client.get("/rotas", headers=HEADERS).json() == []
    assert client.get("/alertas", headers=HEADERS).json() == []


def test_round_trip_collection_and_report_accuracy(client):
    d1 = _future_date(30)
    volta = _future_date(35)
    with patch.object(server, "_serp_get") as mock_serp:
        mock_serp.return_value = _mock_serp_flights(980.0, "LATAM")
        create = client.post(
            "/rotas",
            headers=HEADERS,
            json={"origem": "CGR", "destino": "GRU", "datas": [d1], "data_volta": volta},
        )
    rid = create.json()["id"]

    # Verifica que type=1 e return_date foram passados para a SerpApi
    flight_call = mock_serp.call_args_list[0].kwargs
    assert flight_call["type"] == 1
    assert flight_call["return_date"] == volta

    # Insere coleta anterior mais cara com outra companhia para garantir que ROW_NUMBER escolhe a companhia certa
    with sqlite3.connect(server.get_db_path()) as conn:
        conn.execute(
            "INSERT INTO precos VALUES(?,?,?,?,?,?)",
            (rid, "voo", d1, "2026-12-01T08:00", 1250.0, "CarissimaAir"),
        )
        conn.execute(
            "INSERT INTO precos VALUES(?,?,?,?,?,?)",
            (rid, "voo", d1, "2026-12-02T08:00", 790.0, "BarataAir"),
        )

    rel = client.get(f"/relatorio/{rid}", headers=HEADERS).json()
    assert rel["datas"][0]["preco"] == 790.0
    assert rel["datas"][0]["detalhe"] == "BarataAir"
    assert rel["estatisticas"]["menor_preco"] == 790.0
    assert rel["estatisticas"]["maior_preco"] == 1250.0
    assert rel["estatisticas"]["total_coletas"] == 3
    assert "returning" in rel["google_voos_url"]
    assert len(rel["compra"]) >= 1
    assert len(rel["historico"]) == 3


def test_price_drop_and_target_alerts(client):
    d1 = _future_date(25)
    with patch.object(server, "_serp_get", return_value=_mock_serp_flights(600.0, "GOL")):
        rid = client.post(
            "/rotas",
            headers=HEADERS,
            json={"origem": "CGR", "destino": "GRU", "datas": [d1], "preco_alvo": 450.0},
        ).json()["id"]

    # Ainda acima do alvo, sem alerta
    assert client.get("/alertas", headers=HEADERS).json() == []

    # Caiu para 520 (recorde / >10% de queda)
    with patch.object(server, "_serp_get", return_value=_mock_serp_flights(520.0, "Azul")):
        res = client.post(f"/rotas/{rid}/coletar?sincrono=true&hotel=false", headers=HEADERS)
        assert res.status_code == 200

    alertas = client.get("/alertas", headers=HEADERS).json()
    assert len(alertas) == 1
    assert alertas[0]["tipo"] == "recorde"
    assert alertas[0]["preco"] == 520.0

    # Atingiu preço-alvo (440 <= 450)
    with patch.object(server, "_serp_get", return_value=_mock_serp_flights(440.0, "LATAM")):
        client.post(f"/rotas/{rid}/coletar?sincrono=true&hotel=false", headers=HEADERS)

    alertas = client.get("/alertas?apenas_nao_lidos=true", headers=HEADERS).json()
    assert len(alertas) == 2
    assert alertas[0]["tipo"] == "alvo"
    assert alertas[0]["preco"] == 440.0

    # Marcar um como lido e depois todos
    aid = alertas[0]["id"]
    assert client.post(f"/alertas/{aid}/lido", headers=HEADERS).status_code == 200
    assert len(client.get("/alertas?apenas_nao_lidos=true", headers=HEADERS).json()) == 1
    assert client.post("/alertas/marcar-lidos", headers=HEADERS).status_code == 200
    assert client.get("/alertas?apenas_nao_lidos=true", headers=HEADERS).json() == []


def test_shows_endpoint_success_unconfigured_and_errors(client, monkeypatch):
    fake_resp = MagicMock()
    fake_resp.raise_for_status.return_value = None
    fake_resp.json.return_value = {
        "_embedded": {
            "events": [
                {
                    "name": "Show Legal",
                    "dates": {"start": {"localDate": "2027-05-10"}},
                    "url": "https://ticketmaster.example/show",
                    "priceRanges": [{"min": 250.0}],
                    "_embedded": {"venues": [{"city": {"name": "São Paulo"}}]},
                },
                {"name": "Evento Sem Data"},
            ]
        }
    }
    with patch.object(server.requests, "get", return_value=fake_resp):
        r = client.get("/shows?artista=Coldplay&pais=br", headers=HEADERS)
    assert r.status_code == 200
    data = r.json()
    assert len(data) == 2
    assert data[0]["preco"] == 250.0
    assert data[0]["local"] == "São Paulo"
    assert data[1]["data"] == ""

    # Erro de upstream retorna 502
    with patch.object(server.requests, "get", side_effect=requests.Timeout("timeout")):
        r = client.get("/shows?artista=Coldplay", headers=HEADERS)
    assert r.status_code == 502

    # Sem chave Ticketmaster retorna lista vazia + header informativo
    monkeypatch.delenv("TICKETMASTER_KEY", raising=False)
    r = client.get("/shows?artista=Coldplay", headers=HEADERS)
    assert r.status_code == 200
    assert r.json() == []
    assert r.headers.get("X-Ticketmaster-Configured") == "false"

    # País inválido retorna 422
    assert client.get("/shows?artista=Coldplay&pais=BRA", headers=HEADERS).status_code == 422


def test_migration_from_legacy_db(tmp_path, monkeypatch):
    legacy_db = tmp_path / "legacy.db"
    with sqlite3.connect(legacy_db) as conn:
        conn.execute("CREATE TABLE rotas(id INTEGER PRIMARY KEY, dados TEXT)")
        conn.execute(
            "CREATE TABLE precos(rota INT, tipo TEXT, data TEXT, coleta TEXT, preco REAL, detalhe TEXT)"
        )
        d = (dt.date.today() + dt.timedelta(days=15)).isoformat()
        conn.execute(
            "INSERT INTO rotas VALUES(1, ?)",
            (json.dumps({"origem": "CGR", "destino": "GRU", "datas": [d]}),),
        )
        conn.execute("INSERT INTO precos VALUES(1, 'voo', ?, '2026-12-01T08:00', 499.0, 'LATAM')", (d,))

    monkeypatch.setenv("DB_PATH", str(legacy_db))
    monkeypatch.setenv("APP_TOKEN", TOKEN)
    monkeypatch.setenv("ENABLE_SCHEDULER", "false")
    server.init_db()

    with TestClient(server.app) as c:
        rotas = c.get("/rotas", headers=HEADERS).json()
        assert len(rotas) == 1
        assert rotas[0]["menor_preco"] == 499.0


def test_demo_mode_collects_without_serpapi_key(client, monkeypatch):
    monkeypatch.delenv("SERPAPI_KEY", raising=False)
    monkeypatch.setenv("DEMO_MODE", "true")
    d1 = _future_date(12)
    create = client.post(
        "/rotas",
        headers=HEADERS,
        json={"origem": "CGR", "destino": "BSB", "datas": [d1], "cidade": "Brasília"},
    )
    assert create.status_code == 200
    rid = create.json()["id"]
    rel = client.get(f"/relatorio/{rid}", headers=HEADERS).json()
    assert len(rel["datas"]) == 1
    assert len(rel["hotel"]) == 1
    assert "(demo)" in rel["datas"][0]["detalhe"]


def test_pwa_static_routes(client):
    assert client.get("/").status_code == 200
    assert client.get("/styles.css").status_code == 200
    assert client.get("/app.js").status_code == 200
    assert client.get("/manifest.json").status_code == 200
    assert client.get("/sw.js").status_code == 200


def test_aeroportos_autocomplete(client):
    # Busca sem acento deve retornar SAO (Todos os aeroportos) primeiro + GRU, CGH, VCP
    resp = client.get("/aeroportos?q=sao%20paulo")
    assert resp.status_code == 200
    data = resp.json()
    assert data[0]["code"] == "SAO"
    assert data[0]["all_airports"] is True
    codes = {a["code"] for a in data}
    assert {"GRU", "CGH", "VCP"}.issubset(codes)

    # Busca por nome do aeroporto específico
    gru = client.get("/aeroportos?q=guarulhos").json()
    assert gru[0]["code"] == "GRU"

    # Busca vazia retorna populares incluindo CGR e SAO
    pop = client.get("/aeroportos").json()
    pop_codes = {a["code"] for a in pop}
    assert {"CGR", "SAO", "RIO"}.issubset(pop_codes)

