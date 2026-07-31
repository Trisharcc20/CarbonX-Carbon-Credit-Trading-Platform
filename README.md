# CarbonX — Carbon Credit Trading Platform

A database-focused final-year/portfolio project built with **MySQL, SQL triggers,
Python and Streamlit**. It models verified sustainability projects, issued carbon
credits, company holdings, trades, payments, government audits, certificates and
downloadable management reports.

## Main database tables

1. `companies`
2. `carbon_credits`
3. `transactions`
4. `projects`
5. `government_agencies`
6. `government_audits`
7. `certificates`
8. `payments`
9. `reports`
10. `system_audit_log`

## Automated database logic

- Credits can be issued only for a verified project.
- Initial credits must belong to the project developer.
- A seller cannot sell more credits than it owns.
- Buyer and seller must be different active companies.
- Transaction total must equal quantity × unit price.
- On a completed trade:
  - seller's source credit quantity is reduced;
  - a new credit lot is created for the buyer;
  - seller balance is reduced;
  - buyer balance is increased by the credit-insert trigger;
  - a system audit record is created.
- Payment must exactly match the transaction value.

## Project structure

```text
carbon_credit_trading_platform/
├── app.py
├── db.py
├── requirements.txt
├── .env.example
├── .gitignore
└── sql/
    ├── 01_schema.sql
    ├── 02_triggers.sql
    ├── 03_sample_data.sql
    └── 04_views_and_queries.sql
```

## 1. Install MySQL

Install MySQL Server and MySQL Workbench. During installation, remember the
root password.

## 2. Create the database

Open MySQL Workbench and run these files in order:

```text
sql/01_schema.sql
sql/02_triggers.sql
sql/03_sample_data.sql
sql/04_views_and_queries.sql
```

You can also use Command Prompt:

```bash
mysql -u root -p < sql/01_schema.sql
mysql -u root -p carbon_credit_platform < sql/02_triggers.sql
mysql -u root -p carbon_credit_platform < sql/03_sample_data.sql
mysql -u root -p carbon_credit_platform < sql/04_views_and_queries.sql
```

## 3. Create a Python environment

Windows Command Prompt:

```bat
cd carbon_credit_trading_platform
py -m venv .venv
.venv\Scripts\activate
python -m pip install --upgrade pip
pip install -r requirements.txt
```

## 4. Configure the database

Copy `.env.example` to `.env`:

```bat
copy .env.example .env
```

Edit `.env`:

```env
DB_HOST=localhost
DB_PORT=3306
DB_NAME=carbon_credit_platform
DB_USER=root
DB_PASSWORD=YOUR_REAL_MYSQL_PASSWORD
```

Do not upload `.env` to GitHub.

## 5. Run Streamlit

```bat
streamlit run app.py
```

If the `streamlit` command is not recognized:

```bat
python -m streamlit run app.py
```

The browser normally opens at:

```text
http://localhost:8501
```

## Recommended demonstration flow

1. Open Dashboard and show KPIs.
2. Register a buyer or developer company.
3. Create a sustainability project.
4. Verify it under Audits & Certificates.
5. Issue credits for the verified project.
6. Complete a trade.
7. Show changed company balances.
8. Open Reports → Trigger-generated audit log.
9. Run `SHOW TRIGGERS FROM carbon_credit_platform;` in Workbench.

## Deployment

A Streamlit app should normally be deployed to Streamlit Community Cloud rather
than Vercel. The database cannot remain on your local computer when the app is
public. Use a cloud MySQL provider and store its credentials in Streamlit
Community Cloud secrets.

Example `.streamlit/secrets.toml` used locally:

```toml
[mysql]
host = "your-cloud-host"
port = 3306
database = "carbon_credit_platform"
user = "your-cloud-user"
password = "your-cloud-password"
```

In Streamlit Community Cloud, add the same values through the app's Secrets
settings; do not commit this file.

## Important hosting note

The SQL scripts use MySQL triggers. Therefore, choose a hosted MySQL service
that permits `CREATE TRIGGER`. Some free database plans restrict triggers,
connections or sleeping databases. Verify the provider's current limits before
deployment.
