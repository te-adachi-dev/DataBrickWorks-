# DataBrickWorks

Databricks Feature Store を CLI と WebUI で操作するための完全自動セットアップツール

## 概要

このプロジェクトは、Databricks の Feature Store を活用したデータ処理を学習・検証するための環境構築スクリプトとノートブックテンプレートです。

### 特徴

- ✅ **完全自動セットアップ**: 1つのシェルスクリプトで環境構築完了
- ✅ **CLI操作**: Databricks CLI でテーブル管理・メタデータ確認
- ✅ **Feature Store対応**: Unity Catalog + Feature Store の実践的な利用例
- ✅ **Free Edition対応**: 無料プランでも動作確認可能

## 環境要件

- **OS**: Ubuntu 22.04 以上（または Linux系OS）
- **Databricks**: アカウント（無料トライアル可）
- **必要なツール**: 
  - `curl`
  - `bash`
  - `git`

## セットアップ手順

### 1. リポジトリクローン

```bash
git clone https://github.com/te-adachi-dev/DataBrickWorks-.git
cd DataBrickWorks-
```

### 2. Databricks認証情報設定

以下の環境変数を設定します：

```bash
export DATABRICKS_HOST="https://your-workspace.cloud.databricks.com"
export DATABRICKS_TOKEN="your-personal-access-token"
```

**Personal Access Token取得方法:**

1. Databricks → 右上アイコン → Settings
2. Developer → Access tokens → Generate new token

### 3. 自動セットアップ実行

```bash
chmod +x scripts/databricks_feature_store_v4.sh
./scripts/databricks_feature_store_v4.sh
```

スクリプトが以下を自動実行します：

- Databricks CLI インストール確認
- 認証設定
- ノートブック作成・アップロード
- Feature Store用スキーマ作成（試行）
- 実行URLの表示

### 4. WebUIでノートブック実行

スクリプト完了後に表示されるURLにアクセスし、ノートブックで **「Run All」** を実行します。

## プロジェクト構成

```
DataBrickWorks-/
├── scripts/
│   └── databricks_feature_store_v4.sh    # 自動セットアップスクリプト
├── notebooks/
│   ├── feature_store_test.py             # 基本ETLテスト
│   └── feature_store_table_creation_v2.py # Feature Table作成
└── README.md
```

## 使い方

### CLI操作

#### スキーマ確認

```bash
databricks schemas list workspace
```

#### テーブル一覧取得

```bash
databricks tables list workspace feature_test
```

#### テーブル詳細取得

```bash
databricks tables get workspace.feature_test.product_features
```

#### 統計情報確認

```bash
databricks tables get workspace.feature_test.product_features --output json | grep "spark.sql.statistics.numRows"
```

### ノートブック操作

#### 基本ETLテスト

`notebooks/feature_store_test.py` をアップロードして実行

- サンプルデータ生成（PCパーツ販売データ）
- 特徴量計算（平均価格、総販売数、注文回数）
- 結果表示

#### Feature Table作成

`notebooks/feature_store_table_creation_v2.py` をアップロードして実行

- Feature Store Client初期化
- Feature Tableの作成と登録
- Primary Key設定
- データ読み込みテスト

## 実装例

### Feature Tableの構成

| カラム名 | データ型 | 説明 |
|---------|---------|------|
| product_id | STRING | 商品ID（Primary Key） |
| avg_price | DOUBLE | 平均価格 |
| total_sales | LONG | 総販売数 |
| order_count | LONG | 注文回数 |
| last_updated | TIMESTAMP | 最終更新日時 |

### サンプルデータ

- CPU-Intel-i9
- GPU-NVIDIA-4090
- RAM-DDR5-32GB
- SSD-1TB
- Motherboard-Z790

## トラブルシューティング

### CLI接続エラー

```bash
# 認証情報を再確認
cat ~/.databrickscfg

# 接続テスト
databricks workspace list /
```

### ノートブックでエラー

```python
# モジュールインストール
%pip install databricks-feature-store

# Python環境リスタート
dbutils.library.restartPython()
```

### Feature Store CLI エラー

Free Editionでは一部機能（オンラインストアなど）が制限されています。WebUIを利用してください。

## 制限事項

### Free Edition での制限

- ❌ ジョブの自動実行不可
- ❌ オンラインFeature Store不可
- ❌ CLIからのSQL直接実行不可

### 回避策

- WebUIでノートブックを手動実行
- CLIはメタデータ確認用途に限定

## 参考資料

- [Databricks公式ドキュメント](https://docs.databricks.com/)
- [Feature Store ガイド](https://docs.databricks.com/en/machine-learning/feature-store/index.html)
- [Unity Catalog](https://docs.databricks.com/en/data-governance/unity-catalog/index.html)

## ライセンス

MIT License

## 作成者

[@te-adachi-dev](https://github.com/te-adachi-dev)

## 更新履歴

- 2025-10-08: 初版リリース
  - 自動セットアップスクリプト追加
  - Feature Store基本操作ノートブック追加
  - CLI操作ガイド追加