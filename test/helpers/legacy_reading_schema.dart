/// v1–v6 阅读记录结构，供迁移测试构造旧数据库。
const legacyReadingRecordsSql = '''CREATE TABLE reading_records (
  owner_id TEXT NOT NULL DEFAULT 'guest', article_id TEXT NOT NULL,
  paragraph_index INTEGER NOT NULL DEFAULT 0,
  character_offset INTEGER NOT NULL DEFAULT 0,
  max_progress REAL NOT NULL DEFAULT 0 CHECK(max_progress >= 0 AND max_progress <= 1),
  has_finished INTEGER NOT NULL DEFAULT 0,
  last_read_at INTEGER NOT NULL DEFAULT 1,
  updated_at INTEGER NOT NULL DEFAULT 1,
  sync_status TEXT NOT NULL DEFAULT 'pending',
  is_deleted INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY(owner_id, article_id)
)''';
