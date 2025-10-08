# Databricks notebook source
print("=" * 60)
print("Feature Store Table 作成テスト v2")
print("=" * 60)

# COMMAND ----------
# MAGIC %pip install databricks-feature-store

# COMMAND ----------
dbutils.library.restartPython()

# COMMAND ----------
from databricks.feature_store import FeatureStoreClient
from pyspark.sql.functions import col, avg, sum as spark_sum, count, current_timestamp
from datetime import datetime, timedelta
import random

fs = FeatureStoreClient()
print("✓ Feature Store Client初期化完了")

# COMMAND ----------
# サンプルデータ生成
products = ["CPU-Intel-i9", "GPU-NVIDIA-4090", "RAM-DDR5-32GB", "SSD-1TB", "Motherboard-Z790"]

data = []
for i in range(200):
    data.append({
        "product_id": random.choice(products),
        "quantity": random.randint(1, 10),
        "price": random.randint(10000, 200000),
        "order_date": (datetime.now() - timedelta(days=random.randint(0, 30))).strftime("%Y-%m-%d")
    })

df_raw = spark.createDataFrame(data)
print(f"✓ サンプルデータ: {df_raw.count()}件")

# COMMAND ----------
# 特徴量計算
df_features = df_raw.groupBy("product_id").agg(
    avg("price").alias("avg_price"),
    spark_sum("quantity").alias("total_sales"),
    count("*").alias("order_count")
).withColumn("last_updated", current_timestamp())

print("✓ 特徴量計算完了")
df_features.show()

# COMMAND ----------
# Feature Tableとして登録
table_name = "workspace.feature_test.product_features"

try:
    fs.create_table(
        name=table_name,
        primary_keys=["product_id"],
        df=df_features,
        description="PCパーツの販売特徴量"
    )
    print(f"✓ Feature Table作成完了: {table_name}")
except Exception as e:
    print(f"⚠ テーブル作成エラー: {e}")
    print("既存テーブルを上書きします...")
    fs.write_table(name=table_name, df=df_features, mode="overwrite")
    print(f"✓ Feature Table更新完了: {table_name}")

# COMMAND ----------
# Feature Tableから読み込みテスト
df_read = fs.read_table(name=table_name)
print(f"✓ Feature Table読み込み: {df_read.count()}件")
df_read.show()

print("=" * 60)
print("Feature Store テスト完了！")
print("=" * 60)
