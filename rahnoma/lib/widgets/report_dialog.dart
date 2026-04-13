// lib/widgets/report_dialog.dart
import 'package:flutter/material.dart';
import '../services/report_service.dart';
import '../i18n/app_localizations.dart';

class ReportDialog extends StatefulWidget {
  final String propertyId;
  final String propertyTitle;
  final String propertyOwnerId;

  const ReportDialog({
    Key? key,
    required this.propertyId,
    required this.propertyTitle,
    required this.propertyOwnerId,
  }) : super(key: key);

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  final _descCtrl = TextEditingController();
  String? _selectedReason;
  bool _isLoading = false;

  // Reasons keys matching AppLocalizations
  final List<String> _reasons = [
    'spam',
    'scam',
    'inappropriate_content',
    'sold_unavailable',
    'wrong_info',
    'other',
  ];

  Future<void> _submit() async {
    if (_selectedReason == null) return;

    setState(() => _isLoading = true);
    try {
      await ReportService().submitReport(
        propertyId: widget.propertyId,
        propertyTitle: widget.propertyTitle,
        propertyOwnerId: widget.propertyOwnerId,
        reason: _selectedReason!,
        description: _descCtrl.text.trim(),
      );
      
      if (!mounted) return;
      Navigator.pop(context, true); // Return true on success
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return AlertDialog(
      title: Text(loc.get('report_property') ?? 'Report Property'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(loc.get('select_reason') ?? 'Select a reason:'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: _selectedReason,
              items: _reasons.map((r) {
                return DropdownMenuItem(
                  value: r,
                  child: Text(loc.get(r) ?? r),
                );
              }).toList(),
              onChanged: (v) => setState(() => _selectedReason = v),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: loc.get('description_optional') ?? 'Details (Optional)',
                border: const OutlineInputBorder(),
                hintText: loc.get('tell_us_more') ?? 'Tell us more...',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: Text(loc.get('cancel')),
        ),
        FilledButton(
          onPressed: (_selectedReason != null && !_isLoading) ? _submit : null,
          child: _isLoading 
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(loc.get('submit_report') ?? 'Report'),
        ),
      ],
    );
  }
}