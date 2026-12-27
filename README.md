# 7-Zip para macOS (GUI)

Interface gráfica nativa para macOS que usa o `7z` de linha de comando
(p7zip via Homebrew), com visual e fluxo próximos ao 7-Zip do Windows.

> **Pré-requisito: é necessário ter o [Homebrew](https://brew.sh) instalado na
> máquina.** Se o `7z` (p7zip) não for encontrado ao abrir, o app pergunta se
> deseja instalá-lo via Homebrew (`brew install p7zip`) — exige conexão com a
> internet. Sem Homebrew, instale-o primeiro pelo site oficial.

![Arquitetura](https://img.shields.io/badge/macOS-Apple%20Silicon%20%2B%20Intel%20(universal)-blue) ![7z](https://img.shields.io/badge/requer-Homebrew%20%2B%20p7zip-green)

## Funcionalidades

- **Gerenciador de arquivos** estilo 7zFM: toolbar (Adicionar, Extrair, Testar, Copiar, Mover, Excluir), barra de caminho, histórico, busca e lista com ícone/tamanho/data/tipo. Suporta arrastar arquivos para a janela.
- **Adicionar ao Arquivo** configurável: formato (7z, zip, tar, gzip, bzip2, xz, wim), nível de compressão, método, dicionário, palavra, bloco sólido, threads, divisão em volumes, modo de atualização, parâmetros livres, senha e criptografia de nomes (`-mhe=on`), com prévia do comando executado.
- **Navegar dentro do arquivo compactado** sem descompactar: ao abrir um arquivo, o conteúdo é listado (nome, tamanho, compactado, data, método, criptografado, campo de senha). Permite extrair tudo, só os itens selecionados, testar, e abrir um item com duplo clique. Em `.tar.gz`/`.tgz` ele desce automaticamente para dentro do `.tar`.
- **Menu do botão direito no Finder** (Serviços/Ações Rápidas): *Adicionar ao Arquivo…*, *Comprimir para .7z*, *Comprimir para .zip*, *Extrair Aqui*, *Extrair para Pasta* (cria uma pasta com o nome do arquivo compactado e coloca o conteúdo dentro) e *Testar Arquivo*, via uma extensão FinderSync embutida no app.
- **Tela de progresso**: barra e percentual, arquivo atual, log sequencial do percentual, tempo decorrido, estimativa do restante, botões **Pausar/Continuar** (para o processo real do `7z`) e **Cancelar**.
- **Idioma**: português (Brasil) por padrão e inglês, em Ajustes (`⌘,`) no menu do app.

Formatos suportados = os que o seu `7z` instalado lista/extrai (`7z l`, `7z x`, `7z t`).

## Requisitos

- macOS 14 ou superior, em Apple Silicon **ou Intel** (o `.app` é um binário
  universal arm64 + x86_64 — o mesmo download funciona nos dois)
- **Homebrew instalado na máquina** (https://brew.sh) — necessário para o app
  instalar o motor `7z` caso ele não exista. Se o p7zip não for encontrado na
  abertura, o app oferece instalar via Homebrew (`brew install p7zip`, exige
  internet); se preferir instalar manualmente antes, rode `brew install p7zip`.
- Command Line Tools do Xcode (`xcode-select --install`) — **não** precisa do Xcode completo.

## Instalar

### Opção 1 — Baixar o `.app` pronto (sem compilar)

Baixe **`7-Zip-macOS.zip`** na página de
[Releases](https://github.com/ojoues/7ZipMac/releases/latest), descompacte,
arraste `7-Zip.app` para `/Applications` e abra-o com **clique direito → Abrir**
na primeira vez (o app tem assinatura ad-hoc local; o Gatekeeper pode avisar).

Para ativar as opções no menu do botão direito do Finder, rode na pasta descompactada:

```bash
./install.sh
```

### Opção 2 — Compilar do código-fonte

```bash
git clone https://github.com/ojoues/7ZipMac.git
cd 7ZipMac
./build.sh
```

O `build.sh` compila o app em SwiftUI, instala em `/Applications/7-Zip.app`
(assinatura ad-hoc local), registra a extensão do Finder e instala as Ações
Rápidas em `~/Library/Services`. Para compilar sem instalar os serviços:
`NO_INSTALL=1 ./build.sh`.

## Estrutura

| Arquivo | Descrição |
|---|---|
| `main.swift` | App SwiftUI (gerenciador, diálogos, progresso, navegador de arquivos, ajustes de idioma) |
| `FinderSync.swift` | Extensão FinderSync (menu de contexto do Finder) |
| `make_workflows.py` | Gera as Ações Rápidas/Serviços do Finder |
| `build.sh` / `install.sh` | Compilação, instalação em `/Applications` e registro dos serviços |
| `Localizable/pt-BR.lproj/` | Traduções da interface |
| `make_icon.py` | Gera o ícone do app |

## Notas

- O app localiza automaticamente o binário real do `7z` (inclusive o de
  `/opt/homebrew/Cellar/p7zip/.../lib/p7zip/7z`, ignorando o script wrapper) —
  é ele que recebe os sinais de pausa.
- A assinatura é ad-hoc: funcional em qualquer Mac local, mas sem notarização
  da Apple.
