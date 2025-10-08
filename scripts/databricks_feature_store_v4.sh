#!/bin/bash
set -e

echo "=========================================="
echo "Databricks Feature Store CLI テスト v5"
echo "=========================================="
echo ""

# エラーハンドリング強化
trap 'echo "エラー発生: 行 $LINENO"' ERR

# 事前確認
read -p "Databricksアカウント作成完了？ (y/n): " confirm
if [[ "$confirm" != "y" ]]; then
    echo "先にアカウント作成: https://www.databricks.com/try-databricks"
    exit 1
fi

# ===== STEP 1: CLI インストール確認 =====
echo ""
echo "[STEP 1/6] Databricks CLI 確認"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if ! command -v databricks &> /dev/null; then
    echo "✗ Databricks CLIがインストールされていません"
    echo "インストール方法: curl -fsSL https://raw.githubusercontent.com/databricks/setup-cli/v0.2.0/install.sh | sh"
    exit 1
fi

databricks -v
echo "✓ CLI確認完了"

# ===== STEP 2: 認証設定 =====
echo ""
echo "[STEP 2/6] 認証設定"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [[ -n "$DATABRICKS_HOST" ]] && [[ -n "$DATABRICKS_TOKEN" ]]; then
    echo "✓ 環境変数から取得"
    DATABRICKS_HOST=$(echo "$DATABRICKS_HOST" | sed -E 's|(https?://[^/?]+).*|\1|')
    echo "  Host: $DATABRICKS_HOST"
else
    echo "環境変数未設定。対話式入力します。"
    echo ""
    echo "Personal Access Token 取得方法:"
    echo "1. Databricks → 右上アイコン → Settings"
    echo "2. Developer → Access tokens → Generate new token"
    echo ""
    
    read -p "Workspace URL: " DATABRICKS_HOST
    DATABRICKS_HOST=$(echo "$DATABRICKS_HOST" | sed -E 's|(https?://[^/?]+).*|\1|')
    
    read -s -p "Personal Access Token: " DATABRICKS_TOKEN
    echo ""
    
    export DATABRICKS_HOST
    export DATABRICKS_TOKEN
fi

# 認証ファイル作成
cat > ~/.databrickscfg << EOF
[DEFAULT]
host = $DATABRICKS_HOST
token = $DATABRICKS_TOKEN
EOF

chmod 600 ~/.databrickscfg
echo "✓ 認証設定完了"

# 接続テスト
echo ""
echo "接続テスト中..."
if ! databricks workspace list / > /dev/null 2>&1; then
    echo "✗ 接続失敗。認証情報を確認してください。"
    exit 1
fi
echo "✓ 接続成功"

# ===== STEP 3: ノートブック作成 =====
echo ""
echo "[STEP 3/6] ノートブック作成"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

NOTEBOOK_DIR="databricks_notebooks_$(date +%Y%m%d_%H%M%S)"
mkdir -p $NOTEBOOK_DIR

cat > $NOTEBOOK_DIR/feature_store_test.py << 'NOTEBOOK_EOF'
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
NOTEBOOK_EOF

echo "✓ ノートブック作成完了: $NOTEBOOK_DIR/feature_store_test.py"

# ===== STEP 4: ノートブックインポート =====
echo ""
echo "[STEP 4/6] ノートブックアップロード"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# ユーザー名取得
echo "ユーザー情報取得中..."
USER_NAME=""

# 方法1: current-user meコマンド
USER_INFO=$(databricks current-user me 2>&1 || echo "")
if [[ -n "$USER_INFO" ]] && ! echo "$USER_INFO" | grep -q "error\|Error"; then
    USER_NAME=$(echo "$USER_INFO" | grep -o '"userName":"[^"]*' | cut -d'"' -f4)
fi

# 方法2: workspace listから推測
if [[ -z "$USER_NAME" ]]; then
    echo "workspace listから取得中..."
    WORKSPACE_LIST=$(databricks workspace list /Users 2>&1 || echo "")
    if [[ -n "$WORKSPACE_LIST" ]]; then
        USER_NAME=$(echo "$WORKSPACE_LIST" | grep -o '[^[:space:]]*@[^[:space:]]*' | head -1)
    fi
fi

# 方法3: 手動入力
if [[ -z "$USER_NAME" ]]; then
    echo "ユーザー名の自動取得に失敗しました。"
    read -p "Databricksのユーザー名（メールアドレス）を入力してください: " USER_NAME
fi

WORKSPACE_PATH="/Users/${USER_NAME}"
NOTEBOOK_WS_DIR="$WORKSPACE_PATH/feature_store_test_$(date +%Y%m%d)"
NOTEBOOK_WS_PATH="$NOTEBOOK_WS_DIR/feature_store_test"

echo "アップロード先: $NOTEBOOK_WS_PATH"

# ディレクトリ作成
echo "ワークスペースディレクトリ作成中..."
databricks workspace mkdirs "$NOTEBOOK_WS_DIR" 2>/dev/null || true

# ノートブックインポート
echo "ノートブックアップロード中..."
if databricks workspace import "$NOTEBOOK_WS_PATH" \
    --file "$NOTEBOOK_DIR/feature_store_test.py" \
    --language PYTHON \
    --format SOURCE \
    --overwrite 2>&1; then
    echo "✓ アップロード成功"
else
    echo "✗ アップロード失敗"
    echo "手動でアップロードしてください。"
    exit 1
fi

# ===== STEP 5: ジョブ作成（オプション） =====
echo ""
echo "[STEP 5/6] ジョブ作成（Free Edition対応）"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

echo "Free Editionでのジョブ作成を試みます..."
echo "（エラーが出る場合は、Web UIから手動実行してください）"

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
JOB_NAME="feature_test_${TIMESTAMP}"

# 最小限のジョブ設定
cat > /tmp/minimal_job.json << EOF
{
  "name": "${JOB_NAME}",
  "tasks": [
    {
      "task_key": "test_task",
      "notebook_task": {
        "notebook_path": "${NOTEBOOK_WS_PATH}"
      },
      "new_cluster": {
        "spark_version": "14.3.x-scala2.12",
        "node_type_id": "i3.xlarge",
        "num_workers": 0
      }
    }
  ]
}
EOF

echo ""
echo "ジョブ作成試行中..."
JOB_CREATE_OUTPUT=$(databricks jobs create --json @/tmp/minimal_job.json 2>&1 || echo "CREATE_FAILED")

if echo "$JOB_CREATE_OUTPUT" | grep -q "CREATE_FAILED\|error\|Error"; then
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "⚠ Free Edition制限によりジョブ作成不可"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "【手動実行手順】"
    echo ""
    echo "1. 以下のURLにアクセス:"
    echo "   ${DATABRICKS_HOST}/#workspace${NOTEBOOK_WS_PATH}"
    echo ""
    echo "2. ノートブックを開いて「Run All」をクリック"
    echo ""
    echo "3. 実行完了まで待機（約1-2分）"
    echo ""
    JOB_CREATED="NO"
else
    JOB_ID=$(echo "$JOB_CREATE_OUTPUT" | grep -o '"job_id":[[:space:]]*[0-9]*' | head -1 | grep -o '[0-9]*' || echo "")
    
    if [[ -n "$JOB_ID" ]]; then
        echo "✓ ジョブ作成成功: Job ID = $JOB_ID"
        echo ""
        echo "ジョブURL: ${DATABRICKS_HOST}/#job/${JOB_ID}"
        JOB_CREATED="YES"
        
        # ジョブ実行試行
        echo ""
        echo "ジョブ実行中..."
        RUN_OUTPUT=$(databricks jobs run-now $JOB_ID 2>&1 || echo "RUN_FAILED")
        
        if echo "$RUN_OUTPUT" | grep -q "RUN_FAILED\|error"; then
            echo "⚠ ジョブ実行はWeb UIから行ってください"
        else
            RUN_ID=$(echo "$RUN_OUTPUT" | grep -o '"run_id":[[:space:]]*[0-9]*' | head -1 | grep -o '[0-9]*' || echo "")
            if [[ -n "$RUN_ID" ]]; then
                echo "✓ 実行開始: Run ID = $RUN_ID"
                echo "実行状況: ${DATABRICKS_HOST}/#job/${JOB_ID}/run/${RUN_ID}"
            fi
        fi
    else
        echo "⚠ Job ID取得失敗"
        JOB_CREATED="NO"
    fi
fi

# ===== STEP 6: 完了サマリー =====
echo ""
echo "[STEP 6/6] セットアップ完了"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# 結果ディレクトリ作成
RESULT_DIR="databricks_test_result_$(date +%Y%m%d_%H%M%S)"
mkdir -p $RESULT_DIR

# 実行ログ保存
cat > $RESULT_DIR/execution_log.txt << EOF
Databricks Feature Store テスト実行ログ
実行日時: $(date)
ホスト: $DATABRICKS_HOST
ユーザー: $USER_NAME
ノートブックパス: $NOTEBOOK_WS_PATH
ジョブ作成: $JOB_CREATED
EOF

# セットアップ情報保存
cat > $RESULT_DIR/setup_info.json << EOF
{
  "timestamp": "$(date -Iseconds)",
  "host": "$DATABRICKS_HOST",
  "user": "$USER_NAME",
  "notebook_path": "$NOTEBOOK_WS_PATH",
  "job_created": "$JOB_CREATED",
  "job_id": "${JOB_ID:-null}"
}
EOF

# ノートブックコピー
cp -r $NOTEBOOK_DIR $RESULT_DIR/

echo ""
echo "=========================================="
echo "✓ セットアップ完了！"
echo "=========================================="
echo ""
echo "【次のステップ】"
echo ""
if [[ "$JOB_CREATED" == "YES" ]]; then
    echo "1. ジョブ実行状況確認:"
    echo "   ${DATABRICKS_HOST}/#job/${JOB_ID}"
else
    echo "1. ノートブック手動実行:"
    echo "   ${DATABRICKS_HOST}/#workspace${NOTEBOOK_WS_PATH}"
fi
echo ""
echo "2. ノートブックで「Run All」をクリック"
echo ""
echo "3. 実行結果確認"
echo ""
echo "【ローカル保存先】"
echo "  $RESULT_DIR/"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "スクリプト実行完了"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"