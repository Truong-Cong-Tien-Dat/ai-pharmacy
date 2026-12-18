import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';
import 'common_widgets.dart';

/// Ngữ cảnh hiển thị gợi ý tìm kiếm thuốc.
enum MedicineSearchMode {
  customer,
  adminMedicine,
  adminInventory,
}

/// Thanh tìm kiếm có danh sách gợi ý tức thì dạng Overlay nổi bên dưới,
/// hỗ trợ debounce 250ms, chống race condition và bỏ dấu tiếng Việt.
class MedicineSearchBarWithSuggestions extends StatefulWidget {
  const MedicineSearchBarWithSuggestions({
    super.key,
    required this.controller,
    required this.mode,
    required this.fetchSuggestions,
    required this.onSelected,
    required this.onSubmitted,
    this.onClear,
    this.onViewAll,
    this.hintText = 'Tìm thuốc theo tên, hoạt chất hoặc hãng...',
    this.debounceDuration = const Duration(milliseconds: 250),
    this.maxSuggestions = 6,
    this.itemBuilder,
  });

  final TextEditingController controller;
  final MedicineSearchMode mode;
  final Future<List<Medicine>> Function(String query, int limit) fetchSuggestions;
  final ValueChanged<Medicine> onSelected;
  final ValueChanged<String> onSubmitted;
  final VoidCallback? onClear;
  final ValueChanged<String>? onViewAll;
  final String hintText;
  final Duration debounceDuration;
  final int maxSuggestions;
  final Widget Function(BuildContext context, Medicine medicine, String query)?
      itemBuilder;

  @override
  State<MedicineSearchBarWithSuggestions> createState() =>
      _MedicineSearchBarWithSuggestionsState();
}

class _MedicineSearchBarWithSuggestionsState
    extends State<MedicineSearchBarWithSuggestions> {
  final FocusNode _focusNode = FocusNode();
  final LayerLink _layerLink = LayerLink();
  final GlobalKey _targetKey = GlobalKey();
  final Object _tapGroupId = Object();

  OverlayEntry? _overlayEntry;
  Timer? _debounce;
  int _requestSeq = 0;
  bool _isLoading = false;
  bool _isDisposed = false;
  String? _lastQueried;
  String? _errorMessage;
  List<Medicine> _suggestions = const [];
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    _lastText = widget.controller.text;
    widget.controller.addListener(_onControllerChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant MedicineSearchBarWithSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _lastText = widget.controller.text;
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _debounce?.cancel();
    _requestSeq++;
    _removeOverlay();
    widget.controller.removeListener(_onControllerChanged);
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final current = widget.controller.text;
    if (current != _lastText) {
      _lastText = current;
      if (mounted) {
        setState(() {});
      }
      if (current.trim().length < 2) {
        _resetSuggestionsAndClose();
      }
    }
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) {
      return;
    }
    final trimmed = widget.controller.text.trim();
    if (trimmed.length >= 2 &&
        _lastQueried == trimmed &&
        (_suggestions.isNotEmpty || _errorMessage == null)) {
      _showOrUpdateOverlay();
    }
  }

  void _onTextChanged(String raw) {
    _debounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.length < 2) {
      _resetSuggestionsAndClose();
      return;
    }

    _debounce = Timer(widget.debounceDuration, () {
      _fetchSuggestions(trimmed);
    });
  }

  void _resetSuggestionsAndClose() {
    _debounce?.cancel();
    _requestSeq++;
    _isLoading = false;
    _lastQueried = null;
    _errorMessage = null;
    _suggestions = const [];
    _removeOverlay();
  }

  Future<void> _fetchSuggestions(String query) async {
    if (!mounted || _isDisposed) return;
    final reqId = ++_requestSeq;
    _isLoading = true;
    _errorMessage = null;
    _lastQueried = query;
    _showOrUpdateOverlay();

    try {
      final results = await widget.fetchSuggestions(query, widget.maxSuggestions);
      if (!mounted || _isDisposed || reqId != _requestSeq) return;
      if (widget.controller.text.trim().length < 2) {
        _resetSuggestionsAndClose();
        return;
      }
      _suggestions = results.take(widget.maxSuggestions).toList(growable: false);
      _isLoading = false;
      _errorMessage = null;
      _showOrUpdateOverlay();
    } catch (_) {
      if (!mounted || _isDisposed || reqId != _requestSeq) return;
      _isLoading = false;
      _suggestions = const [];
      _errorMessage = 'Không thể tải gợi ý lúc này';
      _showOrUpdateOverlay();
    }
  }

  void _showOrUpdateOverlay() {
    if (!mounted || _isDisposed) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    if (_overlayEntry == null) {
      _overlayEntry = OverlayEntry(builder: _buildOverlay);
      overlay.insert(_overlayEntry!);
    } else {
      _overlayEntry!.markNeedsBuild();
    }
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _closeDropdown({bool unfocus = true}) {
    _debounce?.cancel();
    _requestSeq++;
    _isLoading = false;
    _removeOverlay();
    if (unfocus && _focusNode.hasFocus) {
      _focusNode.unfocus();
    }
  }

  void _handleSubmit() {
    final trimmed = widget.controller.text.trim();
    _closeDropdown(unfocus: true);
    widget.onSubmitted(trimmed);
  }

  void _handleClear() {
    widget.controller.clear();
    _resetSuggestionsAndClose();
    if (widget.onClear != null) {
      widget.onClear!();
    } else {
      widget.onSubmitted('');
    }
    _focusNode.requestFocus();
  }

  void _handleSelectMedicine(Medicine medicine) {
    _closeDropdown(unfocus: true);
    widget.onSelected(medicine);
  }

  void _handleViewAll(String query) {
    _closeDropdown(unfocus: true);
    if (widget.onViewAll != null) {
      widget.onViewAll!(query);
    } else {
      widget.onSubmitted(query);
    }
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final renderBox =
        _targetKey.currentContext?.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? const Size(320, 52);

    return CompositedTransformFollower(
      link: _layerLink,
      showWhenUnlinked: false,
      offset: Offset(0, size.height + 6),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: size.width,
          child: TapRegion(
            groupId: _tapGroupId,
            onTapOutside: (_) => _closeDropdown(unfocus: true),
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 360),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.navBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A1E3A8A),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isLoading)
                        const LinearProgressIndicator(
                          minHeight: 2.5,
                          color: AppTheme.primary,
                          backgroundColor: AppTheme.primaryLight,
                        ),
                      if (_errorMessage != null && !_isLoading)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        )
                      else if (!_isLoading &&
                          _suggestions.isEmpty &&
                          _lastQueried != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          child: Text(
                            "Không tìm thấy sản phẩm phù hợp với '$_lastQueried'",
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        )
                      else if (_suggestions.isNotEmpty)
                        Flexible(
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            shrinkWrap: true,
                            itemCount: _suggestions.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: Color(0xFFF1F5F9),
                            ),
                            itemBuilder: (context, index) {
                              final item = _suggestions[index];
                              final query = _lastQueried ?? '';
                              final content = widget.itemBuilder != null
                                  ? widget.itemBuilder!(context, item, query)
                                  : _SuggestionRowTile(
                                      medicine: item,
                                      mode: widget.mode,
                                      query: query,
                                    );
                              return InkWell(
                                hoverColor: AppTheme.primaryLight,
                                splashColor: AppTheme.primaryLight,
                                onTap: () => _handleSelectMedicine(item),
                                child: content,
                              );
                            },
                          ),
                        ),
                      if (_lastQueried != null && _lastQueried!.isNotEmpty) ...[
                        const Divider(height: 1, color: AppTheme.border),
                        InkWell(
                          hoverColor: AppTheme.primaryLight,
                          splashColor: AppTheme.primaryLight,
                          onTap: () => _handleViewAll(_lastQueried!),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: AppTheme.primaryDark,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    "Xem tất cả kết quả cho '$_lastQueried'",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: AppTheme.primaryDark,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasText = widget.controller.text.isNotEmpty;

    return TapRegion(
      groupId: _tapGroupId,
      child: CompositedTransformTarget(
        link: _layerLink,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                _closeDropdown(unfocus: true),
          },
          child: Container(
            key: _targetKey,
            decoration: AppTheme.softCardDecoration(radius: 16),
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              textInputAction: TextInputAction.search,
              onChanged: _onTextChanged,
              onSubmitted: (_) => _handleSubmit(),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14.5,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.primary,
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasText)
                      IconButton(
                        tooltip: 'Xóa từ khóa',
                        onPressed: _handleClear,
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppTheme.textSecondary,
                          size: 19,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Tìm kiếm',
                      onPressed: _handleSubmit,
                      icon: const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppTheme.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionRowTile extends StatelessWidget {
  const _SuggestionRowTile({
    required this.medicine,
    required this.mode,
    required this.query,
  });

  final Medicine medicine;
  final MedicineSearchMode mode;
  final String query;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      if ((medicine.genericName ?? '').trim().isNotEmpty)
        medicine.genericName!.trim(),
      if ((medicine.packagingSpec ?? '').trim().isNotEmpty)
        medicine.packagingSpec!.trim()
      else if (mode == MedicineSearchMode.adminInventory)
        medicine.unit,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          MedicineThumbnail(
            imageUrl: medicine.imageUrl,
            size: 44,
            borderRadius: 10,
            padding: 3,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _HighlightedNameText(
                  text: medicine.displayName,
                  query: query,
                ),
                if (subtitleParts.isNotEmpty ||
                    (mode == MedicineSearchMode.adminMedicine &&
                        !medicine.isActive)) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (subtitleParts.isNotEmpty)
                        Flexible(
                          child: Text(
                            subtitleParts.join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      if (mode == MedicineSearchMode.adminMedicine &&
                          !medicine.isActive) ...[
                        if (subtitleParts.isNotEmpty) const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: const Text(
                            'Đang ẩn',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          _buildTrailing(),
        ],
      ),
    );
  }

  Widget _buildTrailing() {
    switch (mode) {
      case MedicineSearchMode.customer:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatPrice(medicine.price),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 3),
            _SaleClassificationChip(
              classification: medicine.saleClassification,
            ),
          ],
        );

      case MedicineSearchMode.adminMedicine:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatPrice(medicine.price),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Tồn: ${medicine.stock}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                _SaleClassificationChip(
                  classification: medicine.saleClassification,
                ),
              ],
            ),
          ],
        );

      case MedicineSearchMode.adminInventory:
        final stockColor = medicine.stock <= 0
            ? AppTheme.error
            : medicine.stock <= 10
                ? AppTheme.warning
                : AppTheme.success;
        return Text(
          'Còn ${medicine.stock} ${medicine.unit}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: stockColor,
          ),
        );
    }
  }
}

class _SaleClassificationChip extends StatelessWidget {
  const _SaleClassificationChip({required this.classification});

  final String classification;

  @override
  Widget build(BuildContext context) {
    final upper = classification.toUpperCase();
    final isRx = upper == 'RX';
    final isOtc = upper == 'OTC';
    final label = isRx
        ? 'Rx'
        : isOtc
            ? 'OTC'
            : 'Khác';
    final bgColor = isRx
        ? const Color(0xFFFEF3C7)
        : isOtc
            ? AppTheme.primaryLight
            : const Color(0xFFF1F5F9);
    final fgColor = isRx
        ? const Color(0xFFB45309)
        : isOtc
            ? AppTheme.primaryDark
            : AppTheme.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fgColor,
        ),
      ),
    );
  }
}

class _HighlightedNameText extends StatelessWidget {
  const _HighlightedNameText({required this.text, required this.query});

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    const baseStyle = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      color: AppTheme.textPrimary,
    );
    const highlightStyle = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w800,
      color: AppTheme.primaryDark,
    );

    final matchRange = _findFoldedMatchRange(text, query);
    if (matchRange == null) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: baseStyle,
        children: [
          if (matchRange.$1 > 0) TextSpan(text: text.substring(0, matchRange.$1)),
          TextSpan(
            text: text.substring(matchRange.$1, matchRange.$2),
            style: highlightStyle,
          ),
          if (matchRange.$2 < text.length)
            TextSpan(text: text.substring(matchRange.$2)),
        ],
      ),
    );
  }
}

const List<String> _viDiacriticGroups = [
  'aàáạảãâầấậẩẫăằắặẳẵ',
  'eèéẹẻẽêềếệểễ',
  'iìíịỉĩ',
  'oòóọỏõôồốộổỗơờớợởỡ',
  'uùúụủũưừứựửữ',
  'yỳýỵỷỹ',
  'dđ',
];

final Map<String, String> _viCharMap = () {
  final map = <String, String>{};
  for (final group in _viDiacriticGroups) {
    final base = group[0];
    for (var i = 1; i < group.length; i++) {
      map[group[i]] = base;
    }
  }
  return map;
}();

String _foldClientSearch(String input) {
  final lower = input.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    if (rune >= 0x0300 && rune <= 0x036F) continue;
    final ch = String.fromCharCode(rune);
    buffer.write(_viCharMap[ch] ?? ch);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

(int, int)? _findFoldedMatchRange(String source, String query) {
  final foldedQuery = _foldClientSearch(query);
  if (foldedQuery.isEmpty) return null;

  final foldedChars = <String>[];
  final startIndices = <int>[];
  final endIndices = <int>[];

  var idx = 0;
  var prevWasSpace = true;
  for (final unit in source.runes) {
    final charStr = String.fromCharCode(unit);
    final charLen = charStr.length;
    if (unit >= 0x0300 && unit <= 0x036F) {
      if (endIndices.isNotEmpty) {
        endIndices[endIndices.length - 1] = idx + charLen;
      }
      idx += charLen;
      continue;
    }

    final folded = _viCharMap[charStr.toLowerCase()] ?? charStr.toLowerCase();
    final isSpace = folded.trim().isEmpty;
    if (isSpace) {
      if (!prevWasSpace) {
        foldedChars.add(' ');
        startIndices.add(idx);
        endIndices.add(idx + charLen);
        prevWasSpace = true;
      }
    } else {
      foldedChars.add(folded);
      startIndices.add(idx);
      endIndices.add(idx + charLen);
      prevWasSpace = false;
    }
    idx += charLen;
  }

  final foldedSource = foldedChars.join();
  final matchPos = foldedSource.indexOf(foldedQuery);
  if (matchPos < 0) return null;

  final origStart = startIndices[matchPos];
  final origEnd = endIndices[matchPos + foldedQuery.length - 1];
  return (origStart, origEnd);
}
