from datetime import date
from decimal import Decimal

import pandas as pd
import plotly.express as px
import streamlit as st
from mysql.connector import Error

from db import execute, fetch_all, fetch_one

st.set_page_config(
    page_title="CarbonX | Carbon Credit Trading",
    page_icon="🌍",
    layout="wide",
)

st.markdown(
    """
    <style>
    .main .block-container {padding-top: 1.4rem; padding-bottom: 3rem;}
    .hero {
        padding: 1.3rem 1.5rem;
        border-radius: 18px;
        background: linear-gradient(135deg, #123524 0%, #1f6f50 100%);
        color: white;
        margin-bottom: 1rem;
    }
    .hero h1 {margin: 0; font-size: 2rem;}
    .hero p {margin: .4rem 0 0; opacity: .9;}
    div[data-testid="stMetric"] {
        border: 1px solid rgba(128,128,128,.22);
        padding: 14px;
        border-radius: 14px;
    }
    </style>
    """,
    unsafe_allow_html=True,
)

st.markdown(
    """
    <div class="hero">
      <h1>CarbonX Trading Platform</h1>
      <p>Issue, verify, trade and audit carbon credits through a trigger-controlled MySQL database.</p>
    </div>
    """,
    unsafe_allow_html=True,
)


def dataframe(rows, *, currency_cols=None):
    df = pd.DataFrame(rows)
    if df.empty:
        st.info("No records found.")
        return df
    currency_cols = currency_cols or []
    for col in currency_cols:
        if col in df.columns:
            df[col] = pd.to_numeric(df[col], errors="coerce")
    st.dataframe(df, use_container_width=True, hide_index=True)
    return df


def dashboard():
    summary = fetch_one(
        """
        SELECT
          (SELECT COUNT(*) FROM companies WHERE status='ACTIVE') active_companies,
          (SELECT COALESCE(SUM(carbon_balance),0) FROM companies) credits_held,
          (SELECT COUNT(*) FROM transactions WHERE trade_status='COMPLETED') completed_trades,
          (SELECT COALESCE(SUM(total_amount),0) FROM transactions WHERE trade_status='COMPLETED') market_value,
          (SELECT COUNT(*) FROM projects WHERE verification_status='VERIFIED') verified_projects
        """
    )

    cols = st.columns(5)
    cols[0].metric("Active companies", int(summary["active_companies"]))
    cols[1].metric("Credits held", f'{float(summary["credits_held"]):,.2f} tCO₂e')
    cols[2].metric("Completed trades", int(summary["completed_trades"]))
    cols[3].metric("Market value", f'₹{float(summary["market_value"]):,.2f}')
    cols[4].metric("Verified projects", int(summary["verified_projects"]))

    left, right = st.columns(2)
    with left:
        st.subheader("Company carbon balances")
        rows = fetch_all(
            """
            SELECT company_name, company_type, carbon_balance
            FROM companies
            WHERE status='ACTIVE'
            ORDER BY carbon_balance DESC
            """
        )
        df = pd.DataFrame(rows)
        if not df.empty:
            df["carbon_balance"] = pd.to_numeric(df["carbon_balance"])
            fig = px.bar(
                df, x="company_name", y="carbon_balance",
                labels={"company_name": "Company", "carbon_balance": "Credits (tCO₂e)"}
            )
            st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("No company data.")

    with right:
        st.subheader("Project credit supply")
        rows = fetch_all(
            """
            SELECT p.project_name, p.project_type,
                   COALESCE(SUM(c.available_tons),0) available_tons
            FROM projects p
            LEFT JOIN carbon_credits c ON c.project_id=p.project_id
            GROUP BY p.project_id, p.project_name, p.project_type
            ORDER BY available_tons DESC
            """
        )
        df = pd.DataFrame(rows)
        if not df.empty:
            df["available_tons"] = pd.to_numeric(df["available_tons"])
            fig = px.pie(df, names="project_type", values="available_tons", hole=.45)
            st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("No project data.")

    st.subheader("Latest completed trades")
    dataframe(
        fetch_all(
            """
            SELECT t.transaction_id,
                   s.company_name seller,
                   b.company_name buyer,
                   t.quantity_tons,
                   t.price_per_ton,
                   t.total_amount,
                   t.trade_date
            FROM transactions t
            JOIN companies s ON s.company_id=t.seller_company_id
            JOIN companies b ON b.company_id=t.buyer_company_id
            WHERE t.trade_status='COMPLETED'
            ORDER BY t.transaction_id DESC
            LIMIT 10
            """
        ),
        currency_cols=["price_per_ton", "total_amount"],
    )


def companies_page():
    st.header("Companies")
    tab1, tab2 = st.tabs(["Company directory", "Register company"])

    with tab1:
        dataframe(
            fetch_all(
                """
                SELECT company_id, company_name, registration_number, company_type,
                       email, phone, carbon_balance, status, created_at
                FROM companies ORDER BY company_id DESC
                """
            )
        )

    with tab2:
        with st.form("company_form", clear_on_submit=True):
            name = st.text_input("Company name")
            reg = st.text_input("Registration number")
            company_type = st.selectbox(
                "Company type", ["BUYER", "SELLER", "BOTH", "PROJECT_DEVELOPER"]
            )
            email = st.text_input("Email")
            phone = st.text_input("Phone")
            submitted = st.form_submit_button("Register company", type="primary")
        if submitted:
            try:
                execute(
                    """
                    INSERT INTO companies
                    (company_name, registration_number, company_type, email, phone)
                    VALUES (%s,%s,%s,%s,%s)
                    """,
                    (name.strip(), reg.strip(), company_type, email.strip(), phone.strip()),
                )
                st.success("Company registered.")
            except Error as exc:
                st.error(f"Database error: {exc}")


def projects_page():
    st.header("Carbon reduction projects")
    tab1, tab2 = st.tabs(["Project catalogue", "Create project"])
    with tab1:
        dataframe(
            fetch_all(
                """
                SELECT p.project_id, p.project_name, p.project_type,
                       c.company_name developer, p.location,
                       p.estimated_reduction_tons, p.verification_status,
                       p.start_date, p.end_date
                FROM projects p
                JOIN companies c ON c.company_id=p.developer_company_id
                ORDER BY p.project_id DESC
                """
            )
        )
    with tab2:
        developers = fetch_all(
            """
            SELECT company_id, company_name FROM companies
            WHERE status='ACTIVE' AND company_type IN ('SELLER','BOTH','PROJECT_DEVELOPER')
            ORDER BY company_name
            """
        )
        options = {x["company_name"]: x["company_id"] for x in developers}
        with st.form("project_form", clear_on_submit=True):
            project_name = st.text_input("Project name")
            developer = st.selectbox("Developer company", list(options))
            project_type = st.selectbox(
                "Project type",
                ["REFORESTATION", "RENEWABLE_ENERGY", "METHANE_CAPTURE",
                 "ENERGY_EFFICIENCY", "WASTE_MANAGEMENT", "OTHER"],
            )
            location = st.text_input("Location")
            reduction = st.number_input("Estimated reduction (tCO₂e)", min_value=0.01)
            start = st.date_input("Start date")
            end = st.date_input("End date")
            submit = st.form_submit_button("Create project", type="primary")
        if submit:
            if end < start:
                st.error("End date must not be earlier than start date.")
            else:
                try:
                    execute(
                        """
                        INSERT INTO projects
                        (developer_company_id, project_name, project_type, location,
                         estimated_reduction_tons, start_date, end_date)
                        VALUES (%s,%s,%s,%s,%s,%s,%s)
                        """,
                        (options[developer], project_name, project_type, location,
                         reduction, start, end),
                    )
                    st.success("Project created and sent for verification.")
                except Error as exc:
                    st.error(f"Database error: {exc}")


def credits_page():
    st.header("Carbon credits")
    tab1, tab2 = st.tabs(["Credit inventory", "Issue verified credits"])

    with tab1:
        dataframe(
            fetch_all(
                """
                SELECT cc.credit_id, cc.serial_number, p.project_name,
                       c.company_name owner, cc.vintage_year,
                       cc.total_tons, cc.available_tons, cc.price_per_ton,
                       cc.credit_status, cc.issued_date
                FROM carbon_credits cc
                JOIN projects p ON p.project_id=cc.project_id
                JOIN companies c ON c.company_id=cc.owner_company_id
                ORDER BY cc.credit_id DESC
                """
            )
        )

    with tab2:
        projects = fetch_all(
            """
            SELECT p.project_id, p.project_name, p.developer_company_id,
                   p.estimated_reduction_tons
            FROM projects p WHERE p.verification_status='VERIFIED'
            ORDER BY p.project_name
            """
        )
        project_map = {x["project_name"]: x for x in projects}
        with st.form("credit_form", clear_on_submit=True):
            project_name = st.selectbox("Verified project", list(project_map))
            serial = st.text_input("Unique serial number")
            vintage = st.number_input("Vintage year", min_value=2000, max_value=2100, value=date.today().year)
            tons = st.number_input("Credits to issue (tCO₂e)", min_value=0.01)
            price = st.number_input("Reference price per ton (₹)", min_value=0.01)
            submit = st.form_submit_button("Issue credits", type="primary")
        if submit:
            project = project_map[project_name]
            try:
                execute(
                    """
                    INSERT INTO carbon_credits
                    (project_id, owner_company_id, serial_number, vintage_year,
                     total_tons, available_tons, price_per_ton)
                    VALUES (%s,%s,%s,%s,%s,%s,%s)
                    """,
                    (
                        project["project_id"], project["developer_company_id"],
                        serial, vintage, tons, tons, price
                    ),
                )
                st.success("Credits issued and company carbon balance updated automatically.")
            except Error as exc:
                st.error(f"Database error: {exc}")


def trading_page():
    st.header("Trade carbon credits")
    available = fetch_all(
        """
        SELECT cc.credit_id, cc.serial_number, cc.available_tons,
               cc.price_per_ton, cc.owner_company_id,
               c.company_name owner, p.project_name
        FROM carbon_credits cc
        JOIN companies c ON c.company_id=cc.owner_company_id
        JOIN projects p ON p.project_id=cc.project_id
        WHERE cc.credit_status='ACTIVE' AND cc.available_tons > 0
        ORDER BY cc.credit_id
        """
    )
    buyers = fetch_all(
        """
        SELECT company_id, company_name FROM companies
        WHERE status='ACTIVE' AND company_type IN ('BUYER','BOTH')
        ORDER BY company_name
        """
    )
    credit_map = {
        f'{x["serial_number"]} | {x["owner"]} | {x["available_tons"]} tCO₂e':
        x for x in available
    }
    buyer_map = {x["company_name"]: x["company_id"] for x in buyers}

    if not credit_map or not buyer_map:
        st.warning("Create active credits and buyer companies before trading.")
        return

    with st.form("trade_form", clear_on_submit=True):
        credit_label = st.selectbox("Credit batch", list(credit_map))
        buyer_name = st.selectbox("Buyer", list(buyer_map))
        selected = credit_map[credit_label]
        quantity = st.number_input(
            "Quantity (tCO₂e)",
            min_value=0.01,
            max_value=float(selected["available_tons"]),
            value=min(1.0, float(selected["available_tons"])),
        )
        price = st.number_input(
            "Price per ton (₹)",
            min_value=0.01,
            value=float(selected["price_per_ton"]),
        )
        payment_method = st.selectbox(
            "Payment method", ["BANK_TRANSFER", "UPI", "CARD", "OTHER"]
        )
        submit = st.form_submit_button("Complete trade", type="primary")

    if submit:
        if buyer_map[buyer_name] == selected["owner_company_id"]:
            st.error("Buyer and seller cannot be the same company.")
            return
        total = Decimal(str(quantity)) * Decimal(str(price))
        try:
            transaction_id = execute(
                """
                INSERT INTO transactions
                (credit_id, seller_company_id, buyer_company_id,
                 quantity_tons, price_per_ton, total_amount, trade_status)
                VALUES (%s,%s,%s,%s,%s,%s,'COMPLETED')
                """,
                (
                    selected["credit_id"], selected["owner_company_id"],
                    buyer_map[buyer_name], quantity, price, total
                ),
            )
            execute(
                """
                INSERT INTO payments
                (transaction_id, amount, payment_method, payment_status, paid_at)
                VALUES (%s,%s,%s,'SUCCESS',NOW())
                """,
                (transaction_id, total, payment_method),
            )
            st.success(
                f"Trade #{transaction_id} completed. Trigger updated credit ownership "
                "and both company balances."
            )
        except Error as exc:
            st.error(f"Trade rejected: {exc}")


def audits_page():
    st.header("Government audits and certificates")
    tab1, tab2, tab3 = st.tabs(["Audits", "Certificates", "Verify project"])

    with tab1:
        dataframe(
            fetch_all(
                """
                SELECT a.audit_id, a.entity_type, a.entity_id, a.audit_type,
                       a.audit_status, a.findings, a.audit_date,
                       g.agency_name
                FROM government_audits a
                LEFT JOIN government_agencies g ON g.agency_id=a.agency_id
                ORDER BY a.audit_id DESC
                """
            )
        )

    with tab2:
        dataframe(
            fetch_all(
                """
                SELECT cert.certificate_id, cert.certificate_number,
                       cert.certificate_type, c.company_name,
                       p.project_name, cert.issue_date, cert.expiry_date,
                       cert.certificate_status
                FROM certificates cert
                LEFT JOIN companies c ON c.company_id=cert.company_id
                LEFT JOIN projects p ON p.project_id=cert.project_id
                ORDER BY cert.certificate_id DESC
                """
            )
        )

    with tab3:
        pending = fetch_all(
            """
            SELECT project_id, project_name FROM projects
            WHERE verification_status='PENDING'
            ORDER BY project_name
            """
        )
        agencies = fetch_all(
            "SELECT agency_id, agency_name FROM government_agencies ORDER BY agency_name"
        )
        pmap = {x["project_name"]: x["project_id"] for x in pending}
        amap = {x["agency_name"]: x["agency_id"] for x in agencies}
        if not pmap or not amap:
            st.info("No pending project or government agency available.")
            return
        with st.form("verification_form", clear_on_submit=True):
            project = st.selectbox("Pending project", list(pmap))
            agency = st.selectbox("Auditing agency", list(amap))
            findings = st.text_area("Audit findings")
            decision = st.selectbox("Decision", ["VERIFIED", "REJECTED"])
            submit = st.form_submit_button("Record verification", type="primary")
        if submit:
            try:
                audit_status = "PASSED" if decision == "VERIFIED" else "FAILED"
                execute(
                    """
                    INSERT INTO government_audits
                    (agency_id, entity_type, entity_id, audit_type,
                     audit_status, findings, audit_date)
                    VALUES (%s,'PROJECT',%s,'VERIFICATION',%s,%s,CURDATE())
                    """,
                    (amap[agency], pmap[project], audit_status, findings),
                )
                execute(
                    "UPDATE projects SET verification_status=%s WHERE project_id=%s",
                    (decision, pmap[project]),
                )
                st.success(f"Project marked {decision}.")
            except Error as exc:
                st.error(f"Database error: {exc}")


def reports_page():
    st.header("Reports")
    report = st.selectbox(
        "Choose report",
        [
            "Trading ledger",
            "Company holdings",
            "Project performance",
            "Payments",
            "Trigger-generated audit log",
        ],
    )
    queries = {
        "Trading ledger": """
            SELECT t.transaction_id, s.company_name seller, b.company_name buyer,
                   cc.serial_number, t.quantity_tons, t.price_per_ton,
                   t.total_amount, t.trade_status, t.trade_date
            FROM transactions t
            JOIN companies s ON s.company_id=t.seller_company_id
            JOIN companies b ON b.company_id=t.buyer_company_id
            JOIN carbon_credits cc ON cc.credit_id=t.credit_id
            ORDER BY t.transaction_id DESC
        """,
        "Company holdings": """
            SELECT company_id, company_name, company_type, carbon_balance, status
            FROM companies ORDER BY carbon_balance DESC
        """,
        "Project performance": """
            SELECT p.project_name, p.project_type, p.verification_status,
                   p.estimated_reduction_tons,
                   COALESCE(SUM(cc.total_tons),0) credits_issued,
                   COALESCE(SUM(cc.available_tons),0) credits_available
            FROM projects p
            LEFT JOIN carbon_credits cc ON cc.project_id=p.project_id
            GROUP BY p.project_id, p.project_name, p.project_type,
                     p.verification_status, p.estimated_reduction_tons
            ORDER BY p.project_name
        """,
        "Payments": """
            SELECT p.payment_id, p.transaction_id, p.amount, p.payment_method,
                   p.payment_status, p.paid_at
            FROM payments p ORDER BY p.payment_id DESC
        """,
        "Trigger-generated audit log": """
            SELECT log_id, table_name, record_id, action_type,
                   description, created_at
            FROM system_audit_log ORDER BY log_id DESC
        """,
    }
    rows = fetch_all(queries[report])
    df = pd.DataFrame(rows)
    if df.empty:
        st.info("No report data.")
        return
    st.dataframe(df, use_container_width=True, hide_index=True)
    st.download_button(
        "Download CSV",
        data=df.to_csv(index=False).encode("utf-8"),
        file_name=report.lower().replace(" ", "_") + ".csv",
        mime="text/csv",
    )


PAGES = {
    "Dashboard": dashboard,
    "Companies": companies_page,
    "Projects": projects_page,
    "Carbon Credits": credits_page,
    "Trading": trading_page,
    "Audits & Certificates": audits_page,
    "Reports": reports_page,
}

page = st.sidebar.radio("Navigation", list(PAGES))
st.sidebar.caption("MySQL • Triggers • Streamlit")
try:
    PAGES[page]()
except Error as exc:
    st.error(
        "Unable to connect to MySQL or execute the query. "
        "Check your database configuration and run the SQL setup scripts."
    )
    st.exception(exc)
