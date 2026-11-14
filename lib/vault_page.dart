import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

import 'database_helper.dart';
import 'app_language.dart';
import 'services/vault_service.dart';

class VaultPage extends StatefulWidget {
  final VaultService vaultService;

  final Color backgroundColor;
  final Color surfaceColor;
  final Color goldColor;
  final Color whiteColor;
  final Color mutedColor;
  final Color dangerColor;

  const VaultPage({
    super.key,
    required this.vaultService,
    required this.backgroundColor,
    required this.surfaceColor,
    required this.goldColor,
    required this.whiteColor,
    required this.mutedColor,
    required this.dangerColor,
  });

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> with WidgetsBindingObserver {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  final _recoveryController = TextEditingController();
  final _searchController = TextEditingController();

  final _database = DatabaseHelper.instance;

  bool _checking = true;
  bool _created = false;
  bool _unlocked = false;
  bool _busy = false;
  bool _pickerActive = false;
  bool _recoveryMode = false;
  bool _mediaDialogOpen = false;
  bool _selectionMode = false;
  bool _longPressSelected = false;
  Timer? _selectionTimer;
  double _fileProgress = 0;
  String _fileOperation = '';
  String _filter = 'all';

  List<Map<String, dynamic>> _clips = [];
  final Set<int> _selectedIds = {};

  VaultService get _vault => widget.vaultService;

  List<Map<String, dynamic>> get _visibleClips {
    final query = _searchController.text.trim().toLowerCase();
    return _clips.where((clip) {
      final type = clip['media_type'] as String? ?? 'text';
      if (_filter != 'all' && type != _filter) return false;

      final searchable = type == 'text'
          ? clip['display_text'] as String? ?? ''
          : clip['display_name'] as String? ?? '';
      return query.isEmpty || searchable.toLowerCase().contains(query);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkVault();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_unlocked &&
        !_pickerActive &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      _lockVault(showMessage: false);
      if (_mediaDialogOpen &&
          Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }

  Future<void> _checkVault() async {
    final created = await _vault.isVaultCreated();

    if (!mounted) return;

    setState(() {
      _created = created;
      _checking = false;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vault.lock();

    _pinController.dispose();
    _confirmController.dispose();
    _recoveryController.dispose();
    _searchController.dispose();
    _selectionTimer?.cancel();

    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  // --------------------------------------------------
  // CREATE VAULT
  // --------------------------------------------------

  Future<void> _createVault() async {
    final pin = _pinController.text.trim();
    final confirm = _confirmController.text.trim();

    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      _message('ሚስጥራዊ ቁጥሩ 4 አሃዝ መሆን አለበት።');
      return;
    }

    if (pin != confirm) {
      _message('ሚስጥራዊ ቁጥሮቹ አይዛመዱም።');
      return;
    }

    setState(() => _busy = true);

    try {
      final recoveryKey = await _vault.createVault(pin);

      if (!mounted) return;

      setState(() {
        _created = true;
        _unlocked = true;
        _busy = false;
      });

      _pinController.clear();
      _confirmController.clear();

      await _showRecoveryKey(recoveryKey);
      await _loadClips();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _busy = false;
        _fileProgress = 0;
        _fileOperation = '';
      });
      _message('የግል ማከማቻውን ማዘጋጀት አልተቻለም: $e');
    }
  }

  Future<void> _showRecoveryKey(String key) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: widget.surfaceColor,
          title: Text('የመመለሻ ቁልፍዎ', style: TextStyle(color: widget.goldColor)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: Colors.green,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                'ይህን ቁልፍ በደህና ቦታ ያስቀምጡ። '
                'ሚስጥራዊ ቁጥርዎን ከረሱ ለመመለስ ይጠቀሙበታል።',
                style: TextStyle(color: widget.whiteColor),
              ),
              const SizedBox(height: 16),
              SelectableText(
                key,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: widget.goldColor,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: key));

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('የመመለሻ ቁልፉ ተቀድቷል።')),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('ቅዳ'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('አስቀምጫለሁ'),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // UNLOCK VAULT
  // --------------------------------------------------

  Future<void> _unlockVault() async {
    if (_recoveryMode) {
      final newPin = _pinController.text.trim();
      if (!RegExp(r'^\d{4}$').hasMatch(newPin)) {
        _message('አዲሱ ሚስጥራዊ ቁጥር 4 አሃዝ መሆን አለበት።');
        return;
      }
      if (newPin != _confirmController.text.trim()) {
        _message('አዲሶቹ ሚስጥራዊ ቁጥሮች አይዛመዱም።');
        return;
      }
    }

    setState(() => _busy = true);

    try {
      final success = _recoveryMode
          ? await _vault.resetPinWithRecoveryKey(
              recoveryKey: _recoveryController.text.trim(),
              newPin: _pinController.text.trim(),
            )
          : await _vault.unlockWithPin(_pinController.text.trim());

      if (!mounted) return;

      if (!success) {
        setState(() => _busy = false);
        _message(
          _recoveryMode ? 'የመመለሻ ቁልፉ ትክክል አይደለም።' : 'ሚስጥራዊ ቁጥሩ ትክክል አይደለም።',
        );
        return;
      }

      setState(() {
        _unlocked = true;
        _busy = false;
        _recoveryMode = false;
      });

      _pinController.clear();
      _confirmController.clear();
      _recoveryController.clear();

      await _loadClips();
    } catch (e) {
      if (!mounted) return;

      setState(() => _busy = false);
      _message('የግል ማከማቻውን መክፈት አልተቻለም።');
    }
  }

  void _lockVault({bool showMessage = true}) {
    _vault.lock();

    setState(() {
      _unlocked = false;
      _clips.clear();
      _selectedIds.clear();
      _selectionMode = false;
      _pinController.clear();
      _confirmController.clear();
      _recoveryController.clear();
    });

    if (showMessage) _message('የግል ማከማቻው ተቆልፏል።');
  }

  Future<void> _changePin() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final values = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.surfaceColor,
        title: const Text('ሚስጥራዊ ቁጥር ቀይር'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogPinField(currentController, 'የአሁኑ ቁጥር'),
            const SizedBox(height: 12),
            _dialogPinField(newController, 'አዲስ ቁጥር'),
            const SizedBox(height: 12),
            _dialogPinField(confirmController, 'አዲሱን እንደገና ያስገቡ'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ተወው'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, [
              currentController.text.trim(),
              newController.text.trim(),
              confirmController.text.trim(),
            ]),
            child: const Text('ቀይር'),
          ),
        ],
      ),
    );

    currentController.dispose();
    newController.dispose();
    confirmController.dispose();

    if (values == null || !mounted) return;
    if (!RegExp(r'^\d{4}$').hasMatch(values[1])) {
      _message('አዲሱ ቁጥር 4 አሃዝ መሆን አለበት።');
      return;
    }
    if (values[1] != values[2]) {
      _message('አዲሶቹ ቁጥሮች አይዛመዱም።');
      return;
    }

    try {
      await _vault.changePin(currentPin: values[0], newPin: values[1]);
      if (mounted) _message('ሚስጥራዊ ቁጥሩ ተቀይሯል።');
    } catch (error) {
      if (mounted) _message('ቁጥሩን መቀየር አልተቻለም: $error');
    }
  }

  Widget _dialogPinField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      maxLength: 4,
      obscureText: true,
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        labelText: AppLanguage.translate(label),
        counterText: '',
      ),
    );
  }

  // --------------------------------------------------
  // LOAD PRIVATE CLIPS
  // --------------------------------------------------

  Future<void> _loadClips() async {
    if (!_vault.isUnlocked) return;

    try {
      final records = await _database.getPrivateTexts();

      final List<Map<String, dynamic>> decryptedClips = [];

      for (final record in records) {
        try {
          final decryptedText = await _vault.decryptText(
            encryptedText: record['encrypted_text'] as String,
            nonce: record['nonce'] as String,
            mac: record['mac'] as String,
          );

          final type = record['media_type'] as String? ?? 'text';
          decryptedClips.add({
            ...record,
            if (type == 'text')
              'display_text': decryptedText
            else
              'display_name': decryptedText,
          });
        } catch (_) {
          decryptedClips.add({
            ...record,
            'display_text': 'ይዘቱን መክፈት አልተቻለም።',
            'display_name': 'የፋይል ስም አልተነበበም።',
          });
        }
      }

      if (!mounted) return;

      setState(() {
        _clips = decryptedClips;
      });
    } catch (e) {
      _message('የግል መረጃውን ማምጣት አልተቻለም: $e');
    }
  }

  // --------------------------------------------------
  // ADD / EDIT PRIVATE CLIP
  // --------------------------------------------------

  Future<void> _showClipEditor({int? id, String initialText = ''}) async {
    final controller = TextEditingController(text: initialText);

    if (!mounted) return;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: widget.surfaceColor,
          title: Text(
            id == null ? 'የግል ጽሑፍ ጨምር' : 'የግል ጽሑፉን አስተካክል',
            style: TextStyle(color: widget.goldColor),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 7,
            minLines: 3,
            style: TextStyle(color: widget.whiteColor),
            decoration: InputDecoration(
              hintText: 'የግል ጽሑፍዎን እዚህ ይጻፉ...',
              hintStyle: TextStyle(color: widget.mutedColor),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(
                  color: widget.mutedColor.withValues(alpha: 0.4),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: widget.goldColor),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('ተወው'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, controller.text.trim());
              },
              child: const Text('አስቀምጥ'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (result == null || result.isEmpty) return;

    try {
      final encrypted = await _vault.encryptText(result);

      if (id == null) {
        await _database.savePrivateText(
          encryptedText: encrypted['encrypted_text']!,
          nonce: encrypted['nonce']!,
          mac: encrypted['mac']!,
        );
      } else {
        await _database.updatePrivateText(
          id: id,
          encryptedText: encrypted['encrypted_text']!,
          nonce: encrypted['nonce']!,
          mac: encrypted['mac']!,
        );
      }

      await _loadClips();

      if (!mounted) return;

      _message(id == null ? 'ጽሑፉ ተቀምጧል።' : 'ጽሑፉ ተሻሽሏል።');
    } catch (e) {
      _message('ጽሑፉን ማስቀመጥ አልተቻለም: $e');
    }
  }

  Future<List<File>> _pickFilesFromDevice({required bool video}) async {
    final file = await FilePicker.pickFile(
      type: video ? FileType.video : FileType.image,
    );

    if (file == null || file.path == null || file.path!.isEmpty) {
      return const [];
    }

    return [File(file.path!)];
  }

  Future<void> _addMedia({required bool video}) async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _fileProgress = 0;
      _fileOperation = video
          ? 'ቪዲዮውን ወደ ማከማቻ በማስገባት ላይ...'
          : 'ምስሉን ወደ ማከማቻ በማስገባት ላይ...';
      _pickerActive = true;
    });

    try {
      final navigator = Navigator.of(context);
      List<File> deviceFiles = const [];
      List<AssetEntity> assets = const [];
      final permission = await PhotoManager.requestPermissionExtend();

      if (permission.hasAccess) {
        assets = await navigator.push<List<AssetEntity>>(
          MaterialPageRoute(
            builder: (_) => _VaultMediaPicker(
              video: video,
              backgroundColor: widget.backgroundColor,
              surfaceColor: widget.surfaceColor,
              goldColor: widget.goldColor,
              whiteColor: widget.whiteColor,
              mutedColor: widget.mutedColor,
            ),
          ),
        ) ?? const [];
      }

      if (!permission.hasAccess || assets.isEmpty) {
        deviceFiles = await _pickFilesFromDevice(video: video);
      }

      _pickerActive = false;

      final filesToSave = <File>[];
      if (assets.isNotEmpty) {
        for (final asset in assets) {
          final file = await asset.originFile;
          if (file != null) filesToSave.add(file);
        }
      }
      filesToSave.addAll(deviceFiles);

      if (filesToSave.isEmpty) {
        if (mounted) {
          setState(() => _busy = false);
        }
        return;
      }

      var savedCount = 0;
      final failures = <String>[];
      final importedFiles = <File>[];

      for (final sourceFile in filesToSave) {
        var name = sourceFile.path.split(RegExp(r'[\\/]')).last;
        File? encryptedFile;
        try {
          final fileSize = await sourceFile.length();
          encryptedFile = await _vault.encryptFile(
            sourceFile,
            onProgress: (completed, total) {
              if (!mounted) return;
              setState(() {
                _fileProgress = total == 0
                    ? 1
                    : (completed / total).clamp(0, 1).toDouble();
                _fileOperation = name;
              });
            },
          );
          final encryptedName = await _vault.encryptText(name);
          await _database.savePrivateFile(
            mediaType: video ? 'video' : 'image',
            filePath: encryptedFile.path,
            encryptedName: encryptedName['encrypted_text']!,
            nonce: encryptedName['nonce']!,
            mac: encryptedName['mac']!,
            fileSize: fileSize,
          );
          savedCount++;
          importedFiles.add(sourceFile);
        } catch (error) {
          if (encryptedFile != null) {
            try {
              await _vault.deleteEncryptedFile(encryptedFile.path);
            } catch (cleanupError) {
              failures.add(
                '$name: $error; ጊዜያዊውን ፋይል መሰረዝ አልተቻለም: $cleanupError',
              );
              continue;
            }
          }
          failures.add('$name: $error');
        }
      }

      if (!mounted) return;
      setState(() {
        _busy = false;
        _fileProgress = 0;
        _fileOperation = '';
      });
      await _loadClips();

      if (!mounted) return;
      var deletedOriginals = 0;
      var originalStatus = 'ዋና ፋይሎቹ በስልኩ ላይ ቀርተዋል።';
      if (importedFiles.isNotEmpty) {
        final deleteOriginals = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: widget.surfaceColor,
            title: const Text('ዋናዎቹን ፋይሎች ይሰርዙ?'),
            content: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected media is encrypted and saved to private storage.',
                ),
                SizedBox(height: 8),
                Text(
                  'Original files remain on your phone unless you approve deletion.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('ይቀሩ'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('አጥፋ'),
              ),
            ],
          ),
        );
        if (deleteOriginals == true) {
          for (final file in importedFiles) {
            try {
              if (await file.exists()) {
                await file.delete();
                deletedOriginals++;
              }
            } catch (_) {
              // Ignore deletion failures.
            }
          }
          originalStatus = '$deletedOriginals የመሠረት ፋይሎች ተሰርዘዋል።';
        }
      }
      if (failures.isEmpty) {
        _message('$savedCount ፋይል በግል ማከማቻ ተቀምጧል። $originalStatus');
      } else {
        _message(
          '$savedCount ፋይል ተቀምጧል። '
          '${failures.length} ፋይል ማስቀመጥ አልተቻለም: ${failures.first} '
          '$originalStatus',
        );
      }
    } catch (error) {
      _pickerActive = false;
      if (mounted) _message('ፋይል መምረጥ አልተቻለም: $error');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _fileProgress = 0;
          _fileOperation = '';
        });
      }
    }
  }

  Future<void> _openMedia(Map<String, dynamic> item) async {
    if (_busy) return;
    final encryptedPath = item['file_path'] as String?;
    if (encryptedPath == null) {
      _message('የፋይሉን መገኛ ማግኘት አልተቻለም።');
      return;
    }

    File? decryptedFile;
    VideoPlayerController? player;
    VaultVideoServer? videoServer;
    Map<String, dynamic>? nextVideo;

    try {
      setState(() {
        _busy = true;
        _fileProgress = 0;
        _fileOperation = 'ፋይሉን በመክፈት ላይ...';
      });
      if ((item['media_type'] as String) == 'image') {
        decryptedFile = await _vault.decryptFile(
          File(encryptedPath),
          item['display_name'] as String? ?? 'private_media',
          originalLength: item['file_size'] as int?,
          onProgress: (completed, total) {
            if (!mounted) return;
            setState(() {
              _fileProgress = total == 0
                  ? 1
                  : (completed / total).clamp(0, 1).toDouble();
            });
          },
        );
        if (mounted) setState(() => _busy = false);
        if (!mounted) return;
        _mediaDialogOpen = true;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => Dialog(
            child: InteractiveViewer(
              child: Image.file(decryptedFile!, fit: BoxFit.contain),
            ),
          ),
        );
      } else {
        final fileSize = item['file_size'] as int?;
        if (fileSize == null || fileSize <= 0) {
          throw const FormatException('Invalid video length.');
        }
        videoServer = await _vault.serveVideo(File(encryptedPath), fileSize);
        player = VideoPlayerController.networkUrl(videoServer.uri);
        await player.initialize();
        if (!mounted) return;
        await player.play();
        if (!mounted) return;
        setState(() => _busy = false);
        final videos = _clips
            .where((clip) => clip['media_type'] == 'video')
            .toList();
        final videoIndex = videos.indexWhere(
          (clip) => clip['id'] == item['id'],
        );
        _mediaDialogOpen = true;
        nextVideo = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => _VaultVideoDialog(
            controller: player!,
            previousVideo: videoIndex > 0 ? videos[videoIndex - 1] : null,
            nextVideo: videoIndex >= 0 && videoIndex + 1 < videos.length
                ? videos[videoIndex + 1]
                : null,
          ),
        );
      }
    } catch (error) {
      if (mounted) _message('ፋይሉን መክፈት አልተቻለም: $error');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _fileProgress = 0;
          _fileOperation = '';
        });
      }
      _mediaDialogOpen = false;
      await player?.dispose();
      await videoServer?.close();
      if (decryptedFile != null && await decryptedFile.exists()) {
        await decryptedFile.delete();
      }
    }
    if (mounted && nextVideo != null) {
      await _openMedia(nextVideo);
    }
  }

  // --------------------------------------------------
  // DELETE PRIVATE CLIP
  // --------------------------------------------------

  Future<void> _deleteClip(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: widget.surfaceColor,
          title: const Text('ይህን የግል ንጥል ይሰርዙ?'),
          content: const Text('ይህን ንጥል ለመሰረዝ እርግጠኛ ነዎት?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('ተወው'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text('ሰርዝ', style: TextStyle(color: widget.dangerColor)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final matches = _clips.where((clip) => clip['id'] == id);
    final filePath = matches.isEmpty
        ? null
        : matches.first['file_path'] as String?;

    try {
      if (filePath != null) {
        await _vault.deleteEncryptedFile(filePath);
      }
      await _database.deletePrivateItem(id);
      await _loadClips();

      if (!mounted) return;
      _message('ንጥሉ ተሰርዟል።');
    } catch (error) {
      if (mounted) _message('ንጥሉን መሰረዝ አልተቻለም: $error');
    }
  }

  void _startSelection(int id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelection(int id) {
    setState(() {
      if (!_selectedIds.add(id)) _selectedIds.remove(id);
      if (_selectedIds.isEmpty) _selectionMode = false;
    });
  }

  void _clearSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _deleteSelected() async {
    final selected = _clips
        .where((clip) => _selectedIds.contains(clip['id'] as int))
        .toList();
    if (selected.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.surfaceColor,
        title: const Text('የተመረጡትን ንጥሎች ይሰርዙ?'),
        content: Text('${selected.length} ንጥሎችን ለመሰረዝ እርግጠኛ ነዎት?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ተወው'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('ሰርዝ', style: TextStyle(color: widget.dangerColor)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    var deleted = 0;
    final failures = <String>[];
    for (final clip in selected) {
      final id = clip['id'] as int;
      try {
        final path = clip['file_path'] as String?;
        if (path != null) await _vault.deleteEncryptedFile(path);
        await _database.deletePrivateItem(id);
        deleted++;
      } catch (error) {
        failures.add('${clip['display_name'] ?? 'ጽሑፍ'}: $error');
      }
    }
    await _loadClips();
    if (!mounted) return;
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });
    _message(
      failures.isEmpty
          ? '$deleted ንጥሎች ተሰርዘዋል።'
          : '$deleted ንጥሎች ተሰርዘዋል። ${failures.length} አልተሳኩም: ${failures.first}',
    );
  }

  Future<Set<String>> _getRestoredNames() async {
    final paths = await PhotoManager.getAssetPathList(type: RequestType.common);
    final names = <String>{};
    for (final path in paths) {
      if (!path.name.toLowerCase().contains('clipboard history vault')) {
        continue;
      }
      final count = await path.assetCountAsync;
      for (var page = 0; page * 100 < count; page++) {
        final assets = await path.getAssetListPaged(page: page, size: 100);
        for (final asset in assets) {
          names.add((await asset.titleAsync).toLowerCase());
        }
      }
    }
    return names;
  }

  Future<String?> _resolveRestoreName(
    String originalName,
    Set<String> existingNames,
  ) async {
    if (!existingNames.contains(originalName.toLowerCase())) {
      return originalName;
    }
    final shouldRename = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.surfaceColor,
        title: const Text('ተመሳሳይ ስም አለ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('A file with this name already exists:'),
            const SizedBox(height: 6),
            SelectableText(originalName),
            const SizedBox(height: 6),
            const Text('Would you like to restore with a new name?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ዝለል'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('አዎ፣ ቀይር'),
          ),
        ],
      ),
    );
    if (shouldRename != true) return null;

    final dot = originalName.lastIndexOf('.');
    final baseName = dot > 0 ? originalName.substring(0, dot) : originalName;
    final extension = dot > 0 ? originalName.substring(dot) : '';
    var suffix = 1;
    var candidate = '$baseName ($suffix)$extension';
    while (existingNames.contains(candidate.toLowerCase())) {
      suffix++;
      candidate = '$baseName ($suffix)$extension';
    }
    return candidate;
  }

  Future<void> _restoreSelected() async {
    final selected = _clips
        .where(
          (clip) =>
              _selectedIds.contains(clip['id'] as int) &&
              (clip['media_type'] as String? ?? 'text') != 'text',
        )
        .toList();
    if (selected.isEmpty) {
      _message('ለመመለስ ምስል ወይም ቪዲዮ ይምረጡ።');
      return;
    }

    late final Set<String> existingNames;
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (!permission.hasAccess) {
        _message('ወደ ስልክ ማከማቻ ለመመለስ የሚዲያ ፈቃድ ያስፈልጋል።');
        return;
      }
      existingNames = await _getRestoredNames();
    } catch (error) {
      if (mounted) _message('የመመለሻ ፈቃድ ወይም ፋይል ስም ማምጣት አልተቻለም: $error');
      return;
    }
    var restored = 0;
    var skipped = 0;
    final failures = <String>[];
    setState(() {
      _busy = true;
      _fileProgress = 0;
      _fileOperation = 'የተመረጡትን ፋይሎች በመመለስ ላይ...';
    });

    for (var index = 0; index < selected.length; index++) {
      final clip = selected[index];
      final name = clip['display_name'] as String? ?? 'restored_media';
      final type = clip['media_type'] as String;
      final path = clip['file_path'] as String?;
      if (path == null) {
        failures.add('$name: የፋይሉ መገኛ የለም');
        continue;
      }

      try {
        final targetName = await _resolveRestoreName(name, existingNames);
        if (targetName == null) {
          skipped++;
          continue;
        }
        final decrypted = await _vault.decryptFile(
          File(path),
          targetName,
          originalLength: clip['file_size'] as int?,
          onProgress: (completed, total) {
            if (mounted) {
              setState(() {
                _fileProgress = total == 0 ? 1 : completed / total;
              });
            }
          },
        );
        try {
          if (type == 'image') {
            await PhotoManager.editor.saveImageWithPath(
              decrypted.path,
              title: targetName,
              relativePath: 'Pictures/Clipboard History Vault',
            );
          } else {
            await PhotoManager.editor.saveVideo(
              decrypted,
              title: targetName,
              relativePath: 'Movies/Clipboard History Vault',
            );
          }
          await _vault.deleteEncryptedFile(path);
          await _database.deletePrivateItem(clip['id'] as int);
          existingNames.add(targetName.toLowerCase());
          restored++;
        } finally {
          if (await decrypted.exists()) await decrypted.delete();
        }
      } catch (error) {
        failures.add('$name: $error');
      }
      if (mounted) {
        setState(() {
          _fileProgress = (index + 1) / selected.length;
          _fileOperation = name;
        });
      }
    }

    if (mounted) {
      setState(() {
        _busy = false;
        _fileProgress = 0;
        _fileOperation = '';
        _selectedIds.clear();
        _selectionMode = false;
      });
    }
    await _loadClips();
    if (!mounted) return;
    _message(
      failures.isEmpty
          ? '$restored ፋይሎች ተመልሰዋል። ${skipped > 0 ? '$skipped ተዘለሉ።' : ''}'
          : '$restored ተመልሰዋል፣ $skipped ተዘለሉ፣ ${failures.length} አልተሳኩም: ${failures.first}',
    );
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return Center(child: CircularProgressIndicator(color: widget.goldColor));
    }

    if (!_created) {
      return _buildSetupPage();
    }

    if (!_unlocked) {
      return _buildUnlockPage();
    }

    return _buildVaultContent();
  }

  // --------------------------------------------------
  // SETUP PAGE
  // --------------------------------------------------

  Widget _buildSetupPage() {
    return _authLayout(
      icon: Icons.lock_outline_rounded,
      title: 'የግል ማከማቻ ይፍጠሩ',
      subtitle: 'የግል መረጃዎን ለመጠበቅ 4 አሃዝ ሚስጥራዊ ቁጥር ያዘጋጁ።',
      children: [
        _pinField(controller: _pinController, hint: 'ሚስጥራዊ ቁጥር ያዘጋጁ'),
        const SizedBox(height: 14),
        _pinField(controller: _confirmController, hint: 'ቁጥሩን እንደገና ያስገቡ'),
        const SizedBox(height: 24),
        _actionButton(label: 'ማከማቻ ይፍጠሩ', onPressed: _createVault),
      ],
    );
  }

  // --------------------------------------------------
  // UNLOCK PAGE
  // --------------------------------------------------

  Widget _buildUnlockPage() {
    return _authLayout(
      icon: Icons.lock_rounded,
      title: 'የግል ማከማቻ',
      subtitle: 'የግል ማከማቻዎን ይክፈቱ።',
      children: [
        if (!_recoveryMode)
          _pinField(controller: _pinController, hint: 'ሚስጥራዊ ቁጥርዎን ያስገቡ')
        else ...[
          TextField(
            controller: _recoveryController,
            style: TextStyle(color: widget.whiteColor),
            decoration: _inputDecoration('የመመለሻ ቁልፍዎን ያስገቡ'),
          ),
          const SizedBox(height: 12),
          _pinField(controller: _pinController, hint: 'አዲስ ሚስጥራዊ ቁጥር'),
          const SizedBox(height: 12),
          _pinField(
            controller: _confirmController,
            hint: 'አዲሱን ቁጥር እንደገና ያስገቡ',
          ),
        ],
        const SizedBox(height: 24),
        _actionButton(
          label: _recoveryMode ? 'ሚስጥራዊ ቁጥሩን ቀይር' : 'ክፈት',
          onPressed: _unlockVault,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            setState(() {
              _recoveryMode = !_recoveryMode;
              _pinController.clear();
              _confirmController.clear();
              _recoveryController.clear();
            });
          },
          child: Text(
            _recoveryMode ? 'በሚስጥራዊ ቁጥር ይክፈቱ' : 'ቁጥሩን ረሱ? የመመለሻ ቁልፍ ይጠቀሙ',
            style: TextStyle(color: widget.goldColor),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // AUTHENTICATION LAYOUT
  // --------------------------------------------------

  Widget _authLayout({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 68, color: widget.goldColor),
              const SizedBox(height: 22),
              Text(
                title,
                style: TextStyle(
                  color: widget.goldColor,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: widget.mutedColor, fontSize: 14),
              ),
              const SizedBox(height: 32),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // PRIVATE CLIPS PAGE
  // --------------------------------------------------

  Widget _buildVaultContent() {
    final visibleClips = _visibleClips;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Row(
            children: [
              Icon(Icons.lock_rounded, color: widget.goldColor, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'የግል ማከማቻ',
                      style: TextStyle(
                        color: widget.goldColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${_clips.length} ንጥሎች',
                      style: TextStyle(color: widget.mutedColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _changePin,
                tooltip: AppLanguage.translate('ሚስጥራዊ ቁጥር ቀይር'),
                icon: Icon(Icons.password_rounded, color: widget.goldColor),
              ),
              IconButton(
                onPressed: _lockVault,
                tooltip: AppLanguage.translate('ማከማቻውን ቆልፍ'),
                icon: Icon(Icons.lock_outline_rounded, color: widget.goldColor),
              ),
              PopupMenuButton<String>(
                tooltip: AppLanguage.translate('ይዘት ጨምር'),
                icon: Icon(Icons.add_circle_outline, color: widget.goldColor),
                onSelected: (value) {
                  if (value == 'text') {
                    _showClipEditor();
                  } else {
                    _addMedia(video: value == 'video');
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'text', child: Text('ጽሑፍ ጨምር')),
                  PopupMenuItem(value: 'image', child: Text('ምስል ጨምር')),
                  PopupMenuItem(value: 'video', child: Text('ቪዲዮ ጨምር')),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: AppLanguage.translate('በግል ማከማቻ ውስጥ ፈልግ'),
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        SizedBox(
          height: 54,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            scrollDirection: Axis.horizontal,
            children: [
              _filterChip('all', 'ሁሉም'),
              _filterChip('text', 'ጽሑፍ'),
              _filterChip('image', 'ምስሎች'),
              _filterChip('video', 'ቪዲዮዎች'),
            ],
          ),
        ),
        Divider(color: widget.mutedColor.withValues(alpha: 0.2), height: 1),
        if (_selectionMode)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_selectedIds.length} ተመርጠዋል',
                        style: TextStyle(
                          color: widget.whiteColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _selectedIds.addAll(
                          visibleClips.map((clip) => clip['id'] as int),
                        );
                      }),
                      child: const Text('ሁሉንም ምረጥ'),
                    ),
                    IconButton(
                      onPressed: _clearSelection,
                      icon: const Icon(Icons.close),
                      tooltip: 'ምርጫውን ዝጋ',
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: _busy ? null : _restoreSelected,
                        icon: const Icon(Icons.restore),
                        label: const Text('ወደ ስልክ መልስ'),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: _busy ? null : _deleteSelected,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('ሰርዝ'),
                        style: TextButton.styleFrom(
                          foregroundColor: widget.dangerColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (_busy && _fileOperation.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _fileOperation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: widget.mutedColor, fontSize: 12),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _fileProgress == 0 ? null : _fileProgress,
                  color: widget.goldColor,
                ),
              ],
            ),
          ),
        Expanded(
          child: visibleClips.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.enhanced_encryption_rounded,
                        size: 55,
                        color: widget.mutedColor,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _clips.isEmpty ? 'የግል ማከማቻው ባዶ ነው' : 'የተገኘ ንጥል የለም',
                        style: TextStyle(
                          color: widget.whiteColor,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _clips.isEmpty
                            ? 'ከላይ ያለውን የመጨመሪያ ምልክት ተጠቅመው ይዘት ያስገቡ።'
                            : 'የፍለጋ ጽሑፉን ወይም የይዘት ክፍሉን ይቀይሩ።',
                        style: TextStyle(
                          color: widget.mutedColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visibleClips.length,
                  itemBuilder: (context, index) {
                    final clip = visibleClips[index];
                    final id = clip['id'] as int;
                    final type = clip['media_type'] as String? ?? 'text';
                    final isText = type == 'text';
                    final text = clip['display_text'] as String? ?? '';
                    final name = clip['display_name'] as String? ?? '';
                    final selected = _selectedIds.contains(id);

                    return Listener(
                      onPointerDown: (_) {
                        _selectionTimer?.cancel();
                        if (!_selectionMode) {
                          _selectionTimer = Timer(
                            const Duration(seconds: 2),
                            () {
                              if (!mounted) return;
                              _longPressSelected = true;
                              _startSelection(id);
                            },
                          );
                        }
                      },
                      onPointerUp: (_) => _selectionTimer?.cancel(),
                      onPointerCancel: (_) => _selectionTimer?.cancel(),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: widget.surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: widget.mutedColor.withValues(alpha: 0.15),
                          ),
                        ),
                        child: ListTile(
                          selected: selected,
                          selectedTileColor: widget.goldColor.withValues(
                            alpha: 0.1,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          onTap: () {
                            if (_longPressSelected) {
                              _longPressSelected = false;
                              return;
                            }
                            if (_selectionMode) {
                              _toggleSelection(id);
                            } else if (!isText) {
                              _openMedia(clip);
                            }
                          },
                          leading: Icon(
                            isText
                                ? Icons.text_snippet_outlined
                                : type == 'image'
                                ? Icons.image_outlined
                                : Icons.video_file_outlined,
                            color: widget.goldColor,
                            size: 28,
                          ),
                          title: Text(
                            isText ? text : name,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            translate: false,
                            style: TextStyle(
                              color: widget.whiteColor,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Row(
                              children: [
                                Text(
                                  type == 'text'
                                      ? 'ጽሑፍ'
                                      : type == 'image'
                                      ? 'ምስል'
                                      : 'ቪዲዮ',
                                  style: TextStyle(
                                    color: widget.goldColor,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    clip['created_at'].toString(),
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: widget.mutedColor,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          trailing: _selectionMode
                              ? Checkbox(
                                  value: selected,
                                  activeColor: widget.goldColor,
                                  onChanged: (_) => _toggleSelection(id),
                                )
                              : PopupMenuButton<String>(
                                  icon: Icon(
                                    Icons.more_vert,
                                    color: widget.mutedColor,
                                  ),
                                  onSelected: (value) {
                                    if (value == 'edit' && isText) {
                                      _showClipEditor(
                                        id: id,
                                        initialText: text,
                                      );
                                    } else if (value == 'open' && !isText) {
                                      _openMedia(clip);
                                    } else if (value == 'restore' && !isText) {
                                      setState(() {
                                        _selectionMode = true;
                                        _selectedIds.add(id);
                                      });
                                      _restoreSelected();
                                    } else if (value == 'delete') {
                                      _deleteClip(id);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    if (isText)
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('ጽሑፉን አስተካክል'),
                                      )
                                    else ...[
                                      const PopupMenuItem(
                                        value: 'open',
                                        child: Text('ክፈት'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'restore',
                                        child: Text('ወደ ስልክ መልስ'),
                                      ),
                                    ],
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('ሰርዝ'),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String value, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == value,
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }

  // --------------------------------------------------
  // REUSABLE WIDGETS
  // --------------------------------------------------

  Widget _pinField({
    required TextEditingController controller,
    required String hint,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      maxLength: 4,
      obscureText: true,
      style: TextStyle(color: widget.whiteColor, letterSpacing: 8),
      textAlign: TextAlign.center,
      decoration: _inputDecoration(hint).copyWith(counterText: ''),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: AppLanguage.translate(hint),
      hintStyle: TextStyle(color: widget.mutedColor, letterSpacing: 1),
      filled: true,
      fillColor: widget.surfaceColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: widget.goldColor),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: widget.goldColor,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.black,
                ),
              )
            : Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class _VaultVideoDialog extends StatefulWidget {
  final VideoPlayerController controller;
  final Map<String, dynamic>? previousVideo;
  final Map<String, dynamic>? nextVideo;

  const _VaultVideoDialog({
    required this.controller,
    required this.previousVideo,
    required this.nextVideo,
  });

  @override
  State<_VaultVideoDialog> createState() => _VaultVideoDialogState();
}

class _VaultVideoDialogState extends State<_VaultVideoDialog> {
  bool _wide = false;
  Offset? _lastDoubleTap;

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Future<void> _toggleWide() async {
    final wide = !_wide;
    await SystemChrome.setPreferredOrientations(
      wide
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    );
    if (mounted) setState(() => _wide = wide);
  }

  Future<void> _handleDoubleTap(
    VideoPlayerController controller,
    double width,
  ) async {
    final tap = _lastDoubleTap;
    if (tap == null || width <= 0) return;
    final position = controller.value.position;
    if (tap.dx < width / 3) {
      final target = position - const Duration(seconds: 5);
      await controller.seekTo(target < Duration.zero ? Duration.zero : target);
    } else if (tap.dx > width * 2 / 3) {
      final target = position + const Duration(seconds: 5);
      final duration = controller.value.duration;
      await controller.seekTo(target > duration ? duration : target);
    } else if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return Dialog(
      insetPadding: _wide
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Padding(
        padding: EdgeInsets.all(_wide ? 8 : 16),
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: controller,
          builder: (context, value, child) {
            return Column(
              mainAxisSize: _wide ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (_wide)
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: value.aspectRatio,
                        child: _videoSurface(controller),
                      ),
                    ),
                  )
                else
                  AspectRatio(
                    aspectRatio: value.aspectRatio,
                    child: _videoSurface(controller),
                  ),
                Row(
                  children: [
                    IconButton(
                      onPressed: widget.previousVideo == null
                          ? null
                          : () => Navigator.pop(context, widget.previousVideo),
                      icon: const Icon(Icons.skip_previous),
                      tooltip: AppLanguage.translate('ቀዳሚ ቪዲዮ'),
                    ),
                    IconButton(
                      onPressed: () async {
                        if (value.isPlaying) {
                          await controller.pause();
                        } else {
                          await controller.play();
                        }
                      },
                      icon: Icon(
                        value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: value.duration.inMilliseconds == 0
                            ? 0
                            : value.position.inMilliseconds
                                  .clamp(0, value.duration.inMilliseconds)
                                  .toDouble(),
                        max: value.duration.inMilliseconds == 0
                            ? 1
                            : value.duration.inMilliseconds.toDouble(),
                        onChanged: (position) {
                          controller.seekTo(
                            Duration(milliseconds: position.round()),
                          );
                        },
                      ),
                    ),
                    IconButton(
                      onPressed: _toggleWide,
                      icon: Icon(
                        _wide ? Icons.fullscreen_exit : Icons.fullscreen,
                      ),
                      tooltip: AppLanguage.translate(
                        _wide ? 'ጠባብ እይታ' : 'ሰፊ እይታ',
                      ),
                    ),
                    IconButton(
                      onPressed: widget.nextVideo == null
                          ? null
                          : () => Navigator.pop(context, widget.nextVideo),
                      icon: const Icon(Icons.skip_next),
                      tooltip: AppLanguage.translate('ቀጣይ ቪዲዮ'),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      tooltip: AppLanguage.translate('ዝጋ'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _videoSurface(VideoPlayerController controller) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        onDoubleTapDown: (details) => _lastDoubleTap = details.localPosition,
        onDoubleTap: () => _handleDoubleTap(controller, constraints.maxWidth),
        child: VideoPlayer(controller),
      ),
    );
  }
}

class _VaultMediaPicker extends StatefulWidget {
  final bool video;
  final Color backgroundColor;
  final Color surfaceColor;
  final Color goldColor;
  final Color whiteColor;
  final Color mutedColor;

  const _VaultMediaPicker({
    required this.video,
    required this.backgroundColor,
    required this.surfaceColor,
    required this.goldColor,
    required this.whiteColor,
    required this.mutedColor,
  });

  @override
  State<_VaultMediaPicker> createState() => _VaultMediaPickerState();
}

class _VaultMediaPickerState extends State<_VaultMediaPicker> {
  static const int _pageSize = 60;

  final ScrollController _scrollController = ScrollController();
  final Set<String> _selectedIds = {};
  List<AssetEntity> _assets = [];
  final Map<String, Future<Uint8List?>> _thumbnailCache = {};
  AssetPathEntity? _album;
  int _assetCount = 0;
  int _page = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMore);
    _loadFirstPage();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (!permission.hasAccess) {
        if (mounted) {
          setState(() {
            _loading = false;
            _permissionDenied = true;
          });
        }
        return;
      }

      final albums = await PhotoManager.getAssetPathList(
        onlyAll: true,
        type: widget.video ? RequestType.video : RequestType.image,
      );
      if (albums.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final album = albums.first;
      final count = await album.assetCountAsync;
      final assets = await album.getAssetListPaged(page: 0, size: _pageSize);
      if (!mounted) return;
      setState(() {
        _album = album;
        _assetCount = count;
        _assets = assets;
        _page = 1;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('ሚዲያውን ማምጣት አልተቻለም: $error')));
    }
  }

  void _loadMore() {
    if (!_scrollController.hasClients ||
        _loadingMore ||
        _assets.length >= _assetCount ||
        _album == null ||
        _scrollController.position.extentAfter > 500) {
      return;
    }
    _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    final album = _album;
    if (album == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final assets = await album.getAssetListPaged(
        page: nextPage,
        size: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _assets.addAll(assets);
        _page = nextPage;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('ተጨማሪ ሚዲያ ማምጣት አልተቻለም: $error')));
    }
  }

  void _toggleAsset(AssetEntity asset) {
    setState(() {
      if (!_selectedIds.add(asset.id)) _selectedIds.remove(asset.id);
    });
  }

  Future<Uint8List?> _thumbnailFor(AssetEntity asset) {
    final thumbnail = _thumbnailCache.putIfAbsent(
      asset.id,
      () => asset.thumbnailDataWithSize(const ThumbnailSize(240, 240)),
    );
    if (_thumbnailCache.length > 120) {
      final oldestId = _thumbnailCache.keys.first;
      if (oldestId != asset.id) _thumbnailCache.remove(oldestId);
    }
    return thumbnail;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.backgroundColor,
      appBar: AppBar(
        title: Text(widget.video ? 'ቪዲዮ ምረጥ' : 'ምስል ምረጥ'),
        actions: [
          TextButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () => Navigator.pop(
                    context,
                    _assets
                        .where((asset) => _selectedIds.contains(asset.id))
                        .toList(),
                  ),
            child: Text(
              'ጨምር (${_selectedIds.length})',
              style: TextStyle(color: widget.goldColor),
            ),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: widget.goldColor))
          : _permissionDenied
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ምስሎችንና ቪዲዮዎችን ለማምጣት ፈቃድ ያስፈልጋል።',
                    style: TextStyle(color: widget.whiteColor),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: PhotoManager.openSetting,
                    child: Text(
                      'ቅንብሮችን ክፈት',
                      style: TextStyle(color: widget.goldColor),
                    ),
                  ),
                ],
              ),
            )
          : _assets.isEmpty
          ? Center(
              child: Text(
                'የሚመረጥ ሚዲያ የለም።',
                style: TextStyle(color: widget.mutedColor),
              ),
            )
          : GridView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(4),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              itemCount: _assets.length + (_loadingMore ? 3 : 0),
              itemBuilder: (context, index) {
                if (index >= _assets.length) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: widget.goldColor,
                      strokeWidth: 2,
                    ),
                  );
                }
                final asset = _assets[index];
                final selected = _selectedIds.contains(asset.id);
                return GestureDetector(
                  onTap: () => _toggleAsset(asset),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FutureBuilder<Uint8List?>(
                        future: _thumbnailFor(asset),
                        builder: (context, snapshot) {
                          final bytes = snapshot.data;
                          if (bytes == null) {
                            return Container(color: widget.surfaceColor);
                          }
                          return Image.memory(bytes, fit: BoxFit.cover);
                        },
                      ),
                      if (widget.video)
                        const Center(
                          child: Icon(
                            Icons.play_circle_fill,
                            color: Colors.white,
                            size: 38,
                          ),
                        ),
                      if (selected)
                        Container(
                          color: widget.goldColor.withValues(alpha: 0.3),
                          alignment: Alignment.topRight,
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.check_circle,
                            color: widget.goldColor,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
