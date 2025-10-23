from databricks.sdk.runtime import spark
from pyspark.sql import DataFrame, SparkSession
from pyspark.sql import functions as F

def find_all_taxis() -> DataFrame:
    return spark.read.table("samples.nyctaxi.trips")


# def find_all_users(spark: SparkSession) -> DataFrame:
#     return spark.read.csv("fixtures/users")

def remove_non_word_characters(col):
    # return F.regexp_replace(col, "[^\\w\\s]+", "")
    return F.regexp_replace(col, "[^A-Za-z\\s]+", "")


def main():
    # find_all_taxis().show(5)
    print("Hello, Hermes!")


if __name__ == "__main__":
    main()
