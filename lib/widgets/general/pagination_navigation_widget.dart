import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';

import '../../utils/input_formatting.dart';
import '../../utils/pagination_utils.dart';

class PaginationNavigationWidget extends StatefulWidget {
  final int currentPage;
  final int totalPages;
  final int pageSize;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onFirst;
  final VoidCallback onLast;
  final void Function(int) jumpToPage;
  final ValueChanged<int> onPageSizeChanged;
  final TextEditingController jumpController;
  final bool isLoading;

  const PaginationNavigationWidget({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.pageSize,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onFirst,
    required this.onLast,
    required this.jumpToPage,
    required this.onPageSizeChanged,
    required this.isLoading,
    required this.jumpController,
  }) : assert(
         pageSize == 5 ||
             pageSize == 10 ||
             pageSize == 20 ||
             pageSize == 50 ||
             pageSize == 100 ||
             pageSize == 500 ||
             pageSize == 1000 ||
             pageSize == 2000,
         'pageSize must be one of the supported pagination options.',
       );

  @override
  State<PaginationNavigationWidget> createState() =>
      _PaginationNavigationWidgetState();
}

class _PaginationNavigationWidgetState
    extends State<PaginationNavigationWidget> {
  static const _animationDuration = Duration(milliseconds: 220);
  static const _animationCurve = Curves.easeInOutCubic;

  bool _isJumping = false;

  @override
  void initState() {
    super.initState();
    _syncJumpController();
  }

  @override
  void didUpdateWidget(covariant PaginationNavigationWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isJumping && oldWidget.currentPage != widget.currentPage) {
      _syncJumpController();
    }
  }

  void _syncJumpController() {
    final text = widget.currentPage.toString();
    widget.jumpController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _showJumpField() {
    _syncJumpController();
    setState(() => _isJumping = true);
  }

  void _hideJumpField() {
    FocusScope.of(context).unfocus();
    setState(() => _isJumping = false);
    _syncJumpController();
  }

  void _submitJump([String? value]) {
    if (widget.isLoading) return;

    final page = int.tryParse((value ?? widget.jumpController.text).trim());
    if (page == null || page < 1 || page > widget.totalPages) return;

    widget.jumpToPage(page);
    _hideJumpField();
  }

  Widget _navigationButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    bool filled = false,
  }) {
    final effectiveOnPressed = widget.isLoading ? null : onPressed;
    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size.square(44),
      maximumSize: const Size.square(44),
      backgroundColor: filled ? AppTheme.primaryColor : null,
      foregroundColor: filled ? Colors.white : null,
      disabledBackgroundColor: filled ? Colors.grey.withAlpha(40) : null,
      disabledForegroundColor: filled ? Colors.grey : null,
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    if (filled) {
      return IconButton.filled(
        style: buttonStyle,
        visualDensity: VisualDensity.compact,
        tooltip: tooltip,
        onPressed: effectiveOnPressed,
        icon: Icon(icon),
      );
    }

    return IconButton(
      style: buttonStyle,
      visualDensity: VisualDensity.compact,
      tooltip: tooltip,
      onPressed: effectiveOnPressed,
      icon: Icon(icon),
    );
  }

  Widget _buildCollapsingGroup({
    required AlignmentGeometry alignment,
    required Widget child,
  }) {
    return ClipRect(
      child: AnimatedSize(
        duration: _animationDuration,
        curve: _animationCurve,
        alignment: alignment,
        child: _isJumping ? const SizedBox.shrink() : child,
      ),
    );
  }

  Widget _buildPageControl(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        ClipRect(
          child: AnimatedSize(
            duration: _animationDuration,
            curve: _animationCurve,
            alignment: Alignment.centerLeft,
            child: _isJumping
                ? Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: Theme.of(context).textTheme.labelLarge,
                      ),
                      onPressed: _hideJumpField,
                      child: const Text('Close'),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
        Expanded(
          child: _isJumping
              ? TextFormField(
                  enabled: !widget.isLoading,
                  controller: widget.jumpController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.go,
                  inputFormatters: [InputFormatting.digitsOnly],
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                  onFieldSubmitted: _submitJump,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Page 1-${widget.totalPages}',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                  ),
                )
              : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    color: Colors.blueGrey.withAlpha(40),
                  ),
                  child: Text(
                    'Pg: ${widget.currentPage}/${widget.totalPages}',
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
        ),

        // const SizedBox(width: 8),
        IconButton(
          style: IconButton.styleFrom(
            minimumSize: const Size.square(44),
            maximumSize: const Size.square(44),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          visualDensity: VisualDensity.compact,
          tooltip: _isJumping ? 'Go to page' : 'Jump to page',
          onPressed: widget.isLoading
              ? null
              : _isJumping
              ? _submitJump
              : _showJumpField,
          icon: Icon(
            _isJumping ? Icons.arrow_forward_rounded : Icons.search_rounded,
            size: 17,
          ),
        ),
      ],
    );
  }

  Widget _buildPageSizeSelector(BuildContext context) {
    return Tooltip(
      message: 'Rows per page',
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: widget.pageSize,
          isDense: true,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(Icons.arrow_drop_down_rounded, size: 18),
          style: Theme.of(context).textTheme.labelLarge,
          onChanged: widget.isLoading
              ? null
              : (value) {
                  if (value == null || value == widget.pageSize) return;
                  widget.onPageSizeChanged(value);
                },
          selectedItemBuilder: (context) => PaginationUtils.pageSizeOptions
              .map(
                (size) => Align(
                  alignment: Alignment.center,
                  child: Text(
                    '$size/pg',
                  ),
                ),
              )
              .toList(),
          items: PaginationUtils.pageSizeOptions
              .map(
                (size) => DropdownMenuItem<int>(
                  value: size,
                  child: Text(
                    size.toString(),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withAlpha(90),
              ),
            ),
          ),
          child: SizedBox(
            height: 36,
            child: Row(
              children: [
                _buildCollapsingGroup(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _navigationButton(
                        tooltip: 'Go to first page',
                        icon: Icons.keyboard_double_arrow_left_rounded,
                        onPressed: widget.currentPage == 1
                            ? null
                            : widget.onFirst,
                      ),
                      const SizedBox(width: 2),
                      _navigationButton(
                        tooltip: 'Go to previous page',
                        icon: Icons.chevron_left_rounded,
                        filled: true,
                        onPressed: widget.canGoPrevious
                            ? widget.onPrevious
                            : null,
                      ),
                      const SizedBox(width: 8),
                      _buildPageSizeSelector(context),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
                Expanded(child: _buildPageControl(context)),
                _buildCollapsingGroup(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 8),
                      _navigationButton(
                        tooltip: 'Go to next page',
                        icon: Icons.chevron_right_rounded,
                        filled: true,
                        onPressed: widget.canGoNext ? widget.onNext : null,
                      ),
                      const SizedBox(width: 2),
                      _navigationButton(
                        tooltip: 'Go to last page',
                        icon: Icons.keyboard_double_arrow_right_rounded,
                        onPressed: widget.currentPage == widget.totalPages
                            ? null
                            : widget.onLast,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
