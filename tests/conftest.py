"""This file configures pytest."""

import os, sys, pathlib
from contextlib import contextmanager


try:
    from databricks.connect import DatabricksSession
    from databricks.sdk import WorkspaceClient
    from pyspark.sql import SparkSession
    import pytest
except ImportError:
    raise ImportError(
        "Test dependencies not found.\n\nRun tests using 'uv run pytest'. See http://docs.astral.sh/uv to learn more about uv."
    )


def enable_fallback_compute():
    """Enable serverless compute if no compute is specified."""
    conf = WorkspaceClient().config
    if conf.serverless_compute_id or conf.cluster_id or os.environ.get("SPARK_REMOTE"):
        return

    url = "https://docs.databricks.com/dev-tools/databricks-connect/cluster-config"
    print("☁️ no compute specified, falling back to serverless compute", file=sys.stderr)
    print(f"  see {url} for manual configuration", file=sys.stderr)

    os.environ["DATABRICKS_SERVERLESS_COMPUTE_ID"] = "auto"


@contextmanager
def allow_stderr_output(config: pytest.Config):
    """Temporarily disable pytest output capture."""
    capman = config.pluginmanager.get_plugin("capturemanager")
    if capman:
        with capman.global_and_fixture_disabled():
            yield
    else:
        yield


def load_extension_env():
    # Adjust this depending on your working directory from which the tests are executed
    # Consider using current file path instead of getcwd.
    env_file_path = os.path.join(os.getcwd(), ".databricks", ".databricks.env")
    with open(env_file_path, "r") as f:
        for line in f.readlines():
            key, value = line.strip().split("=", 1)
            os.environ[key] = value


def pytest_configure(config: pytest.Config):
    """Configure pytest session."""
    print("pytest_configure...")
    with allow_stderr_output(config):
        enable_fallback_compute()

        # Initialize Spark session eagerly, so it is available even when
        # SparkSession.builder.getOrCreate() is used. For DB Connect 15+,
        # we validate version compatibility with the remote cluster.
        if hasattr(DatabricksSession.builder, "validateSession"):
            DatabricksSession.builder.validateSession().getOrCreate()
        else:
            DatabricksSession.builder.getOrCreate()
        print("DatabricksSession initialized.")


@pytest.fixture(scope="session")
def spark() -> SparkSession:
    """Provide a SparkSession fixture for tests."""
    # if os.environ.get("ENV", "local").lower() == "local":
    #     from pyspark.sql import SparkSession
    #     spark = SparkSession.builder.master("local").appName("pytest-local").getOrCreate()
        # import pyspark
        # from pyspark import sql
        # sparkConf = pyspark.SparkConf().setMaster("local[*]")
        # sc = pyspark.SparkContext.getOrCreate(sparkConf)
        # spark = sql.SparkSession(sc)
    # else:
        # load_extension_env()
    # enable_fallback_compute()
    from databricks.sdk.runtime import spark
    return spark
