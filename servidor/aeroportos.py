"""Catálogo local de cidades e aeroportos (inclui códigos metropolitanos 'Todos os aeroportos')."""

from __future__ import annotations

import unicodedata

AEROPORTOS: list[dict] = [
    {"code": "SAO", "city": "São Paulo", "name": "Todos os aeroportos", "region": "SP", "country": "Brasil", "all_airports": True, "included": ["GRU", "CGH", "VCP"]},
    {"code": "GRU", "city": "São Paulo", "name": "Guarulhos (Cumbica)", "region": "SP", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "CGH", "city": "São Paulo", "name": "Congonhas", "region": "SP", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "VCP", "city": "Campinas / São Paulo", "name": "Viracopos", "region": "SP", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "RIO", "city": "Rio de Janeiro", "name": "Todos os aeroportos", "region": "RJ", "country": "Brasil", "all_airports": True, "included": ["GIG", "SDU"]},
    {"code": "GIG", "city": "Rio de Janeiro", "name": "Galeão (Tom Jobim)", "region": "RJ", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "SDU", "city": "Rio de Janeiro", "name": "Santos Dumont", "region": "RJ", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "BHZ", "city": "Belo Horizonte", "name": "Todos os aeroportos", "region": "MG", "country": "Brasil", "all_airports": True, "included": ["CNF", "PLU"]},
    {"code": "CNF", "city": "Belo Horizonte", "name": "Confins (Tancredo Neves)", "region": "MG", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "PLU", "city": "Belo Horizonte", "name": "Pampulha", "region": "MG", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "CGR", "city": "Campo Grande", "name": "Aeroporto Internacional de Campo Grande", "region": "MS", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "BYO", "city": "Bonito", "name": "Aeroporto Regional de Bonito", "region": "MS", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "DOU", "city": "Dourados", "name": "Aeroporto Regional de Dourados", "region": "MS", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "CMG", "city": "Corumbá", "name": "Aeroporto Internacional de Corumbá", "region": "MS", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "TJL", "city": "Três Lagoas", "name": "Aeroporto Plínio Alarcon", "region": "MS", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "BSB", "city": "Brasília", "name": "Presidente Juscelino Kubitschek", "region": "DF", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "SSA", "city": "Salvador", "name": "Deputado Luís Eduardo Magalhães", "region": "BA", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "BPS", "city": "Porto Seguro", "name": "Aeroporto de Porto Seguro", "region": "BA", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "IOS", "city": "Ilhéus", "name": "Jorge Amado", "region": "BA", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "REC", "city": "Recife", "name": "Guararapes", "region": "PE", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "PNZ", "city": "Petrolina", "name": "Senador Nilo Coelho", "region": "PE", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "FEN", "city": "Fernando de Noronha", "name": "Gov. Carlos Wilson", "region": "PE", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "FOR", "city": "Fortaleza", "name": "Pinto Martins", "region": "CE", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "JJD", "city": "Jericoacoara", "name": "Comte. Ariston Pessoa", "region": "CE", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "NAT", "city": "Natal", "name": "São Gonçalo do Amarante", "region": "RN", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "MCZ", "city": "Maceió", "name": "Zumbi dos Palmares", "region": "AL", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "JPA", "city": "João Pessoa", "name": "Presidente Castro Pinto", "region": "PB", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "AJU", "city": "Aracaju", "name": "Santa Maria", "region": "SE", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "SLZ", "city": "São Luís", "name": "Marechal Cunha Machado", "region": "MA", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "THE", "city": "Teresina", "name": "Senador Petrônio Portella", "region": "PI", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "CWB", "city": "Curitiba", "name": "Afonso Pena", "region": "PR", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "IGU", "city": "Foz do Iguaçu", "name": "Cataratas", "region": "PR", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "LDB", "city": "Londrina", "name": "Gov. José Richa", "region": "PR", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "MGF", "city": "Maringá", "name": "Sílvio Name Júnior", "region": "PR", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "POA", "city": "Porto Alegre", "name": "Salgado Filho", "region": "RS", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "FLN", "city": "Florianópolis", "name": "Hercílio Luz", "region": "SC", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "NVT", "city": "Navegantes / Balneário Camboriú", "name": "Min. Victor Konder", "region": "SC", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "JOI", "city": "Joinville", "name": "Lauro Carneiro de Loyola", "region": "SC", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "GYN", "city": "Goiânia", "name": "Santa Genoveva", "region": "GO", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "CGB", "city": "Cuiabá", "name": "Marechal Rondon", "region": "MT", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "MAO", "city": "Manaus", "name": "Eduardo Gomes", "region": "AM", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "BEL", "city": "Belém", "name": "Val-de-Cans", "region": "PA", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "PMW", "city": "Palmas", "name": "Brigadeiro Lysias Rodrigues", "region": "TO", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "PVH", "city": "Porto Velho", "name": "Gov. Jorge Teixeira", "region": "RO", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "RBR", "city": "Rio Branco", "name": "Plácido de Castro", "region": "AC", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "VIX", "city": "Vitória", "name": "Eurico de Aguiar Salles", "region": "ES", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "RAO", "city": "Ribeirão Preto", "name": "Leite Lopes", "region": "SP", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "UDI", "city": "Uberlândia", "name": "César Bombonato", "region": "MG", "country": "Brasil", "all_airports": False, "included": []},
    {"code": "BUE", "city": "Buenos Aires", "name": "Todos os aeroportos", "region": "", "country": "Argentina", "all_airports": True, "included": ["EZE", "AEP"]},
    {"code": "EZE", "city": "Buenos Aires", "name": "Ezeiza", "region": "", "country": "Argentina", "all_airports": False, "included": []},
    {"code": "AEP", "city": "Buenos Aires", "name": "Aeroparque", "region": "", "country": "Argentina", "all_airports": False, "included": []},
    {"code": "BRC", "city": "Bariloche", "name": "Teniente Luis Candelaria", "region": "", "country": "Argentina", "all_airports": False, "included": []},
    {"code": "MDZ", "city": "Mendoza", "name": "Gov. Francisco Gabrielli", "region": "", "country": "Argentina", "all_airports": False, "included": []},
    {"code": "SCL", "city": "Santiago", "name": "Arturo Merino Benítez", "region": "", "country": "Chile", "all_airports": False, "included": []},
    {"code": "MVD", "city": "Montevidéu", "name": "Carrasco", "region": "", "country": "Uruguai", "all_airports": False, "included": []},
    {"code": "ASU", "city": "Assunção", "name": "Silvio Pettirossi", "region": "", "country": "Paraguai", "all_airports": False, "included": []},
    {"code": "LIM", "city": "Lima", "name": "Jorge Chávez", "region": "", "country": "Peru", "all_airports": False, "included": []},
    {"code": "BOG", "city": "Bogotá", "name": "El Dorado", "region": "", "country": "Colômbia", "all_airports": False, "included": []},
    {"code": "PUJ", "city": "Punta Cana", "name": "Punta Cana International", "region": "", "country": "Rep. Dominicana", "all_airports": False, "included": []},
    {"code": "CUN", "city": "Cancún", "name": "Cancún International", "region": "", "country": "México", "all_airports": False, "included": []},
    {"code": "NYC", "city": "Nova York", "name": "Todos os aeroportos", "region": "NY", "country": "EUA", "all_airports": True, "included": ["JFK", "LGA", "EWR"]},
    {"code": "JFK", "city": "Nova York", "name": "John F. Kennedy", "region": "NY", "country": "EUA", "all_airports": False, "included": []},
    {"code": "LGA", "city": "Nova York", "name": "LaGuardia", "region": "NY", "country": "EUA", "all_airports": False, "included": []},
    {"code": "EWR", "city": "Nova York / Newark", "name": "Newark Liberty", "region": "NJ", "country": "EUA", "all_airports": False, "included": []},
    {"code": "MIA", "city": "Miami", "name": "Miami International", "region": "FL", "country": "EUA", "all_airports": False, "included": []},
    {"code": "FLL", "city": "Fort Lauderdale / Miami", "name": "Fort Lauderdale-Hollywood", "region": "FL", "country": "EUA", "all_airports": False, "included": []},
    {"code": "MCO", "city": "Orlando", "name": "Orlando International", "region": "FL", "country": "EUA", "all_airports": False, "included": []},
    {"code": "LAX", "city": "Los Angeles", "name": "Los Angeles International", "region": "CA", "country": "EUA", "all_airports": False, "included": []},
    {"code": "LAS", "city": "Las Vegas", "name": "Harry Reid International", "region": "NV", "country": "EUA", "all_airports": False, "included": []},
    {"code": "CHI", "city": "Chicago", "name": "Todos os aeroportos", "region": "IL", "country": "EUA", "all_airports": True, "included": ["ORD", "MDW"]},
    {"code": "ORD", "city": "Chicago", "name": "O'Hare", "region": "IL", "country": "EUA", "all_airports": False, "included": []},
    {"code": "MDW", "city": "Chicago", "name": "Midway", "region": "IL", "country": "EUA", "all_airports": False, "included": []},
    {"code": "WAS", "city": "Washington", "name": "Todos os aeroportos", "region": "DC", "country": "EUA", "all_airports": True, "included": ["IAD", "DCA", "BWI"]},
    {"code": "IAD", "city": "Washington", "name": "Dulles", "region": "VA", "country": "EUA", "all_airports": False, "included": []},
    {"code": "DCA", "city": "Washington", "name": "Reagan National", "region": "DC", "country": "EUA", "all_airports": False, "included": []},
    {"code": "YTO", "city": "Toronto", "name": "Todos os aeroportos", "region": "ON", "country": "Canadá", "all_airports": True, "included": ["YYZ", "YTZ"]},
    {"code": "YYZ", "city": "Toronto", "name": "Pearson", "region": "ON", "country": "Canadá", "all_airports": False, "included": []},
    {"code": "LIS", "city": "Lisboa", "name": "Humberto Delgado", "region": "", "country": "Portugal", "all_airports": False, "included": []},
    {"code": "OPO", "city": "Porto", "name": "Francisco Sá Carneiro", "region": "", "country": "Portugal", "all_airports": False, "included": []},
    {"code": "MAD", "city": "Madri", "name": "Madrid-Barajas", "region": "", "country": "Espanha", "all_airports": False, "included": []},
    {"code": "BCN", "city": "Barcelona", "name": "El Prat", "region": "", "country": "Espanha", "all_airports": False, "included": []},
    {"code": "PAR", "city": "Paris", "name": "Todos os aeroportos", "region": "", "country": "França", "all_airports": True, "included": ["CDG", "ORY", "BVA"]},
    {"code": "CDG", "city": "Paris", "name": "Charles de Gaulle", "region": "", "country": "França", "all_airports": False, "included": []},
    {"code": "ORY", "city": "Paris", "name": "Orly", "region": "", "country": "França", "all_airports": False, "included": []},
    {"code": "LON", "city": "Londres", "name": "Todos os aeroportos", "region": "", "country": "Reino Unido", "all_airports": True, "included": ["LHR", "LGW", "STN", "LTN", "LCY"]},
    {"code": "LHR", "city": "Londres", "name": "Heathrow", "region": "", "country": "Reino Unido", "all_airports": False, "included": []},
    {"code": "LGW", "city": "Londres", "name": "Gatwick", "region": "", "country": "Reino Unido", "all_airports": False, "included": []},
    {"code": "ROM", "city": "Roma", "name": "Todos os aeroportos", "region": "", "country": "Itália", "all_airports": True, "included": ["FCO", "CIA"]},
    {"code": "FCO", "city": "Roma", "name": "Fiumicino", "region": "", "country": "Itália", "all_airports": False, "included": []},
    {"code": "CIA", "city": "Roma", "name": "Ciampino", "region": "", "country": "Itália", "all_airports": False, "included": []},
    {"code": "MIL", "city": "Milão", "name": "Todos os aeroportos", "region": "", "country": "Itália", "all_airports": True, "included": ["MXP", "LIN", "BGY"]},
    {"code": "MXP", "city": "Milão", "name": "Malpensa", "region": "", "country": "Itália", "all_airports": False, "included": []},
    {"code": "LIN", "city": "Milão", "name": "Linate", "region": "", "country": "Itália", "all_airports": False, "included": []},
    {"code": "AMS", "city": "Amsterdã", "name": "Schiphol", "region": "", "country": "Holanda", "all_airports": False, "included": []},
    {"code": "FRA", "city": "Frankfurt", "name": "Frankfurt am Main", "region": "", "country": "Alemanha", "all_airports": False, "included": []},
    {"code": "ZRH", "city": "Zurique", "name": "Aeroporto de Zurique", "region": "", "country": "Suíça", "all_airports": False, "included": []},
    {"code": "IST", "city": "Istambul", "name": "Aeroporto de Istambul", "region": "", "country": "Turquia", "all_airports": False, "included": []},
    {"code": "DXB", "city": "Dubai", "name": "Dubai International", "region": "", "country": "Emirados Árabes", "all_airports": False, "included": []},
    {"code": "TYO", "city": "Tóquio", "name": "Todos os aeroportos", "region": "", "country": "Japão", "all_airports": True, "included": ["HND", "NRT"]},
    {"code": "HND", "city": "Tóquio", "name": "Haneda", "region": "", "country": "Japão", "all_airports": False, "included": []},
    {"code": "NRT", "city": "Tóquio", "name": "Narita", "region": "", "country": "Japão", "all_airports": False, "included": []},
    {"code": "SEL", "city": "Seul", "name": "Todos os aeroportos", "region": "", "country": "Coreia do Sul", "all_airports": True, "included": ["ICN", "GMP"]},
    {"code": "ICN", "city": "Seul", "name": "Incheon", "region": "", "country": "Coreia do Sul", "all_airports": False, "included": []},
]

_POPULARES = ["CGR", "SAO", "RIO", "BSB", "SSA", "REC", "FOR", "POA", "FLN", "CWB", "BUE", "SCL", "MIA", "MCO", "NYC", "LIS", "PAR", "LON"]


def _norm(texto: str) -> str:
    nfkd = unicodedata.normalize("NFKD", texto or "")
    return "".join(c for c in nfkd if not unicodedata.combining(c)).lower().strip()


def buscar_aeroportos(query: str = "", limite: int = 25) -> list[dict]:
    q = _norm(query)
    if not q:
        mapa = {a["code"]: a for a in AEROPORTOS}
        return [mapa[c] for c in _POPULARES if c in mapa][:limite]

    scored: list[tuple[int, dict]] = []
    for item in AEROPORTOS:
        code = _norm(item["code"])
        city = _norm(item["city"])
        name = _norm(item["name"])
        region = _norm(item["region"])
        country = _norm(item["country"])
        included = [_norm(x) for x in item["included"]]

        if not (
            q in code
            or q in city
            or q in name
            or q in region
            or q in country
            or any(q in inc for inc in included)
        ):
            continue

        score = 100
        if code == q:
            score = 0
        elif city.startswith(q):
            score = 5 if item["all_airports"] else 10
        elif code.startswith(q):
            score = 15
        elif q in city:
            score = 20 if item["all_airports"] else 25
        elif any(inc.startswith(q) for inc in included):
            score = 30
        elif q in name:
            score = 40
        elif country.startswith(q) or region == q:
            score = 50 if item["all_airports"] else 55
        scored.append((score, item))

    scored.sort(key=lambda pair: (pair[0], pair[1]["city"], not pair[1]["all_airports"], pair[1]["code"]))
    return [item for _, item in scored[:limite]]
