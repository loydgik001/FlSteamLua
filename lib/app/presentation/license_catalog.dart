import 'package:flutter/foundation.dart';

final _whitespace = RegExp(r'\s+');
final _paragraphBreak = RegExp(r'\r?\n[ \t]*\r?\n');
const _titleSampleLength = 4096;
const _titleLength = 256;

@immutable
class LicenseNotice {
  const LicenseNotice({required this.title, required this.text});

  final String title;
  final String text;
}

@immutable
class LicensePackage {
  LicensePackage({required this.name, required List<LicenseNotice> notices})
    : notices = List.unmodifiable(notices);

  final String name;
  final List<LicenseNotice> notices;
}

/// Groups raw registry entries by package and removes whitespace-only duplicates.
List<LicensePackage> groupLicenseEntries(Iterable<LicenseEntry> entries) {
  final packages = <String, List<LicenseNotice>>{};
  for (final entry in entries) {
    final text = _entryText(entry);
    if (text.trim().isEmpty) continue;
    final title = _noticeTitle(text);
    final names = entry.packages
        .map((package) => package.trim())
        .where((package) => package.isNotEmpty)
        .toSet();
    for (final name in names.isEmpty ? <String>{''} : names) {
      packages
          .putIfAbsent(name, () => <LicenseNotice>[])
          .add(LicenseNotice(title: title, text: text));
    }
  }

  return [
    for (final MapEntry(key: name, value: rawNotices) in packages.entries)
      LicensePackage(name: name, notices: _dedupeNotices(rawNotices)),
  ]..sort(_comparePackages);
}

String _entryText(LicenseEntry entry) => entry is LicenseEntryWithLineBreaks
    ? entry.text
    : entry.paragraphs.map((paragraph) => paragraph.text).join('\n\n');

String _noticeTitle(String text) {
  final rawSample = text.length <= _titleSampleLength
      ? text
      : text.substring(0, _titleSampleLength);
  final sample = rawSample.trimLeft();
  final end = _paragraphBreak.firstMatch(sample)?.start ?? sample.length;
  final title = sample.substring(0, end).replaceAll(_whitespace, ' ').trim();
  return title.length <= _titleLength
      ? title
      : '${title.substring(0, _titleLength - 1)}…';
}

List<LicenseNotice> _dedupeNotices(List<LicenseNotice> notices) {
  if (notices.length == 1) return notices;
  final unique = <String, LicenseNotice>{};
  for (final notice in notices) {
    final key = notice.text.replaceAll(_whitespace, ' ').trim();
    unique.putIfAbsent(key, () => notice);
  }
  return unique.values.toList(growable: false)..sort(_compareNotices);
}

int _compareNotices(LicenseNotice a, LicenseNotice b) {
  final title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
  return title != 0 ? title : a.text.compareTo(b.text);
}

int _comparePackages(LicensePackage a, LicensePackage b) {
  if (a.name.isEmpty != b.name.isEmpty) return a.name.isEmpty ? 1 : -1;
  final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
  return name != 0 ? name : a.name.compareTo(b.name);
}
