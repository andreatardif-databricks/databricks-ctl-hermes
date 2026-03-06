# Databricks notebook source
# DBTITLE 1,Install dependencies (Databricks only)
import os

if "DATABRICKS_RUNTIME_VERSION" in os.environ:
    os.system("pip install --upgrade 'mlflow[databricks]>=3.1.0'")
    dbutils.library.restartPython()

# COMMAND ----------

# DBTITLE 1,Imports
import hashlib
import os
import sys
from pathlib import Path

_ON_DATABRICKS = "DATABRICKS_RUNTIME_VERSION" in os.environ

if _ON_DATABRICKS:
    sys.path.append("../../")
else:
    _endpoint_api_root = str(Path(__file__).resolve().parent.parent)
    if _endpoint_api_root not in sys.path:
        sys.path.insert(0, _endpoint_api_root)

import mlflow

from bl_texter_simulator.config import SCENARIOS, SUPPORTED_LANGUAGES, VERSION
from bl_texter_simulator.prompt_generation import get_template

if not _ON_DATABRICKS:
    from databricks.sdk import WorkspaceClient

# COMMAND ----------

# DBTITLE 1,Widget creation
# NOTE: In VS Code, widget creation and widget reading MUST be in separate cells.
dbutils.widgets.multiselect(
    "langs2register",
    "en",
    SUPPORTED_LANGUAGES,
    "Register Following Languages",
)

dbutils.widgets.text(
    "scenarios2register_csv",
    "",
    "Scenarios to register (comma-separated). Leave empty = ALL",
)

dbutils.widgets.text("commit_message", "", "Commit Message")
dbutils.widgets.text(
    "uc_schema", "main.default", "UC Prompt Registry schema (catalog.schema)"
)
dbutils.widgets.text("prompt_basename", "texter_simulator", "Prompt basename")
dbutils.widgets.text(
    "experiment_path",
    "/Shared/texter_simulator_prompt_registry",
    "MLflow experiment path",
)
dbutils.widgets.text("alias_to_set", "", "Optional alias (e.g., staging, production)")

# COMMAND ----------

# DBTITLE 1,Read widget values
langs2register = [x for x in dbutils.widgets.get("langs2register").split(",") if x]
commit_message = dbutils.widgets.get("commit_message").strip()
uc_schema = dbutils.widgets.get("uc_schema").strip()
prompt_basename = dbutils.widgets.get("prompt_basename").strip()
experiment_path = dbutils.widgets.get("experiment_path").strip()
alias_to_set = dbutils.widgets.get("alias_to_set").strip()

scenarios2register_csv = dbutils.widgets.get("scenarios2register_csv").strip()
if scenarios2register_csv:
    scenarios2register = [
        s.strip() for s in scenarios2register_csv.split(",") if s.strip()
    ]
else:
    scenarios2register = list(SCENARIOS.keys())

# Validate scenario keys early
unknown = sorted(set(scenarios2register) - set(SCENARIOS.keys()))
if unknown:
    raise ValueError(f"Unknown scenarios in scenarios2register_csv: {unknown}")

print("VERSION:", VERSION)
print("langs2register:", langs2register)
print("scenarios2register:", len(scenarios2register))
print("uc_schema:", uc_schema)
print("prompt_basename:", prompt_basename)
print("experiment_path:", experiment_path)
print("alias_to_set:", alias_to_set or "(none)")

# COMMAND ----------

# DBTITLE 1,Databricks environment context
if _ON_DATABRICKS:
    DB_HOST = f"https://{spark.conf.get('spark.databricks.workspaceUrl')}"
    DB_TOKEN = (
        dbutils.notebook.entry_point.getDbutils()
        .notebook()
        .getContext()
        .apiToken()
        .get()
    )
    AUTHOR = (
        dbutils.notebook.entry_point.getDbutils()
        .notebook()
        .getContext()
        .userName()
        .get()
    )
else:
    w = WorkspaceClient()
    DB_HOST = w.config.host
    DB_TOKEN = w.config.authenticate()["Authorization"].split(" ")[1]
    AUTHOR = w.current_user.me().user_name
    # Bridge SDK auth to MLflow (metadata-service tokens aren't auto-discovered by MLflow)
    os.environ["DATABRICKS_HOST"] = DB_HOST
    os.environ["DATABRICKS_TOKEN"] = DB_TOKEN

print("DB_HOST:", DB_HOST)
print("AUTHOR:", AUTHOR)

# COMMAND ----------

# DBTITLE 1,MLflow setup
mlflow.set_tracking_uri("databricks")
if not _ON_DATABRICKS:
    mlflow.set_registry_uri("databricks-uc")
mlflow.set_experiment(experiment_path)

mlflow.set_experiment_tags({"mlflow.promptRegistryLocation": uc_schema})

# COMMAND ----------


# DBTITLE 1,Helper - build MLflow Prompt Registry chat template
def to_mlflow_chat_template(system_prompt: str) -> str:
    return f"\n<system>\n{system_prompt}\nsystem>"


# COMMAND ----------

# DBTITLE 1,Register prompts
PROMPTS = {}
registered = []

with mlflow.start_run(
    run_name=f"register_{prompt_basename}_scenarios_{VERSION}"
) as run:
    git_commit = run.data.tags.get("mlflow.databricks.gitRepoCommit", "")

    mlflow.log_param("uc_schema", uc_schema)
    mlflow.log_param("prompt_basename", prompt_basename)
    mlflow.log_param("version", VERSION)
    mlflow.log_param("langs", ",".join(langs2register))
    mlflow.log_param("num_scenarios", len(scenarios2register))
    mlflow.log_param("alias_to_set", alias_to_set if alias_to_set else "")

    prompts_registered_count = 0

    for scenario_key in scenarios2register:
        scenario_cfg = SCENARIOS[scenario_key]

        for lang in langs2register:
            system_prompt_text = get_template(language=lang, **scenario_cfg)

            template_i = to_mlflow_chat_template(system_prompt_text)
            prompt_full_name = f"{uc_schema}.{prompt_basename}__{scenario_key}__{lang}"

            print(f"Registering: {prompt_full_name}")

            workspace_url = (
                spark.conf.get("spark.databricks.workspaceUrl")
                if _ON_DATABRICKS
                else DB_HOST
            )

            p = mlflow.genai.register_prompt(
                name=prompt_full_name,
                template=template_i,
                commit_message=commit_message
                or f"Register {prompt_basename} {scenario_key} {lang} {VERSION}",
                tags={
                    "author": AUTHOR,
                    "use_case": "texter_simulator",
                    "task": "roleplay-simulation",
                    "language": lang,
                    "scenario": scenario_key,
                    "version": VERSION,
                    "git_commit": git_commit,
                    "workspace_url": workspace_url,
                },
            )

            PROMPTS[(scenario_key, lang)] = p
            prompts_registered_count += 1

            safe_scenario = (
                scenario_key.replace("/", "_")
                .replace("\\", "_")
                .replace(" ", "_")
                .replace(":", "_")
            )
            artifact_path = f"prompts/{safe_scenario}__{lang}.txt"
            mlflow.log_text(system_prompt_text, artifact_path)

            prompt_sha256 = hashlib.sha256(
                system_prompt_text.encode("utf-8")
            ).hexdigest()

            registered.append(
                {
                    "name": prompt_full_name,
                    "version": p.version,
                    "scenario": scenario_key,
                    "language": lang,
                    "artifact_path": artifact_path,
                    "prompt_sha256": prompt_sha256,
                }
            )

            if alias_to_set:
                mlflow.genai.set_prompt_alias(
                    name=prompt_full_name,
                    alias=alias_to_set,
                    version=p.version,
                )
                print(f"  -> alias '{alias_to_set}' set to version {p.version}")

    mlflow.log_metric("prompts_registered", prompts_registered_count)
    mlflow.log_dict({"registered_prompts": registered}, "registered_prompts.json")

print(f"\nRegistered {len(PROMPTS)} prompts.")
example_key = next(iter(PROMPTS.keys())) if PROMPTS else None
if example_key:
    print(
        "Example registered:",
        PROMPTS[example_key].name,
        "v",
        PROMPTS[example_key].version,
    )

# COMMAND ----------

# DBTITLE 1,List prompts in UC schema (sanity check)
catalog_name, schema_name = uc_schema.split(".", 1)

results = mlflow.genai.search_prompts(
    filter_string=f"catalog = '{catalog_name}' AND schema = '{schema_name}'"
)

prefix = f"{uc_schema}.{prompt_basename}__"
mine = [r for r in results if r.name.startswith(prefix)]
mine_sorted = sorted(mine, key=lambda x: x.name)

print(f"Found {len(mine_sorted)} prompts in UC schema matching prefix '{prefix}'")
for r in mine_sorted[:50]:
    pvc = r.tags.get("PromptVersionCount", "?")
    print(f"- {r.name}  (versions={pvc})")

if len(mine_sorted) > 50:
    print("... (truncated)")

# COMMAND ----------

# DBTITLE 1,Load + print one prompt version (sanity check)
if example_key:
    scenario_key, lang = example_key
    prompt_name = f"{uc_schema}.{prompt_basename}__{scenario_key}__{lang}"

    v = PROMPTS[(scenario_key, lang)].version
    loaded = mlflow.genai.load_prompt(name_or_uri=prompt_name, version=v)

    print("\nLoaded prompt:", prompt_name, "version", v)
    try:
        template_text = loaded.template
    except Exception:
        template_text = str(loaded)

    print("\n--- TEMPLATE START (first 1200 chars) ---")
    print(template_text)
    print("--- TEMPLATE END ---")
else:
    print("No prompts registered (PROMPTS empty).")

# COMMAND ----------
