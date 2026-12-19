# Expense Tracker

A personal finance management application built with Rails 8.1, featuring user accounts with mandatory two-factor authentication, CSV export, monthly budgets, expense filtering, and a futuristic design with an earthy palette.

## Features

- [x] **Accounts:** Sign up, sign in and password reset; every user only ever sees their own categories and entries
- [x] **Two-Factor Authentication:** Mandatory TOTP codes from an authenticator app, with single-use recovery codes
- [x] **Account Protection:** Rate limiting, a one-time emailed sign-in link instead of a lockout after repeated failed sign ins, expiring sessions and a strict Content-Security-Policy
- [x] **CSV Export:** Export filtered entries to CSV with monthly archive support (`entries.csv` / `entries-YYYY-MM.csv`)
- [x] **Monthly Filtering:** Filter entries by month on the Entries listing and the Dashboard (Dashboard defaults to the current month)
- [x] **Monthly Reports:** Monthly expense overviews with daily breakdown charts
- [x] **Budget Alerts:** Set and track monthly budget limits per expense category with progress bars (green <80%, amber 80-99%, red ≥100%)
- [x] **Daily Expenses Chart:** Visual daily spending breakdown using column charts
- [x] **EUR Formatting:** Proper currency display ("25.50 €")
- [ ] **Bank Statement Import:** Import CSV bank statements with automatic categorization rules
- [x] **Recurring Entries:** Monthly or yearly expenses and income (rent, salary, subscriptions) posted automatically by a Solid Queue job, with pause and resume
- [x] **Savings Goals:** Deposits and withdrawals per goal, with a projected date from the pace of the last three months and the monthly amount a target date needs

## Tech Stack

- **Backend:** Ruby 3.3.14, Rails 8.1
- **Database:** SQLite
- **Background jobs:** Solid Queue with its own SQLite database, running inside Puma in development
- **Frontend:** Tailwind CSS v4 (via tailwindcss-rails), Hotwire (Turbo + Stimulus), importmap
- **Authentication:** Rails 8 authentication generator, TOTP via `rotp` and `rqrcode`, Active Record Encryption for 2FA secrets
- **Testing:** Minitest with fixtures, system tests with headless Chrome
- **Design:** Futuristic earthy palette (beige, dark green, dark brown) with a glass navbar and 3D cards

## Skills Demonstrated

- [x] **Full-Stack Rails:** Models, Controllers, Views, Routing, Active Record ORM
- [x] **Database Design:** Schema design with proper relationships and constraints
- [x] **Security:** Per-user data scoping, mandatory 2FA, rate limiting, session expiry, CSP and a NIST-style password policy
- [x] **CSS/Responsive Design:** Tailwind CSS v4 with responsive layouts and custom design tokens
- [x] **JavaScript/Interactivity:** Hotwire (Turbo for navigation, small Stimulus controllers for interactivity)
- [x] **Data Visualization:** Chartkick charts for daily expenses and trend analysis
- [x] **CSV Processing:** Data export and formatting
- [x] **Testing:** Model, controller, integration and system tests with Minitest and fixtures (TDD)

## Current State

The application includes:

* User accounts with mandatory two-factor authentication
* Entry model with category associations, scoped per user
* Category budgeting with monthly limits and visual progress indicators
* Monthly filters, CSV export, per-category budgets, and a visual redesign (beige/green/brown palette), all implemented with TDD
* Full test suite with 246 tests and 17 system tests (0 failures)
* Responsive dashboard with spending overview and budget tracking

## Getting Started

### Prerequisites

- Ruby 3.3.14 and SQLite, **or** Docker

### Setup

1. Clone the repository
```bash
git clone <repository-url>
cd expense_tracker
```

2. Install dependencies, create the database (with demo data) and build the CSS
```bash
bin/setup --skip-server
bin/rails tailwindcss:build
```

3. Start the development server
```bash
bin/dev
```

The application will be available at `http://localhost:3000`

No API keys or secret files are needed: in development, Rails generates a local secret in `tmp/local_secret.txt` (gitignored) and the encryption keys are derived from it.

#### With Docker (no local Ruby)

```bash
docker run --rm -it -p 3000:3000 -e BINDING=0.0.0.0 -v "$PWD:/app" -w /app ruby:3.3.14 \
  bash -c "bin/setup --skip-server && bin/rails tailwindcss:build && bin/dev"
```

### Demo account

Sign in with `demo@example.com` / `sunny-ledger-garden` (created by the seeds, development only). On the first sign in you will be asked to set up two-factor authentication with any authenticator app (Google Authenticator, 1Password, Authy...). Keep the recovery codes it shows you.

Emails sent in development (password resets, sign-in links) are not delivered: open `http://localhost:3000/letter_opener` to read them.

### Running Tests

Run the full test suite:
```bash
bin/rails test
```

Run the system tests (needs Chrome or Chromium):
```bash
bin/rails test:system
```

## Project Structure

- `app/models/` - Active Record models (User, Session, Category, Entry, RecurringEntry, SavingsGoal, SavingsContribution, RecoveryCode), plain Ruby objects (Dashboard, SavingsProjection) and the password policy and two-factor concerns
- `app/controllers/` - Controllers for entries, categories and the dashboard, plus sign in, sign up, password reset, emailed sign-in links and two-factor authentication
- `app/jobs/` - Background jobs; `config/recurring.yml` has their schedule
- `app/views/` - ERB templates styled with Tailwind
- `app/javascript/` - JavaScript entry point (Turbo, Stimulus controllers and Chart.js via importmap)
- `test/` - Minitest model, controller, integration and system tests with fixtures
- `db/` - Database migrations and seed data

## Next Steps

- [ ] Richer Hotwire interactions and an English-only interface
- [x] Recurring entries with background jobs
- [ ] Bank statement (CSV) import with categorization rules
- [ ] Receipt attachments
- [x] Savings goals
- [ ] Spending insights

## License

This is a personal portfolio project.
