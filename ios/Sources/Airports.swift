import Foundation

struct AirportOption: Identifiable, Hashable {
    let code: String
    let city: String
    let name: String
    let region: String
    let country: String
    let isAllAirports: Bool
    let includedAirports: [String]

    var id: String { code }

    var tituloExibicao: String {
        isAllAirports ? "\(city) — Todos os aeroportos" : "\(city) — \(name)"
    }

    var subtitulo: String {
        if isAllAirports && !includedAirports.isEmpty {
            return "\(includedAirports.joined(separator: ", ")) • \(country)"
        }
        return region.isEmpty ? country : "\(region), \(country)"
    }

    var resumoCurto: String {
        isAllAirports ? "\(city) (Todos)" : name
    }

    init(
        code: String,
        city: String,
        name: String,
        region: String = "",
        country: String = "Brasil",
        isAllAirports: Bool = false,
        includedAirports: [String] = []
    ) {
        self.code = code
        self.city = city
        self.name = name
        self.region = region
        self.country = country
        self.isAllAirports = isAllAirports
        self.includedAirports = includedAirports
    }
}

enum AirportCatalog {
    static let all: [AirportOption] = [
        // MARK: - Brasil (Cidades com múltiplos aeroportos primeiro)
        AirportOption(
            code: "SAO", city: "São Paulo", name: "Todos os aeroportos", region: "SP",
            isAllAirports: true, includedAirports: ["GRU", "CGH", "VCP"]
        ),
        AirportOption(code: "GRU", city: "São Paulo", name: "Guarulhos (Cumbica)", region: "SP"),
        AirportOption(code: "CGH", city: "São Paulo", name: "Congonhas", region: "SP"),
        AirportOption(code: "VCP", city: "Campinas / São Paulo", name: "Viracopos", region: "SP"),

        AirportOption(
            code: "RIO", city: "Rio de Janeiro", name: "Todos os aeroportos", region: "RJ",
            isAllAirports: true, includedAirports: ["GIG", "SDU"]
        ),
        AirportOption(code: "GIG", city: "Rio de Janeiro", name: "Galeão (Tom Jobim)", region: "RJ"),
        AirportOption(code: "SDU", city: "Rio de Janeiro", name: "Santos Dumont", region: "RJ"),

        AirportOption(
            code: "BHZ", city: "Belo Horizonte", name: "Todos os aeroportos", region: "MG",
            isAllAirports: true, includedAirports: ["CNF", "PLU"]
        ),
        AirportOption(code: "CNF", city: "Belo Horizonte", name: "Confins (Tancredo Neves)", region: "MG"),
        AirportOption(code: "PLU", city: "Belo Horizonte", name: "Pampulha", region: "MG"),

        // MARK: - Brasil (Demais capitais e principais aeroportos)
        AirportOption(code: "CGR", city: "Campo Grande", name: "Aeroporto Internacional de Campo Grande", region: "MS"),
        AirportOption(code: "BYO", city: "Bonito", name: "Aeroporto Regional de Bonito", region: "MS"),
        AirportOption(code: "DOU", city: "Dourados", name: "Aeroporto Regional de Dourados", region: "MS"),
        AirportOption(code: "CMG", city: "Corumbá", name: "Aeroporto Internacional de Corumbá", region: "MS"),
        AirportOption(code: "TJL", city: "Três Lagoas", name: "Aeroporto Plínio Alarcon", region: "MS"),
        AirportOption(code: "BSB", city: "Brasília", name: "Presidente Juscelino Kubitschek", region: "DF"),
        AirportOption(code: "SSA", city: "Salvador", name: "Deputado Luís Eduardo Magalhães", region: "BA"),
        AirportOption(code: "BPS", city: "Porto Seguro", name: "Aeroporto de Porto Seguro", region: "BA"),
        AirportOption(code: "IOS", city: "Ilhéus", name: "Jorge Amado", region: "BA"),
        AirportOption(code: "REC", city: "Recife", name: "Guararapes (Gilberto Freyre)", region: "PE"),
        AirportOption(code: "PNZ", city: "Petrolina", name: "Senador Nilo Coelho", region: "PE"),
        AirportOption(code: "FEN", city: "Fernando de Noronha", name: "Gov. Carlos Wilson", region: "PE"),
        AirportOption(code: "FOR", city: "Fortaleza", name: "Pinto Martins", region: "CE"),
        AirportOption(code: "JJD", city: "Jericoacoara", name: "Comte. Ariston Pessoa", region: "CE"),
        AirportOption(code: "NAT", city: "Natal", name: "São Gonçalo do Amarante", region: "RN"),
        AirportOption(code: "MCZ", city: "Maceió", name: "Zumbi dos Palmares", region: "AL"),
        AirportOption(code: "JPA", city: "João Pessoa", name: "Presidente Castro Pinto", region: "PB"),
        AirportOption(code: "AJU", city: "Aracaju", name: "Santa Maria", region: "SE"),
        AirportOption(code: "SLZ", city: "São Luís", name: "Marechal Cunha Machado", region: "MA"),
        AirportOption(code: "THE", city: "Teresina", name: "Senador Petrônio Portella", region: "PI"),
        AirportOption(code: "CWB", city: "Curitiba", name: "Afonso Pena", region: "PR"),
        AirportOption(code: "IGU", city: "Foz do Iguaçu", name: "Cataratas", region: "PR"),
        AirportOption(code: "LDB", city: "Londrina", name: "Gov. José Richa", region: "PR"),
        AirportOption(code: "MGF", city: "Maringá", name: "Sílvio Name Júnior", region: "PR"),
        AirportOption(code: "POA", city: "Porto Alegre", name: "Salgado Filho", region: "RS"),
        AirportOption(code: "CXJ", city: "Caxias do Sul", name: "Hugo Cantergiani", region: "RS"),
        AirportOption(code: "FLN", city: "Florianópolis", name: "Hercílio Luz", region: "SC"),
        AirportOption(code: "NVT", city: "Navegantes / Balneário Camboriú", name: "Min. Victor Konder", region: "SC"),
        AirportOption(code: "JOI", city: "Joinville", name: "Lauro Carneiro de Loyola", region: "SC"),
        AirportOption(code: "XAP", city: "Chapecó", name: "Serafin Enoss Bertaso", region: "SC"),
        AirportOption(code: "GYN", city: "Goiânia", name: "Santa Genoveva", region: "GO"),
        AirportOption(code: "CGB", city: "Cuiabá", name: "Marechal Rondon", region: "MT"),
        AirportOption(code: "OPS", city: "Sinop", name: "Presidente João Figueiredo", region: "MT"),
        AirportOption(code: "MAO", city: "Manaus", name: "Eduardo Gomes", region: "AM"),
        AirportOption(code: "BEL", city: "Belém", name: "Val-de-Cans", region: "PA"),
        AirportOption(code: "STM", city: "Santarém", name: "Maestro Wilson Fonseca", region: "PA"),
        AirportOption(code: "PMW", city: "Palmas", name: "Brigadeiro Lysias Rodrigues", region: "TO"),
        AirportOption(code: "PVH", city: "Porto Velho", name: "Gov. Jorge Teixeira", region: "RO"),
        AirportOption(code: "RBR", city: "Rio Branco", name: "Plácido de Castro", region: "AC"),
        AirportOption(code: "MCP", city: "Macapá", name: "Alberto Alcolumbre", region: "AP"),
        AirportOption(code: "BVB", city: "Boa Vista", name: "Atlas Brasil Cantanhede", region: "RR"),
        AirportOption(code: "VIX", city: "Vitória", name: "Eurico de Aguiar Salles", region: "ES"),
        AirportOption(code: "RAO", city: "Ribeirão Preto", name: "Leite Lopes", region: "SP"),
        AirportOption(code: "SJP", city: "São José do Rio Preto", name: "Prof. Eribelto Manoel Reino", region: "SP"),
        AirportOption(code: "PPB", city: "Presidente Prudente", name: "Adhemar de Barros", region: "SP"),
        AirportOption(code: "UDI", city: "Uberlândia", name: "Ten.-Cel. Aviador César Bombonato", region: "MG"),

        // MARK: - América do Sul e Caribe
        AirportOption(
            code: "BUE", city: "Buenos Aires", name: "Todos os aeroportos", country: "Argentina",
            isAllAirports: true, includedAirports: ["EZE", "AEP"]
        ),
        AirportOption(code: "EZE", city: "Buenos Aires", name: "Ezeiza (Min. Pistarini)", country: "Argentina"),
        AirportOption(code: "AEP", city: "Buenos Aires", name: "Aeroparque (Jorge Newbery)", country: "Argentina"),
        AirportOption(code: "BRC", city: "Bariloche", name: "Teniente Luis Candelaria", country: "Argentina"),
        AirportOption(code: "MDZ", city: "Mendoza", name: "Gov. Francisco Gabrielli", country: "Argentina"),
        AirportOption(code: "USH", city: "Ushuaia", name: "Malvinas Argentinas", country: "Argentina"),
        AirportOption(code: "SCL", city: "Santiago", name: "Arturo Merino Benítez", country: "Chile"),
        AirportOption(code: "MVD", city: "Montevidéu", name: "Carrasco", country: "Uruguai"),
        AirportOption(code: "PDP", city: "Punta del Este", name: "Capitán Corbeta CA Curbelo", country: "Uruguai"),
        AirportOption(code: "ASU", city: "Assunção", name: "Silvio Pettirossi", country: "Paraguai"),
        AirportOption(code: "LIM", city: "Lima", name: "Jorge Chávez", country: "Peru"),
        AirportOption(code: "CUZ", city: "Cusco", name: "Alejandro Velasco Astete", country: "Peru"),
        AirportOption(code: "BOG", city: "Bogotá", name: "El Dorado", country: "Colômbia"),
        AirportOption(code: "CTG", city: "Cartagena", name: "Rafael Núñez", country: "Colômbia"),
        AirportOption(code: "MDE", city: "Medellín", name: "José María Córdova", country: "Colômbia"),
        AirportOption(code: "PUJ", city: "Punta Cana", name: "Aeroporto Internacional de Punta Cana", country: "Rep. Dominicana"),
        AirportOption(code: "CUN", city: "Cancún", name: "Aeroporto Internacional de Cancún", country: "México"),
        AirportOption(code: "MEX", city: "Cidade do México", name: "Benito Juárez", country: "México"),

        // MARK: - América do Norte
        AirportOption(
            code: "NYC", city: "Nova York", name: "Todos os aeroportos", region: "NY", country: "EUA",
            isAllAirports: true, includedAirports: ["JFK", "LGA", "EWR"]
        ),
        AirportOption(code: "JFK", city: "Nova York", name: "John F. Kennedy", region: "NY", country: "EUA"),
        AirportOption(code: "LGA", city: "Nova York", name: "LaGuardia", region: "NY", country: "EUA"),
        AirportOption(code: "EWR", city: "Nova York / Newark", name: "Newark Liberty", region: "NJ", country: "EUA"),

        AirportOption(code: "MIA", city: "Miami", name: "Miami International", region: "FL", country: "EUA"),
        AirportOption(code: "FLL", city: "Fort Lauderdale / Miami", name: "Fort Lauderdale-Hollywood", region: "FL", country: "EUA"),
        AirportOption(code: "MCO", city: "Orlando", name: "Orlando International", region: "FL", country: "EUA"),
        AirportOption(code: "LAX", city: "Los Angeles", name: "Los Angeles International", region: "CA", country: "EUA"),
        AirportOption(code: "SFO", city: "San Francisco", name: "San Francisco International", region: "CA", country: "EUA"),
        AirportOption(code: "LAS", city: "Las Vegas", name: "Harry Reid International", region: "NV", country: "EUA"),

        AirportOption(
            code: "CHI", city: "Chicago", name: "Todos os aeroportos", region: "IL", country: "EUA",
            isAllAirports: true, includedAirports: ["ORD", "MDW"]
        ),
        AirportOption(code: "ORD", city: "Chicago", name: "O'Hare", region: "IL", country: "EUA"),
        AirportOption(code: "MDW", city: "Chicago", name: "Midway", region: "IL", country: "EUA"),

        AirportOption(
            code: "WAS", city: "Washington", name: "Todos os aeroportos", region: "DC", country: "EUA",
            isAllAirports: true, includedAirports: ["IAD", "DCA", "BWI"]
        ),
        AirportOption(code: "IAD", city: "Washington", name: "Dulles", region: "VA", country: "EUA"),
        AirportOption(code: "DCA", city: "Washington", name: "Reagan National", region: "DC", country: "EUA"),
        AirportOption(code: "BWI", city: "Washington / Baltimore", name: "Baltimore-Washington", region: "MD", country: "EUA"),

        AirportOption(code: "BOS", city: "Boston", name: "Logan International", region: "MA", country: "EUA"),
        AirportOption(code: "ATL", city: "Atlanta", name: "Hartsfield-Jackson", region: "GA", country: "EUA"),
        AirportOption(code: "IAH", city: "Houston", name: "George Bush Intercontinental", region: "TX", country: "EUA"),
        AirportOption(code: "DFW", city: "Dallas", name: "Dallas/Fort Worth", region: "TX", country: "EUA"),

        AirportOption(
            code: "YTO", city: "Toronto", name: "Todos os aeroportos", region: "ON", country: "Canadá",
            isAllAirports: true, includedAirports: ["YYZ", "YTZ"]
        ),
        AirportOption(code: "YYZ", city: "Toronto", name: "Pearson", region: "ON", country: "Canadá"),
        AirportOption(code: "YTZ", city: "Toronto", name: "Billy Bishop", region: "ON", country: "Canadá"),

        // MARK: - Europa
        AirportOption(code: "LIS", city: "Lisboa", name: "Humberto Delgado", country: "Portugal"),
        AirportOption(code: "OPO", city: "Porto", name: "Francisco Sá Carneiro", country: "Portugal"),
        AirportOption(code: "FAO", city: "Faro", name: "Algarve", country: "Portugal"),
        AirportOption(code: "FNC", city: "Funchal (Madeira)", name: "Cristiano Ronaldo", country: "Portugal"),

        AirportOption(code: "MAD", city: "Madri", name: "Adolfo Suárez Madrid-Barajas", country: "Espanha"),
        AirportOption(code: "BCN", city: "Barcelona", name: "El Prat", country: "Espanha"),

        AirportOption(
            code: "PAR", city: "Paris", name: "Todos os aeroportos", country: "França",
            isAllAirports: true, includedAirports: ["CDG", "ORY", "BVA"]
        ),
        AirportOption(code: "CDG", city: "Paris", name: "Charles de Gaulle", country: "França"),
        AirportOption(code: "ORY", city: "Paris", name: "Orly", country: "França"),
        AirportOption(code: "BVA", city: "Paris", name: "Beauvais", country: "França"),

        AirportOption(
            code: "LON", city: "Londres", name: "Todos os aeroportos", country: "Reino Unido",
            isAllAirports: true, includedAirports: ["LHR", "LGW", "STN", "LTN", "LCY"]
        ),
        AirportOption(code: "LHR", city: "Londres", name: "Heathrow", country: "Reino Unido"),
        AirportOption(code: "LGW", city: "Londres", name: "Gatwick", country: "Reino Unido"),
        AirportOption(code: "STN", city: "Londres", name: "Stansted", country: "Reino Unido"),
        AirportOption(code: "LTN", city: "Londres", name: "Luton", country: "Reino Unido"),
        AirportOption(code: "LCY", city: "Londres", name: "London City", country: "Reino Unido"),

        AirportOption(
            code: "ROM", city: "Roma", name: "Todos os aeroportos", country: "Itália",
            isAllAirports: true, includedAirports: ["FCO", "CIA"]
        ),
        AirportOption(code: "FCO", city: "Roma", name: "Fiumicino (Leonardo da Vinci)", country: "Itália"),
        AirportOption(code: "CIA", city: "Roma", name: "Ciampino", country: "Itália"),

        AirportOption(
            code: "MIL", city: "Milão", name: "Todos os aeroportos", country: "Itália",
            isAllAirports: true, includedAirports: ["MXP", "LIN", "BGY"]
        ),
        AirportOption(code: "MXP", city: "Milão", name: "Malpensa", country: "Itália"),
        AirportOption(code: "LIN", city: "Milão", name: "Linate", country: "Itália"),
        AirportOption(code: "BGY", city: "Milão / Bérgamo", name: "Orio al Serio", country: "Itália"),

        AirportOption(code: "VCE", city: "Veneza", name: "Marco Polo", country: "Itália"),
        AirportOption(code: "FLR", city: "Florença", name: "Peretola", country: "Itália"),
        AirportOption(code: "AMS", city: "Amsterdã", name: "Schiphol", country: "Holanda"),
        AirportOption(code: "FRA", city: "Frankfurt", name: "Frankfurt am Main", country: "Alemanha"),
        AirportOption(code: "MUC", city: "Munique", name: "Franz Josef Strauss", country: "Alemanha"),
        AirportOption(code: "BER", city: "Berlim", name: "Brandenburg", country: "Alemanha"),
        AirportOption(code: "ZRH", city: "Zurique", name: "Aeroporto de Zurique", country: "Suíça"),
        AirportOption(code: "GVA", city: "Genebra", name: "Aeroporto de Genebra", country: "Suíça"),
        AirportOption(code: "VIE", city: "Viena", name: "Schwechat", country: "Áustria"),
        AirportOption(code: "PRG", city: "Praga", name: "Václav Havel", country: "Rep. Tcheca"),
        AirportOption(code: "ATH", city: "Atenas", name: "Eleftherios Venizelos", country: "Grécia"),
        AirportOption(code: "DUB", city: "Dublin", name: "Aeroporto de Dublin", country: "Irlanda"),
        AirportOption(code: "BRU", city: "Bruxelas", name: "Zaventem", country: "Bélgica"),
        AirportOption(code: "IST", city: "Istambul", name: "Aeroporto de Istambul", country: "Turquia"),

        // MARK: - Oriente Médio, Ásia, Oceania e África
        AirportOption(code: "DXB", city: "Dubai", name: "Dubai International", country: "Emirados Árabes"),
        AirportOption(code: "DOH", city: "Doha", name: "Hamad International", country: "Catar"),

        AirportOption(
            code: "TYO", city: "Tóquio", name: "Todos os aeroportos", country: "Japão",
            isAllAirports: true, includedAirports: ["HND", "NRT"]
        ),
        AirportOption(code: "HND", city: "Tóquio", name: "Haneda", country: "Japão"),
        AirportOption(code: "NRT", city: "Tóquio", name: "Narita", country: "Japão"),

        AirportOption(
            code: "SEL", city: "Seul", name: "Todos os aeroportos", country: "Coreia do Sul",
            isAllAirports: true, includedAirports: ["ICN", "GMP"]
        ),
        AirportOption(code: "ICN", city: "Seul", name: "Incheon", country: "Coreia do Sul"),
        AirportOption(code: "GMP", city: "Seul", name: "Gimpo", country: "Coreia do Sul"),

        AirportOption(code: "BKK", city: "Bangkok", name: "Suvarnabhumi", country: "Tailândia"),
        AirportOption(code: "SIN", city: "Singapura", name: "Changi", country: "Singapura"),
        AirportOption(code: "SYD", city: "Sydney", name: "Kingsford Smith", country: "Austrália"),
        AirportOption(code: "CPT", city: "Cidade do Cabo", name: "Cape Town International", country: "África do Sul"),
        AirportOption(code: "JNB", city: "Joanesburgo", name: "O. R. Tambo", country: "África do Sul"),
    ]

    static let populares: [String] = [
        "CGR", "SAO", "RIO", "BSB", "SSA", "REC", "FOR", "POA", "FLN", "CWB", "BUE", "SCL", "MIA", "MCO", "NYC", "LIS", "PAR", "LON"
    ]

    static func byCode(_ code: String) -> AirportOption? {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return all.first { $0.code == normalized }
    }

    private static func normalizar(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func search(_ query: String) -> [AirportOption] {
        let q = normalizar(query)
        guard !q.isEmpty else {
            return populares.compactMap { byCode($0) }
        }

        let scored: [(AirportOption, Int)] = all.compactMap { item in
            let code = normalizar(item.code)
            let city = normalizar(item.city)
            let name = normalizar(item.name)
            let region = normalizar(item.region)
            let country = normalizar(item.country)
            let included = item.includedAirports.map(normalizar)

            let matches = code.contains(q)
                || city.contains(q)
                || name.contains(q)
                || region.contains(q)
                || country.contains(q)
                || included.contains { $0.contains(q) }

            guard matches else { return nil }

            // Prioridade: código exato -> cidade começa com q (e "Todos os aeroportos" primeiro!) -> nome -> demais
            var score = 100
            if code == q {
                score = 0
            } else if city.hasPrefix(q) {
                score = item.isAllAirports ? 5 : 10
            } else if code.hasPrefix(q) {
                score = 15
            } else if city.contains(q) {
                score = item.isAllAirports ? 20 : 25
            } else if included.contains(where: { $0.hasPrefix(q) }) {
                score = 30
            } else if name.contains(q) {
                score = 40
            } else if country.hasPrefix(q) || region == q {
                score = item.isAllAirports ? 50 : 55
            }
            return (item, score)
        }

        return scored
            .sorted { a, b in
                if a.1 != b.1 { return a.1 < b.1 }
                if a.0.city != b.0.city { return a.0.city < b.0.city }
                if a.0.isAllAirports != b.0.isAllAirports { return a.0.isAllAirports }
                return a.0.code < b.0.code
            }
            .map(\.0)
    }
}
