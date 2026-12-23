import XCTest
@testable import SantiniFligths

final class SantiniFligthsTests: XCTestCase {
    func testValidacaoIATA() {
        XCTAssertTrue(Validadores.iataValido("CGR"))
        XCTAssertTrue(Validadores.iataValido(" gru "))
        XCTAssertFalse(Validadores.iataValido("CG"))
        XCTAssertFalse(Validadores.iataValido("GRUU"))
        XCTAssertFalse(Validadores.iataValido("12A"))
    }

    func testValidacaoPayloadRota() {
        var r = Rota(origem: "CGR", destino: "CGR", datas: ["2027-05-10"])
        XCTAssertNotNil(RotaPayload(from: r).validar())

        r.destino = "GRU"
        r.dataVolta = "2027-05-09"
        XCTAssertNotNil(RotaPayload(from: r).validar())

        r.dataVolta = "2027-05-15"
        r.precoAlvo = 450
        XCTAssertNil(RotaPayload(from: r).validar())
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
        let url = Validadores.googleVoosURL(origem: "CGR", destino: "GRU", ida: "2027-05-10", volta: "2027-05-15")
        XCTAssertNotNil(url)
        XCTAssertTrue(url!.absoluteString.contains("returning"))
        XCTAssertTrue(url!.absoluteString.contains("curr=BRL"))
    }
}
