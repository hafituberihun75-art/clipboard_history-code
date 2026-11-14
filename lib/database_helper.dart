import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'clipboard_history.db');

    return openDatabase(
      path,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE clipboard_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            text TEXT NOT NULL,
            created_at TEXT NOT NULL,
            is_pinned INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE private_clipboard_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            encrypted_text TEXT NOT NULL,
            nonce TEXT NOT NULL,
            mac TEXT NOT NULL,
            created_at TEXT NOT NULL,
            media_type TEXT NOT NULL DEFAULT 'text',
            file_path TEXT,
            original_name TEXT,
            file_size INTEGER
          )
        ''');

        await db.execute('''
          CREATE INDEX clipboard_items_order_idx
          ON clipboard_items (is_pinned DESC, created_at DESC, id DESC)
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE clipboard_items ADD COLUMN created_at TEXT NOT NULL DEFAULT ''",
          );

          await db.execute(
            'ALTER TABLE clipboard_items ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0',
          );
        }

        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS private_clipboard_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              encrypted_text TEXT NOT NULL,
              nonce TEXT NOT NULL,
              mac TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
        }

        if (oldVersion < 4) {
          await db.execute(
            "ALTER TABLE private_clipboard_items ADD COLUMN media_type TEXT NOT NULL DEFAULT 'text'",
          );
          await db.execute(
            'ALTER TABLE private_clipboard_items ADD COLUMN file_path TEXT',
          );
          await db.execute(
            'ALTER TABLE private_clipboard_items ADD COLUMN original_name TEXT',
          );
        }

        if (oldVersion < 5) {
          await db.execute(
            'ALTER TABLE private_clipboard_items ADD COLUMN file_size INTEGER',
          );
        }

        if (oldVersion < 6) {
          await db.execute('''
            CREATE INDEX clipboard_items_order_idx
            ON clipboard_items (is_pinned DESC, created_at DESC, id DESC)
          ''');
        }
      },
    );
  }

  // --------------------------------------------------
  // NORMAL CLIPBOARD HISTORY
  // --------------------------------------------------

  // Save text and prevent duplicates.
  Future<void> saveText(String text) async {
    final db = await database;
    final normalized = text.trim();

    if (normalized.isEmpty) return;

    final now = DateTime.now().toIso8601String();

    final existing = await db.query(
      'clipboard_items',
      where: 'text = ?',
      whereArgs: [normalized],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      await db.update(
        'clipboard_items',
        {'created_at': now},
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    } else {
      await db.insert('clipboard_items', {
        'text': normalized,
        'created_at': now,
        'is_pinned': 0,
      });
    }
  }

  // Get one page of history.
  Future<List<Map<String, dynamic>>> getTextsPage({
    int limit = 30,
    int offset = 0,
    String search = '',
  }) async {
    final db = await database;

    if (search.trim().isEmpty) {
      return db.query(
        'clipboard_items',
        orderBy: 'is_pinned DESC, created_at DESC, id DESC',
        limit: limit,
        offset: offset,
      );
    }

    return db.query(
      'clipboard_items',
      where: 'text LIKE ?',
      whereArgs: ['%${search.trim()}%'],
      orderBy: 'is_pinned DESC, created_at DESC, id DESC',
      limit: limit,
      offset: offset,
    );
  }

  // Get all items for backup.
  Future<List<Map<String, dynamic>>> getAllTexts() async {
    final db = await database;

    return db.query(
      'clipboard_items',
      orderBy: 'is_pinned DESC, created_at DESC, id DESC',
    );
  }

  Future<int> deleteText(int id) async {
    final db = await database;

    return db.delete('clipboard_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearAll() async {
    final db = await database;
    return db.delete('clipboard_items');
  }

  Future<int> togglePin(int id, bool pinned) async {
    final db = await database;

    return db.update(
      'clipboard_items',
      {'is_pinned': pinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateText(int id, String text) async {
    final db = await database;

    return db.update(
      'clipboard_items',
      {'text': text.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Restore items from a backup.
  // Existing texts are not duplicated.
  Future<void> restoreTexts(List<dynamic> items) async {
    final db = await database;

    await db.transaction((txn) async {
      for (final item in items) {
        if (item is! Map) continue;

        final text = item['text']?.toString().trim() ?? '';
        if (text.isEmpty) continue;

        final now = DateTime.now().toIso8601String();
        final createdAt = item['created_at']?.toString().isNotEmpty == true
            ? item['created_at'].toString()
            : now;

        final pinned = item['is_pinned'] == 1 ? 1 : 0;

        final existing = await txn.query(
          'clipboard_items',
          where: 'text = ?',
          whereArgs: [text],
          limit: 1,
        );

        if (existing.isNotEmpty) {
          await txn.update(
            'clipboard_items',
            {'created_at': createdAt, 'is_pinned': pinned},
            where: 'id = ?',
            whereArgs: [existing.first['id']],
          );
        } else {
          await txn.insert('clipboard_items', {
            'text': text,
            'created_at': createdAt,
            'is_pinned': pinned,
          });
        }
      }
    });
  }

  // --------------------------------------------------
  // PRIVATE VAULT DATABASE
  // --------------------------------------------------

  // Save encrypted private text.
  Future<int> savePrivateText({
    required String encryptedText,
    required String nonce,
    required String mac,
  }) async {
    final db = await database;

    return db.insert('private_clipboard_items', {
      'encrypted_text': encryptedText,
      'nonce': nonce,
      'mac': mac,
      'created_at': DateTime.now().toIso8601String(),
      'media_type': 'text',
    });
  }

  Future<int> savePrivateFile({
    required String mediaType,
    required String filePath,
    required String encryptedName,
    required String nonce,
    required String mac,
    required int fileSize,
  }) async {
    if (mediaType != 'image' && mediaType != 'video') {
      throw ArgumentError.value(mediaType, 'mediaType');
    }

    final db = await database;
    return db.insert('private_clipboard_items', {
      'encrypted_text': encryptedName,
      'nonce': nonce,
      'mac': mac,
      'created_at': DateTime.now().toIso8601String(),
      'media_type': mediaType,
      'file_path': filePath,
      'file_size': fileSize,
    });
  }

  // Get all encrypted private clips.
  Future<List<Map<String, dynamic>>> getPrivateTexts() async {
    final db = await database;

    return db.query(
      'private_clipboard_items',
      orderBy: 'created_at DESC, id DESC',
    );
  }

  // Update an encrypted private clip.
  Future<int> updatePrivateText({
    required int id,
    required String encryptedText,
    required String nonce,
    required String mac,
  }) async {
    final db = await database;

    return db.update(
      'private_clipboard_items',
      {
        'encrypted_text': encryptedText,
        'nonce': nonce,
        'mac': mac,
        'created_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Delete one private clip.
  Future<int> deletePrivateText(int id) async {
    final db = await database;

    return db.delete(
      'private_clipboard_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deletePrivateItem(int id) async {
    final db = await database;
    return db.delete(
      'private_clipboard_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Delete all private clips.
  Future<int> clearPrivateTexts() async {
    final db = await database;

    return db.delete('private_clipboard_items');
  }
}
