import os
from contextlib import contextmanager

import mysql.connector
from dotenv import load_dotenv

load_dotenv()


def _config() -> dict:
    """Read database configuration from environment variables or Streamlit secrets."""
    config = {
        "host": os.getenv("DB_HOST", "localhost"),
        "port": int(os.getenv("DB_PORT", "3306")),
        "database": os.getenv("DB_NAME", "carbon_credit_platform"),
        "user": os.getenv("DB_USER", "root"),
        "password": os.getenv("DB_PASSWORD", ""),
    }

    try:
        import streamlit as st
        if "mysql" in st.secrets:
            mysql_secrets = st.secrets["mysql"]
            config.update(
                {
                    "host": mysql_secrets.get("host", config["host"]),
                    "port": int(mysql_secrets.get("port", config["port"])),
                    "database": mysql_secrets.get("database", config["database"]),
                    "user": mysql_secrets.get("user", config["user"]),
                    "password": mysql_secrets.get("password", config["password"]),
                }
            )
    except Exception:
        pass

    return config


@contextmanager
def get_connection():
    connection = mysql.connector.connect(**_config())
    try:
        yield connection
    finally:
        if connection.is_connected():
            connection.close()


def fetch_all(query: str, params: tuple | None = None) -> list[dict]:
    with get_connection() as connection:
        cursor = connection.cursor(dictionary=True)
        try:
            cursor.execute(query, params or ())
            return cursor.fetchall()
        finally:
            cursor.close()


def fetch_one(query: str, params: tuple | None = None) -> dict | None:
    rows = fetch_all(query, params)
    return rows[0] if rows else None


def execute(query: str, params: tuple | None = None) -> int:
    with get_connection() as connection:
        cursor = connection.cursor()
        try:
            cursor.execute(query, params or ())
            connection.commit()
            return cursor.lastrowid
        except Exception:
            connection.rollback()
            raise
        finally:
            cursor.close()
