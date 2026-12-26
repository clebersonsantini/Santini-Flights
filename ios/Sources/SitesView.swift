import SwiftUI

struct SiteCompra: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
    var nome: String {
        let texto = url.absoluteString
        if texto.contains("azul-conecta") { return "Azul Conecta" }
        if texto.contains("google.com") { return "Google Voos" }
        return texto.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "www.", with: "")
    }
}

enum CatalogoSites {
    private static func ler(_ texto: String) -> [SiteCompra] {
        texto.split(whereSeparator: \.isWhitespace).compactMap { URL(string: String($0)).map(SiteCompra.init) }
    }

    static let companhias = ler("""
        https://www.voeabaete.com.br
        https://www.aerlingus.com
        https://www.aerolineas.com.ar
        https://www.aeromexico.com
        https://www.aircanada.com
        https://www.airchina.com
        https://www.aireuropa.com
        https://www.airfrance.com.br
        https://www.airindia.com
        https://www.airindiaexpress.com
        https://www.airnostrum.es
        https://www.airasia.com
        https://www.airbaltic.com
        https://www.alaskaair.com
        https://www.aa.com
        https://www.ana.co.jp
        https://www.arajet.com
        https://www.austrian.com
        https://www.avianca.com
        https://www.voeazul.com.br/br/pt/azul-conecta
        https://www.voeazul.com.br
        https://www.boa.bo
        https://www.britishairways.com
        https://www.brusselsairlines.com
        https://www.cathaypacific.com
        https://www.ceair.com
        https://www.csair.com
        https://www.copaair.com
        https://www.corendonairlines.com
        https://www.delta.com
        https://www.easyjet.com
        https://www.flyedelweiss.com
        https://www.egyptair.com
        https://www.elal.com
        https://www.emirates.com
        https://www.ethiopianairlines.com
        https://www.etihad.com
        https://www.eurowings.com
        https://www.voegol.com.br
        https://www.hawaiianairlines.com
        https://www.iberia.com
        https://www.iberiaexpress.com
        https://www.goindigo.in
        https://www.ita-airways.com
        https://www.jetblue.com
        https://www.jetsmart.com
        https://www.klm.com.br
        https://www.koreanair.com
        https://www.latamairlines.com
        https://www.flylevel.com
        https://www.lufthansa.com
        https://www.luxair.lu
        https://flynorse.com
        https://www.flypgs.com
        https://www.qantas.com
        https://www.qatarairways.com
        https://www.royalairmaroc.com
        https://www.ryanair.com
        https://www.azoresairlines.pt
        https://satena.com
        https://www.saudia.com
        https://global.shenzhenair.com
        https://global.sichuanair.com
        https://www.singaporeair.com
        https://www.skyairline.com
        https://www.flysaa.com
        https://www.southwest.com
        https://www.swiss.com
        https://flytaag.com
        https://www.flytap.com
        https://www.transavia.com
        https://www.turkishairlines.com
        https://www.united.com
        https://www.virginatlantic.com
        https://www.virginaustralia.com
        https://www.volaris.com
        https://www.volotea.com
        https://www.vueling.com
        https://wamosair.com
        https://www.wizzair.com
        https://www.w2fly.es
        https://www.xiamenair.com
        """)

    static let agencias = ler("""
        https://123milhas.com
        https://www.agoda.com
        https://awardfares.com
        https://www.awardtool.com
        https://www.booking.com
        https://www.cheapoair.com
        https://www.cheaptickets.com
        https://www.cvc.com.br
        https://www.decolar.com
        https://www.edreams.com
        https://www.expedia.com.br
        https://www.flightnetwork.com
        https://www.flightconnections.com
        https://www.flightlist.io
        https://www.flighttimecalendar.com
        https://www.google.com/travel/flights
        https://www.gotogate.com
        https://www.aviasales.com
        https://www.kayak.com.br
        https://www.kiwi.com
        https://www.maxmilhas.com.br
        https://www.melhoresdestinos.com.br
        https://www.momondo.com.br
        https://www.mytrip.com
        https://www.omio.com
        https://passagenspromo.com.br
        https://www.point.me
        https://www.pointsyeah.com
        https://roame.travel
        https://seats.aero
        https://www.seatspy.com
        https://www.skyscanner.com.br
        https://www.travala.com
        https://www.trip.com
        https://tripmilhas.com
        https://www.turismocity.com.br
        https://www.vaidepromo.com.br
        https://www.viajanet.com.br
        https://voopter.com.br
        https://zupper.com.br
        """)

    static func companhia(_ nome: String) -> SiteCompra? {
        let chaves = ["latam": "latamairlines", "gol": "voegol", "azul": "voeazul.com.br", "tap": "flytap",
                      "avianca": "avianca", "ryanair": "ryanair", "easyjet": "easyjet", "air france": "airfrance",
                      "klm": "klm", "iberia": "iberia", "lufthansa": "lufthansa", "american": "aa.com",
                      "united": "united", "delta": "delta", "copa": "copaair", "wizz": "wizzair",
                      "vueling": "vueling", "transavia": "transavia", "emirates": "emirates", "qatar": "qatarairways"]
        let limpo = nome.lowercased()
        guard let chave = chaves.first(where: { limpo.hasPrefix($0.key) })?.value else { return nil }
        guard let site = companhias.last(where: { $0.url.absoluteString.contains(chave) }) else { return nil }
        return site
    }
}

struct SitesView: View {
    @State private var busca = ""
    @AppStorage("sitesFavoritos") private var favoritos = ""

    private var listaFavoritos: [String] { favoritos.split(separator: " ").map(String.init) }

    var body: some View {
        NavigationStack {
            List {
                secao("Favoritos", (CatalogoSites.companhias + CatalogoSites.agencias).filter { listaFavoritos.contains($0.id) })
                secao("Agências, comparadores e milhas", CatalogoSites.agencias)
                secao("Companhias aéreas", CatalogoSites.companhias)
            }
            .navigationTitle("Sites")
            .searchable(text: $busca, prompt: "Buscar site")
        }
    }

    @ViewBuilder
    private func secao(_ titulo: String, _ sites: [SiteCompra]) -> some View {
        let filtrados = sites.filter { busca.isEmpty || $0.nome.localizedCaseInsensitiveContains(busca) }
        if !filtrados.isEmpty {
            Section(titulo) {
                ForEach(filtrados) { site in
                    Link(site.nome, destination: site.url)
                        .swipeActions {
                            Button(listaFavoritos.contains(site.id) ? "Remover" : "Favoritar") {
                                var lista = listaFavoritos
                                if lista.contains(site.id) { lista.removeAll { $0 == site.id } } else { lista.append(site.id) }
                                favoritos = lista.joined(separator: " ")
                            }
                            .tint(.orange)
                        }
                }
            }
        }
    }
}
