# Expense Tracker

A personal finance management application built with Rails 8.1, featuring CSV export, monthly budgets, expense filtering, and an earthy futuristic design.

## Features

- [x] **CSV Export:** Export filtered expenses to CSV with support for monthly archives (`entries.csv` / `entries-YYYY-MM.csv`)
- [x] **Monthly Filtering:** Filter expenses by month on Entries listing and Dashboard (Dashboard defaults to current month)
- [x] **Monthly Reports:** Generate monthly expense reports with daily breakdown charts
- [x] **Budget Alerts:** Set and monitor monthly budget limits per expense category with progress bars (green <80%, amber 80-99%, red ≥100%)
- [x] **Daily Expenses Chart:** Visual breakdown of daily expenses using column charts
- [x] **EUR Currency Formatting:** Proper currency display ("25.50 €")
- [ ] **Bank Integration:** Connect to bank accounts for automatic transaction import
- [ ] **Recurring Expenses:** Setup and track recurring expense categories

## Tech Stack

- **Backend:** Ruby 3.3.5, Rails 8.1.3
- **Database:** SQLite
- **Frontend:** Tailwind CSS (via tailwindcss-rails), Hotwire (Turbo + Stimulus), importmap
- **Testing:** Minitest with fixtures
- **Design:** Earthy futuristic palette (sand, pine, bark) with glass navbar and 3D cards

## Skills Demonstradas

- [x] **Rails Full-Stack:** Models, Controllers, Views, Routing, Active Record ORM
- [x] **Database Design:** Schema design with proper relationships and constraints
- [x] **CSS/Responsive Design:** Tailwind CSS v4 with responsive layouts and custom components
- [x] **JavaScript/Interactivity:** Stimulus controllers for dynamic UI interactions
- [x] **Data Visualization:** Chartkick for daily expense charts and trend analysis
- [x] **CSV Processing:** Data export and formatting
- [x] **Testing:** Testes de modelos, controllers e helpers com minitest e fixtures (TDD)

## Estado Atual

The application includes:
* Entry model with associations to categories and users
* Category budgeting with monthly limits and visual progress indicators
* Filtros mensais, exportação CSV, orçamentos por categoria e redesign visual (paleta bege/verde/castanho) implementados com TDD
* Complete test suite with 31 tests (0 failures)
* Responsive dashboard with expense overview and budget tracking

## Getting Started

### Prerequisites

- Ruby 3.3.5
- Rails 8.1.3
- Node.js (for JavaScript bundling)

### Setup

1. Clone the repository
```bash
git clone <repository-url>
cd expense_tracker
```

2. Install dependencies
```bash
bundle install
```

3. Setup database
```bash
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
```

4. Start the development server
```bash
./bin/dev
```

The application will be available at `http://localhost:3000`

### Running Tests

Execute the full test suite:
```bash
bin/rails test
```

## Project Structure

- `app/models/` - Active Record models (Entry, Category, User)
- `app/controllers/` - Action controllers for Entries and Categories
- `app/views/` - ERB templates with Tailwind styling
- `app/javascript/` - Stimulus controllers
- `test/` - Minitest unit and integration tests with fixtures
- `db/` - Database migrations and seed data

## Próximos Passos

- [ ] User authentication and multi-user support
- [ ] Mobile app version (React Native or similar)
- [ ] Advanced analytics and spending trends
- [ ] Export to PDF reports
- [ ] API endpoints for third-party integrations

## License

This project is a personal portfolio project.
