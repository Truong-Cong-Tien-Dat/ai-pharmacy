/// Quản lý kết nối MySQL và transaction (mục 4.3).
///
/// Driver: `mysql_dart`.
///
/// Vì sao không dùng `mysql1`: với MySQL 8.0.46, driver đó trả về SỐ DÒNG SAI
/// — kết quả của câu trước đó lấn sang câu sau, và prepared statement lỗi
/// `RangeError` trong `PrepareOkPacket`. Cả hai đều tái hiện được, xem
/// scripts/repro_orders.sh và tool/dbcheck.dart. Driver này cho đúng số dòng,
/// NULL đúng là null, transaction rollback đúng.
library;

import 'dart:async';

import 'package:mysql_dart/mysql_dart.dart';
import 'package:mysql_dart/mysql_protocol.dart';

import '../config/app_config.dart';

/// Kết quả một truy vấn, ở dạng model trong code đọc được.
class DbResult {
  const DbResult({
    required this.rows,
    this.insertId = 0,
    this.affected = 0,
  });

  /// Các dòng dưới dạng Map; SQL NULL là `null`.
  final List<Map<String, dynamic>> rows;

  /// `lastInsertId` của câu lệnh INSERT (0 nếu không phải INSERT).
  final int insertId;

  /// Số dòng bị ảnh hưởng.
  final int affected;

  bool get isEmpty => rows.isEmpty;

  bool get isNotEmpty => rows.isNotEmpty;

  /// Tên thuộc tính cũ, giữ cho code đọc dễ hiểu.
  int get affectedRows => affected;

  /// Các dòng dưới dạng `Map<String, dynamic>`.
  List<Map<String, dynamic>> get rowMaps => rows;

  /// `lastInsertId`; ném lỗi nếu MySQL không trả về.
  ///
  /// Ném thay vì trả 0 để bắt được câu INSERT sai — trả 0 sẽ khiến code âm
  /// thầm ghi vào bản ghi có `id = 0`.
  int get insertedId {
    if (insertId == 0) {
      throw StateError('Câu lệnh INSERT không trả về insertId');
    }
    return insertId;
  }

  /// Dòng đầu tiên dưới dạng Map.
  Map<String, dynamic> get first => rows.first;

  /// Dòng đầu tiên, hoặc null nếu không có kết quả.
  Map<String, dynamic>? get firstRow => rows.isEmpty ? null : rows.first;
}

/// Bất kỳ nguồn nào chạy được SQL.
///
/// Dùng để service viết một lần cho cả connection thường lẫn transaction.
abstract class SqlExecutor {
  Future<DbResult> query(String sql, [List<Object?>? parameters]);
}

class Database implements SqlExecutor {
  Database(this._config);

  final AppConfig _config;

  /// Connection dùng chung cho truy vấn đọc/ghi thường.
  ///
  /// Tạo MỘT LẦN cho cả vòng đời server (xem AppContext singleton). Nếu tạo
  /// ở mỗi request sẽ rò rỉ connection và chạm `max_connections`.
  MySQLConnection? _connection;

  /// Đuôi của hàng đợi tuần tự, xem [_serialize].
  Future<void> _queue = Future<void>.value();

  /// Đưa mọi truy vấn vào một hàng đợi tuần tự.
  ///
  /// Driver ném "connection is busy with another command" nếu có hai lệnh
  /// chạy đồng thời trên một connection, còn backend phục vụ nhiều request
  /// song song nên cần khoá này.
  ///
  /// Quan trọng: gọi truy vấn qua connection dùng chung từ BÊN TRONG một
  /// transaction sẽ tự khóa chết — transaction đang giữ khoá và lại chờ
  /// chính truy vấn của mình. Trong transaction phải dùng `executor: tx`.
  Future<T> _serialize<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final previous = _queue;

    _queue = completer.future.then<void>((_) {}, onError: (Object _) {});

    previous.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });

    return completer.future;
  }

  /// Mở kết nối mới và bắt tay với server.
  ///
  /// Lưu ý: `createConnection` chỉ tạo socket, phải gọi `connect()` để hoàn
  /// tất bắt tay. Bỏ qua `connect()` thì mọi truy vấn sau đó đều lỗi
  /// "Can not execute query: connection closed".
  Future<MySQLConnection> connect() async {
    final connection = await MySQLConnection.createConnection(
      host: _config.mysqlHost,
      port: _config.mysqlPort,
      userName: _config.mysqlUser,
      password: _config.mysqlPassword,
      databaseName: _config.mysqlDatabase,
      // TLS supports caching_sha2_password without retrieving a public key.
      secure: true,
      collation: 'utf8mb4_unicode_ci',
    );
    await connection.connect();
    return connection;
  }

  @override
  Future<DbResult> query(String sql, [List<Object?>? parameters]) {
    return _serialize(() async {
      try {
        final connection = await _liveConnection();
        return _toResult(await connection.execute(sql, parameters));
      } catch (_) {
        // Mất kết nối giữa chừng KHÔNG có nghĩa câu lệnh chưa chạy: MySQL có
        // thể đã thực thi xong rồi mới mất kết nối khi gửi kết quả về. Chạy
        // lại câu ghi sẽ ghi trùng dữ liệu (mục 4 của danh sách lỗi).
        // Vì vậy chỉ câu đọc mới được thử lại; câu ghi ném lỗi gốc ra để
        // người gọi quyết định, thay vì nuốt mất nguyên nhân thật.
        if (!isReadOnly(sql)) rethrow;

        // Đọc thì chạy lại an toàn: không có tác dụng phụ.
        await _discard();
        final fresh = await connect();
        _connection = fresh;
        return _toResult(await fresh.execute(sql, parameters));
      }
    });
  }

  /// Câu lệnh chỉ đọc, không làm thay đổi dữ liệu.
  ///
  /// Chỉ SELECT được coi là đọc. `WITH ... UPDATE` (CTE ghi) bị loại có chủ
  /// ý: tiền tố "WITH" không đủ để kết luận là chỉ đọc.
  static bool isReadOnly(String sql) {
    final trimmed = sql.trimLeft();
    if (trimmed.length < 6) return false;
    return trimmed.substring(0, 6).toUpperCase() == 'SELECT';
  }

  Future<MySQLConnection> _liveConnection() async {
    final existing = _connection;
    if (existing != null) return existing;

    final connection = await connect();
    _connection = connection;
    return connection;
  }

  /// Chạy một khối lệnh trong transaction.
  ///
  /// Tự commit khi thành công, rollback khi có lỗi. Bắt buộc dùng cho:
  /// - Tạo order + chốt giá (mục 26, 37)
  /// - Thanh toán + trừ kho (mục 38, 49)
  ///
  /// Transaction giữ riêng một connection. Mọi truy vấn bên trong PHẢI đi qua
  /// `tx` — xem ghi chú ở [_serialize].
  Future<T> transaction<T>(
    Future<T> Function(SqlExecutor tx) action,
  ) {
    return _serialize(() async {
      final connection = await connect();
      final executor = _ConnectionExecutor(connection);

      await executor.query('START TRANSACTION');
      try {
        final result = await action(executor);
        await executor.query('COMMIT');
        return result;
      } catch (_) {
        try {
          await executor.query('ROLLBACK');
        } catch (_) {
          // Bỏ qua lỗi rollback: lỗi gốc quan trọng hơn.
        }
        rethrow;
      } finally {
        try {
          await connection.close();
        } catch (_) {
          // Bỏ qua lỗi đóng kết nối.
        }
      }
    });
  }

  Future<void> _discard() async {
    final connection = _connection;
    _connection = null;
    try {
      await connection?.close();
    } catch (_) {
      // Bỏ qua.
    }
  }

  /// Đóng connection dùng chung.
  Future<void> close() => _discard();
}

/// Chạy lệnh trên một connection cụ thể (dùng cho transaction).
class _ConnectionExecutor implements SqlExecutor {
  _ConnectionExecutor(this._connection);

  final MySQLConnection _connection;

  @override
  Future<DbResult> query(String sql, [List<Object?>? parameters]) async {
    return _toResult(await _connection.execute(sql, parameters));
  }
}

/// Quy đổi `IResultSet` của driver sang [DbResult].
///
/// Driver trả mọi giá trị ở dạng `String` khi đi qua text protocol, còn model
/// ép kiểu theo kiểu cột thật (`as int`, `as num`, `as DateTime`). Vì vậy
/// phải quy đổi lại theo metadata cột mà server gửi, nếu không sẽ có
/// "type 'String' is not a subtype of type 'int?'".
DbResult _toResult(IResultSet result) {
  final columns = [for (final column in result.cols) column];

  final rows = <Map<String, dynamic>>[];
  for (final row in result.rows) {
    final values = <String, dynamic>{};
    for (final column in columns) {
      values[column.name] = _convert(row.colByName(column.name), column.type);    }
    rows.add(values);
  }

  return DbResult(
    rows: rows,
    insertId: result.lastInsertID.toInt(),
    affected: result.affectedRows.toInt(),
  );
}

/// Các kiểu cột MySQL trả về số nguyên.
const _intColumns = {
  0x01, // TINYINT — gồm cả TINYINT(1) dùng làm cờ bật/tắt
  0x02, // SMALLINT
  0x03, // INT
  0x08, // BIGINT
  0x09, // MEDIUMINT
  0x0d, // YEAR
};

/// Các kiểu cột MySQL trả về số thực.
const _doubleColumns = {
  0x00, // DECIMAL
  0x04, // FLOAT
  0x05, // DOUBLE
  0xf6, // NEWDECIMAL (kiểu DECIMAL của MySQL 5.0+)
};

/// Các kiểu cột MySQL trả về thời gian.
const _dateColumns = {
  0x07, // TIMESTAMP
  0x0a, // DATE
  0x0c, // DATETIME
  0x11, // TIMESTAMP2
  0x12, // DATETIME2
};

/// Đổi một giá trị thô sang kiểu Dart tương ứng kiểu cột trong MySQL.
///
/// TINYINT(1) cố tình trả về `int` chứ không phải `bool`: các cột cờ trong
/// schema (`is_active`) được so sánh với 1.
Object? _convert(Object? value, MySQLColumnType columnType) {
  if (value == null) return null;

  // Driver đã trả đúng kiểu (đường prepared statement) -> giữ nguyên.
  if (value is! String) {
    return value is BigInt ? value.toInt() : value;
  }

  final type = columnType.intVal;
  if (_intColumns.contains(type)) return int.tryParse(value);
  if (_doubleColumns.contains(type)) return double.tryParse(value);
  if (_dateColumns.contains(type)) {
    return DateTime.tryParse(value.replaceFirst(' ', 'T'));
  }

  return value;
}
