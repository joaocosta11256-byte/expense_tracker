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
- [x] **Bank Statement Import:** Import CSV bank statements with categorization rules, a preview to review every row, and duplicate detection
- [x] **Receipts:** Attach a photo or PDF to an entry, only ever served to its owner; photos lose their location and get a thumbnail
- [x] **Recurring Entries:** Monthly or yearly expenses and income (rent, salary, subscriptions) posted automatically by a Solid Queue job, with pause and resume
- [x] **Savings Goals:** Deposits and withdrawals per goal, with a projected date from the pace of the last three months and the monthly amount a target date needs
- [x] **Spending Insights:** A month compared with the average of the three before, the categories that rose the most, the share posted by recurring entries, unusual expenses and an end of month estimate

## Tech Stack

- **Backend:** Ruby 3.3.14, Rails 8.1
- **Database:** SQLite
- **Files:** Active Storage, with libvips (`ruby-vips`) for images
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
* Unit, integration and system tests (see Running Tests)
* Responsive dashboard with spending overview and budget tracking

## Getting Started

### Prerequisites

- Ruby 3.3.14, SQLite and libvips 8.13 or later (`apt install libvips`, `brew install vips`), **or** Docker

Without libvips the app still runs, but receipts can only be PDFs and some tests fail.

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
  bash -c "apt-get update && apt-get install -y --no-install-recommends libvips && bin/setup --skip-server && bin/rails tailwindcss:build && bin/dev"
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

## Importing a bank statement

Upload a CSV file under Import, say which columns hold the date, description and amount, review the rows and confirm. Try it with the invented [`docs/sample-statement.csv`](docs/sample-statement.csv).

- **Limits:** 1 MB, 2000 lines, 30 columns, 3 imports waiting and 10 uploads per 10 minutes per user. Descriptions of at most 255 characters. An unconfirmed statement can't be opened after 24 hours, and an hourly job deletes it.
- **Formats:** `;`, `,` or tab as delimiter; UTF-8 or Windows-1252; dates as `yyyy-mm-dd` or day first (`dd/mm/yyyy`, `dd-mm-yyyy`, `dd.mm.yyyy`); `1.234,56` or `1,234.56`; one signed amount column or a debit and a credit column. These are common conventions chosen for this project, not checked against any bank's documentation.
- **Left out by default:** rows already imported, and rows that look like something a recurring entry already posted (same amount and type, within 3 days). Either can be included by hand. Identical rows are counted, so two real purchases stay two. Entries you typed in by hand are not matched, so check the preview for purchases you have already recorded.

## Receipts

Every entry can have one receipt, attached on the entry's page. A new one replaces it, and deleting the entry or its category deletes it.

- **Files:** JPEG, PNG, WebP or PDF, at most 10 MB, and 20 uploads per 10 minutes per user. The type is read from the content; the file's name and the type the browser sends are ignored. The original name is not kept.
- **Access:** Active Storage's own routes serve a file to anyone who has its URL, so they are turned off (`draw_routes = false`). `ReceiptsController` is the only way to a receipt and looks it up through the signed-in user.
- **Storage:** files are kept unencrypted in `storage/`, like the entries in the database, so protecting a stolen disk is up to disk encryption.
- **Photos:** re-encoded on upload with libvips, turned upright and reduced to 3000 pixels on the longest side. The location, phone model and other metadata are dropped, and the original is not kept. Images over 50 megapixels are rejected from their header, before anything is decoded, JPEGs with more than 100 scans are rejected too, and each server process re-encodes one image at a time. The 10 MB limit is for the upload: a noisy PNG can come out a little larger. PDFs are kept as uploaded, metadata included, and have no thumbnail: making one would mean parsing untrusted PDFs on the server.

## Spending insights

Open them with the Insights button on the dashboard. Everything is worked out by the app when the page loads, from the signed-in user's own entries; nothing is stored or sent anywhere.

- **Period:** the current month is compared up to today with the same days of the months before (all of February when today is the 30th of March). Past months, and the last day of the current one, are compared whole. Entries dated after today don't count as spent. "Today" follows the app's time zone, UTC.
- **Average:** taken over the three months before. A month without any expense is left out, because it is more likely unrecorded than free, and so is the month of the first entry unless it starts on the 1st. At least two months must be left. The page names the months it used.
- **Categories that rose the most:** up to three, each at least 20% and 10 € over its average. There is no percentage when the average is zero.
- **Recurring share:** counts what recurring entries posted, even if the recurring entry itself was deleted since. Regular expenses typed in or imported are not included.
- **Unusual expenses:** up to five, each at least 20 € and three times the median of its category in the six months before. The median hardly moves when one past expense was huge. Categories with fewer than five expenses in those months, and what recurring entries posted, are not checked.
- **End of month estimate:** only for the current month, before its last day: what was spent so far plus the average spent after this day in the months compared. A daily average times the days left would count a rent paid on the 1st over and over. If more than that average is already recorded for later in the month, the recorded amount is used. A recurring entry still to be posted this month only counts through what was spent in those months.
- **Deleted categories:** deleting a category deletes its entries, so past totals and averages change too.

## Project Structure

- `app/models/` - Active Record models (User, Session, Category, Entry, RecurringEntry, SavingsGoal, SavingsContribution, CategorizationRule, Import, ImportRow, RecoveryCode), plain Ruby objects (Dashboard, SpendingInsights, SavingsProjection, the `Statement` parsers, the import preview and confirmation) and the password policy and two-factor concerns
- `app/controllers/` - Controllers for entries, receipts, categories and the dashboard, plus sign in, sign up, password reset, emailed sign-in links and two-factor authentication
- `app/jobs/` - Background jobs; `config/recurring.yml` has their schedule
- `app/views/` - ERB templates styled with Tailwind
- `app/javascript/` - JavaScript entry point (Turbo, Stimulus controllers and Chart.js via importmap)
- `test/` - Minitest model, controller, integration and system tests with fixtures
- `db/` - Database migrations and seed data

## Next Steps

- [ ] Richer Hotwire interactions and an English-only interface
- [x] Recurring entries with background jobs
- [x] Bank statement (CSV) import with categorization rules
- [x] Receipt attachments
- [x] Savings goals
- [x] Spending insights

## License

This is a personal portfolio project.
