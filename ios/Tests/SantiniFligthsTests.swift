import XCTest
@testable import SantiniFligths

final class SantiniFligthsTests: XCTestCase {
    func testValidacaoIATA() {
        XCTAssertTrue(Validadores.iataValido("CGR"))
        XCTAssertTrue(Validadores.iataValido(" gru "))
        XCTAssertTrue(Validadores.iataValido("SAO"))
        XCTAssertFalse(Validadores.iataValido("CG"))
        XCTAssertFalse(Validadores.iataValido("GRUU"))
        XCTAssertFalse(Validadores.iataValido("12A"))
    }

    func testValidacaoPayloadRota() {
        var r = Rota(origem: "CGR", destino: "CGR", datas: ["2027-05-10"])
        XCTAssertNotNil(RotaPayload(from: r).validar())

        r.destino = "SAO"
        r.dataVolta = "2027-05-09"
        XCTAssertNotNil(RotaPayload(from: r).validar())

        r.dataVolta = "2027-05-15"
        r.precoAlvo = 450
        XCTAssertNil(RotaPayload(from: r).validar())
    }

    func testBuscaAeroportosPorCidadeSemAcento() {
        let sp = AirportCatalog.search("sao paulo")
        XCTAssertFalse(sp.isEmpty)
        XCTAssertEqual(sp.first?.code, "SAO")
        XCTAssertTrue(sp.first?.isAllAirports == true)
        XCTAssertTrue(sp.contains(where: { $0.code == "GRU" }))
        XCTAssertTrue(sp.contains(where: { $0.code == "CGH" }))
        XCTAssertTrue(sp.contains(where: { $0.code == "VCP" }))

        let rio = AirportCatalog.search("Rio de Janeiro")
        XCTAssertEqual(rio.first?.code, "RIO")
        XCTAssertTrue(rio.contains(where: { $0.code == "GIG" }))
        XCTAssertTrue(rio.contains(where: { $0.code == "SDU" }))

        let gru = AirportCatalog.search("guarulhos")
        XCTAssertEqual(gru.first?.code, "GRU")

        let cgr = AirportCatalog.search("cgr")
        XCTAssertEqual(cgr.first?.code, "CGR")
    }

    @MainActor
    func testDeteccaoHTML() {
        let html = "<!doctype html><html><body>Google</body></html>".data(using: .utf8)!
        let json = "{\"status\":\"ok\"}".data(using: .utf8)!
        XCTAssertTrue(APIClient.pareceHTML(html))
        XCTAssertFalse(APIClient.pareceHTML(json))
    }

    @MainActor
    func testLocalDataStoreCicloCompleto() async throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("santini_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let store = LocalDataStore(storageURL: tempURL)
        let payload = RotaPayload(from: Rota(
            origem: "CGR",
            destino: "SAO",
            datas: ["2027-06-10", "2027-06-15"],
            dataVolta: "2027-06-20",
            cidade: "São Paulo",
            noitesHotel: 2,
            precoAlvo: 5000.0
        ))
        let rid = store.criarRota(payload)
        try await store.coletarRota(id: rid, serpApiKey: "", demo: true)

        let rotas = store.listarRotas()
        XCTAssertEqual(rotas.count, 1)
        XCTAssertNotNil(rotas[0].menorPreco)
        XCTAssertEqual(rotas[0].alertasNaoLidos, 2)

        let rel = try store.relatorio(id: rid)
        XCTAssertEqual(rel.datas.count, 2)
        XCTAssertEqual(rel.hotel.count, 1)
        XCTAssertEqual(rel.estatisticas.totalColetas, 2)
        XCTAssertNotNil(rel.googleVoosUrl)

        // Persistência ao recarregar do disco
        let reloaded = LocalDataStore(storageURL: tempURL)
        XCTAssertEqual(reloaded.listarRotas().count, 1)
        reloaded.marcarTodosLidos()
        XCTAssertEqual(reloaded.listarRotas()[0].alertasNaoLidos, 0)

        // Exclusão em cascata
        reloaded.apagarRota(id: rid)
        XCTAssertTrue(reloaded.listarRotas().isEmpty)
        XCTAssertTrue(reloaded.listarAlertas().isEmpty)
    }

    func testDecodeRelatorio() throws {
        let json = """
        {
          "datas": [{"nome": "2027-05-10", "preco": 420.5, "detalhe": "LATAM", "coleta": "2026-12-23T08:00"}],
          "compra": [{"nome": "terça", "preco": 450.0, "detalhe": "4 coletas"}],
          "hotel": [{"nome": "2027-05-10", "preco": 310.0, "detalhe": "média de 10 opções"}],
          "historico": [{"data": "2027-05-10", "coleta": "2026-12-23T08:00", "preco": 420.5, "detalhe": "LATAM"}],
          "alertas": [],
          "estatisticas": {
            "menor_preco": 420.5,
            "maior_preco": 500.0,
            "preco_medio": 460.25,
            "total_coletas": 2,
            "variacao_percentual": -15.9,
            "coletando": false
          },
          "google_voos_url": "https://www.google.com/travel/flights?q=test"
        }
        """.data(using: .utf8)!

        let rel = try JSONDecoder().decode(Relatorio.self, from: json)
        XCTAssertEqual(rel.datas.first?.preco, 420.5)
        XCTAssertEqual(rel.datas.first?.detalhe, "LATAM")
        XCTAssertEqual(rel.estatisticas.totalColetas, 2)
        XCTAssertEqual(rel.estatisticas.variacaoPercentual, -15.9)
    }

    func testGoogleVoosURL() {
        let url = Validadores.googleVoosURL(origem: "CGR", destino: "SAO", ida: "2027-05-10", volta: "2027-05-15")
        XCTAssertNotNil(url)
        XCTAssertTrue(url!.absoluteString.contains("returning"))
        XCTAssertTrue(url!.absoluteString.contains("curr=BRL"))
    }
}
