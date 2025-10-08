# Databricks notebook source
print("="*60)
print("Feature Store ETL テスト - 簡易版")
print("="*60)

# COMMAND ----------
# MAGIC %md
# MAGIC ## シンプルなETLテスト

# COMMAND ----------
from pyspark.sql.functions import col, avg, sum as spark_sum, count
from datetime import datetime, timedelta
import random

# サンプルデータ生成
data = []
products = ["CPU-Intel-i9", "GPU-NVIDIA-4090", "RAM-DDR5-32GB", "SSD-1TB", "Motherboard-Z790"]

print("サンプルデータ生成中...")
for i in range(100):  # 少なめのデータで高速テスト
    data.append({
        "order_id": f"ORD{i:05d}",
        "product_id": random.choice(products),
        "quantity": random.randint(1, 10),
        "price": random.randint(10000, 200000),
        "order_date": (datetime.now() - timedelta(days=random.randint(0, 30))).strftime("%Y-%m-%d")
    })

df_raw = spark.createDataFrame(data)
print(f"✓ 生データ: {df_raw.count()}件")
df_raw.show(5)

# COMMAND ----------
# 特徴量計算
print("特徴量計算中...")
df_features = df_raw.groupBy("product_id").agg(
    avg("price").alias("avg_price"),
    spark_sum("quantity").alias("total_quantity"),
    count("order_id").alias("order_count")
)

print("✓ 特徴量計算完了")
df_features.show()

# COMMAND ----------
# 結果をテンポラリビューとして保存
df_features.createOrReplaceTempView("product_features")
print("✓ テンポラリビュー作成: product_features")

# COMMAND ----------
# 結果確認
result = spark.sql("SELECT * FROM product_features").collect()
print("\n=== ETL処理結果 ===")
for row in result:
    print(f"Product: {row['product_id']}")
    print(f"  - 平均価格: {row['avg_price']:.2f}")
    print(f"  - 総販売数: {row['total_quantity']}")
    print(f"  - 注文回数: {row['order_count']}")
    print()

# COMMAND ----------
print("="*60)
print("テスト完了！")
print("="*60)
