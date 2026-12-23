import Foundation
import Security

enum APIError: LocalizedError, Equatable {
    case urlInvalida
    case naoAutorizado
    case servidorErro(Int, String)
    case rede(String)

    var errorDescription: String? {
        switch self {
        case .urlInvalida:
            return "URL do servidor inválida. Confira na aba Ajustes."
        case .naoAutorizado:
            return "Token inválido ou ausente. Confira o APP_TOKEN na aba Ajustes."
        case .servidorErro(_, let msg):
            return msg
        case .rede(let msg):
            return "Sem conexão com o servidor: \(msg)"
        }
    }
}

enum KeychainStore {
    private static let service = "br.com.santini.fligths"
    private static let account = "app_token"

    static func salvarToken(_ token: String) {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        guard !token.isEmpty else { return }
        var attrs = query
        attrs[kSecValueData as String] = data
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func lerToken() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let urlKey = "santini_server_url"
    private let lembretesKey = "santini_lembretes_ativos"

    @Published var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: urlKey) }
    }

    @Published var token: String {
        didSet { KeychainStore.salvarToken(token) }
    }

    @Published var lembretesAtivos: Bool {
        didSet { UserDefaults.standard.set(lembretesAtivos, forKey: lembretesKey) }
    }

    var baseURL: String {
        serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    init() {
        self.serverURL = UserDefaults.standard.string(forKey: urlKey) ?? "http://192.168.0.10:8000"
        self.token = KeychainStore.lerToken()
        if UserDefaults.standard.object(forKey: lembretesKey) == nil {
            self.lembretesAtivos = true
        } else {
            self.lembretesAtivos = UserDefaults.standard.bool(forKey: lembretesKey)
        }
    }
}

@MainActor
final class APIClient {
    static let shared = APIClient()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 45
        cfg.timeoutIntervalForResource = 120
        return URLSession(configuration: cfg)
    }()

    func request(
        _ caminho: String,
        metodo: String = "GET",
        corpo: Data? = nil,
        autenticado: Bool = true
    ) async throws -> Data {
        let settings = AppSettings.shared
        guard let url = URL(string: settings.baseURL + caminho),
              url.scheme == "http" || url.scheme == "https" else {
            throw APIError.urlInvalida
        }

        var req = URLRequest(url: url)
        req.httpMethod = metodo
        req.httpBody = corpo
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if autenticado && !settings.token.isEmpty {
            req.setValue(settings.token, forHTTPHeaderField: "x-token")
        }

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.rede("Resposta inválida.")
            }
            if http.statusCode == 401 {
                throw APIError.naoAutorizado
            }
            guard (200...299).contains(http.statusCode) else {
                let msg = Self.extrairErro(de: data) ?? "Erro do servidor (\(http.statusCode))."
                throw APIError.servidorErro(http.statusCode, msg)
            }
            return data
        } catch let err as APIError {
            throw err
        } catch {
            throw APIError.rede(error.localizedDescription)
        }
    }

    func fetch<T: Decodable>(_ caminho: String, autenticado: Bool = true) async throws -> T {
        let data = try await request(caminho, autenticado: autenticado)
        return try JSONDecoder().decode(T.self, from: data)
    }

    func health() async throws -> StatusSaude {
        try await fetch("/health", autenticado: false)
    }

    func listarRotas() async throws -> [Rota] {
        try await fetch("/rotas")
    }

    func criarRota(_ payload: RotaPayload) async throws -> RespostaRotaID {
        let body = try JSONEncoder().encode(payload)
        let data = try await request("/rotas", metodo: "POST", corpo: body)
        return try JSONDecoder().decode(RespostaRotaID.self, from: data)
    }

    func atualizarRota(id: Int, _ payload: RotaPayload) async throws {
        let body = try JSONEncoder().encode(payload)
        _ = try await request("/rotas/\(id)", metodo: "PUT", corpo: body)
    }

    func apagarRota(id: Int) async throws {
        _ = try await request("/rotas/\(id)", metodo: "DELETE")
    }

    func coletarAgora(id: Int) async throws {
        _ = try await request("/rotas/\(id)/coletar?sincrono=true", metodo: "POST")
    }

    func relatorio(id: Int) async throws -> Relatorio {
        try await fetch("/relatorio/\(id)")
    }

    func listarAlertas() async throws -> [AlertaPreco] {
        try await fetch("/alertas")
    }

    func marcarAlertaLido(id: Int) async throws {
        _ = try await request("/alertas/\(id)/lido", metodo: "POST")
    }

    func marcarTodosLidos() async throws {
        _ = try await request("/alertas/marcar-lidos", metodo: "POST")
    }

    func buscarShows(artista: String, pais: String = "BR") async throws -> [Show] {
        guard let encodedArtist = artista.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedPais = pais.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return []
        }
        return try await fetch("/shows?artista=\(encodedArtist)&pais=\(encodedPais)")
    }

    static func extrairErro(de data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let detail = obj["detail"] as? String {
            return detail
        }
        if let list = obj["detail"] as? [[String: Any]], let first = list.first?["msg"] as? String {
            return first
        }
        return nil
    }
}
