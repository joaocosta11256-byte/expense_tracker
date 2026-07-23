# Expense Tracker

A personal finance management application built with Rails 8.1, featuring CSV export, monthly budgets, expense filtering, and a futuristic design with an earthy palette.

## Features

- [x] **CSV Export:** Export filtered entries to CSV with monthly archive support (`entries.csv` / `entries-YYYY-MM.csv`)
- [x] **Monthly Filtering:** Filter entries by month on the Entries listing and the Dashboard (Dashboard defaults to the current month)
- [x] **Monthly Reports:** Monthly expense overviews with daily breakdown charts
- [x] **Budget Alerts:** Set and track monthly budget limits per expense category with progress bars (green <80%, amber 80-99%, red ≥100%)
- [x] **Daily Expenses Chart:** Visual daily spending breakdown using column charts
- [x] **EUR Formatting:** Proper currency display ("25.50 €")
- [ ] **Bank Integration:** Connect to bank accounts for automatic transaction import
- [ ] **Recurring Expenses:** Set up and track recurring expense categories

## Tech Stack

- **Backend:** Ruby 3.3.5, Rails 8.1.3
- **Database:** SQLite
- **Frontend:** Tailwind CSS v4 (via tailwindcss-rails), Hotwire (Turbo), importmap
- **Testing:** Minitest with fixtures
- **Design:** Futuristic earthy palette (beige, dark green, dark brown) with a glass navbar and 3D cards

## Skills Demonstrated

- [x] **Full-Stack Rails:** Models, Controllers, Views, Routing, Active Record ORM
- [x] **Database Design:** Schema design with proper relationships and constraints
- [x] **CSS/Responsive Design:** Tailwind CSS v4 with responsive layouts and custom design tokens
- [x] **JavaScript/Interactivity:** Hotwire (Turbo) for dynamic navigation without custom JavaScript
- [x] **Data Visualization:** Chartkick charts for daily expenses and trend analysis
- [x] **CSV Processing:** Data export and formatting
- [x] **Testing:** Model, controller, and helper tests with minitest and fixtures (TDD)

## Current State

The application includes:

* Entry model with category associations
* Category budgeting with monthly limits and visual progress indicators
* Monthly filters, CSV export, per-category budgets, and a visual redesign (beige/green/brown palette), all implemented with TDD
* Full test suite with 32 tests (0 failures)
* Responsive dashboard with spending overview and budget tracking

## Getting Started

### Prerequisites

- Ruby 3.3.5
- SQLite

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

3. Set up the database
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

Run the full test suite:
```bash
bin/rails test
```

## Project Structure

- `app/models/` - Active Record models (Entry, Category)
- `app/controllers/` - Action controllers for Entries and Categories
- `app/views/` - ERB templates styled with Tailwind
- `app/javascript/` - JavaScript entry point (Turbo + Chart.js via importmap)
- `test/` - Minitest unit and integration tests with fixtures
- `db/` - Database migrations and seed data

## Next Steps

- [ ] User authentication and multi-user support
- [ ] Mobile app version (React Native or similar)
- [ ] Advanced analytics and spending trends
- [ ] PDF report export
- [ ] API endpoints for third-party integrations

## License

This is a personal portfolio project.
