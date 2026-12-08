# Patrion — Investimentos e Patrimônio

## Baixar

<p align="center">
  <a href="https://github.com/LuccaBueno/patrion/releases/latest/download/Patrion-instalador.exe">
    <img alt="Baixar o Patrion" src="https://img.shields.io/badge/BAIXAR%20O%20PATRION-WINDOWS%2010%20E%2011-1F6B4F?style=for-the-badge&labelColor=0F1113&logo=windows&logoColor=C9A86A">
  </a>
</p>

Página de apresentação: **https://luccabueno.github.io/patrion/**

1. Clique no botão acima para baixar o `Patrion-instalador.exe`.
2. Abra o arquivo baixado. Se aparecer "O Windows protegeu o computador", clique em **Mais informações** > **Executar assim mesmo**.
3. Siga o instalador e abra o Patrion pelo Menu Iniciar.

> **Atenção:** não baixe "Source code (zip)" nem "Source code (tar.gz)": é o código-fonte para programadores, não o app.

Outras versões e o ZIP portátil ficam em [Releases](https://github.com/LuccaBueno/patrion/releases).

## Sobre

Aplicativo desktop pessoal para Windows 10 e 11 que registra, acompanha, analisa e simula investimentos. Os dados ficam no computador e são sincronizados entre PCs por arquivo (`.invsave`), sem servidor.

> Auxílio ao controle de investimentos; não é recomendação nem substitui contador. O app não é corretora e não executa ordens. Simulações e projeções são sempre hipotéticas.

### Funcionalidades

- **Carteira:** ações, FIIs, ETFs, BDRs, renda fixa, Tesouro Direto, ativos no exterior e criptomoedas, em várias corretoras e contas. Preço médio, cotação com fonte, data e tipo, e importação das negociações e da movimentação da B3.
- **Painel e evolução patrimonial:** patrimônio, total aplicado, ganho total e do dia, lucro realizado, rentabilidade (TIR/MWR e TWR), comparação com CDI, Ibovespa e IPCA, risco e distribuição por ativo, classe, setor e custodiante.
- **Proventos:** dividendos, JCP, rendimentos de FII e juros por mês e por ano, renda sobre o patrimônio e próximos pagamentos anunciados.
- **Imposto de Renda:** Bens e Direitos em 31/12 prontos para copiar, rendimentos por fonte pagadora, apuração mensal de renda variável com DARF, IRRF e prejuízos a compensar, e exterior. Exporta em CSV e PDF.
- **Simulações:** carteiras hipotéticas, backtest, projeções e simuladores, separados da carteira real.
- **Sincronização por arquivo:** use em dois ou mais PCs com o arquivo de save `.invsave` (pendrive, pasta na nuvem que você já usa), com senha opcional. Sem servidor.
- **Dados só no seu PC:** sem cadastro; backups automáticos e manuais, restauração e bloqueio opcional (senha, Windows Hello e banco criptografado).
- **Cotações automáticas** de fontes públicas (B3, Banco Central, Tesouro, CVM e outras), sempre com a fonte e a data. Sem dado, o app mostra "indisponível".
- **Atualização com um clique:** "Atualizar agora" faz o backup, instala a versão nova e reabre o app sozinho.

### Telas

Capturas com dados fictícios (empresas, valores e proventos inventados).

| Painel | Carteira |
|---|---|
| ![Painel com a evolução patrimonial](docs-site/img/painel.png) | ![Carteira](docs-site/img/carteira.png) |
| **Proventos** | **Imposto de Renda** |
| ![Proventos por mês](docs-site/img/proventos.png) | ![Bens e Direitos](docs-site/img/imposto-de-renda.png) |

Estado atual do desenvolvimento em `docs/PROGRESS.md`; histórico em `CHANGELOG.md`.

## Documentação

| Arquivo | Conteúdo |
|---|---|
| `docs/SPEC.md` | Especificação e fases |
| `docs/DECISIONS.md` | Decisões técnicas |
| `docs/ARQUITETURA.md` | Camadas e organização do código |
| `docs/BANCO.md` | Modelo de dados |
| `docs/FORMULAS.md` | Fórmulas financeiras |
| `docs/SINCRONIZACAO.md` | Arquivo de save, HLC e regras da mesclagem |
| `docs/BACKUP.md` | Backup, restauração e procedimento de recuperação |
| `docs/BLOQUEIO.md` | Bloqueio do app, chaves, chave de recuperação e senha do arquivo de save |
| `docs/FONTES_DE_DADOS.md` | Provedores de dados avaliados |
| `docs/DESENVOLVIMENTO.md` | Ambiente, comandos, migrações e CI |
| `docs/DISTRIBUICAO.md` | Instalador, versão portátil, Releases, atualizações e testes de instalação |
| `docs/SOLUCAO_DE_PROBLEMAS.md` | Problemas comuns de instalação, `.invsave`, atualizações e dados |
| `docs/PROGRESS.md` | Estado atual |
| `docs-site/` | Página de apresentação (GitHub Pages) |
| `CHANGELOG.md` | Histórico de versões |

## Instalação

Baixe o instalador (`Patrion-X.Y.Z-instalador.exe`) ou o ZIP portátil na página de [Releases](https://github.com/LuccaBueno/patrion/releases). Windows 10 ou 11, 64 bits. O app não é assinado: o SmartScreen pede "Mais informações" > "Executar assim mesmo". Para atualizar, use **Atualizar agora** (Configurações > Sobre ou o aviso de versão nova no Início); também dá para fechar o app e executar o instalador da versão nova. Os dados ficam onde estão. Detalhes em `docs/DISTRIBUICAO.md`.

## Desenvolvimento

Requisitos: Windows 10/11 x64, Flutter 3.47.7 (stable), Visual Studio 2022 com "Desenvolvimento para desktop com C++" e o **Modo de Desenvolvedor do Windows ligado** (o build com plugins exige links simbólicos). Detalhes em `docs/DESENVOLVIMENTO.md`.

```powershell
flutter pub get
dart run build_runner build
dart format .
flutter analyze
flutter test
flutter run -d windows
flutter build windows --release
```

## Onde ficam os dados

- Banco, backups e logs: `%APPDATA%\Patrion\` (logs em `logs\patrion.log`)
- Backups em `%APPDATA%\Patrion\backups\`: automáticos antes de atualizar o formato do banco, de importar um save e de restaurar, e manuais em Configurações > Backup (`docs/BACKUP.md`)
- Sincronização entre computadores pelo arquivo de save `.invsave`, sem servidor, com senha opcional (`docs/SINCRONIZACAO.md`)
- Bloqueio opcional (Configurações): banco criptografado com SQLCipher, senha, Windows Hello, bloqueio por inatividade e chave de recuperação (`docs/BLOQUEIO.md`)
- Cache descartável (arquivos baixados): `%LOCALAPPDATA%\Patrion\cache\`

Esses dados ficam fora da pasta de instalação e sobrevivem a atualização e desinstalação. Para usar outra pasta: `patrion.exe --data-dir <pasta> --cache-dir <pasta>`.
