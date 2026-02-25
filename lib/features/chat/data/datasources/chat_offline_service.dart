import 'dart:convert';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import '../models/chat_models.dart';

class ChatOfflineService {
  static ChatOfflineService? _instance;
  static ChatOfflineService get instance {
    _instance ??= ChatOfflineService._();
    return _instance!;
  }

  ChatOfflineService._();

  Database? _db;

  Future<void> _init() async {
    if (_db != null) return;
    final dbPath = await getDatabasesPath();
    final fullPath = path.join(dbPath, 'atlas_chat.db');

    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cached_messages (
            conversation_id TEXT NOT NULL,
            message_id TEXT NOT NULL,
            message_json TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            PRIMARY KEY (conversation_id, message_id)
          )
        ''');

        await db.execute('''
          CREATE TABLE pending_messages (
            local_id TEXT PRIMARY KEY,
            conversation_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<void> cacheMessages(
    String conversationId,
    List<MessageModel> messages,
  ) async {
    await _init();
    final batch = _db!.batch();
    final now = DateTime.now().toIso8601String();

    for (final message in messages) {
      batch.insert(
        'cached_messages',
        {
          'conversation_id': conversationId,
          'message_id': message.id,
          'message_json': jsonEncode(message.toJson()),
          'created_at': message.createdAt.toIso8601String(),
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> cacheMessage(String conversationId, MessageModel message) async {
    await cacheMessages(conversationId, [message]);
  }

  Future<List<MessageModel>> getCachedMessages(String conversationId) async {
    await _init();
    final rows = await _db!.query(
      'cached_messages',
      where: 'conversation_id = ?',
      whereArgs: [conversationId],
      orderBy: 'created_at ASC',
    );

    return rows.map((row) {
      final jsonMap = jsonDecode(row['message_json'] as String) as Map<String, dynamic>;
      return MessageModel.fromJson(jsonMap);
    }).toList();
  }

  Future<void> removeCachedMessage(String conversationId, String messageId) async {
    await _init();
    await _db!.delete(
      'cached_messages',
      where: 'conversation_id = ? AND message_id = ?',
      whereArgs: [conversationId, messageId],
    );
  }

  Future<void> queuePendingMessage({
    required String localId,
    required String conversationId,
    required Map<String, dynamic> payload,
  }) async {
    await _init();
    await _db!.insert(
      'pending_messages',
      {
        'local_id': localId,
        'conversation_id': conversationId,
        'payload_json': jsonEncode(payload),
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getPendingMessages() async {
    await _init();
    final rows = await _db!.query(
      'pending_messages',
      orderBy: 'created_at ASC',
    );

    return rows
        .map(
          (row) => {
            'localId': row['local_id'],
            'conversationId': row['conversation_id'],
            'payload': jsonDecode(row['payload_json'] as String),
          },
        )
        .toList();
  }

  Future<void> removePendingMessage(String localId) async {
    await _init();
    await _db!.delete(
      'pending_messages',
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }
}
