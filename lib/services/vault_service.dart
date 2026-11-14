import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography_flutter/cryptography_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class VaultService {
  VaultService();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  final Cryptography _cryptography = FlutterCryptography.defaultInstance;
  late final AesGcm _aes = _cryptography.aesGcm();

  Uint8List? _masterKeyBytes;

  static const String _pinWrapKey = 'vault_pin_wrap';
  static const String _recoveryWrapKey = 'vault_recovery_wrap';

  static const int _iterations = 210000;
  static const int _fileChunkSize = 4 * 1024 * 1024;
  static const List<int> _fileMagic = [0x56, 0x4c, 0x54, 0x31];

  // Check whether the Vault has already been created.
  Future<bool> isVaultCreated() async {
    final value = await _storage.read(key: _pinWrapKey);
    return value != null;
  }

  // Generate secure random bytes.
  Uint8List _randomBytes(int length) {
    final random = Random.secure();

    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  // Convert bytes to hexadecimal text.
  String _toHex(List<int> bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  // Derive an encryption key from PIN or Recovery Key.
  Future<SecretKey> _deriveKey(String secret, Uint8List salt) async {
    final algorithm = _cryptography.pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: 256,
    );

    return algorithm.deriveKeyFromPassword(password: secret, nonce: salt);
  }

  // Encrypt the master key using a PIN or Recovery Key.
  Future<String> _wrapMasterKey(Uint8List masterKey, String secret) async {
    final salt = _randomBytes(16);
    final wrappingKey = await _deriveKey(secret, salt);

    final box = await _aes.encrypt(masterKey, secretKey: wrappingKey);

    return jsonEncode({
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'cipherText': base64Encode(box.cipherText),
    });
  }

  // Decrypt the master key.
  Future<Uint8List> _unwrapMasterKey(String wrappedData, String secret) async {
    final data = jsonDecode(wrappedData) as Map<String, dynamic>;

    final salt = base64Decode(data['salt']);
    final nonce = base64Decode(data['nonce']);
    final mac = base64Decode(data['mac']);
    final cipherText = base64Decode(data['cipherText']);

    final wrappingKey = await _deriveKey(secret, salt);

    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(mac));

    final decrypted = await _aes.decrypt(box, secretKey: wrappingKey);

    return Uint8List.fromList(decrypted);
  }

  // Create the Vault with a four-digit PIN.
  // Save the returned Recovery Key somewhere safe.
  Future<String> createVault(String pin) async {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw Exception('PIN must contain exactly 4 digits.');
    }

    if (await isVaultCreated()) {
      throw Exception('Vault has already been created.');
    }

    final masterKey = _randomBytes(32);

    // Generate a 32-byte Recovery Key.
    final recoveryKey = _toHex(_randomBytes(32));

    final pinWrapped = await _wrapMasterKey(masterKey, pin);

    final recoveryWrapped = await _wrapMasterKey(masterKey, recoveryKey);

    await _storage.write(key: _pinWrapKey, value: pinWrapped);

    await _storage.write(key: _recoveryWrapKey, value: recoveryWrapped);

    _masterKeyBytes = Uint8List.fromList(masterKey);

    return recoveryKey;
  }

  // Unlock the Vault using the PIN.
  Future<bool> unlockWithPin(String pin) async {
    try {
      if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
        return false;
      }

      final wrapped = await _storage.read(key: _pinWrapKey);

      if (wrapped == null) return false;

      final masterKey = await _unwrapMasterKey(wrapped, pin);

      if (masterKey.length != 32) return false;

      _masterKeyBytes = masterKey;

      return true;
    } catch (_) {
      return false;
    }
  }

  // Unlock the Vault using the Recovery Key.
  Future<bool> unlockWithRecoveryKey(String recoveryKey) async {
    try {
      final wrapped = await _storage.read(key: _recoveryWrapKey);

      if (wrapped == null) return false;

      final masterKey = await _unwrapMasterKey(
        wrapped,
        recoveryKey.trim().toLowerCase(),
      );

      if (masterKey.length != 32) return false;

      _masterKeyBytes = masterKey;

      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!RegExp(r'^\d{4}$').hasMatch(newPin)) {
      throw ArgumentError('PIN must contain exactly 4 digits.');
    }

    final wrapped = await _storage.read(key: _pinWrapKey);
    if (wrapped == null) {
      throw StateError('Vault has not been created.');
    }

    final masterKey = await _unwrapMasterKey(wrapped, currentPin);
    if (masterKey.length != 32) {
      throw StateError('Incorrect current PIN.');
    }

    final newWrapped = await _wrapMasterKey(masterKey, newPin);
    await _storage.write(key: _pinWrapKey, value: newWrapped);

    _masterKeyBytes?.fillRange(0, _masterKeyBytes!.length, 0);
    _masterKeyBytes = masterKey;
  }

  Future<bool> resetPinWithRecoveryKey({
    required String recoveryKey,
    required String newPin,
  }) async {
    if (!RegExp(r'^\d{4}$').hasMatch(newPin)) return false;

    try {
      final wrapped = await _storage.read(key: _recoveryWrapKey);
      if (wrapped == null) return false;

      final masterKey = await _unwrapMasterKey(
        wrapped,
        recoveryKey.trim().toLowerCase(),
      );
      if (masterKey.length != 32) return false;

      final newWrapped = await _wrapMasterKey(masterKey, newPin);
      await _storage.write(key: _pinWrapKey, value: newWrapped);

      _masterKeyBytes?.fillRange(0, _masterKeyBytes!.length, 0);
      _masterKeyBytes = masterKey;
      return true;
    } catch (_) {
      return false;
    }
  }

  // Check whether the Vault is currently unlocked.
  bool get isUnlocked => _masterKeyBytes != null;

  // Lock the Vault and clear the in-memory key.
  void lock() {
    _masterKeyBytes?.fillRange(0, _masterKeyBytes!.length, 0);

    _masterKeyBytes = null;
  }

  // --------------------------------------------------
  // PRIVATE TEXT ENCRYPTION
  // --------------------------------------------------

  // Encrypt private text before saving it in the database.
  Future<Map<String, String>> encryptText(String text) async {
    if (!isUnlocked) {
      throw Exception('Unlock the Vault first.');
    }

    final secretBox = await _aes.encrypt(
      utf8.encode(text),
      secretKey: SecretKey(_masterKeyBytes!),
    );

    return {
      'encrypted_text': base64Encode(secretBox.cipherText),
      'nonce': base64Encode(secretBox.nonce),
      'mac': base64Encode(secretBox.mac.bytes),
    };
  }

  // Decrypt private text when displaying it in the Vault.
  Future<String> decryptText({
    required String encryptedText,
    required String nonce,
    required String mac,
  }) async {
    if (!isUnlocked) {
      throw Exception('Unlock the Vault first.');
    }

    final secretBox = SecretBox(
      base64Decode(encryptedText),
      nonce: base64Decode(nonce),
      mac: Mac(base64Decode(mac)),
    );

    final decryptedBytes = await _aes.decrypt(
      secretBox,
      secretKey: SecretKey(_masterKeyBytes!),
    );

    return utf8.decode(decryptedBytes);
  }

  // --------------------------------------------------
  // PHOTO AND VIDEO ENCRYPTION
  // --------------------------------------------------

  // Get the private Vault directory.
  Future<Directory> _getVaultDirectory() async {
    final appDirectory = await getApplicationSupportDirectory();

    final vaultDirectory = Directory(
      p.join(appDirectory.path, 'private_vault'),
    );

    if (!await vaultDirectory.exists()) {
      await vaultDirectory.create(recursive: true);
    }

    return vaultDirectory;
  }

  // Encrypt a photo or video and save it inside the Vault.
  Future<File> encryptFile(
    File sourceFile, {
    void Function(int completed, int total)? onProgress,
  }) async {
    if (!isUnlocked) {
      throw Exception('Unlock the Vault first.');
    }

    if (!await sourceFile.exists()) {
      throw Exception('Source file does not exist.');
    }

    final directory = await _getVaultDirectory();
    final fileName = '${_toHex(_randomBytes(16))}.vault';
    final encryptedFile = File(p.join(directory.path, fileName));

    RandomAccessFile? input;
    RandomAccessFile? output;

    try {
      final totalBytes = await sourceFile.length();
      input = await sourceFile.open();
      output = await encryptedFile.open(mode: FileMode.writeOnly);

      final noncePrefix = _randomBytes(8);
      await output.writeFrom(_fileMagic);
      await output.writeFrom(noncePrefix);

      var chunkIndex = 0;
      var completedBytes = 0;
      while (true) {
        final clearText = await input.read(_fileChunkSize);
        if (clearText.isEmpty) break;

        final indexBytes = _uint32Bytes(chunkIndex);
        final box = await _aes.encrypt(
          clearText,
          secretKey: SecretKey(_masterKeyBytes!),
          nonce: [...noncePrefix, ...indexBytes],
          aad: [
            ..._fileMagic,
            ...indexBytes,
            ..._uint32Bytes(clearText.length),
          ],
        );

        await output.writeFrom(_uint32Bytes(clearText.length));
        await output.writeFrom(box.mac.bytes);
        await output.writeFrom(box.cipherText);
        chunkIndex++;
        completedBytes += clearText.length;
        onProgress?.call(completedBytes, totalBytes);
      }

      final finalIndex = _uint32Bytes(chunkIndex);
      final finalBox = await _aes.encrypt(
        const <int>[],
        secretKey: SecretKey(_masterKeyBytes!),
        nonce: [...noncePrefix, ...finalIndex],
        aad: [..._fileMagic, ...finalIndex, 0, 0, 0, 0],
      );
      await output.writeFrom(const [0, 0, 0, 0]);
      await output.writeFrom(finalBox.mac.bytes);
      await output.flush();
      onProgress?.call(totalBytes, totalBytes);
    } catch (_) {
      await input?.close();
      input = null;
      await output?.close();
      output = null;
      if (await encryptedFile.exists()) {
        await encryptedFile.delete();
      }
      rethrow;
    } finally {
      await input?.close();
      await output?.close();
    }

    return encryptedFile;
  }

  // Decrypt a Vault file into a temporary app-private file.
  Future<File> decryptFile(
    File encryptedFile,
    String originalFileName, {
    int? originalLength,
    void Function(int completed, int total)? onProgress,
  }) async {
    if (!isUnlocked) {
      throw Exception('Unlock the Vault first.');
    }
    await _ensureVaultFile(encryptedFile);

    final tempDirectory = await getTemporaryDirectory();
    final safeName = p.basename(originalFileName);
    final outputFile = File(
      p.join(tempDirectory.path, '${_toHex(_randomBytes(8))}_$safeName'),
    );

    RandomAccessFile? input;
    RandomAccessFile? output;

    try {
      input = await encryptedFile.open();
      output = await outputFile.open(mode: FileMode.writeOnly);

      final magic = await _readExact(input, _fileMagic.length);
      if (!_bytesEqual(magic, _fileMagic)) {
        throw const FormatException('Invalid Vault file.');
      }

      final noncePrefix = await _readExact(input, 8);
      var chunkIndex = 0;
      var completedBytes = 0;
      final totalBytes = originalLength != null && originalLength >= 0
          ? originalLength
          : await encryptedFile.length();

      while (true) {
        final lengthBytes = await _readExact(input, 4);
        final length = _readUint32(lengthBytes);
        if (length > _fileChunkSize) {
          throw const FormatException('Invalid Vault file chunk.');
        }

        final macBytes = await _readExact(input, 16);
        final indexBytes = _uint32Bytes(chunkIndex);
        final aad = [..._fileMagic, ...indexBytes, ..._uint32Bytes(length)];
        final cipherText = await _readExact(input, length);

        final clearText = await _aes.decrypt(
          SecretBox(
            cipherText,
            nonce: [...noncePrefix, ...indexBytes],
            mac: Mac(macBytes),
          ),
          secretKey: SecretKey(_masterKeyBytes!),
          aad: aad,
        );

        if (length == 0) {
          if (await input.length() != await input.position()) {
            throw const FormatException('Invalid Vault file ending.');
          }
          break;
        }

        await output.writeFrom(clearText);
        chunkIndex++;
        completedBytes += clearText.length;
        onProgress?.call(
          completedBytes > totalBytes ? totalBytes : completedBytes,
          totalBytes,
        );
      }

      await output.flush();
      onProgress?.call(totalBytes, totalBytes);
      return outputFile;
    } catch (_) {
      await input?.close();
      input = null;
      await output?.close();
      output = null;
      if (await outputFile.exists()) {
        await outputFile.delete();
      }
      rethrow;
    } finally {
      await input?.close();
      await output?.close();
    }
  }

  Future<VaultVideoServer> serveVideo(
    File encryptedFile,
    int plainLength,
  ) async {
    if (!isUnlocked) {
      throw StateError('Unlock the Vault first.');
    }
    await _ensureVaultFile(encryptedFile);
    if (plainLength < 0 || !await encryptedFile.exists()) {
      throw ArgumentError('Invalid video file.');
    }

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final token = base64UrlEncode(_randomBytes(24));
    server.listen((request) async {
      if (request.uri.path != '/$token') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      try {
        await _serveVideoRequest(request, encryptedFile, plainLength);
      } catch (error, stackTrace) {
        stderr.writeln('Vault video stream failed: $error\n$stackTrace');
        await request.response.close();
      }
    });
    return VaultVideoServer(
      server,
      Uri.parse('http://127.0.0.1:${server.port}/$token'),
    );
  }

  Future<void> _serveVideoRequest(
    HttpRequest request,
    File encryptedFile,
    int plainLength,
  ) async {
    if (request.method != 'GET' && request.method != 'HEAD') {
      request.response.statusCode = HttpStatus.methodNotAllowed;
      await request.response.close();
      return;
    }

    var start = 0;
    var end = plainLength - 1;
    final range = request.headers.value(HttpHeaders.rangeHeader);
    if (range != null) {
      final match = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range);
      if (match == null || plainLength == 0) {
        await _rejectVideoRange(request);
        return;
      }
      final rangeStart = match.group(1)!;
      final rangeEnd = match.group(2)!;
      if (rangeStart.isEmpty) {
        final suffixLength = int.tryParse(rangeEnd);
        if (suffixLength == null || suffixLength <= 0) {
          await _rejectVideoRange(request);
          return;
        }
        start = (plainLength - suffixLength).clamp(0, plainLength).toInt();
      } else {
        start = int.parse(rangeStart);
        end = rangeEnd.isEmpty ? plainLength - 1 : int.parse(rangeEnd);
      }
      if (start >= plainLength || end < start) {
        await _rejectVideoRange(request);
        return;
      }
      end = end.clamp(0, plainLength - 1).toInt();
      request.response.statusCode = HttpStatus.partialContent;
      request.response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$end/$plainLength',
      );
    }

    final responseLength = plainLength == 0 ? 0 : end - start + 1;
    request.response.headers
      ..set(HttpHeaders.acceptRangesHeader, 'bytes')
      ..set(HttpHeaders.contentTypeHeader, 'video/mp4')
      ..set(HttpHeaders.contentLengthHeader, responseLength);

    if (request.method == 'HEAD' || responseLength == 0) {
      await request.response.close();
      return;
    }

    final input = await encryptedFile.open();
    try {
      final magic = await _readExact(input, _fileMagic.length);
      if (!_bytesEqual(magic, _fileMagic)) {
        throw const FormatException('Invalid Vault file.');
      }
      final noncePrefix = await _readExact(input, 8);
      await input.setPosition(_fileMagic.length + noncePrefix.length);
      final chunkSize = _readUint32(await _readExact(input, 4));
      if (chunkSize == 0 || chunkSize > _fileChunkSize) {
        throw const FormatException('Invalid Vault video chunk.');
      }
      final firstChunk = start ~/ chunkSize;
      final lastChunk = end ~/ chunkSize;

      for (var index = firstChunk; index <= lastChunk; index++) {
        if (!isUnlocked) throw StateError('Vault was locked.');
        final offset = _fileMagic.length + 8 + index * (chunkSize + 20);
        await input.setPosition(offset);
        final length = _readUint32(await _readExact(input, 4));
        final expectedLength = (plainLength - index * chunkSize).clamp(
          0,
          chunkSize,
        );
        if (length != expectedLength || length == 0) {
          throw const FormatException('Invalid Vault file chunk.');
        }
        final mac = await _readExact(input, 16);
        final cipherText = await _readExact(input, length);
        final indexBytes = _uint32Bytes(index);
        final clearText = await _aes.decrypt(
          SecretBox(
            cipherText,
            nonce: [...noncePrefix, ...indexBytes],
            mac: Mac(mac),
          ),
          secretKey: SecretKey(_masterKeyBytes!),
          aad: [..._fileMagic, ...indexBytes, ..._uint32Bytes(length)],
        );
        final chunkStart = index * chunkSize;
        final from = (start - chunkStart).clamp(0, clearText.length);
        final to = (end - chunkStart + 1).clamp(from, clearText.length);
        request.response.add(clearText.sublist(from, to));
      }
      await request.response.close();
    } finally {
      await input.close();
    }
  }

  Future<void> _rejectVideoRange(HttpRequest request) async {
    request.response
      ..statusCode = HttpStatus.requestedRangeNotSatisfiable
      ..headers.set(HttpHeaders.contentRangeHeader, 'bytes */*');
    await request.response.close();
  }

  Future<void> deleteEncryptedFile(String filePath) async {
    final file = File(filePath);
    await _ensureVaultFile(file);

    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> _ensureVaultFile(File file) async {
    final directory = await _getVaultDirectory();
    if (p.normalize(file.absolute.parent.path) !=
        p.normalize(directory.absolute.path)) {
      throw ArgumentError('File is outside the private Vault.');
    }
  }

  Future<List<int>> _readExact(RandomAccessFile file, int count) async {
    final bytes = await file.read(count);
    if (bytes.length != count) {
      throw const FormatException('Vault file is incomplete.');
    }
    return bytes;
  }

  List<int> _uint32Bytes(int value) => [
    (value >> 24) & 0xff,
    (value >> 16) & 0xff,
    (value >> 8) & 0xff,
    value & 0xff,
  ];

  int _readUint32(List<int> bytes) =>
      (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];

  bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;

    var difference = 0;

    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }

    return difference == 0;
  }
}

class VaultVideoServer {
  final HttpServer _server;
  final Uri uri;

  VaultVideoServer(this._server, this.uri);

  Future<void> close() => _server.close(force: true);
}
