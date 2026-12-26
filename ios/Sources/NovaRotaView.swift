import SwiftUI

struct NovaRotaView: View {
    @Environment(\.dismiss) private var dismiss

    var rotaEdicao: Rota? = nil
    var onSalvo: (() -> Void)? = nil

    @State private var rota: Rota
    @State private var novaData = Date().addingTimeInterval(86_400 * 14)
    @State private var idaEVolta = false
    @State private var dataVolta = Date().addingTimeInterval(86_400 * 21)
    @State private var precoAlvoTexto = ""
    @State private var salvando = false
    @State private var erro: String? = nil

    @State private var escolhendoOrigem = false
    @State private var escolhendoDestino = false

    init(rotaEdicao: Rota? = nil, onSalvo: (() -> Void)? = nil) {
        self.rotaEdicao = rotaEdicao
        self.onSalvo = onSalvo
        let base = rotaEdicao ?? Rota()
        _rota = State(initialValue: base)
        _idaEVolta = State(initialValue: base.ehIdaEVolta)
        if let v = base.dataVolta, let parsed = Formatadores.parseISO(v) {
            _dataVolta = State(initialValue: parsed)
        }
        if let alvo = base.precoAlvo {
            _precoAlvoTexto = State(initialValue: String(format: "%.2f", alvo))
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Trecho") {
                    AirportFieldRow(
                        label: "Origem",
                        icone: "airplane.departure",
                        codigo: rota.origem
                    ) {
                        escolhendoOrigem = true
                    }

                    AirportFieldRow(
                        label: "Destino",
                        icone: "airplane.arrival",
                        codigo: rota.destino
                    ) {
                        escolhendoDestino = true
                    }

                    Button {
                        let tmp = rota.origem
                        rota.origem = rota.destino
                        rota.destino = tmp
                    } label: {
                        Label("Inverter origem e destino", systemImage: "arrow.up.arrow.down")
                            .font(.subheadline)
                    }

                    Toggle("Voo de ida e volta", isOn: $idaEVolta)
                    if idaEVolta {
                        DatePicker(
                            "Data de volta",
                            selection: $dataVolta,
                            in: max(novaData, Date())...,
                            displayedComponents: .date
                        )
                    }
                }

                Section("Datas de ida") {
                    HStack {
                        DatePicker("Data", selection: $novaData, in: Date()..., displayedComponents: .date)
                        Button("Adicionar") {
                            let iso = Formatadores.stringISO(novaData)
                            if !rota.datas.contains(iso) {
                                rota.datas.append(iso)
                                rota.datas.sort()
                            }
                        }
                        .buttonStyle(.bordered)
                    }

                    Button("Adicionar datas flexíveis (±3 dias)") {
                        let hoje = Formatadores.stringISO(Date())
                        let novas = (-3...3).map { Formatadores.stringISO(novaData.addingTimeInterval(Double($0) * 86_400)) }
                        rota.datas = Array(Set(rota.datas + novas.filter { $0 >= hoje })).sorted()
                        if let ultima = rota.datas.last.flatMap(Formatadores.parseISO), dataVolta < ultima {
                            dataVolta = ultima.addingTimeInterval(7 * 86_400)
                        }
                    }
                    .font(.subheadline)

                    if rota.datas.isEmpty {
                        Text("Ao salvar, a data escolhida acima será usada.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(rota.datas, id: \.self) { iso in
                            HStack {
                                Label(Formatadores.dataBR(iso), systemImage: "calendar")
                                Spacer()
                                Button(role: .destructive) {
                                    rota.datas.removeAll { $0 == iso }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                Section("Hospedagem e shows (opcional)") {
                    TextField("Cidade da hospedagem", text: $rota.cidade)
                    Stepper("Noites de hotel: \(rota.noitesHotel)", value: $rota.noitesHotel, in: 1...30)
                    TextField("Artista ou show", text: $rota.artista)
                    TextField("País dos shows (ex.: BR)", text: $rota.pais)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }

                Section("Alerta de preço-alvo (opcional)") {
                    TextField("Avisar quando ficar abaixo de (R$)", text: $precoAlvoTexto)
                        .keyboardType(.decimalPad)
                    TextField("Observações (ex.: só bagagem de mão)", text: $rota.notas, axis: .vertical)
                        .lineLimit(2...4)
                }

                if let erro {
                    Section {
                        Text(erro)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(rotaEdicao == nil ? "Nova rota" : "Editar rota")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await salvar() }
                    } label: {
                        if salvando {
                            ProgressView()
                        } else {
                            Text("Salvar")
                        }
                    }
                    .disabled(salvando)
                }
            }
            .onChange(of: novaData) { _, nova in
                if dataVolta < nova { dataVolta = nova.addingTimeInterval(7 * 86_400) }
            }
            .alert("Não foi possível salvar", isPresented: Binding(get: { erro != nil }, set: { if !$0 { erro = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(erro ?? "")
            }
            .sheet(isPresented: $escolhendoOrigem) {
                AirportPickerView(titulo: "Aeroporto de origem", codigoSelecionado: $rota.origem)
            }
            .sheet(isPresented: $escolhendoDestino) {
                AirportPickerView(
                    titulo: "Aeroporto de destino",
                    codigoSelecionado: Binding(
                        get: { rota.destino },
                        set: { novoCodigo in
                            rota.destino = novoCodigo
                            if rota.cidade.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                               let opt = AirportCatalog.byCode(novoCodigo) {
                                rota.cidade = opt.city.components(separatedBy: " / ").first ?? opt.city
                            }
                        }
                    )
                )
            }
        }
    }

    private func salvar() async {
        erro = nil
        var copia = rota
        if copia.datas.isEmpty { copia.datas = [Formatadores.stringISO(novaData)] }
        copia.dataVolta = idaEVolta ? Formatadores.stringISO(dataVolta) : nil

        let alvoLimpo = precoAlvoTexto
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        if alvoLimpo.isEmpty {
            copia.precoAlvo = nil
        } else if let valor = Double(alvoLimpo) {
            copia.precoAlvo = valor
        } else {
            erro = "Preço-alvo inválido. Informe um número como 450,00."
            return
        }

        let payload = RotaPayload(from: copia)
        if let msgValidacao = payload.validar() {
            erro = msgValidacao
            return
        }

        salvando = true
        defer { salvando = false }

        do {
            if let id = rotaEdicao?.id {
                try await APIClient.shared.atualizarRota(id: id, payload)
            } else {
                _ = try await APIClient.shared.criarRota(payload)
            }
            onSalvo?()
            dismiss()
        } catch {
            erro = error.localizedDescription
        }
    }
}

private struct AirportFieldRow: View {
    let label: String
    let icone: String
    let codigo: String
    let acao: () -> Void

    private var opcao: AirportOption? {
        AirportCatalog.byCode(codigo)
    }

    var body: some View {
        Button(action: acao) {
            HStack(spacing: 12) {
                Image(systemName: icone)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let opcao {
                        Text(opcao.tituloExibicao)
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    } else if !codigo.isEmpty {
                        Text(codigo.uppercased())
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                    } else {
                        Text("Toque para escolher a cidade ou aeroporto")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if !codigo.isEmpty {
                    Text(codigo.uppercased())
                        .font(.caption.bold().monospaced())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.accent.opacity(0.18))
                        .foregroundStyle(Theme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
        }
    }
}
