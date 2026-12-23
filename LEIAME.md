# Santini fligths

Monitor inteligente de passagens aéreas (Google Voos), hospedagem (Google Hotéis) e shows (Ticketmaster opcional), com alertas reais de queda de preço, preço-alvo, histórico em gráfico, app nativo iOS (**SwiftUI**) e **PWA** instalável no iPhone.

## O que foi melhorado nesta versão

### Servidor (`servidor/server.py`)
- **Coleta assíncrona**: `POST /rotas` responde imediatamente enquanto busca preços em segundo plano (`BackgroundTasks`), além de `POST /rotas/{id}/coletar` para atualização manual.
- **SQLite seguro e migrável**: conexões fechadas corretamente (`contextlib.closing`), modo `WAL`, chaves estrangeiras (`ON DELETE CASCADE`), índices e migração automática do banco legado.
- **Ida e volta + preço-alvo + alertas reais**: suporte a `data_volta`, `noites_hotel`, `preco_alvo`, detecção automática de **preço-alvo atingido**, **novo menor preço histórico** e **queda ≥ 10%**.
- **Fuso horário real**: usa `ZoneInfo("America/Campo_Grande")` em vez do relógio do sistema operacional.
- **Relatório completo**: usa `ROW_NUMBER()` no SQLite para retornar a companhia aérea exata do menor preço, além de histórico para gráficos, estatísticas (mínimo, média, máximo, variação %) e link direto preenchido para o Google Voos.
- **Segurança e estabilidade**: comparação de token em tempo constante (`secrets.compare_digest`), endpoint `/health` público, validação rigorosa de IATA/datas/país e tratamento de erros da Ticketmaster.
- **Modo demonstração**: defina `DEMO_MODE=true` para testar tudo sem gastar cota da SerpApi.
- **PWA complementar**: interface responsiva servida em `/` (pode ser adicionada à Tela de Início do iPhone 17 Pro Max pelo Safari).

### App iOS (`ios/`)
- Nome do app: **Santini fligths** (`br.com.santini.fligths`), **iOS 17.0+** (compatível com iPhone 17 Pro Max e demais iPhones).
- Ícone personalizado (`Assets.xcassets/AppIcon.appiconset/AppIcon.png`, 1024×1024).
- Arquitetura organizada em módulos SwiftUI com `TabView` (**Rotas**, **Alertas**, **Ajustes**).
- **Token salvo no Keychain** e URL do servidor editável direto no app (sem precisar recompilar).
- Cadastro e edição de rotas com inversão rápida (`⇄`), **ida e volta**, adicionar e **remover** datas, hospedagem, shows e preço-alvo.
- Gráfico nativo de evolução de preço (**Swift Charts**), botão "Atualizar preços agora", link direto para Google Voos e notificações locais reais para novos alertas + lembretes diários opcionais (8h30 e 20h30).
- Testes unitários `XCTest` (`ios/Tests/SantiniFligthsTests.swift`).

---

## 1. Rodar o servidor

```bash
cd servidor
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env   # edite SERPAPI_KEY e APP_TOKEN (ou use DEMO_MODE=true)
set -a && source .env && set +a
uvicorn server:app --host 0.0.0.0 --port 8000
```

Ou via Docker:

```bash
cd servidor
cp .env.example .env
docker compose up -d --build
```

Acesse `http://IP_DO_SERVIDOR:8000` no Safari do iPhone para usar a versão PWA imediatamente ("Compartilhar" → "Adicionar à Tela de Início").

## 2. Rodar os testes do servidor

```bash
cd servidor
pip install -r requirements-dev.txt
pytest -v tests
```

## 3. Gerar o arquivo `.ipa` para iPhone 17 Pro Max e outros

> A compilação e assinatura de um `.ipa` exigem **macOS + Xcode** (não podem ser executadas em Linux). Você tem dois caminhos:

### Opção A — GitHub Actions (sem precisar de Mac!)
1. Suba esta pasta para um repositório no GitHub.
2. Abra a aba **Actions** → **Build Santini fligths (.ipa)** → **Run workflow**.
3. O workflow roda os testes Python, gera o projeto Xcode, executa os testes `XCTest` no simulador iPhone e disponibiliza o artifact `Santini-fligths-unsigned.ipa`.
4. Para instalar no iPhone 17 Pro Max:
   - **Sem conta paga**: instale o `.ipa` usando **AltStore** ou **Sideloadly** (gratuito, renova a cada 7 dias).
   - **Com Apple Developer Program ($99/ano)**: configure os secrets `APPLE_TEAM_ID`, `APPLE_CERT_P12_BASE64`, `APPLE_CERT_PASSWORD` e `APPLE_PROVISIONING_PROFILE_BASE64` e rode o workflow com `export_signed = true`.

### Opção B — Em um Mac com Xcode
```bash
cd ios
brew install xcodegen
xcodegen generate
open SantiniFligths.xcodeproj
```
No Xcode: **Signing & Capabilities** → selecione seu **Team** → conecte o iPhone 17 Pro Max → **Cmd+R**.

Para exportar o `.ipa` pela linha de comando (substitua `SEU_TEAM_ID`):
```bash
sed "s/SEU_TEAM_ID/SEU_TEAM_ID_REAL/g" ExportOptions.plist > build/ExportOptions.plist
xcodebuild -project SantiniFligths.xcodeproj -scheme SantiniFligths \
  -destination 'generic/platform=iOS' \
  -archivePath build/SantiniFligths.xcarchive \
  DEVELOPMENT_TEAM=SEU_TEAM_ID_REAL -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath build/SantiniFligths.xcarchive \
  -exportOptionsPlist build/ExportOptions.plist \
  -exportPath build/ipa -allowProvisioningUpdates
```

## Limites e observações
- Os preços vêm do Google Voos e Google Hotéis (via SerpApi).
- Cada data de voo consome cerca de 60 buscas/mês; hospedagem, cerca de 30/mês por rota.
- O "melhor dia para comprar" fica confiável após várias semanas de coleta.
- Fora da rede local, hospede o servidor com HTTPS (ex.: Railway, Render, Fly.io ou VPS com Caddy/Nginx).
