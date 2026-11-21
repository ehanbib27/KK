import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:parquet/parquet.dart';

Uint8List _buildParquetFromRows(
  List<String> columnNames,
  List<Map<String, dynamic>> rows,
) {
  final builder = ParquetSchemaBuilder();
  for (final name in columnNames) {
    builder.addBinary(name, utf8: true, nullable: false);
  }
  final schema = builder.build();

  final validity = Validity(rows.length, allValid: true);
  final columns = <ParquetColumn>[];
  for (final name in columnNames) {
    final byteBuilder = BytesBuilder(copy: false);
    final offsets = Uint32List(rows.length + 1);
    var offset = 0;
    for (var i = 0; i < rows.length; i++) {
      offsets[i] = offset;
      final value = (rows[i][name] ?? '').toString();
      final encoded = utf8.encode(value);
      byteBuilder.add(encoded);
      offset += encoded.length;
    }
    offsets[rows.length] = offset;

    columns.add(
      BinaryColumn(
        name: name,
        data: byteBuilder.toBytes(),
        offsets: offsets,
        validity: validity,
        isUtf8: true,
      ),
    );
  }

  final table = ParquetTable(
    schema: schema,
    columns: columns,
    numRows: rows.length,
  );

  return writeParquetTable(
    table,
    options: const ParquetWriterOptions(
      compression: CompressionType.zstd,
    ),
  );
}

void main() {
  final wordsJson = (jsonDecode(
    File('assets/data/kosakata_lengkap.json').readAsStringSync(),
  ) as List<dynamic>)
      .whereType<Map<String, dynamic>>()
      .toList();

  final wordsParquet = _buildParquetFromRows(
    const [
      'id',
      'kata',
      'pelafalan',
      'kelasKata',
      'kategori',
      'dialek',
      'arti',
      'contoh',
      'terjemahan',
      'catatan',
    ],
    wordsJson,
  );
  File('assets/data/kosakata_lengkap.parquet').writeAsBytesSync(wordsParquet);
  stdout.writeln(
    'Wrote assets/data/kosakata_lengkap.parquet (${wordsJson.length} rows, ${wordsParquet.length} bytes)',
  );

  final categoriesJson = (jsonDecode(
    File('assets/data/kategori.json').readAsStringSync(),
  ) as List<dynamic>)
      .whereType<Map<String, dynamic>>()
      .toList();

  final categoriesParquet = _buildParquetFromRows(
    const ['id', 'nama', 'deskripsi', 'ikon'],
    categoriesJson,
  );
  File('assets/data/kategori.parquet').writeAsBytesSync(categoriesParquet);
  stdout.writeln(
    'Wrote assets/data/kategori.parquet (${categoriesJson.length} rows, ${categoriesParquet.length} bytes)',
  );
}
