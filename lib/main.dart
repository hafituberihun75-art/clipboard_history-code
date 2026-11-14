import 'dart:convert';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database_helper.dart';
import 'app_language.dart';
import 'services/vault_service.dart';
import 'vault_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ClipboardHistoryApp());
}

// =====================================================
// 1. APP COLORS
// =====================================================

class AppColors {
  static const background = Color(0xFF0B0B0D);
  static const surface = Color(0xFF171719);
  static const surfaceLight = Color(0xFF222225);
  static const gold = Color(0xFFD6AD55);
  static const goldLight = Color(0xFFF0D18A);
  static const white = Color(0xFFF5F5F5);
  static const muted = Color(0xFF929296);
  static const danger = Color(0xFFE57373);
}

// =====================================================
// 2. MAIN APPLICATION
// =====================================================

class ClipboardHistoryApp extends StatefulWidget {
  const ClipboardHistoryApp({super.key});

  @override
  State<ClipboardHistoryApp> createState() => _ClipboardHistoryAppState();
}

class _ClipboardHistoryAppState extends State<ClipboardHistoryApp> {
  ThemeMode _themeMode = ThemeMode.dark;
  String _language = 'am';

  @override
  void initState() {
    super.initState();
    loadPreferences();
  }

  Future<void> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('theme_mode') ?? 'dark';
    final language = prefs.getString('app_language') == 'en' ? 'en' : 'am';

    if (!mounted) return;

    AppLanguage.code = language;
    setState(() {
      _language = language;
      _themeMode = saved == 'light'
          ? ThemeMode.light
          : saved == 'system'
          ? ThemeMode.system
          : ThemeMode.dark;
    });
  }

  Future<void> changeLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_language', language);

    if (!mounted) return;
    AppLanguage.code = language;
    setState(() => _language = language);
  }

  Future<void> changeTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'theme_mode',
      mode == ThemeMode.light
          ? 'light'
          : mode == ThemeMode.system
          ? 'system'
          : 'dark',
    );

    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  ThemeData buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: dark
          ? AppColors.background
          : const Color(0xFFF5F5F5),
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.gold,
        brightness: brightness,
        surface: dark ? AppColors.surface : Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? AppColors.background : const Color(0xFFF5F5F5),
        foregroundColor: dark ? AppColors.white : const Color(0xFF151515),
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: dark ? AppColors.surface : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: dark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.surface : const Color(0xFFECECEC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.3),
        ),
        hintStyle: const TextStyle(color: AppColors.muted),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceLight,
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerColor: dark ? Colors.white12 : Colors.black12,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppLanguage.translate('Clipboard History'),
      themeMode: _themeMode,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: ClipboardHomePage(
        themeMode: _themeMode,
        onThemeChanged: changeTheme,
        language: _language,
        onLanguageChanged: changeLanguage,
      ),
    );
  }
}

// =====================================================
// 3. HOME SCREEN
// =====================================================

class ClipboardHomePage extends StatefulWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final String language;
  final ValueChanged<String> onLanguageChanged;

  const ClipboardHomePage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.language,
    required this.onLanguageChanged,
  });

  @override
  State<ClipboardHomePage> createState() => _ClipboardHomePageState();
}

class _ClipboardHomePageState extends State<ClipboardHomePage>
    with WidgetsBindingObserver {
  static const int pageSize = 30;

  final _textController = TextEditingController();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final VaultService _vaultService = VaultService();

  List<Map<String, dynamic>> _items = [];

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _checkingClipboard = false;

  int _selectedTab = 0;

  // Selection mode
  bool _selectionMode = false;
  final Set<int> _selectedIds = {};

  bool get isDark => Theme.of(context).brightness == Brightness.dark;

  Color get textColor => isDark ? AppColors.white : const Color(0xFF171717);

  Color get mutedColor => isDark ? AppColors.muted : Colors.black54;

  Color get surfaceColor => isDark ? AppColors.surface : Colors.white;

  Color get backgroundColor =>
      isDark ? AppColors.background : const Color(0xFFF5F5F5);

  Color get goldColor => AppColors.gold;

  List<Map<String, dynamic>> get visibleItems {
    if (_selectedTab == 1) {
      return _items.where((item) => (item['is_pinned'] as int) == 1).toList();
    }

    if (_selectedTab == 0) {
      return _items.where((item) => (item['is_pinned'] as int) != 1).toList();
    }

    return _items;
  }

  List<Map<String, dynamic>> get selectedItems {
    return _items
        .where((item) => _selectedIds.contains(item['id'] as int))
        .toList();
  }

  bool get allSelectedArePinned {
    final items = selectedItems;

    return items.isNotEmpty &&
        items.every((item) => (item['is_pinned'] as int) == 1);
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);

    loadFirstPage();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _textController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ===================================================
  // SELECTION METHODS
  // ===================================================

  void startSelection(int id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);

        if (_selectedIds.isEmpty) {
          _selectionMode = false;
        }
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void clearSelection() {
    if (!_selectionMode) return;

    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void selectAllVisible() {
    if (visibleItems.isEmpty) return;

    setState(() {
      _selectionMode = true;
      _selectedIds.addAll(visibleItems.map((item) => item['id'] as int));
    });
  }

  // ===================================================
  // LOAD DATA
  // ===================================================

  Future<void> loadFirstPage() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _hasMore = true;
    });

    try {
      final data = await DatabaseHelper.instance.getTextsPage(
        limit: pageSize,
        offset: 0,
        search: _searchController.text,
      );

      if (!mounted) return;

      setState(() {
        _items = data;
        _hasMore = data.length == pageSize;
        _loading = false;

        // Remove selected IDs that no longer exist.
        final existingIds = _items.map((item) => item['id'] as int).toSet();

        _selectedIds.removeWhere((id) => !existingIds.contains(id));

        if (_selectedIds.isEmpty) {
          _selectionMode = false;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMessage('Loading error: $e');
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || _loading) return;

    setState(() => _loadingMore = true);

    try {
      final data = await DatabaseHelper.instance.getTextsPage(
        limit: pageSize,
        offset: _items.length,
        search: _searchController.text,
      );

      if (!mounted) return;

      setState(() {
        _items.addAll(data);
        _hasMore = data.length == pageSize;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      showMessage('Loading error: $e');
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (_selectedTab == 0 || _selectedTab == 1) {
        loadMore();
      }
    }
  }

  // ===================================================
  // CLIPBOARD IMPORT
  // ===================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      importClipboard();
    }
  }

  Future<void> importClipboard() async {
    if (_checkingClipboard) return;

    _checkingClipboard = true;

    try {
      final data = await Clipboard.getData('text/plain');
      final text = data?.text?.trim() ?? '';

      if (text.isNotEmpty) {
        await DatabaseHelper.instance.saveText(text);
        await loadFirstPage();
      }
    } catch (e) {
      debugPrint('Clipboard import error: $e');
    } finally {
      _checkingClipboard = false;
    }
  }

  // ===================================================
  // ADD / COPY / DELETE / EDIT
  // ===================================================

  Future<void> addText() async {
    final text = _textController.text.trim();

    if (text.isEmpty) {
      showMessage('Please enter some text');
      return;
    }

    try {
      await DatabaseHelper.instance.saveText(text);

      if (!mounted) return;

      _textController.clear();
      FocusScope.of(context).unfocus();

      await loadFirstPage();
      showMessage('Text saved successfully');
    } catch (e) {
      showMessage('Save error: $e');
    }
  }

  Future<void> copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));

    if (!mounted) return;
    showMessage('Copied to clipboard');
  }

  Future<void> deleteText(int id) async {
    await DatabaseHelper.instance.deleteText(id);
    await loadFirstPage();

    if (mounted) showMessage('Text deleted');
  }

  Future<void> togglePin(int id, bool pinned) async {
    await DatabaseHelper.instance.togglePin(id, !pinned);
    await loadFirstPage();

    if (mounted) {
      showMessage(pinned ? 'Removed from pinned' : 'Pinned successfully');
    }
  }

  Future<void> editText(int id, String oldText) async {
    final controller = TextEditingController(text: oldText);

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: surfaceColor,
            title: Text('Edit Clipboard', style: TextStyle(color: textColor)),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLines: 6,
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                hintText: AppLanguage.translate('Edit your text...'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: goldColor,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => Navigator.pop(dialogContext, controller.text),
                child: const Text('Save Changes'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      if (result != null && result.trim().isNotEmpty) {
        await DatabaseHelper.instance.updateText(id, result.trim());

        await loadFirstPage();
        showMessage('Changes saved');
      }
    } catch (e) {
      if (mounted) showMessage('Edit error: $e');
    } finally {
      controller.dispose();
    }
  }

  // ===================================================
  // BULK ACTIONS
  // ===================================================

  Future<void> copySelected() async {
    final texts = selectedItems.map((item) => item['text'] as String).toList();

    if (texts.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: texts.join('\n\n')));

    if (!mounted) return;

    clearSelection();
    showMessage('${texts.length} items copied');
  }

  Future<void> editSelected() async {
    if (_selectedIds.length != 1) return;

    final item = selectedItems.first;
    final id = item['id'] as int;
    final text = item['text'] as String;

    clearSelection();
    await editText(id, text);
  }

  Future<void> pinSelected() async {
    final items = selectedItems;

    if (items.isEmpty) return;

    final shouldPin = !allSelectedArePinned;

    final ids = items.map((item) => item['id'] as int).toList();

    try {
      for (final id in ids) {
        await DatabaseHelper.instance.togglePin(id, shouldPin);
      }

      if (!mounted) return;

      clearSelection();
      await loadFirstPage();

      if (!mounted) return;

      showMessage(
        shouldPin
            ? '${ids.length} items pinned'
            : '${ids.length} items unpinned',
      );
    } catch (e) {
      if (mounted) showMessage('Pin error: $e');
    }
  }

  Future<void> deleteSelected() async {
    final ids = _selectedIds.toList();

    if (ids.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text(
          'Delete Selected Items?',
          style: TextStyle(color: textColor),
        ),
        content: Text(
          'Are you sure you want to delete ${ids.length} selected items?',
          style: TextStyle(color: mutedColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      for (final id in ids) {
        await DatabaseHelper.instance.deleteText(id);
      }

      if (!mounted) return;

      clearSelection();
      await loadFirstPage();

      if (!mounted) return;

      showMessage('${ids.length} items deleted');
    } catch (e) {
      if (mounted) showMessage('Delete error: $e');
    }
  }

  // ===================================================
  // CLEAR ALL
  // ===================================================

  Future<void> clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text('Clear All History?', style: TextStyle(color: textColor)),
        content: Text(
          'This will delete all saved clipboard texts.',
          style: TextStyle(color: mutedColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.clearAll();

      if (!mounted) return;

      clearSelection();
      await loadFirstPage();

      if (mounted) showMessage('History cleared');
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ===================================================
  // 4. HEADER
  // ===================================================

  Widget buildHeader() {
    return Row(
      children: [
        Container(
          height: 48,
          width: 48,
          decoration: BoxDecoration(
            color: goldColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: goldColor.withValues(alpha: 0.35)),
          ),
          child: const Icon(
            Icons.content_paste_rounded,
            color: AppColors.gold,
            size: 25,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CLIPBOARD',
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                ),
              ),
              Text(
                'History',
                style: TextStyle(
                  color: textColor,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),

        // Top Settings icon removed.
        // Clear All button remains.
        IconButton(
          onPressed: _items.isEmpty ? null : clearAll,
          icon: Icon(Icons.delete_sweep_outlined, color: mutedColor),
          tooltip: AppLanguage.translate('Clear history'),
        ),
      ],
    );
  }

  // ===================================================
  // 5. DASHBOARD
  // ===================================================

  Widget buildDashboard() {
    final pinnedCount = _items
        .where((item) => (item['is_pinned'] as int) == 1)
        .length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF29251C), Color(0xFF171719), Color(0xFF101012)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: goldColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppColors.gold, size: 19),
              const SizedBox(width: 8),
              Text(
                'YOUR WORKSPACE',
                style: TextStyle(
                  color: AppColors.goldLight,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: dashboardStat(
                  'Loaded Clips',
                  '${_items.length}',
                  Icons.content_copy_rounded,
                ),
              ),
              Container(height: 48, width: 1, color: Colors.white24),
              Expanded(
                child: dashboardStat(
                  'Pinned',
                  '$pinnedCount',
                  Icons.push_pin_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(color: Colors.white12),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                color: AppColors.gold,
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Your clipboard, organized.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                color: AppColors.gold,
                size: 13,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget dashboardStat(String title, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.gold, size: 17),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ===================================================
  // 6. SEARCH
  // ===================================================

  Widget buildSearch() {
    return TextField(
      controller: _searchController,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        hintText: AppLanguage.translate('Search your clipboard...'),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.gold),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  clearSelection();
                  loadFirstPage();
                },
                icon: Icon(Icons.close, color: mutedColor),
              ),
      ),
      onChanged: (_) {
        clearSelection();
        loadFirstPage();
      },
    );
  }

  // ===================================================
  // 7. QUICK ADD
  // ===================================================

  Widget buildAddBox() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: goldColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.add_circle_outline, color: AppColors.gold),
              const SizedBox(width: 9),
              Text(
                'Quick Add',
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          TextField(
            controller: _textController,
            minLines: 1,
            maxLines: 3,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              hintText: AppLanguage.translate('Paste or type something...'),
              contentPadding: EdgeInsets.all(15),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: addText,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Save to Clipboard History',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===================================================
  // 8. SECTION TITLE
  // ===================================================

  Widget buildSectionTitle() {
    return Row(
      children: [
        Expanded(
          child: Text(
            _selectedTab == 1 ? 'Pinned Clips' : 'Recent Clips',
            style: TextStyle(
              color: textColor,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Text(
          '${visibleItems.length} items',
          style: TextStyle(color: mutedColor, fontSize: 12),
        ),
      ],
    );
  }

  // ===================================================
  // 9. CLIPBOARD CARD
  // ===================================================

  Widget buildClipCard(Map<String, dynamic> item) {
    final id = item['id'] as int;
    final text = item['text'] as String;
    final pinned = (item['is_pinned'] as int) == 1;
    final selected = _selectedIds.contains(id);

    return GestureDetector(
      onLongPress: () {
        if (!_selectionMode) {
          startSelection(id);
        }
      },
      onTap: () {
        if (_selectionMode) {
          toggleSelection(id);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: selected ? goldColor.withValues(alpha: 0.12) : surfaceColor,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: selected
                ? goldColor
                : pinned
                ? goldColor.withValues(alpha: 0.45)
                : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.06)),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: goldColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      pinned
                          ? Icons.push_pin_rounded
                          : Icons.content_paste_rounded,
                      color: goldColor,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pinned ? 'PINNED CLIP' : 'CLIPBOARD ITEM',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  // Selection indicator replaces the old menu.
                  if (_selectionMode)
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: selected ? goldColor : mutedColor,
                      size: 24,
                    )
                  else if (pinned)
                    const Icon(
                      Icons.push_pin_rounded,
                      color: AppColors.gold,
                      size: 19,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                translate: false,
                style: TextStyle(color: textColor, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 15),

              if (_selectionMode && selected) ...[
                Divider(color: mutedColor.withValues(alpha: 0.15)),
                Row(
                  children: [
                    const Spacer(),
                    Text(
                      'SELECTED',
                      style: TextStyle(
                        color: goldColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ===================================================
  // 10. EMPTY STATE
  // ===================================================

  Widget buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 90,
              width: 90,
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.content_paste_off_rounded,
                size: 42,
                color: AppColors.gold,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _selectedTab == 1
                  ? 'No pinned clips yet'
                  : 'Your clipboard is empty',
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _selectedTab == 1
                  ? 'Pin important texts to find them here.'
                  : 'Copy something or add your first text.',
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedColor, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // 11. SELECTION TOOLBAR
  // ===================================================

  Widget buildSelectionToolbar() {
    final count = _selectedIds.length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(
          top: BorderSide(color: goldColor.withValues(alpha: 0.55), width: 1.2),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$count selected',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              TextButton(
                onPressed: selectAllVisible,
                child: const Text(
                  'Select All',
                  style: TextStyle(color: AppColors.gold),
                ),
              ),
              IconButton(
                tooltip: AppLanguage.translate('Cancel selection'),
                onPressed: clearSelection,
                icon: Icon(Icons.close, color: mutedColor),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: selectionAction(
                  icon: Icons.copy_rounded,
                  label: 'Copy',
                  onPressed: count == 0 ? null : copySelected,
                ),
              ),
              Expanded(
                child: selectionAction(
                  icon: Icons.edit_outlined,
                  label: 'Edit',
                  onPressed: count == 1 ? editSelected : null,
                ),
              ),
              Expanded(
                child: selectionAction(
                  icon: allSelectedArePinned
                      ? Icons.push_pin_outlined
                      : Icons.push_pin_rounded,
                  label: allSelectedArePinned ? 'Unpin' : 'Pin',
                  onPressed: count == 0 ? null : pinSelected,
                ),
              ),
              Expanded(
                child: selectionAction(
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete',
                  color: AppColors.danger,
                  onPressed: count == 0 ? null : deleteSelected,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget selectionAction({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    Color? color,
  }) {
    final actionColor = color ?? goldColor;

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: actionColor,
        disabledForegroundColor: mutedColor.withValues(alpha: 0.4),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  // ===================================================
  // 12. MAIN HOME CONTENT
  // ===================================================

  Widget buildHomeContent() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: buildHeader(),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.gold),
                )
              : RefreshIndicator(
                  color: AppColors.gold,
                  onRefresh: loadFirstPage,
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      if (_selectedTab == 0) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                            child: buildDashboard(),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                            child: buildAddBox(),
                          ),
                        ),
                      ],
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                          child: buildSearch(),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 23, 20, 14),
                          child: buildSectionTitle(),
                        ),
                      ),
                      if (visibleItems.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: buildEmptyState(),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                if (index >= visibleItems.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: AppColors.gold,
                                      ),
                                    ),
                                  );
                                }

                                return buildClipCard(visibleItems[index]);
                              },
                              childCount:
                                  visibleItems.length +
                                  (_selectedTab == 0 && _loadingMore ? 1 : 0),
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 20)),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  // ===================================================
  // 13. BOTTOM NAVIGATION
  // ===================================================

  Widget buildBottomNavigation() {
    final tabs = [
      {'icon': Icons.home_rounded, 'label': 'Home'},
      {'icon': Icons.push_pin_rounded, 'label': 'Pinned'},
      {'icon': Icons.lock_rounded, 'label': 'Vault'},
      {'icon': Icons.settings_rounded, 'label': 'Settings'},
    ];

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(
          top: BorderSide(color: goldColor.withValues(alpha: 0.15)),
        ),
      ),
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final selected = _selectedTab == index;

          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () {
                clearSelection();

                setState(() => _selectedTab = index);

                if (index == 3) return;

                if (index == 0 || index == 1) {
                  loadFirstPage();
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected
                      ? goldColor.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tabs[index]['icon'] as IconData,
                      color: selected ? goldColor : mutedColor,
                      size: 23,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tabs[index]['label'] as String,
                      style: TextStyle(
                        color: selected ? goldColor : mutedColor,
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // 14. MAIN BUILD
  // ===================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        bottom: false,
        child: _selectedTab == 3
            ? SettingsPage(
                themeMode: widget.themeMode,
                onThemeChanged: widget.onThemeChanged,
                language: widget.language,
                onLanguageChanged: widget.onLanguageChanged,
                onRestoreCompleted: loadFirstPage,
              )
            : _selectedTab == 2
            ? VaultPage(
                vaultService: _vaultService,
                backgroundColor: backgroundColor,
                surfaceColor: surfaceColor,
                goldColor: goldColor,
                whiteColor: textColor,
                mutedColor: mutedColor,
                dangerColor: AppColors.danger,
              )
            : buildHomeContent(),
      ),

      // Selection toolbar appears above bottom navigation.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_selectionMode) buildSelectionToolbar(),
          buildBottomNavigation(),
        ],
      ),
    );
  }
}

// =====================================================
// 15. SETTINGS PAGE
// =====================================================

class SettingsPage extends StatelessWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final String language;
  final ValueChanged<String> onLanguageChanged;
  final Future<void> Function() onRestoreCompleted;

  const SettingsPage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.language,
    required this.onLanguageChanged,
    required this.onRestoreCompleted,
  });

  Future<void> backup(BuildContext context) async {
    try {
      final items = await DatabaseHelper.instance.getAllTexts();

      final backupData = {
        'app': 'Clipboard History',
        'version': 1,
        'backup_date': DateTime.now().toIso8601String(),
        'items': items,
      };

      final bytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(backupData)),
      );

      final result = await FilePicker.saveFile(
        dialogTitle: AppLanguage.translate('Save Clipboard Backup'),
        fileName: 'clipboard_backup.json',
        bytes: bytes,
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == null ? 'Backup cancelled' : 'Backup saved successfully',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Backup error: $e')));
    }
  }

  Future<void> restore(BuildContext context) async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      final decoded = jsonDecode(utf8.decode(bytes));

      if (decoded is! Map ||
          decoded['app'] != 'Clipboard History' ||
          decoded['items'] is! List) {
        throw const FormatException('Invalid backup file');
      }

      if (!context.mounted) return;

      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Restore Backup?'),
          content: const Text(
            'Backup items will be merged with your current history.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );

      if (confirm != true) return;

      await DatabaseHelper.instance.restoreTexts(
        decoded['items'] as List<dynamic>,
      );

      await onRestoreCompleted();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup restored successfully')),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Restore error: $e')));
    }
  }

  void openAboutPage(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AboutDeveloperPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final textColor = dark ? AppColors.white : const Color(0xFF171717);

    final mutedColor = dark ? AppColors.muted : Colors.black54;

    final surfaceColor = dark ? AppColors.surface : Colors.white;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 30),
      children: [
        Row(
          children: [
            const Icon(Icons.settings_rounded, color: AppColors.gold, size: 27),
            const SizedBox(width: 12),
            Text(
              'Settings',
              style: TextStyle(
                color: textColor,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Customize your clipboard experience.',
          style: TextStyle(color: mutedColor),
        ),
        const SizedBox(height: 28),

        settingsHeading('APPEARANCE'),
        Card(
          color: surfaceColor,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.palette_outlined, color: AppColors.gold),
                    SizedBox(width: 10),
                    Text(
                      'Theme Selection',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<ThemeMode>(
                  initialValue: themeMode,
                  decoration: InputDecoration(
                    labelText: AppLanguage.translate('Choose Theme'),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text('Dark Mode'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text('Light Mode'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text('System Default'),
                    ),
                  ],
                  onChanged: (mode) {
                    if (mode != null) onThemeChanged(mode);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          color: surfaceColor,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.language_rounded, color: AppColors.gold),
                    SizedBox(width: 10),
                    Text(
                      'Language',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: language,
                  decoration: InputDecoration(
                    labelText: AppLanguage.translate('Language'),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'am', child: Text('አማርኛ')),
                    DropdownMenuItem(value: 'en', child: Text('English')),
                  ],
                  onChanged: (value) {
                    if (value != null) onLanguageChanged(value);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 25),

        settingsHeading('BACKUP & RESTORE'),
        Card(
          color: surfaceColor,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.backup_outlined,
                  color: AppColors.gold,
                ),
                title: const Text('Backup History'),
                subtitle: Text(
                  'Save your history as a JSON file',
                  style: TextStyle(color: mutedColor),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => backup(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.restore_rounded,
                  color: AppColors.gold,
                ),
                title: const Text('Restore History'),
                subtitle: Text(
                  'Import history from a backup',
                  style: TextStyle(color: mutedColor),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => restore(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 25),

        settingsHeading('APPLICATION'),
        Card(
          color: surfaceColor,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline, color: AppColors.gold),
                title: const Text('About Clipboard History'),
                subtitle: Text(
                  'App information and developer profile',
                  style: TextStyle(color: mutedColor),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openAboutPage(context),
              ),
            ],
          ),
        ),

        const SizedBox(height: 25),
        Center(
          child: Column(
            children: [
              const Icon(
                Icons.content_paste_rounded,
                color: AppColors.gold,
                size: 32,
              ),
              const SizedBox(height: 8),
              Text(
                'CLIPBOARD HISTORY',
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 10,
                  letterSpacing: 3,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Made for simplicity.',
                style: TextStyle(color: mutedColor, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget settingsHeading(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.gold,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 2,
        ),
      ),
    );
  }
}

// =====================================================
// 16. ABOUT DEVELOPER PAGE
// =====================================================

class AboutDeveloperPage extends StatelessWidget {
  const AboutDeveloperPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final textColor = dark ? AppColors.white : const Color(0xFF171717);

    final mutedColor = dark ? AppColors.muted : Colors.black54;

    final surfaceColor = dark ? AppColors.surface : Colors.white;

    return Scaffold(
      backgroundColor: dark ? AppColors.background : const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('About'),
        backgroundColor: dark ? AppColors.background : const Color(0xFFF5F5F5),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 15, 20, 35),
        children: [
          // App identity
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF29251C),
                  Color(0xFF171719),
                  Color(0xFF101012),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Container(
                  height: 76,
                  width: 76,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(
                    Icons.content_paste_rounded,
                    color: AppColors.gold,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Clipboard History',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Simple • Smart • Organized',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Text(
                    'VERSION 1.0.0',
                    style: TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          Text(
            'ABOUT THE APP',
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: surfaceColor,
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Text(
                'Clipboard History is designed to help users save, '
                'manage, and organize copied text easily. It provides '
                'a simple and convenient way to keep important '
                'clipboard content and access it whenever needed.',
                style: TextStyle(color: textColor, fontSize: 14, height: 1.7),
              ),
            ),
          ),

          const SizedBox(height: 25),

          const Text(
            'MEET THE DEVELOPER',
            style: TextStyle(
              color: AppColors.gold,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 10),

          Card(
            color: surfaceColor,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    height: 86,
                    width: 86,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.gold,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 15),

                  const Text(
                    'ሀፍቱ በሪሁን',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Haftu Berihun',
                    style: TextStyle(color: mutedColor, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'APP DEVELOPER',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Divider(color: mutedColor.withValues(alpha: 0.2)),
                  const SizedBox(height: 15),

                  aboutInfoRow(
                    Icons.school_outlined,
                    'Academic Institution',
                    'Addis Ababa University',
                    textColor,
                    mutedColor,
                  ),
                  const SizedBox(height: 18),
                  aboutInfoRow(
                    Icons.location_on_outlined,
                    'Location',
                    'Alamata, Ethiopia',
                    textColor,
                    mutedColor,
                  ),
                  const SizedBox(height: 18),
                  aboutInfoRow(
                    Icons.code_rounded,
                    'Development Technology',
                    'Flutter – Android Development',
                    textColor,
                    mutedColor,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            color: surfaceColor,
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                children: [
                  const Icon(
                    Icons.favorite_rounded,
                    color: AppColors.gold,
                    size: 27,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Made with passion and dedication.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Independently developed by Haftu Berihun. '
                    'Addis Ababa University is listed only as '
                    'the developer’s academic institution. '
                    'The university is not the developer or publisher '
                    'of this application.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 25),

          Text(
            '© 2026 Haftu Berihun. All rights reserved.',
            textAlign: TextAlign.center,
            style: TextStyle(color: mutedColor, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget aboutInfoRow(
    IconData icon,
    String title,
    String value,
    Color textColor,
    Color mutedColor,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 40,
          width: 40,
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.gold, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: mutedColor, fontSize: 11)),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
