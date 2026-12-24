import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_bulk_models.dart';
import '../../../providers/employeeProviders/employee_bulk_providers.dart';
import '../../../repositories/employeeRepositories/employee_bulk_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../../utils/date_formats.dart';

// The job-based bulk upload: the dialog that takes a filled-in template through
// check → review → import, the history of past uploads, and the list of rows
// that need attention both of them show. Written for the employee upload and
// shared by Employee Benefits and Employee Deductions, which differ only in the
// repository (their routes), the formats the user may use and a few words.

/// The largest file the server takes (25 MB).
const int employeeBulkMaxBytes = 25 * 1024 * 1024;

/// Gives everything under [child] the feature's own repository, when it is not
/// the employee one the app registers: the sheets and the rows list read it
/// from the tree.
Widget _withRepository(EmployeeBulkRepository? repository, Widget child) =>
    repository == null
    ? child
    : Provider<EmployeeBulkRepository>.value(value: repository, child: child);

/// What a row of the file creates, in "from an Excel sheet" form.
String _sourceNoun(EmployeeBulkFormat format) => switch (format) {
  EmployeeBulkFormat.xlsx => 'an Excel sheet',
  EmployeeBulkFormat.csv => 'a CSV file',
  EmployeeBulkFormat.json => 'a JSON file',
};

String _fileSize(int? bytes) {
  if (bytes == null) return 'Error reading size';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

Color _jobColor(String status) => switch (status) {
  EmployeeBulkStatus.completed => AppStatusColors.base(StatusTone.success),
  EmployeeBulkStatus.partial => AppStatusColors.base(StatusTone.warning),
  EmployeeBulkStatus.failed => AppTheme.dangerColor,
  EmployeeBulkStatus.cancelled => AppStatusColors.base(StatusTone.neutral),
  EmployeeBulkStatus.validated => AppStatusColors.base(StatusTone.info),
  _ => AppStatusColors.base(StatusTone.neutral),
};

// ── Upload dialog ───────────────────────────────────────────────────────────

/// The bulk upload sheet for one company. [onCompleted] runs once when an import
/// finishes, so the list behind it can reload.
///
/// For employees nothing but the company is needed. Another feature passes its
/// own [repository], the [formats] the user holds the permission for (a chooser
/// shows when there is more than one), the [title] and what the file does
/// ([intro], then the company, then the format and [rowNoun]).
class EmployeeBulkUploadModal extends StatelessWidget {
  final int companyId;
  final String companyName;
  final void Function(EmployeeBulkJob job)? onCompleted;
  final EmployeeBulkRepository? repository;
  final List<EmployeeBulkFormat> formats;
  final String title;
  final String intro;
  final String rowNoun;

  /// The record the upload is scoped to (see
  /// [EmployeeBulkUploadProvider.params]).
  final Map<String, String> params;

  const EmployeeBulkUploadModal({
    super.key,
    required this.companyId,
    required this.companyName,
    this.onCompleted,
    this.repository,
    this.formats = const [EmployeeBulkFormat.xlsx],
    this.title = 'Bulk Upload Employees',
    this.intro = 'Create or update employees of ',
    this.rowNoun = 'employee',
    this.params = const {},
  });

  @override
  Widget build(BuildContext context) {
    return _withRepository(
      repository,
      Builder(
        builder: (context) => ChangeNotifierProvider(
          create: (_) => EmployeeBulkUploadProvider(
            repository: context.read<EmployeeBulkRepository>(),
            companyId: companyId,
            formats: formats,
            params: params,
            onCompleted: onCompleted,
          )..loadOptions(),
          child: _UploadBody(
            companyName: companyName,
            title: title,
            intro: intro,
            rowNoun: rowNoun,
          ),
        ),
      ),
    );
  }
}

class _UploadBody extends StatelessWidget {
  final String companyName;
  final String title;
  final String intro;
  final String rowNoun;

  const _UploadBody({
    required this.companyName,
    required this.title,
    required this.intro,
    required this.rowNoun,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeBulkUploadProvider>();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.upload_file_rounded,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _content(context, provider)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    EmployeeBulkUploadProvider provider,
  ) {
    switch (provider.stage) {
      case EmployeeBulkStage.choose:
        return _choose(context, provider);
      case EmployeeBulkStage.working:
        return [
          _JobTimeline(job: provider.job),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Run in background'),
          ),
        ];
      case EmployeeBulkStage.review:
        return _review(context, provider);
      case EmployeeBulkStage.done:
      case EmployeeBulkStage.failed:
        return _finished(context, provider);
    }
  }

  List<Widget> _choose(
    BuildContext context,
    EmployeeBulkUploadProvider provider,
  ) {
    final theme = Theme.of(context);
    if (provider.optionsStatus == DataUiStatus.initial ||
        provider.optionsStatus == DataUiStatus.loading) {
      return const [SkeletonLoaderCard(height: 200)];
    }
    if (provider.optionsStatus == DataUiStatus.error) {
      return [
        Text(
          provider.optionsError ?? 'Could not load the upload options',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: provider.loadOptions,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Retry'),
        ),
      ];
    }

    final spec = provider.spec;
    final file = provider.file;
    final format = provider.format;
    return [
      Text.rich(
        TextSpan(
          text: intro,
          children: [
            TextSpan(
              text: companyName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(
              text: ' from ${_sourceNoun(format)} — one row per $rowNoun.',
            ),
          ],
        ),
        style: theme.textTheme.labelLarge,
      ),
      if (provider.formats.length > 1) ...[
        const SizedBox(height: 16),
        const _SectionLabel('File format'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final option in provider.formats)
              ChoiceChip(
                label: Text(option.label),
                selected: option == format,
                onSelected: provider.isBusy
                    ? null
                    : (_) => provider.setFormat(option),
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      const _SectionLabel('Step 1 — Download the template'),
      const SizedBox(height: 8),
      ElevatedButton.icon(
        onPressed: provider.isDownloadingTemplate
            ? null
            : provider.downloadTemplate,
        icon: provider.isDownloadingTemplate
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.download_rounded),
        label: Text('Download ${format.label} Template'),
      ),
      if (spec != null && spec.prepopulates)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'This template arrives pre-filled — just edit the rows.',
            style: theme.textTheme.labelMedium,
          ),
        ),
      if (spec != null && spec.instructions.isNotEmpty) ...[
        const SizedBox(height: 12),
        _InstructionsCard(lines: spec.instructions),
      ],
      const SizedBox(height: 20),
      const _SectionLabel('Step 2 — Upload the filled-in file'),
      const SizedBox(height: 8),
      if (file != null)
        _PickedFile(file: file, onRemove: () => provider.setFile(null)),
      OutlinedButton.icon(
        onPressed: provider.isBusy ? null : () => _pick(provider),
        icon: const Icon(Icons.attach_file_rounded),
        label: Text(file == null ? 'Choose File' : 'Choose Another File'),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          '${format.hint} up to 25 MB. Nothing is created yet — your file is '
          'checked first and you get to review the result.',
          style: theme.textTheme.labelMedium,
        ),
      ),
      const SizedBox(height: 20),
      ElevatedButton.icon(
        onPressed: file == null || provider.isBusy ? null : provider.upload,
        icon: provider.busyAction == 'start'
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.upload_rounded),
        label: const Text('Upload & Check'),
      ),
    ];
  }

  Future<void> _pick(EmployeeBulkUploadProvider provider) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: provider.format.uploadExtensions,
    );
    if (file == null) return;
    final size = await file.length();
    if (size == null || size > employeeBulkMaxBytes) {
      CustomToast.showToast(
        size == null
            ? 'Failed to get file size'
            : '${file.name} is larger than 25 MB and was not added',
        type: ToastType.warning,
      );
      return;
    }
    provider.setFile(file);
  }

  List<Widget> _review(
    BuildContext context,
    EmployeeBulkUploadProvider provider,
  ) {
    final theme = Theme.of(context);
    final job = provider.job!;
    final strict = provider.strict;
    final canImport = job.validRows > 0 && !(strict && job.invalidRows > 0);
    return [
      _JobTimeline(job: job),
      const SizedBox(height: 16),
      _CountTiles(
        tiles: [
          _Count(
            'Rows found',
            job.totalRows,
            AppStatusColors.base(StatusTone.neutral),
          ),
          _Count(
            'Ready to import',
            job.validRows,
            AppStatusColors.base(StatusTone.success),
          ),
          _Count('Need attention', job.invalidRows, AppTheme.dangerColor),
        ],
      ),
      const SizedBox(height: 16),
      if (job.invalidRows > 0) ...[
        EmployeeBulkRowsList(jobId: job.id),
        const SizedBox(height: 12),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: strict,
          onChanged: provider.isBusy
              ? null
              : (v) => provider.setStrict(v == true),
          title: Text(
            'Require every row to be valid (import nothing until the file is clean)',
            style: theme.textTheme.labelLarge,
          ),
        ),
        OutlinedButton.icon(
          onPressed: provider.downloadErrorReport,
          icon: const Icon(Icons.download_rounded),
          label: const Text('Download error report'),
        ),
      ] else
        _Banner(
          icon: Icons.check_circle_outline_rounded,
          color: AppStatusColors.base(StatusTone.success),
          text: 'Every row passed. Import when you are ready.',
        ),
      const SizedBox(height: 20),
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: provider.isBusy ? null : provider.cancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.dangerColor,
              ),
              child: provider.busyAction == 'cancel'
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Discard'),
            ),
          ),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: canImport && !provider.isBusy ? provider.commit : null,
              icon: provider.busyAction == 'commit'
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                strict
                    ? 'Import all ${job.totalRows} rows'
                    : 'Import ${job.validRows} valid row${job.validRows == 1 ? '' : 's'}',
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _finished(
    BuildContext context,
    EmployeeBulkUploadProvider provider,
  ) {
    final job = provider.job!;
    return [
      _JobTimeline(job: job),
      const SizedBox(height: 16),
      _CountTiles(
        tiles: [
          _Count(
            'Imported',
            job.committedRows,
            AppStatusColors.base(StatusTone.success),
          ),
          _Count('Failed', job.failedRows, AppTheme.dangerColor),
          _Count(
            'Skipped',
            job.skippedRows,
            AppStatusColors.base(StatusTone.warning),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (job.hasRowProblems) ...[
        EmployeeBulkRowsList(jobId: job.id),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: provider.downloadErrorReport,
          icon: const Icon(Icons.download_rounded),
          label: const Text('Download error report'),
        ),
        const SizedBox(height: 12),
      ],
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: provider.startOver,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Upload another'),
            ),
          ),
          Expanded(
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    ];
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
  );
}

class _InstructionsCard extends StatelessWidget {
  final List<String> lines;

  const _InstructionsCard({required this.lines});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: context.statusColors.fill(StatusTone.info),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          for (final line in lines)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: textTheme.labelLarge),
                Expanded(child: Text(line, style: textTheme.labelLarge)),
              ],
            ),
        ],
      ),
    );
  }
}

class _PickedFile extends StatelessWidget {
  final PlatformFile file;
  final VoidCallback onRemove;

  const _PickedFile({required this.file, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.table_chart_outlined),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        titleTextStyle: textTheme.bodySmall,
        subtitle: Text(
          _fileSize(file.lengthSync()),
          style: textTheme.labelMedium,
        ),
        trailing: IconButton(
          tooltip: 'Remove file',
          onPressed: onRemove,
          icon: const Icon(Icons.close_rounded),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _Banner({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: palette.tint(color),
      ),
      child: Row(
        spacing: 8,
        children: [
          Icon(icon, color: palette.readableGraphic(color), size: 20),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

class _Count {
  final String label;
  final int value;
  final Color color;

  const _Count(this.label, this.value, this.color);
}

class _CountTiles extends StatelessWidget {
  final List<_Count> tiles;

  const _CountTiles({required this.tiles});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.statusColors;
    return Row(
      spacing: 8,
      children: [
        for (final tile in tiles)
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                color: palette.tint(tile.color),
              ),
              child: Column(
                children: [
                  Text(
                    '${tile.value}',
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: palette.readable(tile.color),
                    ),
                  ),
                  Text(
                    tile.label,
                    textAlign: TextAlign.center,
                    style: textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Where a job is: Reading → Checking → Review → Importing → Completed, a
/// progress bar and the server's own message about it (written to be shown).
class _JobTimeline extends StatelessWidget {
  final EmployeeBulkJob? job;

  const _JobTimeline({required this.job});

  static const _steps = [
    ('Uploading', <String>[]),
    ('Reading file', [EmployeeBulkStatus.queued, EmployeeBulkStatus.parsing]),
    ('Checking rows', [EmployeeBulkStatus.validating]),
    ('Review', [EmployeeBulkStatus.validated]),
    ('Importing', [EmployeeBulkStatus.committing]),
    ('Completed', [EmployeeBulkStatus.completed, EmployeeBulkStatus.partial]),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = job?.status;
    final failed =
        status == EmployeeBulkStatus.failed ||
        status == EmployeeBulkStatus.cancelled;
    var current = _steps.indexWhere((step) => step.$2.contains(status));
    if (current < 0) current = 0;
    final progress = failed
        ? 1.0
        : ((job?.progressPercent ?? 0).clamp(0, 100)) / 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            for (var i = 0; i < _steps.length; i++)
              _step(context, theme, i, current, failed, status),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: status == null ? null : progress,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: failed
              ? context.statusColors.readableGraphic(AppTheme.dangerColor)
              : status == EmployeeBulkStatus.partial
              ? context.statusColors.readableGraphic(
                  AppStatusColors.base(StatusTone.warning),
                )
              : status == EmployeeBulkStatus.completed
              ? context.statusColors.readableGraphic(
                  AppStatusColors.base(StatusTone.success),
                )
              : null,
        ),
        const SizedBox(height: 8),
        Text(
          job == null
              ? 'Uploading your file…'
              : (job!.statusMessage.isEmpty ? 'Waiting…' : job!.statusMessage),
          style: theme.textTheme.labelLarge?.copyWith(
            color: failed ? AppTheme.dangerColor : null,
          ),
        ),
        if (job?.isStale == true && !failed)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'This job has not reported progress for a while. An '
              'administrator can recover it on the server.',
              style: theme.textTheme.labelMedium?.copyWith(
                color: context.statusColors.text(StatusTone.warning),
              ),
            ),
          ),
      ],
    );
  }

  Widget _step(
    BuildContext context,
    ThemeData theme,
    int index,
    int current,
    bool failed,
    String? status,
  ) {
    final (label, matches) = _steps[index];
    final isDone = index < current;
    final isActive = index == current && !failed;
    final isFailedHere = failed && index == current;
    final isLast = index == _steps.length - 1;
    final isFinished = isLast && matches.contains(status);
    final waitsForUser =
        isActive && matches.contains(EmployeeBulkStatus.validated);

    IconData icon = Icons.radio_button_unchecked_rounded;
    Color? color = theme.hintColor;
    if (isFailedHere) {
      icon = Icons.cancel_rounded;
      color = AppTheme.dangerColor;
    } else if (isDone || isFinished) {
      icon = Icons.check_circle_rounded;
      color = AppStatusColors.base(StatusTone.success);
    } else if (waitsForUser) {
      icon = Icons.edit_note_rounded;
      color = AppStatusColors.base(StatusTone.warning);
    } else if (isActive) {
      icon = Icons.autorenew_rounded;
      color = theme.colorScheme.primary;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(
          icon,
          size: 16,
          color: context.statusColors.readableGraphic(color),
        ),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: isDone || isActive || isFailedHere
                ? FontWeight.bold
                : null,
            color: isFailedHere ? AppTheme.dangerColor : null,
          ),
        ),
      ],
    );
  }
}

// ── Rows that need attention ────────────────────────────────────────────────

/// A job's rejected rows (first 25, more on request): the row number, the
/// employee ID it named and why it was refused.
class EmployeeBulkRowsList extends StatelessWidget {
  final String jobId;

  const EmployeeBulkRowsList({super.key, required this.jobId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      key: ValueKey(jobId),
      create: (_) => EmployeeBulkRowsProvider(
        repository: context.read<EmployeeBulkRepository>(),
        jobId: jobId,
      )..load(),
      child: const _RowsBody(),
    );
  }
}

class _RowsBody extends StatelessWidget {
  const _RowsBody();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeBulkRowsProvider>();
    final theme = Theme.of(context);
    switch (provider.status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator(),
        );
      case DataUiStatus.error:
        return Column(
          children: [
            Text(provider.error ?? 'Could not load the rows'),
            TextButton.icon(
              onPressed: provider.load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        );
      case DataUiStatus.empty:
        return Text(
          'No rows need attention.',
          style: theme.textTheme.labelLarge,
        );
      case DataUiStatus.loaded:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              'Rows that need attention (${provider.totalCount})',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            for (final row in provider.rows) _RowTile(row: row),
            if (provider.hasMore)
              Center(
                child: TextButton(
                  onPressed: provider.isLoadingMore ? null : provider.loadMore,
                  child: Text(
                    provider.isLoadingMore ? 'Loading…' : 'Load More',
                  ),
                ),
              ),
          ],
        );
    }
  }
}

class _RowTile extends StatelessWidget {
  final EmployeeBulkRow row;

  const _RowTile({required this.row});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = row.documentKey;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: AppTheme.dangerColor.withAlpha(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            key == null
                ? 'Row ${row.rowNumber}'
                : 'Row ${row.rowNumber} • $key',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          for (final problem in row.problems)
            Text(
              problem,
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppTheme.dangerColor,
              ),
            ),
        ],
      ),
    );
  }
}

// ── History ─────────────────────────────────────────────────────────────────

/// The upload history sheet: the company's past jobs with their counts, the way
/// to import a checked one that was left waiting and to download an error report.
class EmployeeBulkHistoryModal extends StatelessWidget {
  final int companyId;
  final bool canImport;
  final void Function(EmployeeBulkJob job)? onCompleted;

  /// The feature's own repository and sheet title, as for the upload sheet.
  final EmployeeBulkRepository? repository;
  final String title;

  const EmployeeBulkHistoryModal({
    super.key,
    required this.companyId,
    this.canImport = true,
    this.onCompleted,
    this.repository,
    this.title = 'Employee Bulk Upload History',
  });

  @override
  Widget build(BuildContext context) {
    return _withRepository(
      repository,
      Builder(
        builder: (context) => ChangeNotifierProvider(
          create: (_) => EmployeeBulkHistoryProvider(
            repository: context.read<EmployeeBulkRepository>(),
            companyId: companyId,
            onCompleted: onCompleted,
          )..load(),
          child: _HistoryBody(canImport: canImport, title: title),
        ),
      ),
    );
  }
}

class _HistoryBody extends StatefulWidget {
  final bool canImport;
  final String title;

  const _HistoryBody({required this.canImport, required this.title});

  @override
  State<_HistoryBody> createState() => _HistoryBodyState();
}

class _HistoryBodyState extends State<_HistoryBody> {
  String? _expandedId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeBulkHistoryProvider>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.history_rounded,
              title: widget.title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _content(context, provider)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    EmployeeBulkHistoryProvider provider,
  ) {
    final theme = Theme.of(context);
    switch (provider.status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        if (provider.jobs.isNotEmpty) break;
        return const [
          SkeletonLoaderCard(height: 110),
          SkeletonLoaderCard(height: 110),
        ];
      case DataUiStatus.error:
        return [
          Text(
            provider.error ?? 'Could not load the upload history',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: provider.load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ];
      case DataUiStatus.empty:
        return [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                const Icon(Icons.history_toggle_off_rounded, size: 56),
                const SizedBox(height: 12),
                Text(
                  'No bulk uploads yet',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ];
      case DataUiStatus.loaded:
        break;
    }

    return [
      for (final job in provider.jobs)
        _JobCard(
          job: job,
          expanded: _expandedId == job.id,
          committing: provider.committingId == job.id,
          canImport: widget.canImport,
          onToggle: () => setState(
            () => _expandedId = _expandedId == job.id ? null : job.id,
          ),
          onImport: () => provider.commitJob(job),
          onErrorReport: () => provider.downloadErrorReport(job),
        ),
      if (provider.totalPages > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: provider.canGoPrevious
                    ? provider.goToPreviousPage
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
                label: const Text('Previous'),
              ),
              Text(
                '${provider.page} / ${provider.totalPages}',
                style: theme.textTheme.labelLarge,
              ),
              TextButton.icon(
                onPressed: provider.canGoNext ? provider.goToNextPage : null,
                icon: const Icon(Icons.chevron_right_rounded),
                iconAlignment: IconAlignment.end,
                label: const Text('Next'),
              ),
            ],
          ),
        ),
    ];
  }
}

class _JobCard extends StatelessWidget {
  final EmployeeBulkJob job;
  final bool expanded;
  final bool committing;
  final bool canImport;
  final VoidCallback onToggle;
  final VoidCallback onImport;
  final VoidCallback onErrorReport;

  const _JobCard({
    required this.job,
    required this.expanded,
    required this.committing,
    required this.canImport,
    required this.onToggle,
    required this.onImport,
    required this.onErrorReport,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final when = job.createdAt == null
        ? '—'
        : dateFormat('dd MMM yyyy, hh:mm a').format(job.createdAt!.toLocal());
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: job.hasRowProblems ? onToggle : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      job.originalFilename ?? 'Upload #${job.id}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SolidColorChip(
                    label: job.statusDisplay.isEmpty
                        ? job.status
                        : job.statusDisplay,
                    color: _jobColor(job.status),
                    fontSize: theme.textTheme.labelLarge?.fontSize,
                  ),
                ],
              ),
              Text(
                [
                  if (job.createdByName != null) job.createdByName!,
                  when,
                ].join(' • '),
                style: theme.textTheme.labelMedium,
              ),
              Wrap(
                spacing: 12,
                runSpacing: 2,
                children: [
                  _stat(theme, 'Rows', job.totalRows),
                  _stat(theme, 'Valid', job.validRows),
                  _stat(theme, 'Invalid', job.invalidRows),
                  _stat(theme, 'Imported', job.committedRows),
                  _stat(theme, 'Failed', job.failedRows),
                ],
              ),
              if (job.isWorking)
                LinearProgressIndicator(
                  value: job.progressPercent / 100,
                  minHeight: 4,
                ),
              if (job.statusMessage.isNotEmpty)
                Text(job.statusMessage, style: theme.textTheme.labelMedium),
              Wrap(
                spacing: 8,
                children: [
                  if (job.isAwaitingConfirmation &&
                      canImport &&
                      job.validRows > 0)
                    ElevatedButton.icon(
                      onPressed: committing ? null : onImport,
                      icon: committing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text('Import ${job.validRows} valid'),
                    ),
                  if (job.hasErrorReport)
                    OutlinedButton.icon(
                      onPressed: onErrorReport,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Error report'),
                    ),
                  if (job.hasRowProblems)
                    TextButton.icon(
                      onPressed: onToggle,
                      icon: Icon(
                        expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                      ),
                      label: Text(expanded ? 'Hide rows' : 'Show rows'),
                    ),
                ],
              ),
              if (expanded) EmployeeBulkRowsList(jobId: job.id),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(ThemeData theme, String label, int value) => Text.rich(
    TextSpan(
      text: '$label: ',
      children: [
        TextSpan(
          text: '$value',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ),
    style: theme.textTheme.labelLarge,
  );
}
