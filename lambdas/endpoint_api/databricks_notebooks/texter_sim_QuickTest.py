# Databricks notebook source
# DBTITLE 1,Install dependencies (Databricks only)
import os

if "DATABRICKS_RUNTIME_VERSION" in os.environ:
    os.system("pip install '.[databricks-runtime]'")
    dbutils.library.restartPython()

# COMMAND ----------

# DBTITLE 1,Imports
import os
import sys
from pathlib import Path

_ON_DATABRICKS = "DATABRICKS_RUNTIME_VERSION" in os.environ

if _ON_DATABRICKS:
    sys.path.append("../")
else:
    _endpoint_api_root = str(Path(__file__).resolve().parent.parent)
    if _endpoint_api_root not in sys.path:
        sys.path.insert(0, _endpoint_api_root)

from bl_texter_simulator.business_logic import process_app_request

if not _ON_DATABRICKS:
    from databricks.sdk import WorkspaceClient

# COMMAND ----------

# DBTITLE 1,Authenticate & configure endpoint
SERVING_ENDPOINT_NAME = "texter_simulator_staging"

if _ON_DATABRICKS:
    endpoint_url = f"https://{spark.conf.get('spark.databricks.workspaceUrl')}/serving-endpoints/{SERVING_ENDPOINT_NAME}/invocations"
    endpoint_bearer_token = (
        dbutils.notebook.entry_point.getDbutils()
        .notebook()
        .getContext()
        .apiToken()
        .get()
    )
else:
    w = WorkspaceClient()
    endpoint_url = f"{w.config.host.rstrip('/')}/serving-endpoints/{SERVING_ENDPOINT_NAME}/invocations"
    endpoint_bearer_token = w.config.authenticate()["Authorization"].split(" ")[1]

print("Endpoint:", endpoint_url)

# COMMAND ----------

# DBTITLE 1,Test input
input_test = {
    "messages": [
        {
            "role": "texter",
            "message": "I need help",
            "metadata": {"tags": ["SA_Desire"]},
        },
        {
            "role": "helper",
            "message": "Hi my name is Daniella how can I help you. Also what is your name?",
            "metadata": {},
        },
        # {
        #   "role": "texter",
        #   "message": "I'm in need of help",
        #   "metadata": {}
        # },
        # {
        #   "role": "helper",
        #   "message": "want to checkin your safety. Have you had any thoughts of suicide?",
        #   "metadata": {
        #     "tags": [
        #       "IRA_Thoughts"
        #     ]
        #   }
        # },
        # {
        #   "role": "texter",
        #   "message": "No",
        #   "metadata": {}
        # },
        # {
        #   "role": "helper",
        #   "message": "Thanks. Also have you taken any action to harm yourself today?",
        #   "metadata": {
        #     "tags": [
        #       "IRA_SelfHarm"
        #     ]
        #   }
        # }
    ],
    "ip_address": "190.1.1",
    "language": "es",
    "scenario": "full_convo",
    "conversation_id": "123abc",
}

# COMMAND ----------

# DBTITLE 1,Run test
model_response = process_app_request(input_test, endpoint_url, endpoint_bearer_token)
model_response

# COMMAND ----------
