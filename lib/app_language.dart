import 'package:flutter/material.dart' as material;

class AppLanguage {
  static String code = 'am';

  static const Map<String, String> _translations = {
    'Clipboard History': 'የቅጂ ታሪክ',
    'Loading error': 'የመጫን ስህተት',
    'Please enter some text': 'እባክዎ ጽሑፍ ያስገቡ',
    'Text saved successfully': 'ጽሑፉ በተሳካ ሁኔታ ተቀምጧል',
    'Save error': 'የማስቀመጥ ስህተት',
    'Copied to clipboard': 'ወደ ቅጂ ሰሌዳ ተቀድቷል',
    'Text deleted': 'ጽሑፉ ተሰርዟል',
    'Removed from pinned': 'ከተለጠፉት ተወግዷል',
    'Pinned successfully': 'በተሳካ ሁኔታ ተለጥፏል',
    'Edit Clipboard': 'የቅጂ ጽሑፍን አስተካክል',
    'Edit your text...': 'ጽሑፍዎን ያስተካክሉ...',
    'Cancel': 'ተወው',
    'Save Changes': 'ለውጦቹን አስቀምጥ',
    'Changes saved': 'ለውጦቹ ተቀምጠዋል',
    'Edit error': 'የማስተካከል ስህተት',
    'Delete Selected Items?': 'የተመረጡትን ንጥሎች ይሰርዙ?',
    'Delete': 'ሰርዝ',
    'Delete All': 'ሁሉንም ሰርዝ',
    'Clear All History?': 'ሁሉንም ታሪክ ያጥፉ?',
    'This will delete all saved clipboard texts.': 'ይህ ሁሉንም የተቀመጡ ጽሑፎች ያጠፋል።',
    'History cleared': 'ታሪኩ ጠፍቷል',
    'CLIPBOARD': 'ቅጂ ሰሌዳ',
    'History': 'ታሪክ',
    'Clear history': 'ታሪክን አጥፋ',
    'YOUR WORKSPACE': 'የእርስዎ የሥራ ቦታ',
    'Loaded Clips': 'የተጫኑ ንጥሎች',
    'Pinned': 'የተለጠፉ',
    'Your clipboard, organized.': 'የቅጂ ሰሌዳዎ ተደራጅቷል።',
    'Search your clipboard...': 'በቅጂ ታሪክዎ ውስጥ ይፈልጉ...',
    'Quick Add': 'በፍጥነት ጨምር',
    'Paste or type something...': 'አንድ ነገር ይለጥፉ ወይም ይጻፉ...',
    'Save to Clipboard History': 'ወደ ቅጂ ታሪክ አስቀምጥ',
    'Pinned Clips': 'የተለጠፉ ንጥሎች',
    'Recent Clips': 'የቅርብ ጊዜ ንጥሎች',
    'PINNED CLIP': 'የተለጠፈ ንጥል',
    'CLIPBOARD ITEM': 'የቅጂ ንጥል',
    'SELECTED': 'ተመርጧል',
    'No pinned clips yet': 'እስካሁን የተለጠፈ ንጥል የለም',
    'Your clipboard is empty': 'የቅጂ ታሪክዎ ባዶ ነው',
    'Pin important texts to find them here.': 'አስፈላጊ ጽሑፎችን እዚህ ለማግኘት ይለጥፉ።',
    'Copy something or add your first text.':
        'አንድ ነገር ይቅዱ ወይም የመጀመሪያ ጽሑፍዎን ያክሉ።',
    'Select All': 'ሁሉንም ምረጥ',
    'Cancel selection': 'ምርጫውን ተወው',
    'Copy': 'ቅዳ',
    'Edit': 'አስተካክል',
    'Unpin': 'ከለጠፉት አንሳ',
    'Pin': 'ለጥፍ',
    'Home': 'መነሻ',
    'Vault': 'የግል ማከማቻ',
    'Settings': 'ቅንብሮች',
    'Backup error': 'የቅጂ ማስቀመጥ ስህተት',
    'Save Clipboard Backup': 'የቅጂ ታሪክ ቅጂን አስቀምጥ',
    'Backup cancelled': 'ቅጂ ማስቀመጡ ተሰርዟል',
    'Backup saved successfully': 'ቅጂው በተሳካ ሁኔታ ተቀምጧል',
    'Invalid backup file': 'የቅጂ ፋይሉ ትክክል አይደለም',
    'Restore Backup?': 'ቅጂውን ይመልሱ?',
    'Backup items will be merged with your current history.':
        'የቅጂው ንጥሎች ከአሁኑ ታሪክዎ ጋር ይቀላቀላሉ።',
    'Restore': 'መልስ',
    'Backup restored successfully': 'ቅጂው በተሳካ ሁኔታ ተመልሷል',
    'Restore error': 'የመመለስ ስህተት',
    'Customize your clipboard experience.': 'የቅጂ ታሪክዎን ያበጁ።',
    'APPEARANCE': 'ገጽታ',
    'Theme Selection': 'የገጽታ ምርጫ',
    'Choose Theme': 'ገጽታ ይምረጡ',
    'Dark Mode': 'ጨለማ ገጽታ',
    'Light Mode': 'ብርሃን ገጽታ',
    'System Default': 'የስልኩን ገጽታ ተከተል',
    'Language': 'ቋንቋ',
    'Amharic': 'አማርኛ',
    'English': 'እንግሊዝኛ',
    'BACKUP & RESTORE': 'ቅጂ ማስቀመጥና መመለስ',
    'Backup History': 'የቅጂ ታሪክን አስቀምጥ',
    'Save your history as a JSON file': 'ታሪክዎን እንደ ፋይል ያስቀምጡ',
    'Restore History': 'የቅጂ ታሪክን መልስ',
    'Import history from a backup': 'ከቅጂ ፋይል ታሪክን ይመልሱ',
    'APPLICATION': 'መተግበሪያ',
    'About Clipboard History': 'ስለ ቅጂ ታሪክ',
    'App information and developer profile': 'ስለ መተግበሪያውና ስለ ገንቢው መረጃ',
    'CLIPBOARD HISTORY': 'የቅጂ ታሪክ',
    'Made for simplicity.': 'ለቀላል አጠቃቀም የተሰራ።',
    'About': 'ስለ መተግበሪያው',
    'Simple • Smart • Organized': 'ቀላል • ብልህ • የተደራጀ',
    'VERSION 1.0.0': 'ስሪት 1.0.0',
    'ABOUT THE APP': 'ስለ መተግበሪያው',
    'MEET THE DEVELOPER': 'ስለ ገንቢው',
    'Haftu Berihun': 'ሀፍቱ በሪሁን',
    'APP DEVELOPER': 'የመተግበሪያ ገንቢ',
    'Academic Institution': 'የትምህርት ተቋም',
    'Addis Ababa University': 'አዲስ አበባ ዩኒቨርሲቲ',
    'Location': 'አድራሻ',
    'Alamata, Ethiopia': 'አላማታ፣ ኢትዮጵያ',
    'Development Technology': 'የልማት ቴክኖሎጂ',
    'Flutter – Android Development': 'ፍላተር – የአንድሮይድ ልማት',
    'Made with passion and dedication.': 'በፍቅርና በትጋት የተሰራ።',
    'Clipboard History is designed to help users save, manage, and organize copied text easily. It provides a simple and convenient way to keep important clipboard content and access it whenever needed.': 'የቅጂ ታሪክ የተቀዱ ጽሑፎችን በቀላሉ ለማስቀመጥ፣ ለማስተዳደርና ለማደራጀት ይረዳል። አስፈላጊ የቅጂ ይዘቶችን በማንኛውም ጊዜ ለማግኘት ያስችላል።',
    'Independently developed by Haftu Berihun. Addis Ababa University is listed only as the developer’s academic institution. The university is not the developer or publisher of this application.': 'በሀፍቱ በሪሁን በግል የተሰራ ነው። አዲስ አበባ ዩኒቨርሲቲ የገንቢው የትምህርት ተቋም ብቻ ነው፤ የዚህ መተግበሪያ ገንቢ ወይም አሳታሚ አይደለም።',
    '© 2026 Haftu Berihun. All rights reserved.':
        '© 2026 ሀፍቱ በሪሁን። መብቱ በሕግ የተጠበቀ ነው።',
    'የመመለሻ ቁልፍዎ': 'Your Recovery Key',
    'ይህን ቁልፍ በደህና ቦታ ያስቀምጡ። ሚስጥራዊ ቁጥርዎን ከረሱ ለመመለስ ይጠቀሙበታል።':
        'Keep this key somewhere safe. Use it if you forget your passcode.',
    'የመመለሻ ቁልፉ ተቀድቷል።': 'Recovery key copied.',
    'ቅዳ': 'Copy',
    'አስቀምጫለሁ': 'I saved it',
    'ሚስጥራዊ ቁጥር ቀይር': 'Change passcode',
    'የአሁኑ ቁጥር': 'Current passcode',
    'አዲስ ቁጥር': 'New passcode',
    'አዲሱን እንደገና ያስገቡ': 'Confirm new passcode',
    'ተወው': 'Cancel',
    'ቀይር': 'Change',
    'የግል ማከማቻው ተቆልፏል።': 'Private storage locked.',
    'የግል ማከማቻ': 'Private storage',
    'የግል ማከማቻዎን ይክፈቱ።': 'Unlock your private storage.',
    'ሚስጥራዊ ቁጥሩ 4 አሃዝ መሆን አለበት።': 'The passcode must contain 4 digits.',
    'አዲሱ ሚስጥራዊ ቁጥር 4 አሃዝ መሆን አለበት።': 'The new passcode must contain 4 digits.',
    'አዲሱ ቁጥር 4 አሃዝ መሆን አለበት።': 'The new passcode must contain 4 digits.',
    'ሚስጥራዊ ቁጥሮቹ አይዛመዱም።': 'The passcodes do not match.',
    'አዲሶቹ ሚስጥራዊ ቁጥሮች አይዛመዱም።': 'The new passcodes do not match.',
    'አዲሶቹ ቁጥሮች አይዛመዱም።': 'The new passcodes do not match.',
    'የመመለሻ ቁልፉ ትክክል አይደለም።': 'The recovery key is incorrect.',
    'ሚስጥራዊ ቁጥሩ ትክክል አይደለም።': 'The passcode is incorrect.',
    'የግል ማከማቻውን መክፈት አልተቻለም።': 'Could not open private storage.',
    'የግል ማከማቻውን ማዘጋጀት አልተቻለም': 'Could not set up private storage',
    'የግል መረጃውን ማምጣት አልተቻለም': 'Could not load private items',
    'ሚስጥራዊ ቁጥሩ ተቀይሯል።': 'Passcode changed.',
    'ቁጥሩን መቀየር አልተቻለም': 'Could not change passcode',
    'ጊዜያዊውን ፋይል መሰረዝ አልተቻለም': 'Could not remove temporary file',
    'የግል ጽሑፍ ጨምር': 'Add private text',
    'የግል ጽሑፉን አስተካክል': 'Edit private text',
    'የግል ጽሑፍዎን እዚህ ይጻፉ...': 'Write your private text...',
    'አስቀምጥ': 'Save',
    'ጽሑፉ ተቀምጧል።': 'Text saved.',
    'ጽሑፉ ተሻሽሏል።': 'Text updated.',
    'ጽሑፉን ማስቀመጥ አልተቻለም': 'Could not save text',
    'ፋይሉን ማስቀመጥ አልተቻለም': 'Could not save the file',
    'የግል ማከማቻ ይፍጠሩ': 'Create private storage',
    'የግል መረጃዎን ለመጠበቅ 4 አሃዝ ሚስጥራዊ ቁጥር ያዘጋጁ።':
        'Set a 4-digit passcode to protect your private items.',
    'ሚስጥራዊ ቁጥር ያዘጋጁ': 'Create passcode',
    'ቁጥሩን እንደገና ያስገቡ': 'Confirm passcode',
    'ማከማቻ ይፍጠሩ': 'Create storage',
    'ሚስጥራዊ ቁጥርዎን ያስገቡ': 'Enter your passcode',
    'የመመለሻ ቁልፍዎን ያስገቡ': 'Enter your recovery key',
    'አዲስ ሚስጥራዊ ቁጥር': 'New passcode',
    'አዲሱን ቁጥር እንደገና ያስገቡ': 'Confirm new passcode',
    'ሚስጥራዊ ቁጥሩን ቀይር': 'Reset passcode',
    'ክፈት': 'Open',
    'በሚስጥራዊ ቁጥር ይክፈቱ': 'Use passcode instead',
    'ቁጥሩን ረሱ? የመመለሻ ቁልፍ ይጠቀሙ': 'Forgot passcode? Use recovery key',
    'ይህን የግል ንጥል ይሰርዙ?': 'Delete this private item?',
    'ይህን ንጥል ለመሰረዝ እርግጠኛ ነዎት?': 'Are you sure you want to delete this item?',
    'ሰርዝ': 'Delete',
    'ንጥሉ ተሰርዟል።': 'Item deleted.',
    'የግል ማከማቻው ባዶ ነው': 'Your private storage is empty',
    'የተገኘ ንጥል የለም': 'No matching items',
    'ከላይ ያለውን የመጨመሪያ ምልክት ተጠቅመው ይዘት ያስገቡ።':
        'Use the add button above to save an item.',
    'የፍለጋ ጽሑፉን ወይም የይዘት ክፍሉን ይቀይሩ።': 'Change your search or item category.',
    'Search private storage': 'በግል ማከማቻ ውስጥ ፈልግ',
    'All': 'ሁሉም',
    'Text': 'ጽሑፍ',
    'Images': 'ምስሎች',
    'Videos': 'ቪዲዮዎች',
    'Image': 'ምስል',
    'Video': 'ቪዲዮ',
    'Add text': 'ጽሑፍ ጨምር',
    'Add image': 'ምስል ጨምር',
    'Add video': 'ቪዲዮ ጨምር',
    'Lock private storage': 'ማከማቻውን ቆልፍ',
    'Add item': 'ይዘት ጨምር',
    'Close': 'ዝጋ',
    'Opening file...': 'ፋይሉን በመክፈት ላይ...',
    'Importing image...': 'ምስሉን ወደ ማከማቻ በማስገባት ላይ...',
    'Importing video...': 'ቪዲዮውን ወደ ማከማቻ በማስገባት ላይ...',
    'Could not find the file location.': 'የፋይሉን መገኛ ማግኘት አልተቻለም።',
    'Could not open the file': 'ፋይሉን መክፈት አልተቻለም',
    'Could not select file': 'ፋይል መምረጥ አልተቻለም',
    'Could not decrypt item.': 'ይዘቱን መክፈት አልተቻለም።',
    'Could not read file name.': 'የፋይል ስም አልተነበበም።',
    'Private file saved.': 'ፋይሉ በግል ማከማቻ ተቀምጧል።',
    'Pin error': 'የመለጠፍ ስህተት',
    'Delete error': 'የመሰረዝ ስህተት',
    'Your Recovery Key': 'የመመለሻ ቁልፍዎ',
    'Recovery key copied.': 'የመመለሻ ቁልፉ ተቀድቷል።',
    'I saved it': 'አስቀምጫለሁ',
    'Selected media is encrypted and saved to private storage.':
        'የተመረጠው ሚዲያ በምስጠራ በግል ማከማቻ ተቀምጧል።',
    'Original files remain on your phone unless you approve deletion.':
        'ካልፈቀዱ ዋናዎቹ ፋይሎች በስልክዎ ላይ ይቀራሉ።',
    'A file with this name already exists:': 'ይህ ስም ያለው ፋይል አስቀድሞ አለ፦',
    'Would you like to restore with a new name?': 'በአዲስ ስም መመለስ ይፈልጋሉ?',
    'ዋናዎቹን ፋይሎች ይሰርዙ?': 'Delete original files?',
    'ይቀሩ': 'Keep originals',
    'ሁሉንም ምረጥ': 'Select all',
    'ምርጫውን ዝጋ': 'Close selection',
    'ወደ ስልክ መልስ': 'Restore to phone',
    'ተመሳሳይ ስም አለ': 'A file with this name already exists',
    'ዝለል': 'Skip',
    'አዎ፣ ቀይር': 'Yes, rename',
    'ቪዲዮ ምረጥ': 'Select videos',
    'ምስል ምረጥ': 'Select images',
    'ምስሎችንና ቪዲዮዎችን ለማምጣት ፈቃድ ያስፈልጋል።': 'Media access permission is required.',
    'ቅንብሮችን ክፈት': 'Open settings',
    'የሚመረጥ ሚዲያ የለም።': 'No media to select.',
    'ጠባብ እይታ': 'Portrait view',
    'ሰፊ እይታ': 'Landscape view',
    'ቀዳሚ ቪዲዮ': 'Previous video',
    'ቀጣይ ቪዲዮ': 'Next video',
    'ሚዲያውን ማምጣት አልተቻለም': 'Could not load media',
    'ተጨማሪ ሚዲያ ማምጣት አልተቻለም': 'Could not load more media',
    'ለመመለስ ምስል ወይም ቪዲዮ ይምረጡ።': 'Select an image or video to restore.',
    'ወደ ስልክ ማከማቻ ለመመለስ የሚዲያ ፈቃድ ያስፈልጋል።':
        'Media access permission is required to restore files.',
  };

  static final Map<String, String> _reverseTranslations = {
    for (final entry in _translations.entries)
      if (!RegExp(r'[\u1200-\u137F]').hasMatch(entry.key))
        entry.value: entry.key,
  };

  static String translate(String source) {
    final containsAmharic = RegExp(r'[\u1200-\u137F]').hasMatch(source);

    if (code == 'en') {
      if (!containsAmharic) return source;
      final direct = _translations[source];
      if (direct != null) return direct;
      final result = _reverseTranslations[source];
      if (result != null) return result;
      final selectedCount = RegExp(r'^(\d+) ተመርጠዋል$').firstMatch(source);
      if (selectedCount != null) return '${selectedCount.group(1)} selected';
      final count = RegExp(r'^(\d+) ንጥሎች$').firstMatch(source);
      if (count != null) return '${count.group(1)} items';
      final saved = RegExp(r'^(\d+) ፋይል በግል ማከማቻ ተቀምጧል።$').firstMatch(source);
      if (saved != null) {
        return '${saved.group(1)} files saved to Private Storage.';
      }
      final savedWithStatus = RegExp(r'^(\d+) ፋይል በግል ማከማቻ ተቀምጧል። (.*)$')
          .firstMatch(source);
      if (savedWithStatus != null) {
        var status = savedWithStatus.group(2)!;
        if (status == 'ዋና ፋይሎቹ በስልኩ ላይ ቀርተዋል።') {
          status = 'Original files remain on your phone.';
        } else if (status == 'ዋና ፋይሎቹ ተሰርዘዋል።') {
          status = 'Original files were deleted.';
        }
        return '${savedWithStatus.group(1)} files saved to Private Storage. '
            '$status';
      }
      final partialImport = RegExp(
        r'^(\d+) ፋይል ተቀምጧል። (\d+) ፋይል ማስቀመጥ አልተቻለም: (.*)$',
      ).firstMatch(source);
      if (partialImport != null) {
        return '${partialImport.group(1)} files saved. Could not save '
            '${partialImport.group(2)} files: ${partialImport.group(3)}';
      }
      for (final entry in _translations.entries) {
        if (source.startsWith('${entry.key}: ')) {
          return '${entry.value}: ${source.substring(entry.key.length + 2)}';
        }
        if (RegExp(r'[\u1200-\u137F]').hasMatch(entry.value) &&
            source.startsWith('${entry.value}: ')) {
          return '${entry.key}: ${source.substring(entry.value.length + 2)}';
        }
      }
      return source;
    }

    if (code == 'am' && !containsAmharic) {
      final result = _translations[source];
      if (result != null) return result;

      final count = RegExp(r'^(\d+) items$').firstMatch(source);
      if (count != null) return '${count.group(1)} ንጥሎች';

      final selectedCount = RegExp(r'^(\d+) selected$').firstMatch(source);
      if (selectedCount != null) return '${selectedCount.group(1)} ተመርጠዋል';

      final copied = RegExp(r'^(\d+) items copied$').firstMatch(source);
      if (copied != null) return '${copied.group(1)} ንጥሎች ተቀድተዋል';

      final pinned = RegExp(r'^(\d+) items pinned$').firstMatch(source);
      if (pinned != null) return '${pinned.group(1)} ንጥሎች ተለጥፈዋል';

      final unpinned = RegExp(r'^(\d+) items unpinned$').firstMatch(source);
      if (unpinned != null) {
        return '${unpinned.group(1)} ንጥሎች ከተለጠፉት ተነስተዋል';
      }

      final deleted = RegExp(r'^(\d+) items deleted$').firstMatch(source);
      if (deleted != null) return '${deleted.group(1)} ንጥል ተሰርዟል';
      final selectedDeleted = RegExp(
        r'^Are you sure you want to delete (\d+) selected items\?$',
      ).firstMatch(source);
      if (selectedDeleted != null) {
        return '${selectedDeleted.group(1)} የተመረጡ ንጥሎችን ለመሰረዝ እርግጠኛ ነዎት?';
      }

      for (final entry in _translations.entries) {
        if (source.startsWith('${entry.key}: ')) {
          return '${entry.value}: ${source.substring(entry.key.length + 2)}';
        }
      }
    }
    return source;
  }
}

class Text extends material.StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.textDirection,
    this.translate = true,
  });

  final String data;
  final material.TextStyle? style;
  final material.TextAlign? textAlign;
  final int? maxLines;
  final material.TextOverflow? overflow;
  final bool? softWrap;
  final material.TextDirection? textDirection;
  final bool translate;

  @override
  material.Widget build(material.BuildContext context) {
    return material.Text(
      translate ? AppLanguage.translate(data) : data,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textDirection: textDirection,
    );
  }
}
