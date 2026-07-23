# Gestor de Despesas

Uma aplicação pessoal de gestão financeira construída com Rails 8.1, com suporte para exportação CSV, orçamentos mensais, filtragem de despesas e um design futurista com paleta natural.

## Funcionalidades

- [x] **Exportação CSV:** Exportar despesas filtradas para CSV com suporte para arquivos mensais (`entries.csv` / `entries-YYYY-MM.csv`)
- [x] **Filtragem Mensal:** Filtrar despesas por mês na listagem de Entries e no Dashboard (Dashboard utiliza mês atual por predefinição)
- [x] **Relatórios Mensais:** Gerar relatórios mensais de despesas com gráficos de desagregação diária
- [x] **Alertas de Orçamento:** Definir e monitorizar limites de orçamento mensais por categoria de despesa com barras de progresso (verde <80%, âmbar 80-99%, vermelho ≥100%)
- [x] **Gráfico de Despesas Diárias:** Desagregação visual de despesas diárias usando gráficos de colunas
- [x] **Formatação EUR:** Exibição adequada de moeda ("25.50 €")
- [ ] **Integração Bancária:** Conectar a contas bancárias para importação automática de transações
- [ ] **Despesas Recorrentes:** Configurar e rastrear categorias de despesa recorrentes

## Stack Tecnológico

- **Backend:** Ruby 3.3.5, Rails 8.1.3
- **Base de Dados:** SQLite
- **Frontend:** Tailwind CSS (via tailwindcss-rails), Hotwire (Turbo + Stimulus), importmap
- **Testes:** Minitest com fixtures
- **Design:** Paleta natural futurista (bege, verde, castanho) com navbar glass e cartões 3D

## Competências Demonstradas

- [x] **Rails Full-Stack:** Modelos, Controladores, Vistas, Routing, ORM Active Record
- [x] **Design de Base de Dados:** Design de esquema com relacionamentos e restrições adequadas
- [x] **CSS/Design Responsivo:** Tailwind CSS v4 com layouts responsivos e componentes personalizados
- [x] **JavaScript/Interatividade:** Hotwire (Turbo) para navegação dinâmica sem JavaScript custom
- [x] **Visualização de Dados:** Chartkick para gráficos de despesas diárias e análise de tendências
- [x] **Processamento CSV:** Exportação e formatação de dados
- [x] **Testes:** Testes de modelos, controladores e helpers com minitest e fixtures (TDD)

## Estado Atual

A aplicação inclui:
* Modelo Entry com associações a categorias
* Orçamentação de categorias com limites mensais e indicadores visuais de progresso
* Filtros mensais, exportação CSV, orçamentos por categoria e redesign visual (paleta bege/verde/castanho) implementados com TDD
* Suite de testes completa com 31 testes (0 falhas)
* Dashboard responsivo com visão geral de despesas e rastreamento de orçamento

## Começar

### Pré-requisitos

- Ruby 3.3.5
- SQLite

### Configuração

1. Clonar o repositório
```bash
git clone <repository-url>
cd expense_tracker
```

2. Instalar dependências
```bash
bundle install
```

3. Configurar a base de dados
```bash
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
```

4. Iniciar o servidor de desenvolvimento
```bash
./bin/dev
```

A aplicação estará disponível em `http://localhost:3000`

### Executar Testes

Executar a suite de testes completa:
```bash
bin/rails test
```

## Estrutura do Projeto

- `app/models/` - Modelos Active Record (Entry, Category)
- `app/controllers/` - Controladores de Ação para Entries e Categories
- `app/views/` - Templates ERB com estilos Tailwind
- `app/javascript/` - Entry point JavaScript (Turbo + Chart.js via importmap)
- `test/` - Testes unitários e de integração Minitest com fixtures
- `db/` - Migrações de base de dados e dados de seed

## Próximos Passos

- [ ] Autenticação de utilizador e suporte para múltiplos utilizadores
- [ ] Versão de aplicação móvel (React Native ou similar)
- [ ] Análise avançada e tendências de gastos
- [ ] Exportação para relatórios PDF
- [ ] Endpoints de API para integrações de terceiros

## Licença

Este projeto é um projeto pessoal de portefólio.
